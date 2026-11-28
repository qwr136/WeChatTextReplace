#import <Foundation/Foundation.h>
#import "../Sources/WeChatTextReplacePluginManager.h"

int main(void) {
    @autoreleasepool {
        if (wechattextreplace_registerPluginControllerNow()) {
            fputs("FAIL: missing WCPluginsMgr must not report registration success\n", stderr);
            return 1;
        }
        puts("无插件管理器时安全退出：1 项通过");
    }
    return 0;
}
