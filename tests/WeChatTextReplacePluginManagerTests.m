#import <Foundation/Foundation.h>
#import <dispatch/dispatch.h>
#import <objc/runtime.h>
#include <stdlib.h>
#include <string.h>
#import "../Sources/WeChatTextReplacePluginManager.h"

static BOOL wechattextreplace_testMethodMatches(Method method, const char *returnType,
                                                  const char * const *argumentTypes,
                                                  unsigned int argumentCount) {
    if (method == NULL || method_getNumberOfArguments(method) != argumentCount) return NO;
    char *actualReturn = method_copyReturnType(method);
    BOOL matches = actualReturn != NULL && strcmp(actualReturn, returnType) == 0;
    free(actualReturn);
    for (unsigned int index = 0; matches && index < argumentCount; index += 1) {
        if (argumentTypes[index] == NULL) continue;
        char *actualArgument = method_copyArgumentType(method, index);
        matches = actualArgument != NULL && strcmp(actualArgument, argumentTypes[index]) == 0;
        free(actualArgument);
    }
    return matches;
}

@interface WCPluginsMgr : NSObject
+ (instancetype)sharedInstance;
- (void)registerControllerWithTitle:(NSString *)title version:(NSString *)version controller:(NSString *)controller;
@end

@interface WeChatTextReplaceSettingsController : NSObject
@end

static NSUInteger wechattextreplace_testRegistrationCount;
static NSString *wechattextreplace_testTitle;
static NSString *wechattextreplace_testVersion;
static NSString *wechattextreplace_testController;

@implementation WeChatTextReplaceSettingsController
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
        const char *sharedArguments[] = {NULL, @encode(SEL)};
        const char *registerArguments[] = {NULL, @encode(SEL), @encode(id), @encode(id), @encode(id)};
        if (!wechattextreplace_testMethodMatches(class_getClassMethod(WCPluginsMgr.class, @selector(sharedInstance)),
                                                     @encode(id), sharedArguments, 2)) {
            fputs("FAIL: sharedInstance ABI mismatch\\n", stderr);
            return 1;
        }
        if (!wechattextreplace_testMethodMatches(class_getInstanceMethod(WCPluginsMgr.class,
                                                      @selector(registerControllerWithTitle:version:controller:)),
                                                     @encode(void), registerArguments, 5)) {
            fputs("FAIL: registerController ABI mismatch\\n", stderr);
            return 1;
        }
        if (!wechattextreplace_registerPluginControllerNow()) {
            fprintf(stderr, "registration failed: manager=%p editor=%p\\n",
                    NSClassFromString(@"WCPluginsMgr"), NSClassFromString(@"WeChatTextReplaceSettingsController"));
            return 1;
        }
        if (![wechattextreplace_testTitle isEqualToString:@"微信文字替换"] ||
            ![wechattextreplace_testVersion isEqualToString:@"0.79"] ||
            ![wechattextreplace_testController isEqualToString:@"WeChatTextReplaceSettingsController"] ||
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
