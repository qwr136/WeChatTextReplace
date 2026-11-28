#import "WeChatTextReplaceHooks.h"
#import "WeChatTextReplaceEditor.h"
#import "WeChatTextReplaceRules.h"
#import "WeChatTextReplaceStore.h"
#import <dispatch/dispatch.h>
#import <objc/runtime.h>
#import <stdlib.h>
#import <string.h>

static NSMutableSet<NSString *> *wechattextreplace_hookedLabelClasses;
static IMP wechattextreplace_originalViewDidAppear = NULL;
static int wechattextreplace_lastScannedLabelClassCount = 0;
static dispatch_once_t wechattextreplace_labelScanObserverOnce;
static char wechattextreplace_internalViewKey;
static char wechattextreplace_drawingKey;
static BOOL wechattextreplace_scanLoadedLabelSubclasses(BOOL force);

void wechattextreplace_markInternalView(UIView *view) {
    if (view != nil) {
        objc_setAssociatedObject(view, &wechattextreplace_internalViewKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

BOOL wechattextreplace_isInternalView(UIView *view) {
    for (UIView *current = view; current != nil; current = current.superview) {
        if ([objc_getAssociatedObject(current, &wechattextreplace_internalViewKey) boolValue]) {
            return YES;
        }
    }
    return NO;
}

static BOOL wechattextreplace_methodIsDirectlyDeclared(Class cls, SEL selector, Method *result) {
    unsigned int count = 0;
    Method *methods = class_copyMethodList(cls, &count);
    Method found = NULL;
    for (unsigned int index = 0; index < count; index += 1) {
        if (method_getName(methods[index]) == selector) {
            found = methods[index];
            break;
        }
    }
    free(methods);
    if (result != NULL) {
        *result = found;
    }
    return found != NULL;
}

static BOOL wechattextreplace_methodHasSignature(Method method, const char *returnType,
                                                   const char * const *argumentTypes,
                                                   unsigned int argumentCount) {
    if (method == NULL || method_getNumberOfArguments(method) != argumentCount) {
        return NO;
    }
    char *actualReturn = method_copyReturnType(method);
    BOOL matches = actualReturn != NULL && strcmp(actualReturn, returnType) == 0;
    free(actualReturn);
    for (unsigned int index = 0; matches && index < argumentCount; index += 1) {
        char *actualArgument = method_copyArgumentType(method, index);
        matches = actualArgument != NULL && strcmp(actualArgument, argumentTypes[index]) == 0;
        free(actualArgument);
    }
    return matches;
}

static void wechattextreplace_drawLabelWithOriginal(UILabel *label, SEL selector, CGRect rect,
                                                    IMP originalImplementation) {
    void (*original)(UILabel *, SEL, CGRect) = (void (*)(UILabel *, SEL, CGRect))originalImplementation;
    if (original == NULL) {
        return;
    }
    if (![NSThread isMainThread] || wechattextreplace_isInternalView(label) ||
        [objc_getAssociatedObject(label, &wechattextreplace_drawingKey) boolValue]) {
        original(label, selector, rect);
        return;
    }

    NSArray<NSDictionary<NSString *, NSString *> *> *rules =
        [[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_rules];
    if (rules.count == 0) {
        original(label, selector, rect);
        return;
    }

    NSAttributedString *originalAttributed = label.attributedText;
    NSString *originalText = label.text;
    id replacement = nil;
    BOOL useAttributed = originalAttributed != nil;
    if (useAttributed) {
        replacement = [WeChatTextReplaceRules wechattextreplace_replacingAttributedString:originalAttributed rules:rules];
        if (replacement == originalAttributed ||
            [((NSAttributedString *)replacement) isEqualToAttributedString:originalAttributed]) {
            replacement = nil;
        }
    } else if (originalText != nil) {
        NSString *changed = [WeChatTextReplaceRules wechattextreplace_replacingString:originalText rules:rules];
        if (![changed isEqualToString:originalText]) {
            replacement = changed;
        }
    }

    if (replacement == nil) {
        original(label, selector, rect);
        return;
    }

    objc_setAssociatedObject(label, &wechattextreplace_drawingKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    @try {
        if (useAttributed) {
            label.attributedText = replacement;
        } else {
            label.text = replacement;
        }
        original(label, selector, rect);
    } @finally {
        if (useAttributed) {
            label.attributedText = originalAttributed;
        } else {
            label.text = originalText;
        }
        objc_setAssociatedObject(label, &wechattextreplace_drawingKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

static void wechattextreplace_viewDidAppear(UIViewController *controller, SEL selector, BOOL animated) {
    void (*original)(UIViewController *, SEL, BOOL) =
        (void (*)(UIViewController *, SEL, BOOL))wechattextreplace_originalViewDidAppear;
    if (original == NULL) {
        return;
    }
    original(controller, selector, animated);
    if ([NSThread isMainThread]) {
        (void)wechattextreplace_scanLoadedLabelSubclasses(NO);
    }
}

static char wechattextreplace_doubleTapDelegateKey;
static char wechattextreplace_doubleTapInstalledKey;
static dispatch_once_t wechattextreplace_doubleTapObserverOnce;

@interface WeChatTextReplaceDoubleTapDelegate : NSObject <UIGestureRecognizerDelegate>
- (void)wechattextreplace_handleDoubleTap:(UITapGestureRecognizer *)recognizer;
@end

@implementation WeChatTextReplaceDoubleTapDelegate

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer
shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer {
    (void)gestureRecognizer;
    (void)otherGestureRecognizer;
    return YES;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldReceiveTouch:(UITouch *)touch {
    (void)gestureRecognizer;
    return [[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_quickAddEnabled] &&
           !wechattextreplace_isInternalView(touch.view);
}

- (void)wechattextreplace_handleDoubleTap:(UITapGestureRecognizer *)recognizer {
    if (recognizer.state != UIGestureRecognizerStateRecognized || ![NSThread isMainThread]) {
        return;
    }
    UIWindow *window = (UIWindow *)recognizer.view;
    if (![window isKindOfClass:UIWindow.class] || !window.isKeyWindow) {
        return;
    }

    UIView *hitView = [window hitTest:[recognizer locationInView:window] withEvent:nil];
    UIViewController *controller = nil;
    for (UIResponder *responder = hitView; responder != nil; responder = responder.nextResponder) {
        if ([responder isKindOfClass:UIViewController.class]) {
            controller = (UIViewController *)responder;
            break;
        }
    }

    if (controller == nil) {
        controller = window.rootViewController;
        while (controller != nil) {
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
            UIViewController *visibleChild = nil;
            for (UIViewController *child in controller.childViewControllers.reverseObjectEnumerator) {
                if (child.isViewLoaded && child.view.window == window) {
                    visibleChild = child;
                    break;
                }
            }
            if (visibleChild != nil && visibleChild != controller) {
                controller = visibleChild;
                continue;
            }
            break;
        }
    }

    while (controller.presentedViewController != nil && !controller.presentedViewController.isBeingDismissed) {
        controller = controller.presentedViewController;
    }

    if (controller == nil || [controller isKindOfClass:UIAlertController.class] ||
        controller.presentedViewController != nil) {
        return;
    }
    [WeChatTextReplaceEditorController wechattextreplace_presentQuickAddRuleFrom:controller];
}

@end

static void wechattextreplace_installDoubleTapOnWindow(UIWindow *window) {
    if (![NSThread isMainThread] || ![window isKindOfClass:UIWindow.class] ||
        [objc_getAssociatedObject(window, &wechattextreplace_doubleTapInstalledKey) boolValue]) {
        return;
    }

    WeChatTextReplaceDoubleTapDelegate *delegate = [[WeChatTextReplaceDoubleTapDelegate alloc] init];
    UITapGestureRecognizer *recognizer = [[UITapGestureRecognizer alloc]
                                          initWithTarget:delegate
                                          action:@selector(wechattextreplace_handleDoubleTap:)];
    recognizer.numberOfTapsRequired = 2;
    recognizer.cancelsTouchesInView = NO;
    recognizer.delaysTouchesBegan = NO;
    recognizer.delaysTouchesEnded = NO;
    recognizer.delegate = delegate;
    [window addGestureRecognizer:recognizer];
    objc_setAssociatedObject(window, &wechattextreplace_doubleTapDelegateKey, delegate,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(window, &wechattextreplace_doubleTapInstalledKey, @YES,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void wechattextreplace_installDoubleTapOnVisibleWindows(void) {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            wechattextreplace_installDoubleTapOnVisibleWindows();
        });
        return;
    }
    UIApplication *application = UIApplication.sharedApplication;
    for (UIScene *scene in application.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) {
            continue;
        }
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            wechattextreplace_installDoubleTapOnWindow(window);
        }
    }
}

void wechattextreplace_installDoubleTapGestures(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        dispatch_once(&wechattextreplace_doubleTapObserverOnce, ^{
            NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
            [center addObserverForName:UIWindowDidBecomeVisibleNotification
                                object:nil
                                 queue:NSOperationQueue.mainQueue
                            usingBlock:^(NSNotification *notification) {
                if ([notification.object isKindOfClass:UIWindow.class]) {
                    wechattextreplace_installDoubleTapOnWindow((UIWindow *)notification.object);
                }
            }];
            [center addObserverForName:UIApplicationDidBecomeActiveNotification
                                object:nil
                                 queue:NSOperationQueue.mainQueue
                            usingBlock:^(__unused NSNotification *notification) {
                wechattextreplace_installDoubleTapOnVisibleWindows();
            }];
        });
        wechattextreplace_installDoubleTapOnVisibleWindows();
    });
}

static void wechattextreplace_refreshView(UIView *view) {
    if ([view isKindOfClass:UILabel.class] && !wechattextreplace_isInternalView(view)) {
        [view setNeedsDisplay];
    }
    for (UIView *child in view.subviews) {
        wechattextreplace_refreshView(child);
    }
}

void wechattextreplace_refreshVisibleLabels(void) {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            wechattextreplace_refreshVisibleLabels();
        });
        return;
    }

    UIApplication *application = UIApplication.sharedApplication;
    NSMutableSet<NSValue *> *visited = [NSMutableSet set];
    for (UIScene *scene in application.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) {
            continue;
        }
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            NSValue *identity = [NSValue valueWithNonretainedObject:window];
            if (![visited containsObject:identity]) {
                [visited addObject:identity];
                wechattextreplace_refreshView(window);
            }
        }
    }
}

static BOOL wechattextreplace_isLabelSubclass(Class candidate) {
    for (Class current = candidate; current != Nil; current = class_getSuperclass(current)) {
        if (current == UILabel.class) {
            return YES;
        }
    }
    return NO;
}

static BOOL wechattextreplace_installDrawHookForClass(Class cls, BOOL required) {
    Method drawMethod = NULL;
    if (!wechattextreplace_methodIsDirectlyDeclared(cls, @selector(drawTextInRect:), &drawMethod)) {
        return !required;
    }

    const char *drawArguments[] = {@encode(id), @encode(SEL), @encode(CGRect)};
    if (!wechattextreplace_methodHasSignature(drawMethod, @encode(void), drawArguments, 3)) {
        return !required;
    }

    NSString *className = NSStringFromClass(cls);
    if (className.length == 0) {
        return !required;
    }
    if (wechattextreplace_hookedLabelClasses == nil) {
        wechattextreplace_hookedLabelClasses = [NSMutableSet set];
    }

    @synchronized (wechattextreplace_hookedLabelClasses) {
        if ([wechattextreplace_hookedLabelClasses containsObject:className]) {
            return YES;
        }
        IMP originalImplementation = method_getImplementation(drawMethod);
        if (originalImplementation == NULL) {
            return !required;
        }
        IMP replacement = imp_implementationWithBlock(^(__unsafe_unretained UILabel *label, CGRect rect) {
            wechattextreplace_drawLabelWithOriginal(label, @selector(drawTextInRect:), rect,
                                                    originalImplementation);
        });
        if (replacement == NULL) {
            return !required;
        }
        IMP previous = method_setImplementation(drawMethod, replacement);
        if (previous == NULL || previous != originalImplementation) {
            if (previous != NULL) {
                method_setImplementation(drawMethod, previous);
            }
            (void)imp_removeBlock(replacement);
            return !required;
        }
        [wechattextreplace_hookedLabelClasses addObject:className];
    }
    return YES;
}

static BOOL wechattextreplace_scanLoadedLabelSubclasses(BOOL force) {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            (void)wechattextreplace_scanLoadedLabelSubclasses(force);
        });
        return YES;
    }

    int requestedCapacity = objc_getClassList(NULL, 0);
    if (requestedCapacity <= 0) {
        return NO;
    }
    if (!force && requestedCapacity <= wechattextreplace_lastScannedLabelClassCount) {
        return YES;
    }

    int capacity = requestedCapacity;
    Class *classes = (Class *)calloc((size_t)capacity, sizeof(Class));
    if (classes == NULL) {
        return NO;
    }

    int classCount = 0;
    BOOL classListStable = NO;
    for (NSUInteger attempt = 0; attempt < 8; attempt += 1) {
        classCount = objc_getClassList(classes, capacity);
        if (classCount < 0) {
            free(classes);
            return NO;
        }
        if (classCount <= capacity) {
            classListStable = YES;
            break;
        }

        Class *expanded = (Class *)realloc(classes, (size_t)classCount * sizeof(Class));
        if (expanded == NULL) {
            free(classes);
            return NO;
        }
        classes = expanded;
        capacity = classCount;
    }
    if (!classListStable || classCount > capacity) {
        free(classes);
        return NO;
    }

    for (int index = 0; index < classCount; index += 1) {
        Class cls = classes[index];
        if (cls != UILabel.class && wechattextreplace_isLabelSubclass(cls)) {
            (void)wechattextreplace_installDrawHookForClass(cls, NO);
        }
    }
    free(classes);
    wechattextreplace_lastScannedLabelClassCount = classCount;
    return YES;
}

static void wechattextreplace_installLabelScanObservers(void) {
    dispatch_once(&wechattextreplace_labelScanObserverOnce, ^{
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        [center addObserverForName:UIApplicationDidBecomeActiveNotification
                            object:nil
                             queue:NSOperationQueue.mainQueue
                        usingBlock:^(__unused NSNotification *notification) {
            (void)wechattextreplace_scanLoadedLabelSubclasses(NO);
        }];
        [center addObserverForName:UIWindowDidBecomeVisibleNotification
                            object:nil
                             queue:NSOperationQueue.mainQueue
                        usingBlock:^(__unused NSNotification *notification) {
            (void)wechattextreplace_scanLoadedLabelSubclasses(NO);
        }];
    });
}

BOOL wechattextreplace_installHooks(void) {
    static BOOL installed = NO;
    if (installed) {
        (void)wechattextreplace_scanLoadedLabelSubclasses(NO);
        return YES;
    }

    wechattextreplace_hookedLabelClasses = [NSMutableSet set];
    if (!wechattextreplace_installDrawHookForClass(UILabel.class, YES)) {
        return NO;
    }

    Method appearMethod = NULL;
    if (wechattextreplace_methodIsDirectlyDeclared(UIViewController.class,
                                                   @selector(viewDidAppear:), &appearMethod)) {
        const char *appearArguments[] = {@encode(id), @encode(SEL), @encode(BOOL)};
        if (wechattextreplace_methodHasSignature(appearMethod, @encode(void), appearArguments, 3)) {
            IMP originalAppearance = method_setImplementation(appearMethod,
                                                               (IMP)wechattextreplace_viewDidAppear);
            if (originalAppearance != NULL) {
                wechattextreplace_originalViewDidAppear = originalAppearance;
            }
        }
    }

    (void)wechattextreplace_scanLoadedLabelSubclasses(YES);
    wechattextreplace_installLabelScanObservers();
    installed = YES;
    return YES;
}
