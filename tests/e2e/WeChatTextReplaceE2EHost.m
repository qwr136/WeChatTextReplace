// Test-only scene composition. All hooks, gestures, editor and storage are production.
#import <UIKit/UIKit.h>
#import "WeChatTextReplaceHooks.h"
#import "WeChatTextReplaceStore.h"
#import <unistd.h>

static NSString * const WeChatTextReplaceE2EOriginal = @"WeChatTextReplace 原词预填验证";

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

@interface WeChatTextReplaceE2ESceneDelegate : UIResponder <UIWindowSceneDelegate>
@property(nonatomic, strong) UIWindow *window;
@property(nonatomic, strong) UILabel *wechattextreplace_target;
@property(nonatomic, strong) NSTimer *wechattextreplace_timer;
@property(nonatomic, copy) NSString *wechattextreplace_case;
@property(nonatomic, copy) NSString *wechattextreplace_lastSnapshot;
@property(nonatomic, strong) NSMutableArray<NSDictionary *> *wechattextreplace_mutations;
@property(nonatomic, strong) NSMutableArray<NSString *> *wechattextreplace_observedStages;
@end
@implementation WeChatTextReplaceE2ESceneDelegate
- (void)wechattextreplace_snapshot {
    WeChatTextReplaceStore *store = [WeChatTextReplaceStore wechattextreplace_sharedStore];
    for (NSString *stage in store.wechattextreplace_longPressDiagnosticStages)
        if (![self.wechattextreplace_observedStages containsObject:stage]) [self.wechattextreplace_observedStages addObject:stage];
    NSMutableArray *gestures = [NSMutableArray array];
    for (UIGestureRecognizer *gesture in self.window.gestureRecognizers) {
        if (![gesture isKindOfClass:UILongPressGestureRecognizer.class]) continue;
        [gestures addObject:@{@"class": NSStringFromClass(gesture.class), @"enabled": @(gesture.enabled),
            @"state": @(gesture.state), @"duration": @(((UILongPressGestureRecognizer *)gesture).minimumPressDuration)}];
    }
    UIViewController *presented = self.window.rootViewController.presentedViewController;
    NSString *prefill = @"";
    if ([presented isKindOfClass:UIAlertController.class])
        prefill = ((UIAlertController *)presented).textFields.firstObject.text ?: @"";
    CGPoint point = [self.wechattextreplace_target convertPoint:CGPointMake(CGRectGetMidX(self.wechattextreplace_target.bounds), CGRectGetMidY(self.wechattextreplace_target.bounds)) toView:self.window];
    NSDictionary *snapshot = @{@"case": self.wechattextreplace_case, @"source": WeChatTextReplaceE2EOriginal,
        @"enabled": @(store.wechattextreplace_longPressAddEnabled), @"main_thread": @(NSThread.isMainThread),
        @"key_window": @(self.window.isKeyWindow), @"gestures": gestures,
        @"hit_view": NSStringFromClass([self.window hitTest:point withEvent:nil].class) ?: @"nil",
        @"presented_class": presented ? NSStringFromClass(presented.class) : @"",
        @"presented_title": presented.title ?: @"", @"prefill": prefill,
        @"process_id": @(getpid()), @"mutations": self.wechattextreplace_mutations ?: @[],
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
    self.wechattextreplace_mutations = [NSMutableArray array];
    self.wechattextreplace_observedStages = [NSMutableArray array];
    self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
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
    [store wechattextreplace_saveRules:@[]];
    [store wechattextreplace_setQuickAddEnabled:NO];
    BOOL enabled = ![NSProcessInfo.processInfo.environment[@"WECHATTEXTREPLACE_E2E_CASE"] isEqual:@"disabled"];
    [store wechattextreplace_setLongPressAddEnabled:enabled];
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
