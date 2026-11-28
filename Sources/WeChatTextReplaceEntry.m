#import <UIKit/UIKit.h>
#import "WeChatTextReplaceHooks.h"
#import "WeChatTextReplaceStore.h"
#import "WeChatTextReplacePluginManager.h"

static void wechattextreplace_initialize(void) {
    (void)[WeChatTextReplaceStore wechattextreplace_sharedStore];
    (void)wechattextreplace_installHooks();
    wechattextreplace_beginPluginManagerRegistration();
}

__attribute__((constructor))
static void wechattextreplace_entry(void) {
    @autoreleasepool {
        NSString *bundleIdentifier = NSBundle.mainBundle.bundleIdentifier;
        if (![bundleIdentifier isEqualToString:@"com.tencent.wx"]) {
            return;
        }
        wechattextreplace_initialize();
    }
}
