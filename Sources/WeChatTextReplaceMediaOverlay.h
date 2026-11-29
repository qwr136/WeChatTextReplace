#import <UIKit/UIKit.h>
#import "WeChatTextReplaceMediaDecoder.h"

NS_ASSUME_NONNULL_BEGIN

@interface WeChatTextReplaceMediaOverlayView : UIView
@property (nonatomic, copy, readonly, nullable) NSString *wechattextreplace_messageKey;
- (void)wechattextreplace_applyDecodedMedia:(WeChatTextReplaceDecodedMedia *)media
                                  messageKey:(NSString *)messageKey;
- (void)wechattextreplace_clear;
@end

NS_ASSUME_NONNULL_END
