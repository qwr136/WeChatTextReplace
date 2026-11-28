#import "WeChatTextReplaceHooks.h"
#import "WeChatTextReplaceEditor.h"
#import "WeChatTextReplaceRules.h"
#import "WeChatTextReplaceStore.h"
#import <dispatch/dispatch.h>
#import <objc/runtime.h>
#import <stdlib.h>
#import <string.h>

static IMP wechattextreplace_originalDrawTextInRect = NULL;
static IMP wechattextreplace_originalViewDidAppear = NULL;
static char wechattextreplace_internalViewKey;
static char wechattextreplace_settingsButtonKey;
static char wechattextreplace_drawingKey;
static NSString * const wechattextreplace_settingsEntryIdentifier = @"com.minis.wechattextreplace.settings-entry";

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

static BOOL wechattextreplace_titleIsSettings(NSString *title) {
    if (![title isKindOfClass:NSString.class]) {
        return NO;
    }
    return [title isEqualToString:@"设置"] || [title isEqualToString:@"設定"] ||
           [title caseInsensitiveCompare:@"Settings"] == NSOrderedSame;
}

static BOOL wechattextreplace_viewContainsSettingsTitle(UIView *view) {
    if ([view isKindOfClass:UILabel.class] &&
        wechattextreplace_titleIsSettings(((UILabel *)view).text)) {
        return YES;
    }
    for (UIView *child in view.subviews) {
        if (wechattextreplace_viewContainsSettingsTitle(child)) {
            return YES;
        }
    }
    return NO;
}

static BOOL wechattextreplace_isSettingsController(UIViewController *controller) {
    NSString *title = controller.navigationItem.title ?: controller.title;
    if ([title isKindOfClass:NSString.class] && title.length > 0) {
        return wechattextreplace_titleIsSettings(title);
    }
    UIView *customTitle = controller.navigationItem.titleView;
    return customTitle != nil && wechattextreplace_viewContainsSettingsTitle(customTitle);
}

static void wechattextreplace_addSettingsButton(UIViewController *controller) {
    UINavigationItem *item = controller.navigationItem;
    NSArray<UIBarButtonItem *> *currentItems = item.rightBarButtonItems;
    NSMutableArray<UIBarButtonItem *> *items = currentItems != nil ? [currentItems mutableCopy] : [NSMutableArray array];
    if (item.rightBarButtonItem != nil && ![items containsObject:item.rightBarButtonItem]) {
        [items insertObject:item.rightBarButtonItem atIndex:0];
    }
    for (UIBarButtonItem *existing in items) {
        if ([objc_getAssociatedObject(existing.customView, &wechattextreplace_settingsButtonKey) boolValue] ||
            [existing.customView.accessibilityIdentifier isEqualToString:wechattextreplace_settingsEntryIdentifier]) {
            return;
        }
    }

    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.accessibilityIdentifier = wechattextreplace_settingsEntryIdentifier;
    [button setTitle:@"文字替换" forState:UIControlStateNormal];
    button.frame = CGRectMake(0.0, 0.0, 80.0, 32.0);
    [button addTarget:controller action:@selector(wechattextreplace_openRuleEditor:)
     forControlEvents:UIControlEventTouchUpInside];
    wechattextreplace_markInternalView(button);
    objc_setAssociatedObject(button, &wechattextreplace_settingsButtonKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [items addObject:[[UIBarButtonItem alloc] initWithCustomView:button]];
    item.rightBarButtonItems = items;
}

static void wechattextreplace_drawTextInRect(UILabel *label, SEL selector, CGRect rect) {
    void (*original)(UILabel *, SEL, CGRect) = (void (*)(UILabel *, SEL, CGRect))wechattextreplace_originalDrawTextInRect;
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
    void (*original)(UIViewController *, SEL, BOOL) = (void (*)(UIViewController *, SEL, BOOL))wechattextreplace_originalViewDidAppear;
    if (original == NULL) {
        return;
    }
    original(controller, selector, animated);
    if ([NSThread isMainThread] && wechattextreplace_isSettingsController(controller)) {
        wechattextreplace_addSettingsButton(controller);
    }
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

BOOL wechattextreplace_installHooks(void) {
    static BOOL installed = NO;
    if (installed) {
        return YES;
    }

    Class labelClass = UILabel.class;
    Class controllerClass = UIViewController.class;
    Method drawMethod = NULL;
    Method appearMethod = NULL;
    if (!wechattextreplace_methodIsDirectlyDeclared(labelClass, @selector(drawTextInRect:), &drawMethod) ||
        !wechattextreplace_methodIsDirectlyDeclared(controllerClass, @selector(viewDidAppear:), &appearMethod)) {
        return NO;
    }

    const char *drawArguments[] = {@encode(id), @encode(SEL), @encode(CGRect)};
    const char *appearArguments[] = {@encode(id), @encode(SEL), @encode(BOOL)};
    if (!wechattextreplace_methodHasSignature(drawMethod, @encode(void), drawArguments, 3) ||
        !wechattextreplace_methodHasSignature(appearMethod, @encode(void), appearArguments, 3)) {
        return NO;
    }

    IMP fallbackDraw = method_getImplementation(drawMethod);
    IMP fallbackAppear = method_getImplementation(appearMethod);
    if (fallbackDraw == NULL || fallbackAppear == NULL) {
        return NO;
    }

    IMP previousDraw = method_setImplementation(drawMethod, (IMP)wechattextreplace_drawTextInRect);
    if (previousDraw == NULL) {
        method_setImplementation(drawMethod, fallbackDraw);
        return NO;
    }
    wechattextreplace_originalDrawTextInRect = previousDraw;

    IMP previousAppear = method_setImplementation(appearMethod, (IMP)wechattextreplace_viewDidAppear);
    if (previousAppear == NULL) {
        method_setImplementation(appearMethod, fallbackAppear);
        method_setImplementation(drawMethod, previousDraw);
        wechattextreplace_originalDrawTextInRect = NULL;
        return NO;
    }
    wechattextreplace_originalViewDidAppear = previousAppear;
    installed = YES;
    return YES;
}
