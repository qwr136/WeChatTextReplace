// Test-only scene composition. All hooks, gestures, editor and storage are production.
#import <UIKit/UIKit.h>
#import "WeChatTextReplaceHooks.h"
#import "WeChatTextReplaceStore.h"
#import "WeChatTextReplaceRules.h"
#import "WeChatTextReplaceLongPressRecognizer.h"
#import <unistd.h>
#import <objc/runtime.h>

static NSString * const WeChatTextReplaceE2EOriginal = @"WeChatTextReplace 原词预填验证";

// Host-only Objective-C names match the exact hierarchy observed in WeChat.
__attribute__((objc_runtime_name("MMUIHookView")))
@interface WeChatTextReplaceE2EHookView : UIView @end
@implementation WeChatTextReplaceE2EHookView @end

__attribute__((objc_runtime_name("MMUIButton")))
@interface WeChatTextReplaceE2EWrappedButton : UIButton
@property(nonatomic, strong) UILabel *wechattextreplace_hiddenTitle;
@end
@implementation WeChatTextReplaceE2EWrappedButton
- (UILabel *)titleLabel {
    // Do not alter UIKit's native titleLabel; reading it can reset hidden.
    return self.wechattextreplace_hiddenTitle ?: [super titleLabel];
}
@end

@interface WeChatTextReplaceE2ERole4Window : UIWindow
@property(nonatomic, weak) UIView *wechattextreplace_contentView;
@property(nonatomic, copy) NSDictionary *wechattextreplace_firstContentEnd;
@property(nonatomic) NSUInteger wechattextreplace_contentTraceID;
@property(nonatomic, copy) void (^wechattextreplace_didEndContentTouch)(void);
@end
@implementation WeChatTextReplaceE2ERole4Window
- (void)sendEvent:(UIEvent *)event {
    [super sendEvent:event]; // Only observe the actual UIKit dispatch; never replace it.
    if (event.type != UIEventTypeTouches || self.wechattextreplace_firstContentEnd != nil) return;
    for (UITouch *touch in event.allTouches) {
        if (touch.view == nil || touch.view != self.wechattextreplace_contentView) continue;
        if (touch.phase == UITouchPhaseBegan) {
            for (UIGestureRecognizer *gesture in self.gestureRecognizers) {
                if ([gesture isKindOfClass:WeChatTextReplaceLongPressRecognizer.class])
                    self.wechattextreplace_contentTraceID = ((WeChatTextReplaceLongPressRecognizer *)gesture).wechattextreplace_traceID;
            }
        } else if (touch.phase == UITouchPhaseEnded) {
            self.wechattextreplace_firstContentEnd = @{
                @"view_class": NSStringFromClass(object_getClass(touch.view)), @"phase": @(touch.phase),
                @"trace_id": @(self.wechattextreplace_contentTraceID), @"process_id": @(getpid())};
            if (self.wechattextreplace_didEndContentTouch) self.wechattextreplace_didEndContentTouch();
            return;
        }
    }
}
@end

// These fixtures receive actual UIKit touch delivery from XCUI, never invoke the
// recognizer/delegate, and mutate only the view tree 120 ms after touch down.
@interface WeChatTextReplaceE2EDriftOverlay : UIView @end
@implementation WeChatTextReplaceE2EDriftOverlay @end
@interface WeChatTextReplaceE2EMutatingContainer : UIView
@property(nonatomic, strong) UILabel *wechattextreplace_label;
@property(nonatomic, copy) NSString *wechattextreplace_mode;
@property(nonatomic, copy) void (^wechattextreplace_didMutate)(NSDictionary *record);
@property(nonatomic, strong) UIView *wechattextreplace_overlay;
@property(nonatomic) NSUInteger wechattextreplace_pressCount;
@end
@implementation WeChatTextReplaceE2EMutatingContainer
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [super touchesBegan:touches withEvent:event];
    UITouch *touch = touches.anyObject;
    if (touch == nil || touch.view != self) return;
    self.wechattextreplace_pressCount++;
    NSUInteger index = self.wechattextreplace_pressCount;
    UIWindow *window = self.window;
    CGPoint point = [touch locationInView:window];
    NSString *initialHit = NSStringFromClass([window hitTest:point withEvent:event].class) ?: @"nil";
    NSString *initialTouch = NSStringFromClass(touch.view.class) ?: @"nil";
    NSTimeInterval started = NSProcessInfo.processInfo.systemUptime;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.12 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        NSString *mode = self.wechattextreplace_mode;
        if ([mode isEqual:@"late_text"]) {
            self.wechattextreplace_label.text = [WeChatTextReplaceE2EOriginal stringByAppendingString:@" changed"];
        } else if ([mode isEqual:@"late_remove"]) {
            [self.wechattextreplace_label removeFromSuperview];
        } else if ([mode isEqual:@"late_disabled"]) {
            [[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_setLongPressAddEnabled:NO];
        } else {
            UIView *overlay = [mode isEqual:@"late_control"] ? [[UIControl alloc] initWithFrame:self.bounds]
                : [[WeChatTextReplaceE2EDriftOverlay alloc] initWithFrame:self.bounds];
            overlay.userInteractionEnabled = YES;
            overlay.opaque = [mode isEqual:@"late_black"];
            overlay.backgroundColor = overlay.opaque ? UIColor.blackColor : UIColor.clearColor;
            [self addSubview:overlay];
            self.wechattextreplace_overlay = overlay;
        }
        UIView *hit = [window hitTest:point withEvent:nil];
        NSDictionary *record = @{@"mode": mode, @"press_index": @(index),
            @"delay_seconds": @(NSProcessInfo.processInfo.systemUptime - started),
            @"initial_hit_class": initialHit, @"initial_touch_view_class": initialTouch,
            @"mutated_hit_class": NSStringFromClass(hit.class) ?: @"nil",
            @"touch_view_class_after": NSStringFromClass(touch.view.class) ?: @"nil",
            @"touch_still_original": touch.view == self ? @YES : @NO,
            @"hit_is_overlay": (self.wechattextreplace_overlay != nil && hit == self.wechattextreplace_overlay) ? @YES : @NO,
            @"overlay_interactive": @(self.wechattextreplace_overlay.userInteractionEnabled),
            @"overlay_children": @(self.wechattextreplace_overlay.subviews.count),
            @"overlay_is_control": @([self.wechattextreplace_overlay isKindOfClass:UIControl.class]),
            @"overlay_opaque": @(self.wechattextreplace_overlay.opaque),
            @"label_attached": self.wechattextreplace_label.window == window ? @YES : @NO,
            @"text_unchanged": @([self.wechattextreplace_label.text isEqual:WeChatTextReplaceE2EOriginal]),
            @"enabled": @([[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_longPressAddEnabled])};
        if (self.wechattextreplace_didMutate) self.wechattextreplace_didMutate(record);
    });
}
- (void)wechattextreplace_finishTouch {
    // Cleanup only after real touch completion, so three drift presses can run in
    // one process without changing the production recognizer or its reset path.
    if ([self.wechattextreplace_mode isEqual:@"drift"]) {
        [self.wechattextreplace_overlay removeFromSuperview];
        self.wechattextreplace_overlay = nil;
    }
}
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [super touchesEnded:touches withEvent:event];
    [self wechattextreplace_finishTouch];
}
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [super touchesCancelled:touches withEvent:event];
    [self wechattextreplace_finishTouch];
}
@end

// Observes UIKit's actual delivery only: no target/delegate call, synthetic event,
// recognizer state write, or timing-based inference of release is used here.
@interface WeChatTextReplaceE2EReleaseContainer : UIView
@property(nonatomic, copy) void (^wechattextreplace_didReceiveTouch)(NSDictionary *record);
@property(nonatomic) NSUInteger wechattextreplace_pressCount;
@property(nonatomic) NSUInteger wechattextreplace_traceID;
@end
@implementation WeChatTextReplaceE2EReleaseContainer
- (void)wechattextreplace_recordTouch:(UITouch *)touch event:(NSString *)event {
    if (touch == nil || touch.view != self) return;
    if (touch.phase == UITouchPhaseBegan) {
        self.wechattextreplace_pressCount++;
        self.wechattextreplace_traceID = 0;
        for (UIGestureRecognizer *gesture in self.window.gestureRecognizers) {
            if ([gesture isKindOfClass:WeChatTextReplaceLongPressRecognizer.class])
                self.wechattextreplace_traceID = ((WeChatTextReplaceLongPressRecognizer *)gesture).wechattextreplace_traceID;
        }
    }
    if (self.wechattextreplace_didReceiveTouch) self.wechattextreplace_didReceiveTouch(@{
        @"event": event, @"phase": @(touch.phase), @"press_index": @(self.wechattextreplace_pressCount),
        @"trace_id": @(self.wechattextreplace_traceID), @"process_id": @(getpid()),
        @"touch_view_is_container": touch.view == self ? @YES : @NO});
}
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [self wechattextreplace_recordTouch:touches.anyObject event:@"began"];
    [super touchesBegan:touches withEvent:event];
}
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [self wechattextreplace_recordTouch:touches.anyObject event:@"ended"];
    [super touchesEnded:touches withEvent:event];
}
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [self wechattextreplace_recordTouch:touches.anyObject event:@"cancelled"];
    [super touchesCancelled:touches withEvent:event];
}
@end

@interface WeChatTextReplaceE2ESceneDelegate : UIResponder <UIWindowSceneDelegate>
@property(nonatomic, strong) UIWindow *window;
@property(nonatomic, strong) UILabel *wechattextreplace_target;
@property(nonatomic, strong) NSTimer *wechattextreplace_timer;
@property(nonatomic, copy) NSString *wechattextreplace_case;
@property(nonatomic, copy) NSString *wechattextreplace_lastSnapshot;
@property(nonatomic, strong) NSMutableArray<NSDictionary *> *wechattextreplace_mutations;
@property(nonatomic, strong) NSMutableArray<NSString *> *wechattextreplace_observedStages;
@property(nonatomic, strong) NSMutableArray<NSDictionary *> *wechattextreplace_releaseEvents;
@property(nonatomic, strong) NSMutableArray<NSDictionary *> *wechattextreplace_diagnosticTransitions;
@property(nonatomic, strong) UILabel *wechattextreplace_diagnosticStatus;
@property(nonatomic) NSUInteger wechattextreplace_buttonActionCount;
@property(nonatomic, strong) UILabel *wechattextreplace_buttonActionStatus;
@property(nonatomic, strong) UILabel *wechattextreplace_effectiveDisplayStatus;
@property(nonatomic, copy) NSString *wechattextreplace_editPopupTitle;
@property(nonatomic, copy) NSString *wechattextreplace_editPopupSource;
@property(nonatomic, copy) NSString *wechattextreplace_editPopupReplacement;
@property(nonatomic, copy) NSArray<NSString *> *wechattextreplace_editPopupActions;
@property(nonatomic, copy) NSArray<NSDictionary<NSString *,NSString *> *> *wechattextreplace_rulesBeforeEdit;
@property(nonatomic, copy) NSString *wechattextreplace_effectiveDisplayBeforeEdit;
@end
@implementation WeChatTextReplaceE2ESceneDelegate
- (void)wechattextreplace_buttonActivated {
    self.wechattextreplace_buttonActionCount++;
    self.wechattextreplace_buttonActionStatus.text = [NSString stringWithFormat:@"actions=%lu", (unsigned long)self.wechattextreplace_buttonActionCount];
    [self wechattextreplace_snapshot];
}
- (void)wechattextreplace_recordDiagnosticState {
    BOOL enabled = [WeChatTextReplaceStore wechattextreplace_sharedStore].wechattextreplace_longPressDiagnosticEnabled;
    [self.wechattextreplace_diagnosticTransitions addObject:@{
        @"enabled": enabled ? @YES : @NO, @"process_id": @(getpid())}];
    self.wechattextreplace_diagnosticStatus.text = enabled ? @"diagnostic=on" : @"diagnostic=off";
}
- (void)wechattextreplace_enableDiagnostics {
    // Real XCUI button delivery changes only the production Store preference.
    [[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_setLongPressDiagnosticEnabled:YES];
    [self wechattextreplace_recordDiagnosticState];
    [self wechattextreplace_snapshot];
}
- (void)wechattextreplace_snapshot {
    WeChatTextReplaceStore *store = [WeChatTextReplaceStore wechattextreplace_sharedStore];
    NSArray *rules = store.wechattextreplace_rules;
    NSString *effectiveDisplay = [WeChatTextReplaceRules wechattextreplace_replacingString:WeChatTextReplaceE2EOriginal rules:rules] ?: WeChatTextReplaceE2EOriginal;
    if ([self.wechattextreplace_case hasPrefix:@"replaced_rule_"] && self.wechattextreplace_rulesBeforeEdit == nil &&
        self.wechattextreplace_editPopupTitle == nil) {
        self.wechattextreplace_rulesBeforeEdit = [rules copy];
        self.wechattextreplace_effectiveDisplayBeforeEdit = effectiveDisplay;
    }
    if (self.wechattextreplace_effectiveDisplayStatus != nil) self.wechattextreplace_effectiveDisplayStatus.text = effectiveDisplay;
    for (NSString *stage in store.wechattextreplace_longPressDiagnosticStages)
        if (![self.wechattextreplace_observedStages containsObject:stage]) [self.wechattextreplace_observedStages addObject:stage];
    NSMutableArray *gestures = [NSMutableArray array];
    for (UIGestureRecognizer *gesture in self.window.gestureRecognizers) {
        if (![gesture isKindOfClass:UILongPressGestureRecognizer.class]) continue;
        [gestures addObject:@{@"class": NSStringFromClass(gesture.class), @"enabled": @(gesture.enabled),
            @"state": @(gesture.state), @"duration": @(((UILongPressGestureRecognizer *)gesture).minimumPressDuration)}];
    }
    UIViewController *presented = self.window.rootViewController.presentedViewController;
    if ([presented isKindOfClass:UIAlertController.class] && [presented.title isEqualToString:@"编辑已有词句规则"] &&
        self.wechattextreplace_editPopupTitle == nil) {
        UIAlertController *edit = (UIAlertController *)presented;
        self.wechattextreplace_editPopupTitle = edit.title;
        self.wechattextreplace_editPopupSource = edit.textFields.firstObject.text ?: @"";
        self.wechattextreplace_editPopupReplacement = edit.textFields.lastObject.text ?: @"";
        NSMutableArray<NSString *> *actions = [NSMutableArray array];
        for (UIAlertAction *action in edit.actions) [actions addObject:action.title ?: @""];
        self.wechattextreplace_editPopupActions = [actions copy];
    }
    NSString *prefill = @"";
    if ([presented isKindOfClass:UIAlertController.class])
        prefill = ((UIAlertController *)presented).textFields.firstObject.text ?: @"";
    CGPoint point = [self.wechattextreplace_target convertPoint:CGPointMake(CGRectGetMidX(self.wechattextreplace_target.bounds), CGRectGetMidY(self.wechattextreplace_target.bounds)) toView:self.window];
    WeChatTextReplaceE2ERole4Window *role4Window = [self.window isKindOfClass:WeChatTextReplaceE2ERole4Window.class]
        ? (WeChatTextReplaceE2ERole4Window *)self.window : nil;
    NSDictionary *snapshot = @{@"case": self.wechattextreplace_case, @"source": WeChatTextReplaceE2EOriginal,
        @"enabled": @(store.wechattextreplace_longPressAddEnabled), @"main_thread": @(NSThread.isMainThread),
        @"key_window": @(self.window.isKeyWindow), @"gestures": gestures,
        @"scene_id": self.window.windowScene.session.persistentIdentifier ?: @"",
        @"diagnostic_enabled": store.wechattextreplace_longPressDiagnosticEnabled ? @YES : @NO,
        @"diagnostic_transitions": self.wechattextreplace_diagnosticTransitions ?: @[],
        @"hit_view": NSStringFromClass([self.window hitTest:point withEvent:nil].class) ?: @"nil",
        @"rules_before_edit": self.wechattextreplace_rulesBeforeEdit ?: @[],
        @"effective_display_before_edit": self.wechattextreplace_effectiveDisplayBeforeEdit ?: @"",
        @"rules": rules,
        @"rule_count": @(rules.count),
        @"effective_display": effectiveDisplay,
        @"edit_popup_title": self.wechattextreplace_editPopupTitle ?: @"",
        @"edit_popup_source": self.wechattextreplace_editPopupSource ?: @"",
        @"edit_popup_replacement": self.wechattextreplace_editPopupReplacement ?: @"",
        @"edit_popup_actions": self.wechattextreplace_editPopupActions ?: @[],
        @"presented_class": presented ? NSStringFromClass(presented.class) : @"",
        @"presented_title": presented.title ?: @"", @"prefill": prefill,
        @"process_id": @(getpid()), @"mutations": self.wechattextreplace_mutations ?: @[],
        @"release_events": self.wechattextreplace_releaseEvents ?: @[],
        @"button_action_count": @(self.wechattextreplace_buttonActionCount),
        @"role4_short_touch": role4Window.wechattextreplace_firstContentEnd ?: @{},
        @"diagnostic_stages": self.wechattextreplace_observedStages ?: @[]};
    NSData *data = [NSJSONSerialization dataWithJSONObject:snapshot options:NSJSONWritingPrettyPrinted error:nil];
    NSString *json = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    if ([json isEqual:self.wechattextreplace_lastSnapshot]) return;
    self.wechattextreplace_lastSnapshot = json;
    NSURL *documents = [NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject;
    NSString *filename = [NSString stringWithFormat:@"WeChatTextReplaceE2E-%@.json", self.wechattextreplace_case];
    [data writeToURL:[documents URLByAppendingPathComponent:filename] options:NSDataWritingAtomic error:nil];
    NSLog(@"WeChatTextReplace E2E %@", json);
}
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    (void)session; (void)options;
    self.wechattextreplace_case = NSProcessInfo.processInfo.environment[@"WECHATTEXTREPLACE_E2E_CASE"] ?: @"plain";
    // Remove only this case's old report. Device clock may differ from the Mac runner,
    // so the verifier uses fresh-file presence rather than comparing cross-machine mtimes.
    NSURL *documentsURL = [NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject;
    if (documentsURL != nil) {
        NSString *filename = [NSString stringWithFormat:@"WeChatTextReplaceE2E-%@.json", self.wechattextreplace_case];
        [NSFileManager.defaultManager removeItemAtURL:[documentsURL URLByAppendingPathComponent:filename] error:nil];
    }
    self.wechattextreplace_mutations = [NSMutableArray array];
    self.wechattextreplace_observedStages = [NSMutableArray array];
    self.wechattextreplace_releaseEvents = [NSMutableArray array];
    BOOL wrappedButton = [self.wechattextreplace_case isEqual:@"role_wrapped_button"];
    Class windowClass = wrappedButton ? WeChatTextReplaceE2ERole4Window.class : UIWindow.class;
    self.window = [[windowClass alloc] initWithWindowScene:(UIWindowScene *)scene];
    UIViewController *controller = [UIViewController new];
    controller.view.backgroundColor = UIColor.whiteColor;
    self.window.rootViewController = controller;
    UILabel *target = [[UILabel alloc] initWithFrame:CGRectMake(24, 220, self.window.bounds.size.width - 48, 120)];
    target.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    target.text = WeChatTextReplaceE2EOriginal;
    target.numberOfLines = 0;
    target.font = [UIFont systemFontOfSize:22];
    target.textColor = UIColor.blackColor;
    target.textAlignment = NSTextAlignmentCenter;
    target.accessibilityIdentifier = @"WeChatTextReplaceE2ETarget";
    // Keep UILabel's default noninteractive behavior, as in real label containers.
    [controller.view addSubview:target];
    self.wechattextreplace_target = target;
    self.wechattextreplace_diagnosticTransitions = [NSMutableArray array];
    UILabel *diagnosticStatus = [[UILabel alloc] initWithFrame:CGRectMake(24, 380, self.window.bounds.size.width - 48, 40)];
    diagnosticStatus.accessibilityIdentifier = @"WeChatTextReplaceE2EDiagnosticStatus";
    self.wechattextreplace_diagnosticStatus = diagnosticStatus;
    if ([self.wechattextreplace_case hasPrefix:@"diagnostic_"]) [controller.view addSubview:diagnosticStatus];
    if ([self.wechattextreplace_case hasPrefix:@"replaced_rule_"]) {
        UILabel *effective = [[UILabel alloc] initWithFrame:CGRectMake(24, 390, self.window.bounds.size.width - 48, 40)];
        effective.accessibilityIdentifier = @"WeChatTextReplaceE2EEffectiveDisplay";
        self.wechattextreplace_effectiveDisplayStatus = effective;
        [controller.view addSubview:effective];
    }
    [self wechattextreplace_recordDiagnosticState];
    if ([self.wechattextreplace_case isEqual:@"diagnostic_reenabled"]) {
        UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
        button.frame = CGRectMake(24, 440, self.window.bounds.size.width - 48, 50);
        button.accessibilityIdentifier = @"WeChatTextReplaceE2EEnableDiagnostics";
        [button setTitle:@"Enable diagnostic recording" forState:UIControlStateNormal];
        [button addTarget:self action:@selector(wechattextreplace_enableDiagnostics) forControlEvents:UIControlEventTouchUpInside];
        [controller.view addSubview:button];
    }
    if (wrappedButton) {
        UIView *wrapper = [[WeChatTextReplaceE2EHookView alloc] initWithFrame:target.frame];
        WeChatTextReplaceE2EWrappedButton *button = [[WeChatTextReplaceE2EWrappedButton alloc] initWithFrame:wrapper.bounds];
        [controller.view addSubview:wrapper];
        [wrapper addSubview:button];

        UILabel *hiddenTitle = [[UILabel alloc] initWithFrame:button.bounds];
        hiddenTitle.text = @"Hidden system title, not the source";
        hiddenTitle.hidden = YES;
        button.wechattextreplace_hiddenTitle = hiddenTitle;
        [button addSubview:hiddenTitle];

        UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        cell.frame = button.bounds;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        [button addSubview:cell];
        [cell layoutIfNeeded];
        UIView *content = cell.contentView;
        content.userInteractionEnabled = YES;
        target.frame = content.bounds;
        [content addSubview:target];

        UILabel *status = [[UILabel alloc] initWithFrame:CGRectMake(24, 390, 250, 40)];
        status.text = @"content=pending";
        status.accessibilityIdentifier = @"WeChatTextReplaceE2EWrappedTouchStatus";
        [controller.view addSubview:status];
        WeChatTextReplaceE2ERole4Window *observingWindow = (WeChatTextReplaceE2ERole4Window *)self.window;
        observingWindow.wechattextreplace_contentView = content;
        __weak typeof(self) weakSelf = self;
        observingWindow.wechattextreplace_didEndContentTouch = ^{
            status.text = @"content=ended";
            [weakSelf wechattextreplace_snapshot];
        };
    }
    if ([self.wechattextreplace_case isEqual:@"role_button"]) {
        [target removeFromSuperview];
        UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
        button.frame = CGRectMake(24, 220, self.window.bounds.size.width - 48, 120);
        button.accessibilityIdentifier = @"WeChatTextReplaceE2ETarget";
        [button setTitle:WeChatTextReplaceE2EOriginal forState:UIControlStateNormal];
        [button addTarget:self action:@selector(wechattextreplace_buttonActivated) forControlEvents:UIControlEventTouchUpInside];
        [controller.view addSubview:button];
        [button layoutIfNeeded];
        self.wechattextreplace_target = button.titleLabel;
        UILabel *count = [[UILabel alloc] initWithFrame:CGRectMake(24, 390, 250, 40)];
        count.text = @"actions=0";
        count.accessibilityIdentifier = @"WeChatTextReplaceE2EButtonActions";
        [controller.view addSubview:count];
        self.wechattextreplace_buttonActionStatus = count;
    }
    if ([self.wechattextreplace_case isEqual:@"role_nav"]) {
        UINavigationBar *bar = [[UINavigationBar alloc] initWithFrame:CGRectMake(0, 210, self.window.bounds.size.width, 100)];
        UINavigationItem *item = [[UINavigationItem alloc] initWithTitle:WeChatTextReplaceE2EOriginal];
        UIControl *titleHost = [[UIControl alloc] initWithFrame:CGRectMake(0, 0, 270, 60)];
        target.frame = titleHost.bounds;
        [titleHost addSubview:target];
        item.titleView = titleHost;
        bar.items = @[item];
        [controller.view addSubview:bar];
        [bar layoutIfNeeded];
    }
    if ([self.wechattextreplace_case isEqual:@"role_member"] || [self.wechattextreplace_case isEqual:@"role_body"]) {
        // Test-only exact runtime classes/ivar encodings; no private methods/getters.
        Class chatClass = objc_allocateClassPair(UIView.class, "BaseChatCellView", 0);
        objc_registerClassPair(chatClass);
        Class baseClass = objc_allocateClassPair(chatClass, "BaseMessageCellView", 0);
        class_addIvar(baseClass, "m_contentView", sizeof(id), __builtin_ctzl(sizeof(id)), "@\"UIView\"");
        objc_registerClassPair(baseClass);
        Class cellClass = objc_allocateClassPair(baseClass, "CommonMessageCellView", 0);
        class_addIvar(cellClass, "m_chatRoomNameLabel", sizeof(id), __builtin_ctzl(sizeof(id)), "@\"UILabel\"");
        objc_registerClassPair(cellClass);
        UIView *cell = [[cellClass alloc] initWithFrame:CGRectMake(24, 220, self.window.bounds.size.width - 48, 200)];
        [controller.view addSubview:cell];
        target.frame = CGRectMake(0, 0, cell.bounds.size.width, 80);
        [cell addSubview:target];
        UIView *body = [[UIView alloc] initWithFrame:CGRectMake(0, 100, cell.bounds.size.width, 90)];
        [cell addSubview:body];
        UILabel *bodyLabel = [[UILabel alloc] initWithFrame:body.bounds];
        bodyLabel.text = WeChatTextReplaceE2EOriginal; // Deliberately identical content.
        bodyLabel.numberOfLines = 0;
        bodyLabel.accessibilityIdentifier = @"WeChatTextReplaceE2EBodyTarget";
        [body addSubview:bodyLabel];
        object_setIvar(cell, class_getInstanceVariable(baseClass, "m_contentView"), body);
        object_setIvar(cell, class_getInstanceVariable(cellClass, "m_chatRoomNameLabel"), target);
        if ([self.wechattextreplace_case isEqual:@"role_body"]) {
            target.accessibilityIdentifier = @"WeChatTextReplaceE2ENicknameNotTarget";
            bodyLabel.accessibilityIdentifier = @"WeChatTextReplaceE2ETarget";
            self.wechattextreplace_target = bodyLabel;
        }
    }
    if ([self.wechattextreplace_case isEqual:@"release_boundary"]) {
        WeChatTextReplaceE2EReleaseContainer *container = [[WeChatTextReplaceE2EReleaseContainer alloc] initWithFrame:target.frame];
        container.backgroundColor = UIColor.clearColor;
        container.opaque = NO;
        container.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        [controller.view addSubview:container];
        target.frame = container.bounds;
        [container addSubview:target];
        __weak typeof(self) weakSelf = self;
        container.wechattextreplace_didReceiveTouch = ^(NSDictionary *record) {
            [weakSelf.wechattextreplace_releaseEvents addObject:record];
            [weakSelf wechattextreplace_snapshot];
        };
    }
    if ([self.wechattextreplace_case isEqual:@"drift"] || [self.wechattextreplace_case hasPrefix:@"late_"]) {
        WeChatTextReplaceE2EMutatingContainer *container = [[WeChatTextReplaceE2EMutatingContainer alloc] initWithFrame:target.frame];
        container.backgroundColor = UIColor.clearColor;
        container.opaque = NO;
        container.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        [controller.view addSubview:container];
        target.frame = container.bounds;
        [container addSubview:target];
        container.wechattextreplace_label = target;
        container.wechattextreplace_mode = self.wechattextreplace_case;
        UILabel *mutationStatus = [[UILabel alloc] initWithFrame:CGRectMake(24, 165, self.window.bounds.size.width - 48, 40)];
        mutationStatus.accessibilityIdentifier = @"WeChatTextReplaceE2EMutationStatus";
        mutationStatus.text = @"pending";
        [controller.view addSubview:mutationStatus];
        __weak typeof(self) weakSelf = self;
        container.wechattextreplace_didMutate = ^(NSDictionary *record) {
            [weakSelf.wechattextreplace_mutations addObject:record];
            mutationStatus.text = [NSString stringWithFormat:@"%@#%@", record[@"mode"], record[@"press_index"]];
            [weakSelf wechattextreplace_snapshot];
        };
    }
    if ([self.wechattextreplace_case isEqual:@"empty_image"] || [self.wechattextreplace_case isEqual:@"opaque"]) {
        UIImageView *overlay = [[UIImageView alloc] initWithFrame:target.frame];
        overlay.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        overlay.userInteractionEnabled = NO;
        overlay.backgroundColor = UIColor.clearColor;
        overlay.opaque = NO;
        if ([self.wechattextreplace_case isEqual:@"opaque"]) {
            overlay.backgroundColor = UIColor.blackColor;
            overlay.opaque = YES;
            overlay.isAccessibilityElement = YES;
            overlay.accessibilityIdentifier = @"WeChatTextReplaceE2EOpaqueCover";
            overlay.accessibilityLabel = @"WeChatTextReplace opaque cover";
        }
        [controller.view addSubview:overlay];
    }
    UILabel *ready = [[UILabel alloc] initWithFrame:CGRectMake(24, 120, self.window.bounds.size.width - 48, 40)];
    ready.accessibilityIdentifier = @"WeChatTextReplaceE2EReady";
    ready.text = @"installing";
    [controller.view addSubview:ready];
    [self.window makeKeyAndVisible];
    wechattextreplace_installLongPressGestures();
    dispatch_async(dispatch_get_main_queue(), ^{
        NSUInteger installed = 0;
        for (UIGestureRecognizer *gesture in self.window.gestureRecognizers)
            if ([gesture isKindOfClass:UILongPressGestureRecognizer.class]) installed++;
        ready.text = installed == 1 ? @"ready" : @"INSTALL_FAILED";
        [self wechattextreplace_snapshot];
        self.wechattextreplace_timer = [NSTimer scheduledTimerWithTimeInterval:0.2 target:self selector:@selector(wechattextreplace_snapshot) userInfo:nil repeats:YES];
    });
}
@end

@interface WeChatTextReplaceE2EAppDelegate : UIResponder <UIApplicationDelegate> @end
@implementation WeChatTextReplaceE2EAppDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    (void)application; (void)options;
    // Dedicated host bundle: reset only its own defaults; diagnostic files survive launches.
    [NSUserDefaults.standardUserDefaults removePersistentDomainForName:NSBundle.mainBundle.bundleIdentifier];
    WeChatTextReplaceStore *store = [WeChatTextReplaceStore wechattextreplace_sharedStore];
    NSString *mode = NSProcessInfo.processInfo.environment[@"WECHATTEXTREPLACE_E2E_CASE"];
    NSArray *seedRules = [mode hasPrefix:@"replaced_rule_"]
        ? @[@{@"source": WeChatTextReplaceE2EOriginal, @"replacement": @"B"}] : @[];
    [store wechattextreplace_saveRules:seedRules];
    [store wechattextreplace_setQuickAddEnabled:NO];
    BOOL enabled = ![mode isEqual:@"disabled"];
    [store wechattextreplace_setLongPressAddEnabled:enabled];
    // Every pre-existing case explicitly opts in; production defaults stay OFF.
    if ([mode isEqual:@"diagnostic_off"] || [mode isEqual:@"diagnostic_reenabled"])
        [store wechattextreplace_setLongPressDiagnosticEnabled:NO];
    else
        [store wechattextreplace_setLongPressDiagnosticEnabled:YES];
    if (!wechattextreplace_installHooks()) {
        NSLog(@"WeChatTextReplace E2E production hooks installation failed");
        abort();
    }
    return YES;
}
@end
int main(int argc, char **argv) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass(WeChatTextReplaceE2EAppDelegate.class)); }
}
