#import "WeChatTextReplaceStore.h"
#import "WeChatTextReplaceHooks.h"

@interface WeChatTextReplaceEditorController : UITableViewController
@end

@interface UIViewController (WeChatTextReplaceSettings)
- (void)wechattextreplace_openRuleEditor:(id)sender;
@end
