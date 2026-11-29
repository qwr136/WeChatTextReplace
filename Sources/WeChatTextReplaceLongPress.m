#import "WeChatTextReplaceEditor.h"
#import "WeChatTextReplaceHooks.h"
#import "WeChatTextReplaceStore.h"
#import "WeChatTextReplaceLongPressRecognizer.h"
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <math.h>
#import <stdlib.h>

static char wechattextreplace_longPressDelegateKey;
static char wechattextreplace_longPressInstalledKey;
static dispatch_once_t wechattextreplace_longPressObserverOnce;
static NSUInteger wechattextreplace_nextTraceID;

static WeChatTextReplaceLongPressRecognizer *wechattextreplace_tracingRecognizer(UIGestureRecognizer *recognizer) {
    return [recognizer isKindOfClass:WeChatTextReplaceLongPressRecognizer.class]
        ? (WeChatTextReplaceLongPressRecognizer *)recognizer : nil;
}

static void wechattextreplace_longPressDiagnostic(NSString *stage) {
    if (stage.length == 0 || stage.length > 64) return;
    static NSMutableDictionary<NSString *, NSNumber *> *lastStageTimes;
    NSTimeInterval now = NSDate.date.timeIntervalSince1970;
    @synchronized ([NSObject class]) {
        if (lastStageTimes == nil) lastStageTimes = [NSMutableDictionary dictionary];
        NSNumber *last = lastStageTimes[stage];
        if (last != nil && now - last.doubleValue < 0.5) return;
        lastStageTimes[stage] = @(now);
    }
    [[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_recordLongPressDiagnosticStage:stage];
}

static NSString *wechattextreplace_longPressClassCode(id object) {
    if (object == nil) return @"nil";
    NSString *name = NSStringFromClass(object_getClass(object));
    if (name.length > 20) name = [name substringToIndex:20];
    return [[name componentsSeparatedByCharactersInSet:
        [[NSCharacterSet alphanumericCharacterSet] invertedSet]] componentsJoinedByString:@""];
}

// The trace is attached to the production search, not a second permissive tree walk.
@interface WeChatTextReplaceHitAudit : NSObject
@property (nonatomic, copy) NSString *wechattextreplace_reason;
@property (nonatomic, weak) UIView *wechattextreplace_view;
@property (nonatomic) BOOL wechattextreplace_coversPoint;
@property (nonatomic) BOOL wechattextreplace_frontSibling;
@property (nonatomic) BOOL wechattextreplace_decisive;
@property (nonatomic) NSUInteger wechattextreplace_visited;
@end
@implementation WeChatTextReplaceHitAudit @end

static void wechattextreplace_traceEvent(NSUInteger traceID, NSString *event) {
    if (traceID == 0 || event.length == 0) return;
    NSString *stage = [NSString stringWithFormat:@"79#%lu %@", (unsigned long)traceID, event];
    if (stage.length > 224) stage = [stage substringToIndex:224];
    [[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_recordLongPressDiagnosticStage:stage];
}

static void wechattextreplace_noteHit(WeChatTextReplaceHitAudit *audit, NSString *reason,
                                      UIView *view, CGPoint point, BOOL decisive) {
    if (audit == nil || (!decisive && audit.wechattextreplace_reason != nil)) return;
    audit.wechattextreplace_decisive = decisive;
    audit.wechattextreplace_reason = reason;
    audit.wechattextreplace_view = view;
    audit.wechattextreplace_coversPoint = view.window != nil &&
        CGRectContainsPoint(view.bounds, [view convertPoint:point fromView:view.window]);
}

static NSString *wechattextreplace_hitSummary(WeChatTextReplaceHitAudit *audit) {
    UIView *view = audit.wechattextreplace_view;
    NSMutableString *summary = [NSMutableString stringWithFormat:@"%@ %@ c=%@ p=%@ cover=%d front=%d n=%lu",
        audit.wechattextreplace_decisive ? @"blocked" : @"no_candidate_hint",
        audit.wechattextreplace_reason ?: @"no_label", wechattextreplace_longPressClassCode(view),
        wechattextreplace_longPressClassCode(view.superview), audit.wechattextreplace_coversPoint,
        audit.wechattextreplace_frontSibling, (unsigned long)audit.wechattextreplace_visited];
    if ([view isKindOfClass:UIImageView.class]) {
        UIImageView *image = (UIImageView *)view;
        CGFloat bg = view.backgroundColor ? CGColorGetAlpha(view.backgroundColor.CGColor) : 0;
        [summary appendFormat:@" im=%d hi=%d an=%d on=%d a=%.2f bg=%.2f lc=%d sub=%d",
            image.image != nil, image.highlightedImage != nil,
            image.animationImages.count > 0 || image.highlightedAnimationImages.count > 0,
            image.isAnimating, image.alpha, bg, image.layer.contents != nil,
            image.layer.sublayers.count > 0];
    }
    return summary;
}

// Only a known, empty UIKit image view is proven not to draw. Unknown subclasses,
// layer delegates/contents and even dormant image arrays remain conservative blockers.
static BOOL wechattextreplace_imageViewIsEmptyPlaceholder(UIImageView *image) {
    if (object_getClass(image) != UIImageView.class || object_getClass(image.layer) != NSClassFromString(@"CALayer")) return NO;
    if (image.image != nil || image.highlightedImage != nil || image.animationImages.count > 0 ||
        image.highlightedAnimationImages.count > 0 || image.isAnimating) return NO;
    CALayer *layer = image.layer;
    if (layer.contents != nil || layer.sublayers.count > 0 || layer.animationKeys.count > 0 ||
        (layer.delegate != nil && layer.delegate != image) || layer.borderWidth > 0 || layer.shadowOpacity > 0) return NO;
    if ((image.backgroundColor != nil && CGColorGetAlpha(image.backgroundColor.CGColor) > 0) ||
        (layer.backgroundColor != NULL && CGColorGetAlpha(layer.backgroundColor) > 0)) return NO;
    return YES;
}

@interface WeChatTextReplaceLongPressDelegate : NSObject <UIGestureRecognizerDelegate>
- (void)wechattextreplace_handleLongPress:(UILongPressGestureRecognizer *)recognizer;
@end

static BOOL wechattextreplace_longPressExcludedClass(Class cls) {
    for (Class current = cls; current != Nil; current = class_getSuperclass(current)) {
        NSString *name = [[NSString stringWithUTF8String:class_getName(current)] lowercaseString];
        for (NSString *token in @[@"messagecell", @"msgcell", @"messagecontent", @"msgcontent",
                                  @"chatcontent", @"chatroomviewcontroller", @"basechatviewcontroller",
                                  @"basechatcontent", @"basemsgcontent"]) {
            if ([name containsString:token]) {
                return YES;
            }
        }
    }
    return NO;
}

static BOOL wechattextreplace_longPressExcludedResponderChain(UIResponder *responder) {
    for (UIResponder *current = responder; current != nil; current = current.nextResponder) {
        if (wechattextreplace_longPressExcludedClass(object_getClass(current))) {
            return YES;
        }
    }
    return NO;
}

static BOOL wechattextreplace_longPressViewIsVisibleAtPoint(UIView *view, CGPoint windowPoint, WeChatTextReplaceHitAudit *audit) {
    if (view == nil || view.window == nil) return NO;
    for (UIView *ancestor = view; ancestor != nil; ancestor = ancestor.superview) {
        if (ancestor.hidden || ancestor.alpha < 0.01 || wechattextreplace_isInternalView(ancestor) ||
            [ancestor isKindOfClass:UIControl.class] || [ancestor isKindOfClass:UITextView.class]) {
            wechattextreplace_noteHit(audit, @"ancestor_hidden_control_internal", ancestor, windowPoint, YES);
            return NO;
        }
        // Clipping is geometry, not a container's custom touch-handling policy.
        CGPoint ancestorPoint = [ancestor convertPoint:windowPoint fromView:view.window];
        if (ancestor.clipsToBounds && !CGRectContainsPoint(ancestor.bounds, ancestorPoint)) {
            wechattextreplace_noteHit(audit, @"ancestor_clipped", ancestor, windowPoint, YES);
            return NO;
        }
    }
    return YES;
}

static UILabel *wechattextreplace_findTextLabelInViewWithState(UIView *view, CGPoint windowPoint,
                                                              NSUInteger depth, NSUInteger *budget,
                                                              BOOL *blocked, WeChatTextReplaceHitAudit *audit) {
    *blocked = NO;
    if (view == nil || view.hidden || view.alpha < 0.01 || view.window == nil) {
        wechattextreplace_noteHit(audit, @"hidden_or_detached", view, windowPoint, NO);
        return nil;
    }
    if (depth > 64 || *budget == 0) {
        wechattextreplace_noteHit(audit, @"budget", view, windowPoint, YES);
        *blocked = YES;
        return nil;
    }
    *budget -= 1;
    audit.wechattextreplace_visited += 1;
    CGPoint localPoint = [view convertPoint:windowPoint fromView:view.window];
    BOOL coversPoint = CGRectContainsPoint(view.bounds, localPoint);
    if (view.clipsToBounds && !coversPoint) {
        wechattextreplace_noteHit(audit, @"clipped", view, windowPoint, NO);
        return nil;
    }
    if (wechattextreplace_isInternalView(view) || [view isKindOfClass:UIControl.class] ||
        [view isKindOfClass:UITextField.class] || [view isKindOfClass:UITextView.class] ||
        wechattextreplace_longPressExcludedClass(object_getClass(view)) ||
        ([view isKindOfClass:UIWindow.class] && ((UIWindow *)view).windowLevel != UIWindowLevelNormal)) {
        *blocked = coversPoint;
        wechattextreplace_noteHit(audit, @"excluded_view", view, windowPoint, coversPoint);
        return nil;
    }
    if ([view isKindOfClass:UILabel.class]) {
        UILabel *label = (UILabel *)view;
        NSString *text = label.attributedText != nil ? label.attributedText.string : label.text;
        NSString *reason = nil;
        if (text.length == 0 || text.length > 256) reason = @"label_length";
        else if (![label pointInside:localPoint withEvent:nil]) reason = @"label_outside";
        else if (!wechattextreplace_longPressViewIsVisibleAtPoint(label, windowPoint, audit)) reason = @"ancestor_visibility";
        else if (wechattextreplace_longPressExcludedResponderChain(label)) reason = @"excluded_chain";
        if (reason == nil) return label;
        if (![reason isEqualToString:@"ancestor_visibility"])
            wechattextreplace_noteHit(audit, reason, view, windowPoint, coversPoint);
        *blocked = coversPoint;
        return nil;
    }
    for (UIView *child in view.subviews.reverseObjectEnumerator) {
        BOOL childBlocked = NO;
        UILabel *label = wechattextreplace_findTextLabelInViewWithState(child, windowPoint,
                                                                       depth + 1, budget, &childBlocked, audit);
        if (label != nil) return label;
        // Only an actual obstruction at this point stops lower siblings. Propagate it
        // through transparent wrappers; unrelated images must never abort the search.
        if (childBlocked) {
            *blocked = YES;
            return nil;
        }
    }
    UIColor *background = view.backgroundColor;
    BOOL imageBlock = [view isKindOfClass:UIImageView.class] &&
        !wechattextreplace_imageViewIsEmptyPlaceholder((UIImageView *)view);
    *blocked = coversPoint && (imageBlock ||
        (background != nil && CGColorGetAlpha(background.CGColor) * view.alpha >= 0.98));
    if (*blocked) wechattextreplace_noteHit(audit, imageBlock ? @"image_block" : @"opaque_block", view, windowPoint, YES);
    return nil;
}

static UILabel *wechattextreplace_findTextLabelInViewAudited(UIView *view, CGPoint windowPoint, WeChatTextReplaceHitAudit *audit) {
    NSUInteger budget = 512;
    BOOL blocked = NO;
    UILabel *label = wechattextreplace_findTextLabelInViewWithState(view, windowPoint, 0, &budget, &blocked, audit);
    if (label == nil) return nil;
    audit.wechattextreplace_reason = nil;
    audit.wechattextreplace_view = nil;
    audit.wechattextreplace_decisive = NO;
    // hitTest ignores noninteractive image overlays. Verify front siblings all the
    // way to the window without ever selecting a candidate outside the touch tree.
    for (UIView *branch = label; branch.superview != nil; branch = branch.superview) {
        for (UIView *front in branch.superview.subviews.reverseObjectEnumerator) {
            if (front == branch) break;
            BOOL frontBlocked = NO;
            UILabel *frontLabel = wechattextreplace_findTextLabelInViewWithState(front, windowPoint,
                                                                                0, &budget, &frontBlocked, audit);
            if (frontLabel != nil || frontBlocked) {
                audit.wechattextreplace_frontSibling = YES;
                if (frontLabel != nil) wechattextreplace_noteHit(audit, @"front_label", frontLabel, windowPoint, YES);
                return nil;
            }
        }
    }
    return label;
}

static __attribute__((unused)) UILabel *wechattextreplace_findTextLabelInView(UIView *view, CGPoint windowPoint) {
    return wechattextreplace_findTextLabelInViewAudited(view, windowPoint, nil);
}

static UIViewController *wechattextreplace_visibleControllerFrom(UIViewController *controller, UIWindow *window) {
    for (NSUInteger depth = 0; controller != nil && depth < 32; depth += 1) {
        if ([controller isKindOfClass:UINavigationController.class]) {
            UIViewController *visible = ((UINavigationController *)controller).visibleViewController;
            if (visible != nil && visible != controller) {
                controller = visible;
                continue;
            }
        }
        if ([controller isKindOfClass:UITabBarController.class]) {
            UIViewController *selected = ((UITabBarController *)controller).selectedViewController;
            if (selected != nil && selected != controller) {
                controller = selected;
                continue;
            }
        }
        UIViewController *childController = nil;
        for (UIViewController *child in controller.childViewControllers.reverseObjectEnumerator) {
            if (child.isViewLoaded && child.view.window == window) {
                childController = child;
                break;
            }
        }
        if (childController != nil && childController != controller) {
            controller = childController;
            continue;
        }
        break;
    }
    return controller;
}

static UIViewController *wechattextreplace_longPressPresenter(UIView *view, UIWindow *window) {
    for (UIResponder *responder = view; responder != nil; responder = responder.nextResponder) {
        if ([responder isKindOfClass:UIViewController.class]) {
            return (UIViewController *)responder;
        }
    }
    return wechattextreplace_visibleControllerFrom(window.rootViewController, window);
}

@implementation WeChatTextReplaceLongPressDelegate

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldReceiveTouch:(UITouch *)touch {
    if (![[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_longPressAddEnabled]) {
        wechattextreplace_longPressDiagnostic(@"switch_disabled");
        return NO;
    }
    WeChatTextReplaceLongPressRecognizer *tracing = wechattextreplace_tracingRecognizer(gestureRecognizer);
    NSUInteger traceID = tracing.wechattextreplace_traceID;
    if (traceID == 0) traceID = ++wechattextreplace_nextTraceID;
    UIWindow *gestureWindow = [gestureRecognizer.view isKindOfClass:UIWindow.class]
        ? (UIWindow *)gestureRecognizer.view : nil;
    if (touch.window == nil || touch.window != gestureWindow ||
        touch.window.windowLevel != UIWindowLevelNormal) {
        wechattextreplace_traceEvent(traceID, @"filter_window");
        return NO;
    }
    if (touch.view == nil) {
        wechattextreplace_traceEvent(traceID, @"filter_nil_view");
        return NO;
    }
    if (wechattextreplace_isInternalView(touch.view)) {
        wechattextreplace_traceEvent(traceID, @"filter_internal_view");
        return NO;
    }
    if ([touch.view isKindOfClass:UIControl.class] || [touch.view isKindOfClass:UITextField.class] ||
        [touch.view isKindOfClass:UITextView.class]) {
        NSString *stage = [NSString stringWithFormat:@"filter_control_%@", wechattextreplace_longPressClassCode(touch.view)];
        wechattextreplace_traceEvent(traceID, stage);
        return NO;
    }
    if (wechattextreplace_longPressExcludedResponderChain(touch.view)) {
        wechattextreplace_traceEvent(traceID, @"filter_chat_context");
        return NO;
    }
    CGPoint point = [touch locationInView:touch.window];
    WeChatTextReplaceHitAudit *audit = [WeChatTextReplaceHitAudit new];
    UILabel *label = wechattextreplace_findTextLabelInViewAudited(touch.view, point, audit);
    if (label == nil) {
        wechattextreplace_traceEvent(traceID, [@"reject " stringByAppendingString:wechattextreplace_hitSummary(audit)]);
        return NO;
    }
    if (tracing.wechattextreplace_traceID == 0) [tracing wechattextreplace_prepareTrace:traceID];
    wechattextreplace_traceEvent(traceID, @"touch_text_candidate");
    // On an eligible non-chat label, make native long-press menus wait for this quick-add gesture.
    for (UIView *ancestor = touch.view; ancestor != nil; ancestor = ancestor.superview) {
        for (UIGestureRecognizer *other in ancestor.gestureRecognizers) {
            if (other != gestureRecognizer && [other isKindOfClass:UILongPressGestureRecognizer.class]) {
                [other requireGestureRecognizerToFail:gestureRecognizer];
            }
        }
    }
    return YES;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer
shouldRequireFailureOfGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer {
    (void)gestureRecognizer;
    (void)otherGestureRecognizer;
    return NO;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer
shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer {
    (void)gestureRecognizer;
    (void)otherGestureRecognizer;
    return NO;
}

- (void)wechattextreplace_handleLongPress:(UILongPressGestureRecognizer *)recognizer {
    if (recognizer.state != UIGestureRecognizerStateBegan) return;
    NSUInteger traceID = wechattextreplace_tracingRecognizer(recognizer).wechattextreplace_traceID;
    wechattextreplace_traceEvent(traceID, @"gesture_began");
    if (![NSThread isMainThread] ||
        ![[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_longPressAddEnabled]) {
        wechattextreplace_traceEvent(traceID, @"gesture_rejected_disabled_or_thread");
        return;
    }
    UIWindow *window = (UIWindow *)recognizer.view;
    if (![window isKindOfClass:UIWindow.class] || window.isHidden ||
        window.windowLevel != UIWindowLevelNormal) {
        return;
    }
    CGPoint point = [recognizer locationInView:window];
    UIView *hitView = [window hitTest:point withEvent:nil];
    if (hitView == nil || wechattextreplace_isInternalView(hitView) ||
        [hitView isKindOfClass:UIControl.class] || [hitView isKindOfClass:UITextField.class] ||
        [hitView isKindOfClass:UITextView.class] ||
        wechattextreplace_longPressExcludedResponderChain(hitView)) {
        wechattextreplace_traceEvent(traceID, @"gesture_rejected_hit_view");
        return;
    }
    WeChatTextReplaceHitAudit *audit = [WeChatTextReplaceHitAudit new];
    UILabel *label = wechattextreplace_findTextLabelInViewAudited(hitView, point, audit);
    if (label == nil) {
        wechattextreplace_traceEvent(traceID, [@"began_reject " stringByAppendingString:wechattextreplace_hitSummary(audit)]);
        return;
    }
    wechattextreplace_traceEvent(traceID, @"gesture_label_matched");
    NSString *originalText = [(label.attributedText != nil ? label.attributedText.string : label.text) copy];
    if (originalText.length == 0 || originalText.length > 256) {
        return;
    }
    UIViewController *presenter = wechattextreplace_longPressPresenter(hitView, window);
    if (presenter == nil || wechattextreplace_longPressExcludedResponderChain(presenter) ||
        presenter.presentedViewController != nil || presenter.isBeingDismissed || presenter.isBeingPresented ||
        presenter.view.window != window) {
        wechattextreplace_traceEvent(traceID, @"gesture_rejected_presenter");
        return;
    }
    __weak UIViewController *weakPresenter = presenter;
    __weak UIWindow *weakWindow = window;
    dispatch_async(dispatch_get_main_queue(), ^{
        UIViewController *strongPresenter = weakPresenter;
        UIWindow *strongWindow = weakWindow;
        if (strongPresenter == nil || strongWindow == nil || !strongWindow.isKeyWindow ||
            ![[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_longPressAddEnabled] ||
            strongPresenter.presentedViewController != nil || strongPresenter.isBeingDismissed ||
            strongPresenter.isBeingPresented || strongPresenter.view.window != strongWindow) {
            wechattextreplace_traceEvent(traceID, @"popup_rejected_state_changed");
            return;
        }
        wechattextreplace_traceEvent(traceID, @"popup_present_requested");
        [WeChatTextReplaceRulesController wechattextreplace_presentQuickAddRuleFrom:strongPresenter
                                                                       originalText:originalText];
    });
}

@end

static void wechattextreplace_installLongPressOnWindow(UIWindow *window) {
    if (![NSThread isMainThread]) {
        wechattextreplace_longPressDiagnostic(@"install_deferred");
        return;
    }
    if (![window isKindOfClass:UIWindow.class]) {
        wechattextreplace_longPressDiagnostic(@"install_invalid_window");
        return;
    }
    if ([objc_getAssociatedObject(window, &wechattextreplace_longPressInstalledKey) boolValue]) {
        return;
    }
    WeChatTextReplaceLongPressDelegate *delegate = [[WeChatTextReplaceLongPressDelegate alloc] init];
    WeChatTextReplaceLongPressRecognizer *recognizer = [[WeChatTextReplaceLongPressRecognizer alloc]
                                                        initWithTarget:delegate
                                                        action:@selector(wechattextreplace_handleLongPress:)];
    recognizer.wechattextreplace_traceSink = ^(NSUInteger traceID, NSString *event) {
        wechattextreplace_traceEvent(traceID, event);
    };
    recognizer.minimumPressDuration = 0.65;
    recognizer.cancelsTouchesInView = NO;
    recognizer.delaysTouchesBegan = NO;
    recognizer.delaysTouchesEnded = NO;
    recognizer.delegate = delegate;
    [window addGestureRecognizer:recognizer];
    objc_setAssociatedObject(window, &wechattextreplace_longPressDelegateKey, delegate,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(window, &wechattextreplace_longPressInstalledKey, @YES,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    wechattextreplace_longPressDiagnostic(@"window_installed");
}

static void wechattextreplace_installLongPressOnVisibleWindows(void) {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ wechattextreplace_installLongPressOnVisibleWindows(); });
        return;
    }
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) {
            continue;
        }
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            wechattextreplace_installLongPressOnWindow(window);
        }
    }
}

void wechattextreplace_installLongPressGestures(void) {
    wechattextreplace_longPressDiagnostic(@"installer_requested");
    dispatch_async(dispatch_get_main_queue(), ^{
        dispatch_once(&wechattextreplace_longPressObserverOnce, ^{
            NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
            [center addObserverForName:UIWindowDidBecomeVisibleNotification object:nil
                                 queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
                if ([note.object isKindOfClass:UIWindow.class]) {
                    wechattextreplace_installLongPressOnWindow((UIWindow *)note.object);
                }
            }];
            [center addObserverForName:UIApplicationDidBecomeActiveNotification object:nil
                                 queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
                wechattextreplace_installLongPressOnVisibleWindows();
            }];
        });
        wechattextreplace_installLongPressOnVisibleWindows();
    });
}
