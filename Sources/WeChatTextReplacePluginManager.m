#import "WeChatTextReplacePluginManager.h"
#import <dispatch/dispatch.h>
#import <objc/runtime.h>
#include <stdlib.h>
#include <string.h>

static NSString * const wechattextreplace_managerClassName = @"WCPluginsMgr";
static NSString * const wechattextreplace_editorClassName = @"WeChatTextReplaceSettingsController";
static NSString * const wechattextreplace_displayName = @"微信文字替换";
static NSString * const wechattextreplace_version = @"0.80";
static BOOL wechattextreplace_managerRegistrationComplete = NO;
static NSUInteger wechattextreplace_managerRegistrationAttempts = 0;
static dispatch_once_t wechattextreplace_managerObserverOnce;
static const NSUInteger wechattextreplace_managerMaximumAttempts = 20;
static const useconds_t wechattextreplace_managerRetryDelayMicroseconds = 500000;

static BOOL wechattextreplace_managerMethodMatches(Method method,
                                                    const char *returnType,
                                                    const char * const *argumentTypes,
                                                    unsigned int argumentCount) {
    if (method == NULL || method_getNumberOfArguments(method) != argumentCount) {
        return NO;
    }
    char *actualReturnType = method_copyReturnType(method);
    BOOL matches = actualReturnType != NULL && strcmp(actualReturnType, returnType) == 0;
    free(actualReturnType);
    for (unsigned int index = 0; matches && index < argumentCount; index += 1) {
        if (argumentTypes[index] == NULL) {
            continue;
        }
        char *actualArgumentType = method_copyArgumentType(method, index);
        matches = actualArgumentType != NULL && strcmp(actualArgumentType, argumentTypes[index]) == 0;
        free(actualArgumentType);
    }
    return matches;
}

static NSInvocation *wechattextreplace_invocationForMethod(Method method) {
    if (method == NULL) {
        return nil;
    }
    const char *encoding = method_getTypeEncoding(method);
    if (encoding == NULL) {
        return nil;
    }
    NSMethodSignature *signature = [NSMethodSignature signatureWithObjCTypes:encoding];
    return signature != nil ? [NSInvocation invocationWithMethodSignature:signature] : nil;
}

static NSInteger wechattextreplace_attemptPluginManagerRegistration(void) {
    if (wechattextreplace_managerRegistrationComplete) {
        return 1;
    }

    Class managerClass = NSClassFromString(wechattextreplace_managerClassName);
    Class controllerClass = NSClassFromString(wechattextreplace_editorClassName);
    if (managerClass == Nil || controllerClass == Nil) {
        return 0;
    }

    SEL sharedSelector = NSSelectorFromString(@"sharedInstance");
    SEL registerSelector = NSSelectorFromString(@"registerControllerWithTitle:version:controller:");
    Method sharedMethod = class_getClassMethod(managerClass, sharedSelector);
    Method registerMethod = class_getInstanceMethod(managerClass, registerSelector);
    const char *sharedArguments[] = {NULL, @encode(SEL)};
    const char *registerArguments[] = {NULL, @encode(SEL), @encode(id), @encode(id), @encode(id)};
    if (!wechattextreplace_managerMethodMatches(sharedMethod, @encode(id), sharedArguments, 2) ||
        !wechattextreplace_managerMethodMatches(registerMethod, @encode(void), registerArguments, 5)) {
        return -1;
    }

    NSInvocation *sharedInvocation = wechattextreplace_invocationForMethod(sharedMethod);
    if (sharedInvocation == nil) {
        return -1;
    }
    sharedInvocation.target = managerClass;
    sharedInvocation.selector = sharedSelector;
    [sharedInvocation invoke];
    __unsafe_unretained id unretainedManager = nil;
    [sharedInvocation getReturnValue:&unretainedManager];
    id manager = unretainedManager;
    if (manager == nil) {
        return 0;
    }

    NSInvocation *registerInvocation = wechattextreplace_invocationForMethod(registerMethod);
    if (registerInvocation == nil) {
        return -1;
    }
    NSString *title = wechattextreplace_displayName;
    NSString *version = wechattextreplace_version;
    NSString *controller = wechattextreplace_editorClassName;
    __unsafe_unretained NSString *titleArgument = title;
    __unsafe_unretained NSString *versionArgument = version;
    __unsafe_unretained NSString *controllerArgument = controller;
    registerInvocation.target = manager;
    registerInvocation.selector = registerSelector;
    [registerInvocation setArgument:&titleArgument atIndex:2];
    [registerInvocation setArgument:&versionArgument atIndex:3];
    [registerInvocation setArgument:&controllerArgument atIndex:4];
    [registerInvocation invoke];

    wechattextreplace_managerRegistrationComplete = YES;
    return 1;
}

static void wechattextreplace_schedulePluginManagerRetry(void) {
    if (wechattextreplace_managerRegistrationComplete) {
        return;
    }
    NSInteger result = wechattextreplace_attemptPluginManagerRegistration();
    if (result == 1 || result < 0 || wechattextreplace_managerRegistrationAttempts >= wechattextreplace_managerMaximumAttempts) {
        return;
    }
    wechattextreplace_managerRegistrationAttempts += 1;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
                                 (int64_t)wechattextreplace_managerRetryDelayMicroseconds * NSEC_PER_USEC),
                   dispatch_get_main_queue(), ^{
        wechattextreplace_schedulePluginManagerRetry();
    });
}

BOOL wechattextreplace_registerPluginControllerNow(void) {
    if (![NSThread isMainThread]) {
        return NO;
    }
    NSInteger result = wechattextreplace_attemptPluginManagerRegistration();
    return result == 1;
}

void wechattextreplace_beginPluginManagerRegistration(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        dispatch_once(&wechattextreplace_managerObserverOnce, ^{
            [[NSNotificationCenter defaultCenter] addObserverForName:@"UIApplicationDidBecomeActiveNotification"
                                                               object:nil
                                                                queue:NSOperationQueue.mainQueue
                                                           usingBlock:^(__unused NSNotification *notification) {
                if (!wechattextreplace_managerRegistrationComplete) {
                    wechattextreplace_managerRegistrationAttempts = 0;
                    wechattextreplace_schedulePluginManagerRetry();
                }
            }];
        });
        wechattextreplace_managerRegistrationAttempts = 0;
        wechattextreplace_schedulePluginManagerRetry();
    });
}
