#import <Foundation/Foundation.h>
#import <dispatch/dispatch.h>
#import "../Sources/WeChatTextReplacePluginManager.h"

@interface WCPluginsMgr : NSObject
+ (instancetype)sharedInstance;
- (void)registerControllerWithTitle:(NSString *)title version:(NSString *)version controller:(NSString *)controller;
@end

@interface WeChatTextReplaceEditorController : NSObject
@end

static NSUInteger wechattextreplace_testRegistrationCount;
static NSString *wechattextreplace_testTitle;
static NSString *wechattextreplace_testVersion;
static NSString *wechattextreplace_testController;

@implementation WeChatTextReplaceEditorController
@end

@implementation WCPluginsMgr

+ (instancetype)sharedInstance {
    static WCPluginsMgr *manager;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        manager = [[self alloc] init];
    });
    return manager;
}

- (void)registerControllerWithTitle:(NSString *)title version:(NSString *)version controller:(NSString *)controller {
    wechattextreplace_testRegistrationCount += 1;
    wechattextreplace_testTitle = [title copy];
    wechattextreplace_testVersion = [version copy];
    wechattextreplace_testController = [controller copy];
}

@end

int main(void) {
    @autoreleasepool {
        if (!wechattextreplace_registerPluginControllerNow()) {
            fputs("FAIL: manager registration returned false\n", stderr);
            return 1;
        }
        if (![wechattextreplace_testTitle isEqualToString:@"微信文字替换"] ||
            ![wechattextreplace_testVersion isEqualToString:@"0.1"] ||
            ![wechattextreplace_testController isEqualToString:@"WeChatTextReplaceEditorController"] ||
            wechattextreplace_testRegistrationCount != 1) {
            fputs("FAIL: manager registration metadata mismatch\n", stderr);
            return 1;
        }
        if (!wechattextreplace_registerPluginControllerNow() || wechattextreplace_testRegistrationCount != 1) {
            fputs("FAIL: registration is not idempotent\n", stderr);
            return 1;
        }
        puts("微信插件管理器注册测试：3 项通过");
    }
    return 0;
}
