#import <UIKit/UIKit.h>
#import "WeChatTextReplaceStore.h"

NS_ASSUME_NONNULL_BEGIN

@interface WeChatTextReplaceSettingsController : UITableViewController
@end

@interface WeChatTextReplaceRulesController : UITableViewController
+ (void)wechattextreplace_presentQuickAddRuleFrom:(UIViewController *)presenter;
+ (void)wechattextreplace_presentQuickAddRuleFrom:(UIViewController *)presenter
                                  originalText:(NSString * _Nullable)originalText;
@end

NS_ASSUME_NONNULL_END
