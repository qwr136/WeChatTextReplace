#import "WeChatTextReplaceMediaOverlay.h"
#import <QuartzCore/QuartzCore.h>

static NSString * const wechattextreplace_mediaAnimationKey = @"com.minis.wechattextreplace.media-frames";

@interface WeChatTextReplaceMediaOverlayView ()
@property (nonatomic, copy, readwrite, nullable) NSString *wechattextreplace_messageKey;
@end

@implementation WeChatTextReplaceMediaOverlayView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.userInteractionEnabled = NO;
        self.clipsToBounds = YES;
        self.opaque = NO;
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.layer.contentsGravity = kCAGravityResizeAspectFill;
        self.hidden = YES;
    }
    return self;
}

- (void)wechattextreplace_clear {
    self.wechattextreplace_messageKey = nil;
    self.hidden = YES;
    [self.layer removeAnimationForKey:wechattextreplace_mediaAnimationKey];
    self.layer.contents = nil;
}

- (void)wechattextreplace_applyDecodedMedia:(WeChatTextReplaceDecodedMedia *)media
                                  messageKey:(NSString *)messageKey {
    if (media == nil || messageKey.length == 0 || media.wechattextreplace_frames.count == 0) {
        [self wechattextreplace_clear];
        return;
    }
    self.wechattextreplace_messageKey = [messageKey copy];
    self.hidden = NO;
    [self.layer removeAnimationForKey:wechattextreplace_mediaAnimationKey];
    CGImageRef first = [media wechattextreplace_frameAtIndex:0];
    self.layer.contents = first != NULL ? (__bridge id)first : nil;
    if (media.wechattextreplace_frames.count < 2 || media.wechattextreplace_totalDuration <= 0.0) {
        return;
    }

    NSMutableArray *values = [NSMutableArray arrayWithCapacity:media.wechattextreplace_frames.count];
    NSMutableArray<NSNumber *> *keyTimes = [NSMutableArray arrayWithCapacity:media.wechattextreplace_frames.count];
    NSTimeInterval elapsed = 0.0;
    for (NSUInteger index = 0; index < media.wechattextreplace_frames.count; index += 1) {
        CGImageRef image = [media wechattextreplace_frameAtIndex:index];
        if (image == NULL) {
            [self wechattextreplace_clear];
            return;
        }
        [values addObject:(__bridge id)image];
        [keyTimes addObject:@(MIN(1.0, elapsed / media.wechattextreplace_totalDuration))];
        NSTimeInterval frameDuration = index < media.wechattextreplace_durations.count
            ? media.wechattextreplace_durations[index].doubleValue : 0.1;
        if (!isfinite(frameDuration) || frameDuration <= 0.0) frameDuration = 0.1;
        elapsed += frameDuration;
    }
    CAKeyframeAnimation *animation = [CAKeyframeAnimation animationWithKeyPath:@"contents"];
    animation.values = values;
    animation.keyTimes = keyTimes;
    animation.duration = media.wechattextreplace_totalDuration;
    animation.calculationMode = kCAAnimationDiscrete;
    animation.repeatCount = HUGE_VALF;
    animation.removedOnCompletion = NO;
    [self.layer addAnimation:animation forKey:wechattextreplace_mediaAnimationKey];
}

@end
