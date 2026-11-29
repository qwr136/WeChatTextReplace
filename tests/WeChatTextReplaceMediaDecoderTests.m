#import <Foundation/Foundation.h>
#import <ImageIO/ImageIO.h>
#import "WeChatTextReplaceMediaDecoder.h"
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

static NSUInteger wechattextreplace_passed, wechattextreplace_failed, wechattextreplace_skipped;

static BOOL wechattextreplace_expect(BOOL value, NSString *message) {
    if (!value) fprintf(stderr, "    %s\n", message.UTF8String);
    return value;
}

static void wechattextreplace_test(NSString *name, BOOL (^body)(void)) {
    BOOL ok = NO;
    @autoreleasepool {
        @try { ok = body(); }
        @catch (NSException *exception) {
            fprintf(stderr, "    exception: %s\n", exception.description.UTF8String);
        }
    }
    if (ok) wechattextreplace_passed++; else wechattextreplace_failed++;
    printf("%s %s\n", ok ? "PASS" : "FAIL", name.UTF8String);
    fflush(stdout);
}

static NSData *wechattextreplace_fixture(NSString *type, size_t width, size_t height,
                                         NSArray<NSNumber *> *delays) {
    NSMutableData *data = [NSMutableData data];
    CGImageDestinationRef destination = CGImageDestinationCreateWithData(
        (__bridge CFMutableDataRef)data, (__bridge CFStringRef)type, delays.count, NULL);
    if (!destination) return nil;
    CGColorSpaceRef color = CGColorSpaceCreateDeviceRGB();
    CGContextRef context = CGBitmapContextCreate(NULL, width, height, 8, width * 4, color,
        kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(color);
    if (!context) { CFRelease(destination); return nil; }
    for (NSUInteger index = 0; index < delays.count; index++) {
        CGContextSetRGBFillColor(context, index % 2 ? 0 : 1, 0, index % 2 ? 1 : 0, 1);
        CGContextFillRect(context, CGRectMake(0, 0, width, height));
        CGImageRef image = CGBitmapContextCreateImage(context);
        NSDictionary *properties = [type isEqualToString:@"com.compuserve.gif"]
            ? @{(__bridge NSString *)kCGImagePropertyGIFDictionary:
                  @{(__bridge NSString *)kCGImagePropertyGIFDelayTime: delays[index],
                    (__bridge NSString *)kCGImagePropertyGIFUnclampedDelayTime: delays[index]}}
            : @{};
        CGImageDestinationAddImage(destination, image, (__bridge CFDictionaryRef)properties);
        CGImageRelease(image);
    }
    CGContextRelease(context);
    BOOL ok = CGImageDestinationFinalize(destination);
    CFRelease(destination);
    return ok ? [data copy] : nil;
}

static BOOL wechattextreplace_reject(NSData *data, NSInteger expectedCode) {
    NSError *error = nil;
    WeChatTextReplaceDecodedMedia *result = [WeChatTextReplaceMediaDecoder
        wechattextreplace_decodeData:data error:&error];
    return wechattextreplace_expect(!result && error &&
        [error.domain isEqualToString:WeChatTextReplaceMediaDecoderErrorDomain] &&
        error.localizedDescription.length > 0 && (!expectedCode || error.code == expectedCode),
        [NSString stringWithFormat:@"Expected error %ld, got result=%@ error=%@",
         (long)expectedCode, result, error]);
}

static BOOL wechattextreplace_valid(WeChatTextReplaceDecodedMedia *media, NSUInteger count) {
    if (!wechattextreplace_expect(media && media.wechattextreplace_frames.count == count &&
        media.wechattextreplace_durations.count == count &&
        media.wechattextreplace_isStatic == (count == 1), @"Result/frame/duration/static contract failed")) return NO;
    size_t bytes = 0;
    for (NSUInteger index = 0; index < count; index++) {
        CGImageRef image = [media wechattextreplace_frameAtIndex:index];
        if (!wechattextreplace_expect(image && CGImageGetWidth(image) > 0 && CGImageGetHeight(image) > 0 &&
            CGImageGetWidth(image) <= 512 && CGImageGetHeight(image) <= 512,
            @"Thumbnail dimensions invalid")) return NO;
        bytes += CGImageGetBytesPerRow(image) * CGImageGetHeight(image);
    }
    return wechattextreplace_expect(bytes > 0 && bytes <= 24 * 1024 * 1024 &&
        bytes == media.wechattextreplace_decodedBytes &&
        ![media wechattextreplace_frameAtIndex:count], @"Actual byte accounting / bounds failed");
}

static BOOL wechattextreplace_pixel(CGImageRef image, BOOL red) {
    uint8_t rgba[4] = {0};
    CGColorSpaceRef color = CGColorSpaceCreateDeviceRGB();
    CGContextRef context = CGBitmapContextCreate(rgba, 1, 1, 8, 4, color,
        kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(color);
    if (!context) return NO;
    CGContextDrawImage(context, CGRectMake(0, 0, 1, 1), image);
    CGContextRelease(context);
    return red ? (rgba[0] > 200 && rgba[2] < 40) : (rgba[2] > 200 && rgba[0] < 40);
}

static uint32_t wechattextreplace_crc(const uint8_t *bytes, size_t count) {
    uint32_t value = UINT32_MAX;
    for (size_t index = 0; index < count; index++) {
        value ^= bytes[index];
        for (NSUInteger bit = 0; bit < 8; bit++) value = (value >> 1) ^ ((value & 1) ? 0xedb88320 : 0);
    }
    return ~value;
}

static void wechattextreplace_put32(uint8_t *bytes, uint32_t value) {
    bytes[0] = value >> 24; bytes[1] = value >> 16; bytes[2] = value >> 8; bytes[3] = value;
}

static NSData *wechattextreplace_pngDimensions(NSData *png, uint32_t width, uint32_t height) {
    NSMutableData *data = [png mutableCopy];
    if (data.length < 33) return nil;
    uint8_t *p = data.mutableBytes;
    wechattextreplace_put32(p + 16, width);
    wechattextreplace_put32(p + 20, height);
    wechattextreplace_put32(p + 29, wechattextreplace_crc(p + 12, 17));
    return data;
}

// Fixture locator only; production parsing is never replaced or mocked.
static NSArray<NSNumber *> *wechattextreplace_gifCodeOffsets(NSData *gif) {
    const uint8_t *p = gif.bytes;
    size_t length = gif.length, offset = 13;
    if (length < 13) return @[];
    if (p[10] & 128) offset += (size_t)3 << ((p[10] & 7) + 1);
    NSMutableArray *positions = [NSMutableArray array];
    while (offset < length) {
        uint8_t tag = p[offset++];
        if (tag == 0x3b) return positions;
        if (tag == 0x2c) {
            if (length - offset < 9) return @[];
            uint8_t packed = p[offset + 8];
            offset += 9;
            if (packed & 128) offset += (size_t)3 << ((packed & 7) + 1);
            if (offset >= length) return @[];
            [positions addObject:@(offset++)];
        } else if (tag == 0x21) {
            if (offset >= length) return @[];
            offset++;
        } else return @[];
        while (offset < length) {
            size_t count = p[offset++];
            if (!count) break;
            if (count > length - offset) return @[];
            offset += count;
        }
    }
    return @[];
}

int main(void) {
    setvbuf(stdout, NULL, _IONBF, 0);
    @autoreleasepool {
        NSData *png = wechattextreplace_fixture(@"public.png", 32, 16, @[@0]);
        NSData *gif = wechattextreplace_fixture(@"com.compuserve.gif", 24, 12, @[@0.05, @0.20]);
        wechattextreplace_test(@"fixture generation", ^BOOL{
            return wechattextreplace_expect(png.length > 0 && gif.length > 0, @"ImageIO fixture generation failed");
        });
        wechattextreplace_test(@"static PNG, actual bytes, cleared error", ^BOOL{
            NSError *error = [NSError errorWithDomain:@"WeChatTextReplaceTest" code:99 userInfo:nil];
            WeChatTextReplaceDecodedMedia *media = [WeChatTextReplaceMediaDecoder wechattextreplace_decodeData:png error:&error];
            return wechattextreplace_valid(media, 1) && wechattextreplace_expect(!error &&
                media.wechattextreplace_totalDuration == 0 && [media.wechattextreplace_durations[0] doubleValue] == 0 &&
                wechattextreplace_pixel([media wechattextreplace_frameAtIndex:0], YES), @"Static PNG contract failed");
        });
        wechattextreplace_test(@"static JPEG", ^BOOL{
            NSData *jpeg = wechattextreplace_fixture(@"public.jpeg", 32, 16, @[@0]);
            return jpeg && wechattextreplace_valid([WeChatTextReplaceMediaDecoder wechattextreplace_decodeData:jpeg error:NULL], 1);
        });
        NSArray *destinations = CFBridgingRelease(CGImageDestinationCopyTypeIdentifiers());
        if ([destinations containsObject:@"public.heic"]) {
            wechattextreplace_test(@"static HEIC production decode", ^BOOL{
                NSData *heic = wechattextreplace_fixture(@"public.heic", 64, 32, @[@0]);
                return wechattextreplace_expect(heic.length > 0, @"Advertised HEIC encoder failed") &&
                    wechattextreplace_valid([WeChatTextReplaceMediaDecoder wechattextreplace_decodeData:heic error:NULL], 1);
            });
        } else {
            wechattextreplace_skipped++;
            printf("SKIP static HEIC: this host has no ImageIO HEIC encoder\n");
        }
        wechattextreplace_test(@"two GIF frames, different delays and pixel colors", ^BOOL{
            WeChatTextReplaceDecodedMedia *media = [WeChatTextReplaceMediaDecoder wechattextreplace_decodeData:gif error:NULL];
            return wechattextreplace_valid(media, 2) && wechattextreplace_expect(
                fabs([media.wechattextreplace_durations[0] doubleValue] - .05) < .001 &&
                fabs([media.wechattextreplace_durations[1] doubleValue] - .20) < .001 &&
                fabs(media.wechattextreplace_totalDuration - .25) < .001 &&
                wechattextreplace_pixel([media wechattextreplace_frameAtIndex:0], YES) &&
                wechattextreplace_pixel([media wechattextreplace_frameAtIndex:1], NO), @"GIF pixels or per-frame timing lost");
        });
        wechattextreplace_test(@"CGImage ARC ownership after source and autorelease pool destruction", ^BOOL{
            WeChatTextReplaceDecodedMedia *media;
            @autoreleasepool {
                NSMutableData *temporary = [gif mutableCopy];
                media = [WeChatTextReplaceMediaDecoder wechattextreplace_decodeData:temporary error:NULL];
                [temporary setLength:0];
            }
            return wechattextreplace_valid(media, 2) &&
                wechattextreplace_pixel([media wechattextreplace_frameAtIndex:1], NO);
        });
        wechattextreplace_test(@"2048 x 1024 PNG is thumbnail decoded", ^BOOL{
            NSData *large = wechattextreplace_fixture(@"public.png", 2048, 1024, @[@0]);
            WeChatTextReplaceDecodedMedia *media = [WeChatTextReplaceMediaDecoder wechattextreplace_decodeData:large error:NULL];
            return wechattextreplace_valid(media, 1) && wechattextreplace_expect(
                CGImageGetWidth([media wechattextreplace_frameAtIndex:0]) == 512 &&
                CGImageGetHeight([media wechattextreplace_frameAtIndex:0]) == 256, @"Thumbnail did not preserve aspect ratio");
        });
        wechattextreplace_test(@"nil input", ^BOOL{ return wechattextreplace_reject(nil, WeChatTextReplaceMediaDecoderErrorEmptyInput); });
        wechattextreplace_test(@"empty input", ^BOOL{ return wechattextreplace_reject([NSData data], WeChatTextReplaceMediaDecoderErrorEmptyInput); });
        wechattextreplace_test(@"malformed non-image bytes", ^BOOL{
            return wechattextreplace_reject([@"not a picture" dataUsingEncoding:NSUTF8StringEncoding], WeChatTextReplaceMediaDecoderErrorMalformedData);
        });
        wechattextreplace_test(@"encoded bytes above 8 MiB", ^BOOL{
            return wechattextreplace_reject([NSMutableData dataWithLength:8 * 1024 * 1024 + 1], WeChatTextReplaceMediaDecoderErrorInputTooLarge);
        });
        wechattextreplace_test(@"encoded bytes exactly 8 MiB reach format validation", ^BOOL{
            return wechattextreplace_reject([NSMutableData dataWithLength:8 * 1024 * 1024], WeChatTextReplaceMediaDecoderErrorMalformedData);
        });
        wechattextreplace_test(@"truncated PNG", ^BOOL{
            return png.length > 16 && wechattextreplace_reject([png subdataWithRange:NSMakeRange(0, png.length - 7)], WeChatTextReplaceMediaDecoderErrorMalformedData);
        });
        wechattextreplace_test(@"zero PNG dimensions", ^BOOL{
            return png && wechattextreplace_reject(wechattextreplace_pngDimensions(png, 0, 16), 0);
        });
        wechattextreplace_test(@"uint32-max dimensions / multiplication overflow guard", ^BOOL{
            return png && wechattextreplace_reject(wechattextreplace_pngDimensions(png, UINT32_MAX, UINT32_MAX), 0);
        });
        wechattextreplace_test(@"121 GIF frames are rejected, not truncated", ^BOOL{
            NSMutableArray *delays = [NSMutableArray array];
            for (NSUInteger i = 0; i < 121; i++) [delays addObject:@0.05];
            NSData *many = wechattextreplace_fixture(@"com.compuserve.gif", 2, 2, delays);
            return many && wechattextreplace_reject(many, WeChatTextReplaceMediaDecoderErrorTooManyFrames);
        });
        wechattextreplace_test(@"120 small GIF frames are all retained", ^BOOL{
            NSMutableArray *delays = [NSMutableArray array];
            for (NSUInteger i = 0; i < 120; i++) [delays addObject:@0.05];
            NSData *many = wechattextreplace_fixture(@"com.compuserve.gif", 2, 2, delays);
            return many && wechattextreplace_valid([WeChatTextReplaceMediaDecoder wechattextreplace_decodeData:many error:NULL], 120);
        });
        wechattextreplace_test(@"small compressed GIF exceeds decoded budget", ^BOOL{
            NSMutableArray *delays = [NSMutableArray array];
            for (NSUInteger i = 0; i < 25; i++) [delays addObject:@0.05];
            NSData *large = wechattextreplace_fixture(@"com.compuserve.gif", 512, 512, delays);
            return large && wechattextreplace_expect(large.length < 8 * 1024 * 1024, @"Budget fixture must fit encoded limit") &&
                wechattextreplace_reject(large, WeChatTextReplaceMediaDecoderErrorMemoryBudget);
        });
        wechattextreplace_test(@"source canvas budget prevents huge-raster thumbnail bomb", ^BOOL{
            NSData *large = wechattextreplace_fixture(@"public.png", 2048, 2048, @[@0]);
            return large && wechattextreplace_reject(large, WeChatTextReplaceMediaDecoderErrorMemoryBudget);
        });
        wechattextreplace_test(@"single-frame GIF retains delay and static flag", ^BOOL{
            NSData *single = wechattextreplace_fixture(@"com.compuserve.gif", 4, 4, @[@0.20]);
            WeChatTextReplaceDecodedMedia *media = [WeChatTextReplaceMediaDecoder wechattextreplace_decodeData:single error:NULL];
            return wechattextreplace_valid(media, 1) && fabs(media.wechattextreplace_totalDuration - .20) < .001;
        });
        wechattextreplace_test(@"GIF zero delay produces finite positive fallback", ^BOOL{
            NSData *zero = wechattextreplace_fixture(@"com.compuserve.gif", 4, 4, @[@0, @0.2]);
            WeChatTextReplaceDecodedMedia *media = [WeChatTextReplaceMediaDecoder wechattextreplace_decodeData:zero error:NULL];
            return wechattextreplace_valid(media, 2) &&
                wechattextreplace_expect(isfinite(media.wechattextreplace_totalDuration) &&
                    [media.wechattextreplace_durations[0] doubleValue] > 0, @"Unsafe GIF delay");
        });
        wechattextreplace_test(@"NaN, infinity, negative, zero delay use production normalizer", ^BOOL{
            // GIF stores integer centiseconds, so NaN cannot be represented in a file.
            // Test the real shared normalization function, not a copied algorithm.
            return WeChatTextReplaceMediaNormalizedGIFDuration(NAN) == .1 &&
                WeChatTextReplaceMediaNormalizedGIFDuration(INFINITY) == .1 &&
                WeChatTextReplaceMediaNormalizedGIFDuration(-1) == .1 &&
                WeChatTextReplaceMediaNormalizedGIFDuration(0) == .1 &&
                WeChatTextReplaceMediaNormalizedGIFDuration(.001) == .01 &&
                WeChatTextReplaceMediaNormalizedGIFDuration(.2) == .2;
        });
        wechattextreplace_test(@"GIF total duration above 120 seconds", ^BOOL{
            NSData *longGIF = wechattextreplace_fixture(@"com.compuserve.gif", 4, 4, @[@60.01, @60.01]);
            return longGIF && wechattextreplace_reject(longGIF, WeChatTextReplaceMediaDecoderErrorDurationLimit);
        });
        wechattextreplace_test(@"GIF total duration exactly 120 seconds", ^BOOL{
            NSData *longGIF = wechattextreplace_fixture(@"com.compuserve.gif", 4, 4, @[@60, @60]);
            WeChatTextReplaceDecodedMedia *media = [WeChatTextReplaceMediaDecoder wechattextreplace_decodeData:longGIF error:NULL];
            return wechattextreplace_valid(media, 2) && media.wechattextreplace_totalDuration == 120;
        });
        wechattextreplace_test(@"corrupted second GIF frame cannot degrade to first-frame success", ^BOOL{
            NSArray<NSNumber *> *positions = wechattextreplace_gifCodeOffsets(gif);
            if (!wechattextreplace_expect(positions.count == 2, @"Need two actual GIF image descriptors")) return NO;
            NSMutableData *broken = [gif mutableCopy];
            ((uint8_t *)broken.mutableBytes)[positions[1].unsignedIntegerValue] = 0; // illegal LZW code size
            return wechattextreplace_reject(broken, WeChatTextReplaceMediaDecoderErrorMalformedData);
        });
        wechattextreplace_test(@"truncation inside second GIF frame", ^BOOL{
            NSArray<NSNumber *> *positions = wechattextreplace_gifCodeOffsets(gif);
            if (positions.count != 2) return NO;
            NSData *broken = [gif subdataWithRange:NSMakeRange(0, positions[1].unsignedIntegerValue + 1)];
            return wechattextreplace_reject(broken, WeChatTextReplaceMediaDecoderErrorMalformedData);
        });
        wechattextreplace_test(@"GIF zero logical canvas", ^BOOL{
            NSMutableData *broken = [gif mutableCopy];
            if (broken.length < 10) return NO;
            uint8_t *p = broken.mutableBytes; p[6] = 0; p[7] = 0;
            return wechattextreplace_reject(broken, WeChatTextReplaceMediaDecoderErrorInvalidDimensions);
        });
        wechattextreplace_test(@"damaged PNG compressed pixels with valid chunk CRC stay bounded", ^BOOL{
            NSMutableData *broken = [png mutableCopy];
            uint8_t *p = broken.mutableBytes;
            size_t offset = 8;
            while (broken.length - offset >= 12) {
                size_t count = ((size_t)p[offset] << 24) | ((size_t)p[offset + 1] << 16) |
                    ((size_t)p[offset + 2] << 8) | p[offset + 3];
                if (count > broken.length - offset - 12) return NO;
                if (!memcmp(p + offset + 4, "IDAT", 4) && count > 2) {
                    p[offset + 8] = 0; p[offset + 9] = 0;
                    wechattextreplace_put32(p + offset + 8 + count, wechattextreplace_crc(p + offset + 4, count + 4));
                    NSError *error = nil;
                    WeChatTextReplaceDecodedMedia *decoded = [WeChatTextReplaceMediaDecoder wechattextreplace_decodeData:broken error:&error];
                    return decoded ? wechattextreplace_valid(decoded, 1) && !error
                                   : error != nil && error.localizedDescription.length > 0;
                }
                offset += count + 12;
            }
            return NO;
        });
        wechattextreplace_test(@"APNG rejected even with one animation frame", ^BOOL{
            if (png.length < 33) return NO;
            // Legal one-frame APNG: IHDR, acTL, fcTL, original IDAT, IEND.
            uint8_t control[58] = {0};
            wechattextreplace_put32(control, 8); memcpy(control + 4, "acTL", 4);
            wechattextreplace_put32(control + 8, 1);
            wechattextreplace_put32(control + 16, wechattextreplace_crc(control + 4, 12));
            wechattextreplace_put32(control + 20, 26); memcpy(control + 24, "fcTL", 4);
            wechattextreplace_put32(control + 32, 32); wechattextreplace_put32(control + 36, 16);
            control[49] = 1; control[51] = 10;
            wechattextreplace_put32(control + 54, wechattextreplace_crc(control + 24, 30));
            NSMutableData *apng = [[png subdataWithRange:NSMakeRange(0, 33)] mutableCopy];
            [apng appendBytes:control length:sizeof(control)];
            [apng appendData:[png subdataWithRange:NSMakeRange(33, png.length - 33)]];
            return wechattextreplace_reject(apng, WeChatTextReplaceMediaDecoderErrorUnsupportedType);
        });
        wechattextreplace_test(@"valid TIFF explicitly unsupported", ^BOOL{
            NSData *tiff = wechattextreplace_fixture(@"public.tiff", 16, 16, @[@0]);
            return tiff && wechattextreplace_reject(tiff, WeChatTextReplaceMediaDecoderErrorUnsupportedType);
        });
        wechattextreplace_test(@"WebP explicitly unsupported", ^BOOL{
            NSData *webp = [[NSData alloc] initWithBase64EncodedString:
                @"UklGRiIAAABXRUJQVlA4IBYAAAAwAQCdASoBAAEADsD+JaQAA3AAAAAA" options:0];
            return wechattextreplace_reject(webp, WeChatTextReplaceMediaDecoderErrorUnsupportedType);
        });
        printf("WeChatTextReplaceMediaDecoder: executed=%lu passed=%lu failed=%lu skipped=%lu\n",
            (unsigned long)(wechattextreplace_passed + wechattextreplace_failed),
            (unsigned long)wechattextreplace_passed, (unsigned long)wechattextreplace_failed,
            (unsigned long)wechattextreplace_skipped);
    }
    return wechattextreplace_failed || wechattextreplace_passed == 0 ? 1 : 0;
}
