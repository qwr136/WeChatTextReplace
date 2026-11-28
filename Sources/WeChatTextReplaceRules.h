#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSString * const WeChatTextReplaceRuleSourceKey;
FOUNDATION_EXPORT NSString * const WeChatTextReplaceRuleReplacementKey;

@interface WeChatTextReplaceRules : NSObject
+ (nullable NSString *)wechattextreplace_replacingString:(nullable NSString *)input
                                                    rules:(nullable NSArray<NSDictionary<NSString *, id> *> *)rules;
+ (nullable NSAttributedString *)wechattextreplace_replacingAttributedString:(nullable NSAttributedString *)input
                                                                        rules:(nullable NSArray<NSDictionary<NSString *, id> *> *)rules;
@end

NS_ASSUME_NONNULL_END
