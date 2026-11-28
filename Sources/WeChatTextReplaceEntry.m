#import <UIKit/UIKit.h>
#import "WeChatTextReplaceHooks.h"
#import "WeChatTextReplaceStore.h"

static void wechattextreplace_initialize(void) {
    (void)[WeChatTextReplaceStore wechattextreplace_sharedStore];
    (void)wechattextreplace_installHooks();
}

__attribute__((constructor))
static void wechattextreplace_entry(void) {
    @autoreleasepool {
        NSString *bundleIdentifier = NSBundle.mainBundle.bundleIdentifier;
        if (![bundleIdentifier isEqualToString:@"com.tencent.xin"]) {
            return;
        }
        wechattextreplace_initialize();
    }
}
