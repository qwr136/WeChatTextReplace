#import <UIKit/UIKit.h>
#import "WeChatTextReplaceHooks.h"
#import "WeChatTextReplaceStore.h"
#import "WeChatTextReplacePluginManager.h"

static void wechattextreplace_initialize(void) {
    (void)[WeChatTextReplaceStore wechattextreplace_sharedStore];
    (void)wechattextreplace_installHooks();
    wechattextreplace_installDoubleTapGestures();
    wechattextreplace_installLongPressGestures();
    wechattextreplace_beginPluginManagerRegistration();
}

__attribute__((constructor))
static void wechattextreplace_entry(void) {
    @autoreleasepool {
        NSString *bundleIdentifier = NSBundle.mainBundle.bundleIdentifier;
        NSArray<NSString *> *wechattextreplace_supportedBundles = @[@"com.tencent.wx", @"com.tencent.xin"];
        if (bundleIdentifier == nil || ![wechattextreplace_supportedBundles containsObject:bundleIdentifier]) {
            return;
        }
        wechattextreplace_initialize();
    }
}
