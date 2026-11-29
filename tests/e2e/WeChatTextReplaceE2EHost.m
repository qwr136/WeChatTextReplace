// Test-only scene composition. All hooks, gestures, editor and storage are production.
#import <UIKit/UIKit.h>
#import "WeChatTextReplaceHooks.h"
#import "WeChatTextReplaceStore.h"

static NSString * const WeChatTextReplaceE2EOriginal = @"WeChatTextReplace 原词预填验证";

@interface WeChatTextReplaceE2ESceneDelegate : UIResponder <UIWindowSceneDelegate>
@property(nonatomic, strong) UIWindow *window;
@property(nonatomic, strong) UILabel *wechattextreplace_target;
@property(nonatomic, strong) NSTimer *wechattextreplace_timer;
@property(nonatomic, copy) NSString *wechattextreplace_case;
@property(nonatomic, copy) NSString *wechattextreplace_lastSnapshot;
@end
@implementation WeChatTextReplaceE2ESceneDelegate
- (void)wechattextreplace_snapshot {
    WeChatTextReplaceStore *store = [WeChatTextReplaceStore wechattextreplace_sharedStore];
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
        @"diagnostic_stages": store.wechattextreplace_longPressDiagnosticStages};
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
