#import "WeChatTextReplaceMediaDecoder.h"
#import <ImageIO/ImageIO.h>
#include <math.h>
#include <stdint.h>
#include <string.h>

NSErrorDomain const WeChatTextReplaceMediaDecoderErrorDomain = @"WeChatTextReplaceMediaDecoder";
const NSUInteger WeChatTextReplaceMediaMaximumInputBytes = 8 * 1024 * 1024;
const NSUInteger WeChatTextReplaceMediaMaximumFrames = 120;
const NSUInteger WeChatTextReplaceMediaMaximumPixelDimension = 512;
const NSUInteger WeChatTextReplaceMediaMaximumDecodedBytes = 24 * 1024 * 1024;
const NSTimeInterval WeChatTextReplaceMediaMaximumDuration = 120.0;

NSTimeInterval WeChatTextReplaceMediaNormalizedGIFDuration(NSTimeInterval value) {
    return (!isfinite(value) || value <= 0.0) ? 0.1 : fmax(0.01, value);
}

static BOOL wechattextreplace_fail(NSError * __strong *error, WeChatTextReplaceMediaDecoderError code,
                                   NSString *message) {
    if (error) *error = [NSError errorWithDomain:WeChatTextReplaceMediaDecoderErrorDomain
                                         code:code userInfo:@{NSLocalizedDescriptionKey: message}];
    return NO;
}

static BOOL wechattextreplace_multiply(size_t a, size_t b, size_t *result) {
    if (b && a > SIZE_MAX / b) return NO;
    *result = a * b;
    return YES;
}

static uint32_t wechattextreplace_be32(const uint8_t *p) {
    return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) | ((uint32_t)p[2] << 8) | p[3];
}

static size_t wechattextreplace_le16(const uint8_t *p) {
    return p[0] | ((size_t)p[1] << 8);
}

// Parse framing before ImageIO: it must not silently accept a truncated animation
// as a valid still image, nor silently treat APNG as an ordinary static PNG.
static BOOL wechattextreplace_checkPNG(NSData *data, NSError * __strong *error) {
    const uint8_t *p = data.bytes;
    size_t length = data.length, offset = 8;
    BOOL first = YES;
    while (offset <= length && length - offset >= 12) {
        size_t count = wechattextreplace_be32(p + offset);
        if (count > length - offset - 12) break;
        const uint8_t *type = p + offset + 4;
        if (first && (memcmp(type, "IHDR", 4) || count != 13)) break;
        first = NO;
        if (!memcmp(type, "acTL", 4) || !memcmp(type, "fcTL", 4) || !memcmp(type, "fdAT", 4))
            return wechattextreplace_fail(error, WeChatTextReplaceMediaDecoderErrorUnsupportedType,
                                          @"APNG 动画不受支持；请使用 GIF。");
        offset += count + 12;
        if (!memcmp(type, "IEND", 4)) {
            if (!count && offset == length) return YES;
            break;
        }
    }
    return wechattextreplace_fail(error, WeChatTextReplaceMediaDecoderErrorMalformedData,
                                  @"PNG 数据结构损坏或不完整。");
}

static BOOL wechattextreplace_skipGIFBlocks(const uint8_t *p, size_t length,
                                            size_t *offset, BOOL requirePayload) {
    BOOL hasPayload = NO;
    while (*offset < length) {
        size_t count = p[(*offset)++];
        if (!count) return !requirePayload || hasPayload;
        if (count > length - *offset) return NO;
        *offset += count;
        hasPayload = YES;
    }
    return NO;
}

static BOOL wechattextreplace_checkGIF(NSData *data, size_t *frames,
                                       size_t *width, size_t *height, NSError * __strong *error) {
    const uint8_t *p = data.bytes;
    size_t length = data.length;
    if (length < 13) goto malformed;
    *width = wechattextreplace_le16(p + 6);
    *height = wechattextreplace_le16(p + 8);
    if (!*width || !*height)
        return wechattextreplace_fail(error, WeChatTextReplaceMediaDecoderErrorInvalidDimensions,
                                      @"GIF 画布尺寸必须大于零。");
    size_t offset = 13;
    if (p[10] & 0x80) offset += (size_t)3 << ((p[10] & 7) + 1);
    *frames = 0;
    while (offset < length) {
        uint8_t tag = p[offset++];
        if (tag == 0x3b) {
            if (*frames && offset == length) return YES;
            goto malformed;
        }
        if (tag == 0x21) {
            if (offset == length) goto malformed;
            uint8_t label = p[offset++];
            if (label == 0xf9) {
                if (length - offset < 6 || p[offset] != 4 || p[offset + 5] != 0)
                    goto malformed;
                offset += 6;
            } else if (!wechattextreplace_skipGIFBlocks(p, length, &offset, NO)) {
                goto malformed;
            }
        } else if (tag == 0x2c) {
            if (length - offset < 9) goto malformed;
            size_t x = wechattextreplace_le16(p + offset);
            size_t y = wechattextreplace_le16(p + offset + 2);
            size_t w = wechattextreplace_le16(p + offset + 4);
            size_t h = wechattextreplace_le16(p + offset + 6);
            if (!w || !h || x > *width || y > *height || w > *width - x || h > *height - y)
                return wechattextreplace_fail(error, WeChatTextReplaceMediaDecoderErrorInvalidDimensions,
                                              @"GIF 帧尺寸无效或越出画布。");
            uint8_t packed = p[offset + 8];
            offset += 9;
            if (packed & 0x80) offset += (size_t)3 << ((packed & 7) + 1);
            if (offset >= length || p[offset] < 2 || p[offset] > 8) goto malformed;
            offset++; // LZW minimum code size; ImageIO validates/decompresses the pixels.
            if (!wechattextreplace_skipGIFBlocks(p, length, &offset, YES)) goto malformed;
            if (++*frames > WeChatTextReplaceMediaMaximumFrames)
                return wechattextreplace_fail(error, WeChatTextReplaceMediaDecoderErrorTooManyFrames,
                                              @"GIF 超过 120 帧，不截断解码。");
        } else {
            goto malformed;
        }
    }
malformed:
    return wechattextreplace_fail(error, WeChatTextReplaceMediaDecoderErrorMalformedData,
                                  @"GIF 数据损坏、帧缺失或文件未完整结束。");
}

static BOOL wechattextreplace_dimension(id value, size_t *result) {
    if (![value isKindOfClass:NSNumber.class]) return NO;
    double number = [value doubleValue];
    if (!isfinite(number) || number < 1 || number > UINT32_MAX || floor(number) != number)
        return NO;
    *result = (size_t)number;
    return YES;
}

static BOOL wechattextreplace_frameBudget(size_t width, size_t height, size_t bytesPerPixel,
                                          size_t *budget, NSError * __strong *error) {
    size_t sourcePixels = 0, sourceBytes = 0;
    if (!wechattextreplace_multiply(width, height, &sourcePixels) ||
        !wechattextreplace_multiply(sourcePixels, bytesPerPixel, &sourceBytes) ||
        sourceBytes > WeChatTextReplaceMediaMaximumDecodedBytes)
        return wechattextreplace_fail(error, WeChatTextReplaceMediaDecoderErrorMemoryBudget,
                                      @"源图画布工作预算超过 24 MiB，拒绝解压缩炸弹。");
    size_t longest = MAX(width, height);
    if (longest > WeChatTextReplaceMediaMaximumPixelDimension) {
        // Inputs are uint32-sized, but every multiplication is still checked.
        size_t w = 0, h = 0;
        if (!wechattextreplace_multiply(width, WeChatTextReplaceMediaMaximumPixelDimension, &w) ||
            !wechattextreplace_multiply(height, WeChatTextReplaceMediaMaximumPixelDimension, &h) ||
            w > SIZE_MAX - longest + 1 || h > SIZE_MAX - longest + 1)
            return wechattextreplace_fail(error, WeChatTextReplaceMediaDecoderErrorInvalidDimensions,
                                          @"缩略图尺寸计算溢出。");
        width = (w + longest - 1) / longest;
        height = (h + longest - 1) / longest;
    }
    size_t row = 0, rotatedRow = 0, normal = 0, rotated = 0;
    if (!wechattextreplace_multiply(width, bytesPerPixel, &row) ||
        !wechattextreplace_multiply(height, bytesPerPixel, &rotatedRow) ||
        row > SIZE_MAX - 63 || rotatedRow > SIZE_MAX - 63 ||
        !wechattextreplace_multiply((row + 63) & ~(size_t)63, height, &normal) ||
        !wechattextreplace_multiply((rotatedRow + 63) & ~(size_t)63, width, &rotated))
        return wechattextreplace_fail(error, WeChatTextReplaceMediaDecoderErrorInvalidDimensions,
                                      @"解码行长度或像素尺寸计算溢出。");
    *budget = MAX(normal, rotated);
    return YES;
}

@interface WeChatTextReplaceDecodedMedia ()
- (instancetype)wechattextreplace_initWithFrames:(NSArray *)frames
                                      durations:(NSArray<NSNumber *> *)durations
                                  totalDuration:(NSTimeInterval)totalDuration
                                   decodedBytes:(NSUInteger)decodedBytes
    __attribute__((objc_method_family(init)));
@end

@implementation WeChatTextReplaceDecodedMedia
- (instancetype)wechattextreplace_initWithFrames:(NSArray *)frames
                                      durations:(NSArray<NSNumber *> *)durations
                                  totalDuration:(NSTimeInterval)totalDuration
                                   decodedBytes:(NSUInteger)decodedBytes {
    self = [super init];
    if (self) {
        _wechattextreplace_frames = [frames copy];
        _wechattextreplace_durations = [durations copy];
        _wechattextreplace_totalDuration = totalDuration;
        _wechattextreplace_decodedBytes = decodedBytes;
        _wechattextreplace_isStatic = frames.count == 1;
    }
    return self;
}
- (CGImageRef)wechattextreplace_frameAtIndex:(NSUInteger)index {
    return index < _wechattextreplace_frames.count
        ? (__bridge CGImageRef)_wechattextreplace_frames[index] : NULL;
}
@end

static WeChatTextReplaceDecodedMedia *wechattextreplace_decodeSource(
    CGImageSourceRef source, BOOL isGIF, size_t parsedFrames, size_t canvasWidth,
    size_t canvasHeight, size_t bytesPerPixel, NSError * __strong *error) {
    size_t count = CGImageSourceGetCount(source);
    if (!count || CGImageSourceGetStatus(source) != kCGImageStatusComplete) {
        wechattextreplace_fail(error, WeChatTextReplaceMediaDecoderErrorMalformedData,
                               @"图片容器不完整或没有可解码的帧。");
        return nil;
    }
    if (count > WeChatTextReplaceMediaMaximumFrames) {
        wechattextreplace_fail(error, WeChatTextReplaceMediaDecoderErrorTooManyFrames,
                               @"图片超过 120 帧，不截断解码。");
        return nil;
    }
    if ((!isGIF && count != 1) || (isGIF && count != parsedFrames)) {
        wechattextreplace_fail(error, isGIF ? WeChatTextReplaceMediaDecoderErrorMalformedData
                                           : WeChatTextReplaceMediaDecoderErrorUnsupportedType,
                               isGIF ? @"GIF 帧数与完整容器不一致。" : @"仅 GIF 支持多帧容器。");
        return nil;
    }
    NSMutableArray<NSNumber *> *durations = [NSMutableArray arrayWithCapacity:count];
    NSMutableArray<NSNumber *> *budgets = [NSMutableArray arrayWithCapacity:count];
    size_t estimatedBytes = 0;
    NSTimeInterval totalDuration = 0;
    NSDictionary *metadataOptions = @{(__bridge NSString *)kCGImageSourceShouldCache: @NO};
    // Metadata-only pass for EVERY frame. No bitmap allocation occurs in our code
    // until the entire animation has passed dimensions, time, and memory preflight.
    for (size_t index = 0; index < count; index++) {
        @autoreleasepool {
            NSDictionary *properties = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(
                source, index, (__bridge CFDictionaryRef)metadataOptions));
            size_t width = 0, height = 0, budget = 0;
            if (!wechattextreplace_dimension(properties[(__bridge NSString *)kCGImagePropertyPixelWidth], &width) ||
                !wechattextreplace_dimension(properties[(__bridge NSString *)kCGImagePropertyPixelHeight], &height)) {
                wechattextreplace_fail(error, WeChatTextReplaceMediaDecoderErrorInvalidDimensions,
                                       @"图片帧宽高无效、为零或溢出。");
                return nil;
            }
            if (isGIF) { width = MAX(width, canvasWidth); height = MAX(height, canvasHeight); }
            if (!wechattextreplace_frameBudget(width, height, bytesPerPixel, &budget, error)) return nil;
            if (budget > WeChatTextReplaceMediaMaximumDecodedBytes - estimatedBytes) {
                wechattextreplace_fail(error, WeChatTextReplaceMediaDecoderErrorMemoryBudget,
                                       @"所有帧的解码预估总预算超过 24 MiB。");
                return nil;
            }
            estimatedBytes += budget;
            [budgets addObject:@(budget)];
            NSTimeInterval duration = 0;
            if (isGIF) {
                NSDictionary *gif = properties[(__bridge NSString *)kCGImagePropertyGIFDictionary];
                id delay = gif[(__bridge NSString *)kCGImagePropertyGIFUnclampedDelayTime];
                if (![delay isKindOfClass:NSNumber.class])
                    delay = gif[(__bridge NSString *)kCGImagePropertyGIFDelayTime];
                duration = WeChatTextReplaceMediaNormalizedGIFDuration(
                    [delay isKindOfClass:NSNumber.class] ? [delay doubleValue] : 0);
                if (duration > WeChatTextReplaceMediaMaximumDuration - totalDuration) {
                    wechattextreplace_fail(error, WeChatTextReplaceMediaDecoderErrorDurationLimit,
                                           @"GIF 单轮总时长超过 120 秒。");
                    return nil;
                }
                totalDuration += duration;
            }
            [durations addObject:@(duration)];
        }
    }
    NSDictionary *options = @{
        (__bridge NSString *)kCGImageSourceCreateThumbnailFromImageAlways: @YES,
        (__bridge NSString *)kCGImageSourceCreateThumbnailWithTransform: @YES,
        (__bridge NSString *)kCGImageSourceThumbnailMaxPixelSize: @(WeChatTextReplaceMediaMaximumPixelDimension),
        (__bridge NSString *)kCGImageSourceShouldCacheImmediately: @YES,
        (__bridge NSString *)kCGImageSourceShouldAllowFloat: @NO
    };
    NSMutableArray *frames = [NSMutableArray arrayWithCapacity:count];
    size_t decodedBytes = 0;
    for (size_t index = 0; index < count; index++) {
        @autoreleasepool {
            CGImageRef image = CGImageSourceCreateThumbnailAtIndex(source, index,
                                                                  (__bridge CFDictionaryRef)options);
            if (!image || CGImageSourceGetStatusAtIndex(source, index) != kCGImageStatusComplete) {
                if (image) CGImageRelease(image);
                wechattextreplace_fail(error, WeChatTextReplaceMediaDecoderErrorFrameDecode,
                                       [NSString stringWithFormat:@"第 %zu 帧解码失败或帧数据损坏。", index + 1]);
                return nil;
            }
            size_t width = CGImageGetWidth(image), height = CGImageGetHeight(image), bytes = 0;
            size_t row = CGImageGetBytesPerRow(image);
            if (!width || !height || width > WeChatTextReplaceMediaMaximumPixelDimension ||
                height > WeChatTextReplaceMediaMaximumPixelDimension || !row ||
                !wechattextreplace_multiply(row, height, &bytes)) {
                CGImageRelease(image);
                wechattextreplace_fail(error, WeChatTextReplaceMediaDecoderErrorInvalidDimensions,
                                       @"解码帧尺寸、行长度无效或超过 512 像素。");
                return nil;
            }
            if (bytes > [budgets[index] unsignedLongLongValue] ||
                bytes > WeChatTextReplaceMediaMaximumDecodedBytes - decodedBytes) {
                CGImageRelease(image);
                wechattextreplace_fail(error, WeChatTextReplaceMediaDecoderErrorMemoryBudget,
                                       @"实际帧内存超过预检预算或总量超过 24 MiB。");
                return nil;
            }
            decodedBytes += bytes;
            // Explicit +1 Create -> ARC transfer; NSArray retains each CGImage.
            [frames addObject:CFBridgingRelease(image)];
            CGImageSourceRemoveCacheAtIndex(source, index);
        }
    }
    return [[WeChatTextReplaceDecodedMedia alloc] wechattextreplace_initWithFrames:frames
        durations:durations totalDuration:totalDuration decodedBytes:decodedBytes];
}

static WeChatTextReplaceDecodedMedia *wechattextreplace_decodeOwned(NSData *data, NSError * __strong *error) {
    if (error) *error = nil;
    if (!data.length) {
        wechattextreplace_fail(error, WeChatTextReplaceMediaDecoderErrorEmptyInput, @"图片数据为空。");
        return nil;
    }
    if (data.length > WeChatTextReplaceMediaMaximumInputBytes) {
        wechattextreplace_fail(error, WeChatTextReplaceMediaDecoderErrorInputTooLarge,
                               @"原始图片数据超过 8 MiB。");
        return nil;
    }
    @autoreleasepool {
        NSData *snapshot = [data copy];
        const uint8_t *p = snapshot.bytes;
        size_t length = snapshot.length;
        const uint8_t pngSignature[] = {137, 80, 78, 71, 13, 10, 26, 10};
        BOOL isPNG = length >= 8 && !memcmp(p, pngSignature, 8);
        BOOL isGIF = length >= 6 && (!memcmp(p, "GIF87a", 6) || !memcmp(p, "GIF89a", 6));
        BOOL isTIFF = length >= 4 &&
            ((!memcmp(p, "II", 2) && p[2] == 42 && p[3] == 0) ||
             (!memcmp(p, "MM", 2) && p[2] == 0 && p[3] == 42));
        size_t parsedFrames = 0, canvasWidth = 0, canvasHeight = 0;
        if (isPNG && !wechattextreplace_checkPNG(snapshot, error)) return nil;
        if (isGIF && !wechattextreplace_checkGIF(snapshot, &parsedFrames, &canvasWidth, &canvasHeight, error))
            return nil;
        if (isTIFF) {
            wechattextreplace_fail(error, WeChatTextReplaceMediaDecoderErrorUnsupportedType,
                                   @"TIFF 不受此图片/GIF替换功能支持。");
            return nil;
        }
        if (length >= 12 && !memcmp(p, "RIFF", 4) && !memcmp(p + 8, "WEBP", 4)) {
            wechattextreplace_fail(error, WeChatTextReplaceMediaDecoderErrorUnsupportedType,
                                   @"WebP 不受此解码模块支持。");
            return nil;
        }
        NSDictionary *options = @{(__bridge NSString *)kCGImageSourceShouldCache: @NO,
                                  (__bridge NSString *)kCGImageSourceShouldAllowFloat: @NO};
        CGImageSourceRef source = CGImageSourceCreateWithData((__bridge CFDataRef)snapshot,
                                                            (__bridge CFDictionaryRef)options);
        if (!source) {
            wechattextreplace_fail(error, WeChatTextReplaceMediaDecoderErrorMalformedData,
                                   @"无法识别或读取图片数据。");
            return nil;
        }
        NSString *type = (__bridge NSString *)CGImageSourceGetType(source);
        BOOL allowed = (isGIF && [type isEqualToString:@"com.compuserve.gif"]) ||
                       (isPNG && [type isEqualToString:@"public.png"]) ||
                       [type isEqualToString:@"public.jpeg"] ||
                       [type isEqualToString:@"public.heic"] || [type isEqualToString:@"public.heif"];
        if (!allowed) {
            CFRelease(source);
            wechattextreplace_fail(error, WeChatTextReplaceMediaDecoderErrorMalformedData,
                                   @"图片数据签名无效，已在调用 ImageIO 前拒绝。");
            return nil;
        }
        size_t bytesPerPixel = (isGIF || [type isEqualToString:@"public.jpeg"]) ? 4 : 8;
        WeChatTextReplaceDecodedMedia *result = wechattextreplace_decodeSource(source, isGIF,
            parsedFrames, canvasWidth, canvasHeight, bytesPerPixel, error);
        CFRelease(source);
        return result;
    }
}

@implementation WeChatTextReplaceMediaDecoder
+ (WeChatTextReplaceDecodedMedia *)wechattextreplace_decodeData:(NSData *)data error:(NSError **)error {
    // Strong variables outlive every decoder/frame autorelease pool. Never publish
    // an autoreleasing NSError through the caller's out-parameter inside a pool.
    NSError *ownedError = nil;
    WeChatTextReplaceDecodedMedia *result = nil;
    @autoreleasepool {
        result = wechattextreplace_decodeOwned(data, &ownedError);
    }
    if (error) *error = ownedError;
    return result;
}
@end
