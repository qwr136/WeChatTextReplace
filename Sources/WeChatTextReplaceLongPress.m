#import "WeChatTextReplaceEditor.h"
#import "WeChatTextReplaceHooks.h"
#import "WeChatTextReplaceStore.h"
#import <objc/runtime.h>
#import <math.h>
#import <stdlib.h>

static char wechattextreplace_longPressDelegateKey;
static char wechattextreplace_longPressInstalledKey;
static dispatch_once_t wechattextreplace_longPressObserverOnce;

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

static void wechattextreplace_traceViewTree(UIView *view, CGPoint windowPoint, NSUInteger depth, NSUInteger *budget) {
    if (view == nil || budget == NULL || *budget == 0 || depth > 12 || view.hidden || view.alpha < 0.01) return;
    *budget -= 1;
    NSString *classCode = wechattextreplace_longPressClassCode(view);
    wechattextreplace_longPressDiagnostic([@"tree_" stringByAppendingString:classCode]);
    if ([view isKindOfClass:UILabel.class]) {
        UILabel *label = (UILabel *)view;
        NSString *text = label.attributedText != nil ? label.attributedText.string : label.text;
        CGPoint point = [label convertPoint:windowPoint fromView:label.window];
        if (text.length == 0) wechattextreplace_longPressDiagnostic([@"label_empty_" stringByAppendingString:classCode]);
        else if (![label pointInside:point withEvent:nil]) wechattextreplace_longPressDiagnostic([@"label_outside_" stringByAppendingString:classCode]);
        else if (text.length > 256) wechattextreplace_longPressDiagnostic([@"label_too_long_" stringByAppendingString:classCode]);
        else wechattextreplace_longPressDiagnostic([@"label_eligible_" stringByAppendingString:classCode]);
    }
    for (UIView *child in view.subviews.reverseObjectEnumerator) {
        wechattextreplace_traceViewTree(child, windowPoint, depth + 1, budget);
        if (*budget == 0) break;
    }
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

static BOOL wechattextreplace_longPressViewIsVisibleAtPoint(UIView *view, CGPoint windowPoint) {
    if (view == nil || view.window == nil) return NO;
    for (UIView *ancestor = view; ancestor != nil; ancestor = ancestor.superview) {
        if (ancestor.hidden || ancestor.alpha < 0.01 || wechattextreplace_isInternalView(ancestor) ||
            [ancestor isKindOfClass:UIControl.class] || [ancestor isKindOfClass:UITextView.class]) {
            return NO;
        }
        // Clipping is geometry, not a container's custom touch-handling policy.
        CGPoint ancestorPoint = [ancestor convertPoint:windowPoint fromView:view.window];
        if (ancestor.clipsToBounds && !CGRectContainsPoint(ancestor.bounds, ancestorPoint)) return NO;
    }
    return YES;
}

static UILabel *wechattextreplace_findTextLabelInViewWithState(UIView *view, CGPoint windowPoint,
                                                              NSUInteger depth, NSUInteger *budget,
                                                              BOOL *blocked) {
    *blocked = NO;
    if (view == nil || view.hidden || view.alpha < 0.01 || view.window == nil) return nil;
    if (depth > 64 || *budget == 0) {
        *blocked = YES;
        return nil;
    }
    *budget -= 1;
    CGPoint localPoint = [view convertPoint:windowPoint fromView:view.window];
    BOOL coversPoint = CGRectContainsPoint(view.bounds, localPoint);
    if (view.clipsToBounds && !coversPoint) return nil;
    if (wechattextreplace_isInternalView(view) || [view isKindOfClass:UIControl.class] ||
        [view isKindOfClass:UITextField.class] || [view isKindOfClass:UITextView.class] ||
        wechattextreplace_longPressExcludedClass(object_getClass(view)) ||
        ([view isKindOfClass:UIWindow.class] && ((UIWindow *)view).windowLevel != UIWindowLevelNormal)) {
        *blocked = coversPoint;
        return nil;
    }
    if ([view isKindOfClass:UILabel.class]) {
        UILabel *label = (UILabel *)view;
        NSString *text = label.attributedText != nil ? label.attributedText.string : label.text;
        if (text.length > 0 && text.length <= 256 &&
            [label pointInside:localPoint withEvent:nil] &&
            wechattextreplace_longPressViewIsVisibleAtPoint(label, windowPoint) &&
            !wechattextreplace_longPressExcludedResponderChain(label)) {
            return label;
        }
        *blocked = coversPoint;
        return nil;
    }
    for (UIView *child in view.subviews.reverseObjectEnumerator) {
        BOOL childBlocked = NO;
        UILabel *label = wechattextreplace_findTextLabelInViewWithState(child, windowPoint,
                                                                       depth + 1, budget, &childBlocked);
        if (label != nil) return label;
        // Only an actual obstruction at this point stops lower siblings. Propagate it
        // through transparent wrappers; unrelated images must never abort the search.
        if (childBlocked) {
            *blocked = YES;
            return nil;
        }
    }
    UIColor *background = view.backgroundColor;
    *blocked = coversPoint && ([view isKindOfClass:UIImageView.class] ||
        (background != nil && CGColorGetAlpha(background.CGColor) * view.alpha >= 0.98));
    return nil;
}

static UILabel *wechattextreplace_findTextLabelInView(UIView *view, CGPoint windowPoint) {
    NSUInteger budget = 512;
    BOOL blocked = NO;
    UILabel *label = wechattextreplace_findTextLabelInViewWithState(view, windowPoint, 0, &budget, &blocked);
    if (label == nil) return nil;
    // hitTest ignores noninteractive image overlays. Verify front siblings all the
    // way to the window without ever selecting a candidate outside the touch tree.
    for (UIView *branch = label; branch.superview != nil; branch = branch.superview) {
        for (UIView *front in branch.superview.subviews.reverseObjectEnumerator) {
            if (front == branch) break;
            BOOL frontBlocked = NO;
            UILabel *frontLabel = wechattextreplace_findTextLabelInViewWithState(front, windowPoint,
                                                                                0, &budget, &frontBlocked);
            if (frontLabel != nil || frontBlocked) return nil;
        }
    }
    return label;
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
    UIWindow *gestureWindow = [gestureRecognizer.view isKindOfClass:UIWindow.class]
        ? (UIWindow *)gestureRecognizer.view : nil;
    if (touch.window == nil || touch.window != gestureWindow ||
        touch.window.windowLevel != UIWindowLevelNormal) {
        wechattextreplace_longPressDiagnostic(@"filter_window");
        return NO;
    }
    if (touch.view == nil) {
        wechattextreplace_longPressDiagnostic(@"filter_nil_view");
        return NO;
    }
    if (wechattextreplace_isInternalView(touch.view)) {
        wechattextreplace_longPressDiagnostic(@"filter_internal_view");
        return NO;
    }
    if ([touch.view isKindOfClass:UIControl.class] || [touch.view isKindOfClass:UITextField.class] ||
        [touch.view isKindOfClass:UITextView.class]) {
        NSString *stage = [NSString stringWithFormat:@"filter_control_%@", wechattextreplace_longPressClassCode(touch.view)];
        wechattextreplace_longPressDiagnostic(stage);
        return NO;
    }
    if (wechattextreplace_longPressExcludedResponderChain(touch.view)) {
        wechattextreplace_longPressDiagnostic(@"filter_chat_context");
        return NO;
    }
    CGPoint point = [touch locationInView:touch.window];
    UILabel *label = wechattextreplace_findTextLabelInView(touch.view, point);
    if (label == nil || !wechattextreplace_longPressViewIsVisibleAtPoint(label, point) ||
        wechattextreplace_longPressExcludedResponderChain(label)) {
        NSString *stage = [NSString stringWithFormat:@"miss_touch_%@", wechattextreplace_longPressClassCode(touch.view)];
        wechattextreplace_longPressDiagnostic(stage);
        NSUInteger budget = 20;
        wechattextreplace_traceViewTree(touch.view, point, 0, &budget);
        return NO;
    }
    wechattextreplace_longPressDiagnostic(@"touch_text_candidate");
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
    wechattextreplace_longPressDiagnostic(@"gesture_began");
    if (![NSThread isMainThread] ||
        ![[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_longPressAddEnabled]) {
        wechattextreplace_longPressDiagnostic(@"gesture_rejected_disabled_or_thread");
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
        wechattextreplace_longPressDiagnostic(@"gesture_rejected_hit_view");
        return;
    }
    UILabel *label = wechattextreplace_findTextLabelInView(hitView, point);
    if (label == nil || !wechattextreplace_longPressViewIsVisibleAtPoint(label, point) ||
        wechattextreplace_longPressExcludedResponderChain(label)) {
        wechattextreplace_longPressDiagnostic(@"gesture_rejected_no_label");
        return;
    }
    wechattextreplace_longPressDiagnostic(@"gesture_label_matched");
    NSString *originalText = [(label.attributedText != nil ? label.attributedText.string : label.text) copy];
    if (originalText.length == 0 || originalText.length > 256) {
        return;
    }
    UIViewController *presenter = wechattextreplace_longPressPresenter(hitView, window);
    if (presenter == nil || wechattextreplace_longPressExcludedResponderChain(presenter) ||
        presenter.presentedViewController != nil || presenter.isBeingDismissed || presenter.isBeingPresented ||
        presenter.view.window != window) {
        wechattextreplace_longPressDiagnostic(@"gesture_rejected_presenter");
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
            wechattextreplace_longPressDiagnostic(@"popup_rejected_state_changed");
            return;
        }
        wechattextreplace_longPressDiagnostic(@"popup_present_requested");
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
    UILongPressGestureRecognizer *recognizer = [[UILongPressGestureRecognizer alloc]
                                                 initWithTarget:delegate
                                                 action:@selector(wechattextreplace_handleLongPress:)];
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
