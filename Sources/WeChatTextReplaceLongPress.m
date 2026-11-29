#import "WeChatTextReplaceEditor.h"
#import "WeChatTextReplaceHooks.h"
#import "WeChatTextReplaceStore.h"
#import <objc/runtime.h>
#import <math.h>
#import <stdlib.h>

static char wechattextreplace_longPressDelegateKey;
static char wechattextreplace_longPressInstalledKey;
static dispatch_once_t wechattextreplace_longPressObserverOnce;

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
    if (view == nil || view.hidden || view.alpha < 0.01 || view.window == nil ||
        wechattextreplace_isInternalView(view)) {
        return NO;
    }
    CGPoint point = [view convertPoint:windowPoint fromView:view.window];
    if (view.clipsToBounds && ![view pointInside:point withEvent:nil]) {
        return NO;
    }
    for (UIView *ancestor = view.superview; ancestor != nil; ancestor = ancestor.superview) {
        if (ancestor.hidden || ancestor.alpha < 0.01 || wechattextreplace_isInternalView(ancestor)) {
            return NO;
        }
        if (ancestor.clipsToBounds) {
            CGPoint ancestorPoint = [ancestor convertPoint:windowPoint fromView:view.window];
            if (![ancestor pointInside:ancestorPoint withEvent:nil]) {
                return NO;
            }
        }
    }
    return YES;
}

static UILabel *wechattextreplace_findTextLabelInView(UIView *view, CGPoint windowPoint) {
    if (view == nil || view.hidden || view.alpha < 0.01 ||
        wechattextreplace_isInternalView(view) || [view isKindOfClass:UIControl.class] ||
        [view isKindOfClass:UITextField.class] || [view isKindOfClass:UITextView.class] ||
        wechattextreplace_longPressExcludedClass(object_getClass(view))) {
        return nil;
    }
    CGPoint localPoint = [view convertPoint:windowPoint fromView:view.window];
    if (view.clipsToBounds && ![view pointInside:localPoint withEvent:nil]) {
        return nil;
    }
    if ([view isKindOfClass:UILabel.class]) {
        UILabel *label = (UILabel *)view;
        NSString *text = label.attributedText != nil ? label.attributedText.string : label.text;
        if (text.length == 0 || text.length > 256 || label.attributedText != nil ||
            label.numberOfLines != 1 || label.adjustsFontSizeToFitWidth || label.font == nil ||
            ![label pointInside:localPoint withEvent:nil]) {
            return nil;
        }
        CGRect textRect = [label textRectForBounds:label.bounds limitedToNumberOfLines:1];
        if (!CGRectContainsPoint(textRect, localPoint)) {
            return nil;
        }
        CGSize measured = [text sizeWithAttributes:@{NSFontAttributeName: label.font}];
        if (!isfinite(measured.width) || measured.width <= 0 || measured.width > textRect.size.width + 1.0) {
            return nil;
        }
        return label;
    }
    if ([view isKindOfClass:UIWindow.class] && ((UIWindow *)view).windowLevel != UIWindowLevelNormal) {
        return nil;
    }
    for (UIView *child in view.subviews.reverseObjectEnumerator) {
        if (child.hidden || child.alpha < 0.01) {
            continue;
        }
        CGPoint childPoint = [child convertPoint:windowPoint fromView:view.window];
        if (![child pointInside:childPoint withEvent:nil]) {
            continue;
        }
        UILabel *label = wechattextreplace_findTextLabelInView(child, windowPoint);
        // The frontmost view under the finger may obscure a label behind it.
        return label;
    }
    return nil;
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
    if (![[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_longPressAddEnabled] ||
        touch.window == nil || !touch.window.isKeyWindow || touch.window.windowLevel != UIWindowLevelNormal ||
        touch.view == nil || wechattextreplace_isInternalView(touch.view) ||
        [touch.view isKindOfClass:UIControl.class] || [touch.view isKindOfClass:UITextField.class] ||
        [touch.view isKindOfClass:UITextView.class] ||
        wechattextreplace_longPressExcludedResponderChain(touch.view)) {
        return NO;
    }
    CGPoint point = [touch locationInView:touch.window];
    UIView *hitView = [touch.window hitTest:point withEvent:nil];
    if (hitView == nil || [hitView isKindOfClass:UIControl.class] ||
        wechattextreplace_longPressExcludedResponderChain(hitView)) {
        return NO;
    }
    UILabel *label = wechattextreplace_findTextLabelInView(hitView, point);
    if (label == nil || !wechattextreplace_longPressViewIsVisibleAtPoint(label, point) ||
        wechattextreplace_longPressExcludedResponderChain(label)) {
        return NO;
    }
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
    if (recognizer.state != UIGestureRecognizerStateBegan || ![NSThread isMainThread] ||
        ![[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_longPressAddEnabled]) {
        return;
    }
    UIWindow *window = (UIWindow *)recognizer.view;
    if (![window isKindOfClass:UIWindow.class] || !window.isKeyWindow || window.isHidden ||
        window.windowLevel != UIWindowLevelNormal) {
        return;
    }
    CGPoint point = [recognizer locationInView:window];
    UIView *hitView = [window hitTest:point withEvent:nil];
    if (hitView == nil || wechattextreplace_isInternalView(hitView) ||
        [hitView isKindOfClass:UIControl.class] || [hitView isKindOfClass:UITextField.class] ||
        [hitView isKindOfClass:UITextView.class] ||
        wechattextreplace_longPressExcludedResponderChain(hitView)) {
        return;
    }
    UILabel *label = wechattextreplace_findTextLabelInView(hitView, point);
    if (label == nil || !wechattextreplace_longPressViewIsVisibleAtPoint(label, point) ||
        wechattextreplace_longPressExcludedResponderChain(label)) {
        return;
    }
    NSString *originalText = [label.text copy];
    if (originalText.length == 0 || originalText.length > 256) {
        return;
    }
    UIViewController *presenter = wechattextreplace_longPressPresenter(hitView, window);
    if (presenter == nil || wechattextreplace_longPressExcludedResponderChain(presenter) ||
        presenter.presentedViewController != nil || presenter.isBeingDismissed || presenter.isBeingPresented ||
        presenter.view.window != window) {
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
            return;
        }
        [WeChatTextReplaceRulesController wechattextreplace_presentQuickAddRuleFrom:strongPresenter
                                                                       originalText:originalText];
    });
}

@end

static void wechattextreplace_installLongPressOnWindow(UIWindow *window) {
    if (![NSThread isMainThread] || ![window isKindOfClass:UIWindow.class] ||
        [objc_getAssociatedObject(window, &wechattextreplace_longPressInstalledKey) boolValue]) {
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
