#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSNotificationName const WeChatTextReplaceMediaEnabledDidChangeNotification;

@interface WeChatTextReplaceStore : NSObject
+ (instancetype)wechattextreplace_sharedStore;
- (NSArray<NSDictionary<NSString *, NSString *> *> *)wechattextreplace_rules;
- (BOOL)wechattextreplace_saveRules:(NSArray<NSDictionary<NSString *, NSString *> *> *)rules;
- (BOOL)wechattextreplace_quickAddEnabled;
- (void)wechattextreplace_setQuickAddEnabled:(BOOL)enabled;
- (BOOL)wechattextreplace_mediaEnabled;
- (void)wechattextreplace_setMediaEnabled:(BOOL)enabled;
@end

NS_ASSUME_NONNULL_END
