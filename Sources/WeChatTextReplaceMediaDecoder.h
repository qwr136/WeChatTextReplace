#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSErrorDomain const WeChatTextReplaceMediaDecoderErrorDomain;
FOUNDATION_EXPORT const NSUInteger WeChatTextReplaceMediaMaximumInputBytes;
FOUNDATION_EXPORT const NSUInteger WeChatTextReplaceMediaMaximumFrames;
FOUNDATION_EXPORT const NSUInteger WeChatTextReplaceMediaMaximumPixelDimension;
FOUNDATION_EXPORT const NSUInteger WeChatTextReplaceMediaMaximumDecodedBytes;
FOUNDATION_EXPORT const NSTimeInterval WeChatTextReplaceMediaMaximumDuration;

typedef NS_ERROR_ENUM(WeChatTextReplaceMediaDecoderErrorDomain,
                      WeChatTextReplaceMediaDecoderError) {
    WeChatTextReplaceMediaDecoderErrorEmptyInput = 1,
    WeChatTextReplaceMediaDecoderErrorInputTooLarge,
    WeChatTextReplaceMediaDecoderErrorUnsupportedType,
    WeChatTextReplaceMediaDecoderErrorMalformedData,
    WeChatTextReplaceMediaDecoderErrorTooManyFrames,
    WeChatTextReplaceMediaDecoderErrorInvalidDimensions,
    WeChatTextReplaceMediaDecoderErrorMemoryBudget,
    WeChatTextReplaceMediaDecoderErrorDurationLimit,
    WeChatTextReplaceMediaDecoderErrorFrameDecode
};

/// GIF delays <= 0 / NaN / infinity become 0.1 s; positive delays have a 0.01 s floor.
/// The decoder separately rejects a total (including any single delay) over 120 s.
FOUNDATION_EXPORT NSTimeInterval
WeChatTextReplaceMediaNormalizedGIFDuration(NSTimeInterval wechattextreplace_duration);

@interface WeChatTextReplaceDecodedMedia : NSObject
/// Immutable array of CGImage objects. Each Create reference is transferred to ARC
/// with CFBridgingRelease; the array strongly retains it for this result's lifetime.
@property (nonatomic, copy, readonly) NSArray *wechattextreplace_frames;
@property (nonatomic, copy, readonly) NSArray<NSNumber *> *wechattextreplace_durations;
@property (nonatomic, readonly) NSTimeInterval wechattextreplace_totalDuration;
/// YES iff there is one frame. A single-frame GIF still retains its GIF delay.
@property (nonatomic, readonly) BOOL wechattextreplace_isStatic;
/// Sum of the actual CGImageGetBytesPerRow(frame) * CGImageGetHeight(frame).
@property (nonatomic, readonly) NSUInteger wechattextreplace_decodedBytes;
/// Borrowed reference; valid while this result (or its frames array) is retained.
- (nullable CGImageRef)wechattextreplace_frameAtIndex:(NSUInteger)wechattextreplace_index;
- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;
@end

@interface WeChatTextReplaceMediaDecoder : NSObject
/// Synchronous, stateless, local-only; run off the main thread. No cache or I/O.
/// Accepts static PNG/JPEG/HEIC/HEIF and every GIF frame, never truncates animation.
/// Rejects APNG, WebP, other types, and non-GIF multi-image containers explicitly.
/// Non-GIF durations are @[ @0 ], totalDuration is 0. GIF uses unclamped delays.
/// Limits: encoded <= 8 MiB, <= 120 frames, thumbnails <= 512 px on either axis,
/// preflight and actual retained raster <= 24 MiB, one cycle <= 120 s.
/// Preflight conservatively budgets 4 B/px (GIF/JPEG) or 8 B/px (PNG/HEIC),
/// 64-byte-aligned rows, both orientations, and full GIF canvas dimensions.
/// A source canvas above 24 MiB at that same B/px is also rejected, even when a
/// smaller thumbnail would fit: ImageIO may need a full canvas as working memory.
/// These are per-call raster bounds, not a hard cap on ImageIO/OS process RSS.
/// Do not concurrently mutate NSMutableData while calling; a snapshot is taken.
+ (nullable WeChatTextReplaceDecodedMedia *)wechattextreplace_decodeData:
    (nullable NSData *)wechattextreplace_data error:(NSError * _Nullable * _Nullable)wechattextreplace_error;
@end

NS_ASSUME_NONNULL_END
