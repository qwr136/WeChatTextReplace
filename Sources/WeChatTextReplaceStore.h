#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSNotificationName const WeChatTextReplaceLongPressAddEnabledDidChangeNotification;
FOUNDATION_EXPORT NSNotificationName const WeChatTextReplaceLongPressDiagnosticEnabledDidChangeNotification;

@interface WeChatTextReplaceStore : NSObject
+ (instancetype)wechattextreplace_sharedStore;
- (NSArray<NSDictionary<NSString *, NSString *> *> *)wechattextreplace_rules;
- (BOOL)wechattextreplace_saveRules:(NSArray<NSDictionary<NSString *, NSString *> *> *)rules;
- (BOOL)wechattextreplace_quickAddEnabled;
- (void)wechattextreplace_setQuickAddEnabled:(BOOL)enabled;
- (BOOL)wechattextreplace_longPressAddEnabled;
- (void)wechattextreplace_setLongPressAddEnabled:(BOOL)enabled;
- (BOOL)wechattextreplace_longPressDiagnosticEnabled;
- (void)wechattextreplace_setLongPressDiagnosticEnabled:(BOOL)enabled;
- (void)wechattextreplace_recordLongPressDiagnosticStage:(NSString *)stage;
- (NSArray<NSString *> *)wechattextreplace_longPressDiagnosticStages;
@end

NS_ASSUME_NONNULL_END
