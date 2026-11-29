#import <Foundation/Foundation.h>
#import <ImageIO/ImageIO.h>
#import <CoreGraphics/CoreGraphics.h>
#import <CommonCrypto/CommonDigest.h>
#import <dispatch/dispatch.h>
#import "WeChatTextReplaceMediaStore.h"
#include <sys/stat.h>
#include <fcntl.h>
#include <unistd.h>
#include <stdio.h>
#include <stdlib.h>
#include <limits.h>

static NSUInteger wechattextreplace_storePassed, wechattextreplace_storeFailed;
#define WeChatTextReplaceStoreRequire(condition) do { if (!(condition)) { \
    fprintf(stderr, "    line %d: %s\n", __LINE__, #condition); return NO; } } while (0)

static BOOL wechattextreplace_storeTrySave(WeChatTextReplaceMediaStore *store, NSData *data, NSString *key) {
    NSError *error = nil;
    BOOL ok = [store wechattextreplace_saveData:data forKey:key error:&error];
    if (!ok) fprintf(stderr, "    save error key=%s code=%ld: %s\\n", key.UTF8String,
                     (long)error.code, error.localizedDescription.UTF8String);
    return ok;
}

static NSURL *wechattextreplace_storeChild(NSURL *root, NSString *name) {
    return [root URLByAppendingPathComponent:name];
}

static NSData *wechattextreplace_storePNG(BOOL red) {
    NSMutableData *bytes = [NSMutableData data];
    CGImageDestinationRef destination = CGImageDestinationCreateWithData(
        (__bridge CFMutableDataRef)bytes, CFSTR("public.png"), 1, NULL);
    if (!destination) return nil;
    CGColorSpaceRef color = CGColorSpaceCreateDeviceRGB();
    CGContextRef context = CGBitmapContextCreate(NULL, 2, 2, 8, 8, color,
        kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(color);
    if (!context) { CFRelease(destination); return nil; }
    CGContextSetRGBFillColor(context, red ? 1 : 0, 0, red ? 0 : 1, 1);
    CGContextFillRect(context, CGRectMake(0, 0, 2, 2));
    CGImageRef image = CGBitmapContextCreateImage(context);
    CGContextRelease(context);
    if (!image) { CFRelease(destination); return nil; }
    CGImageDestinationAddImage(destination, image, NULL);
    CGImageRelease(image);
    BOOL ok = CGImageDestinationFinalize(destination);
    CFRelease(destination);
    return ok ? [bytes copy] : nil;
}

static NSString *wechattextreplace_storeTestHash(NSString *key) {
    NSData *data = [key dataUsingEncoding:NSUTF8StringEncoding];
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(data.bytes, (CC_LONG)data.length, digest);
    NSMutableString *result = [NSMutableString string];
    for (NSUInteger i = 0; i < sizeof(digest); i++) [result appendFormat:@"%02x", digest[i]];
    return result;
}

static NSURL *wechattextreplace_storeTestDirectory(NSURL *root) {
    // The test temp root is trusted/created by Foundation; resolve the macOS /var
    // alias only here. Production store paths remain no-follow and are not resolved.
    char canonical[PATH_MAX];
    if (!realpath(root.fileSystemRepresentation, canonical)) return nil;
    NSString *resolved = [NSString stringWithUTF8String:canonical];
    if (!resolved) return nil;
    return wechattextreplace_storeChild([NSURL fileURLWithPath:resolved isDirectory:YES], @"store");
}

static WeChatTextReplaceMediaStore *wechattextreplace_storeCreate(NSURL *root) {
    NSURL *directory = wechattextreplace_storeTestDirectory(root);
    WeChatTextReplaceMediaStore *store = [[WeChatTextReplaceMediaStore alloc] wechattextreplace_initWithDirectory:directory];
    if (!store) fprintf(stderr, "    store init failed root=%s path=%s\\n", root.path.UTF8String, directory.path.UTF8String);
    return store;
}

static NSURL *wechattextreplace_storeManifestURL(NSURL *root) {
    return wechattextreplace_storeChild(wechattextreplace_storeTestDirectory(root), @"manifest.plist");
}

static NSDictionary *wechattextreplace_storeManifest(NSURL *root) {
    NSData *data = [NSData dataWithContentsOfURL:wechattextreplace_storeManifestURL(root)];
    return data ? [NSPropertyListSerialization propertyListWithData:data options:0 format:NULL error:NULL] : nil;
}

static BOOL wechattextreplace_storeWriteManifest(NSURL *root, id value) {
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:value
        format:NSPropertyListBinaryFormat_v1_0 options:0 error:NULL];
    return [data writeToURL:wechattextreplace_storeManifestURL(root) options:0 error:NULL];
}

static NSURL *wechattextreplace_storeMediaURL(NSURL *root, NSString *key) {
    NSString *name = wechattextreplace_storeManifest(root)[wechattextreplace_storeTestHash(key)];
    return name ? wechattextreplace_storeChild(wechattextreplace_storeTestDirectory(root), name) : nil;
}

static NSArray *wechattextreplace_storeFiles(NSURL *root) {
    return [NSFileManager.defaultManager contentsOfDirectoryAtPath:
        wechattextreplace_storeTestDirectory(root).path error:NULL];
}

static BOOL wechattextreplace_storeSparse(NSURL *url, off_t length) {
    int fd = open(url.fileSystemRepresentation, O_WRONLY | O_CREAT | O_TRUNC, 0600);
    if (fd < 0) return NO;
    BOOL ok = ftruncate(fd, length) == 0;
    close(fd);
    return ok;
}

static void wechattextreplace_storeTest(NSString *name, BOOL (^body)(NSURL *)) {
    BOOL ok = NO;
    @autoreleasepool {
        NSString *base = [NSTemporaryDirectory() stringByResolvingSymlinksInPath];
        NSURL *root = [NSURL fileURLWithPath:[base stringByAppendingPathComponent:
            [@"wechattextreplace-store-" stringByAppendingString:NSUUID.UUID.UUIDString]] isDirectory:YES];
        @try {
            if ([NSFileManager.defaultManager createDirectoryAtURL:root withIntermediateDirectories:NO
                attributes:@{NSFilePosixPermissions: @0700} error:NULL]) ok = body(root);
        } @catch (NSException *exception) {
            fprintf(stderr, "    exception: %s\n", exception.description.UTF8String);
        } @finally {
            [NSFileManager.defaultManager removeItemAtURL:root error:NULL];
        }
    }
    if (ok) wechattextreplace_storePassed++; else wechattextreplace_storeFailed++;
    printf("%s %s\n", ok ? "PASS" : "FAIL", name.UTF8String);
}

int main(void) {
    @autoreleasepool {
        NSData *red = wechattextreplace_storePNG(YES), *blue = wechattextreplace_storePNG(NO);
        if (!red.length || !blue.length || [red isEqual:blue]) {
            fprintf(stderr, "PNG fixture creation failed; zero tests run.\n");
            return 1;
        }
        NSString *key = @"current-user-A|conversation-A|local-1";
        wechattextreplace_storeTest(@"save/read/overwrite uses a fresh UUID and deletes old file after commit", ^BOOL(NSURL *root) {
            WeChatTextReplaceMediaStore *store = wechattextreplace_storeCreate(root);
            NSError *error = nil;
            WeChatTextReplaceStoreRequire(store && wechattextreplace_storeTrySave(store, red, key));
            WeChatTextReplaceStoreRequire([[store wechattextreplace_dataForKey:key] isEqual:red]);
            NSURL *old = wechattextreplace_storeMediaURL(root, key);
            WeChatTextReplaceStoreRequire([store wechattextreplace_saveData:blue forKey:key error:&error] && !error);
            NSURL *newURL = wechattextreplace_storeMediaURL(root, key);
            WeChatTextReplaceStoreRequire(![old isEqual:newURL] && ![NSFileManager.defaultManager fileExistsAtPath:old.path]);
            WeChatTextReplaceStoreRequire([[store wechattextreplace_dataForKey:key] isEqual:blue]);
            WeChatTextReplaceStoreRequire(wechattextreplace_storeFiles(root).count == 2);
            return YES;
        });
        wechattextreplace_storeTest(@"reconstruction persists and live instances reload the index", ^BOOL(NSURL *root) {
            WeChatTextReplaceMediaStore *one = wechattextreplace_storeCreate(root);
            WeChatTextReplaceStoreRequire([one wechattextreplace_saveData:red forKey:key error:NULL]);
            WeChatTextReplaceMediaStore *two = wechattextreplace_storeCreate(root);
            WeChatTextReplaceStoreRequire([[two wechattextreplace_dataForKey:key] isEqual:red]);
            WeChatTextReplaceStoreRequire([two wechattextreplace_saveData:blue forKey:@"u|c|2" error:NULL]);
            WeChatTextReplaceStoreRequire([one wechattextreplace_saveData:red forKey:@"u|c|3" error:NULL]);
            WeChatTextReplaceStoreRequire([[two wechattextreplace_dataForKey:@"u|c|3"] isEqual:red]);
            WeChatTextReplaceStoreRequire([[one wechattextreplace_dataForKey:@"u|c|2"] isEqual:blue]);
            WeChatTextReplaceStoreRequire(wechattextreplace_storeManifest(root).count == 3);
            return YES;
        });
        wechattextreplace_storeTest(@"same bytes and user/conversation/local-ID keys remain isolated", ^BOOL(NSURL *root) {
            WeChatTextReplaceMediaStore *store = wechattextreplace_storeCreate(root);
            NSArray *keys = @[key, @"current-user-B|conversation-A|local-1", @"current-user-A|conversation-B|local-1", @"current-user-A|conversation-A|local-2"];
            for (NSString *item in keys) WeChatTextReplaceStoreRequire([store wechattextreplace_saveData:red forKey:item error:NULL]);
            NSDictionary *manifest = wechattextreplace_storeManifest(root);
            WeChatTextReplaceStoreRequire([NSSet setWithArray:manifest.allValues].count == keys.count);
            WeChatTextReplaceStoreRequire([store wechattextreplace_saveData:blue forKey:key error:NULL]);
            for (NSString *item in keys) WeChatTextReplaceStoreRequire([[store wechattextreplace_dataForKey:item] isEqual:[item isEqual:key] ? blue : red]);
            return YES;
        });
        wechattextreplace_storeTest(@"only SHA256 UTF8 keys and UUID.bin names are persisted", ^BOOL(NSURL *root) {
            WeChatTextReplaceMediaStore *store = wechattextreplace_storeCreate(root);
            NSString *unicode = @"用户甲|会话乙|消息42";
            WeChatTextReplaceStoreRequire([store wechattextreplace_saveData:red forKey:unicode error:NULL]);
            NSDictionary *manifest = wechattextreplace_storeManifest(root);
            WeChatTextReplaceStoreRequire(manifest.count == 1 && manifest[wechattextreplace_storeTestHash(unicode)]);
            NSString *name = manifest.allValues.firstObject;
            WeChatTextReplaceStoreRequire(name.length == 40 && [name hasSuffix:@".bin"]);
            WeChatTextReplaceStoreRequire([[NSUUID alloc] initWithUUIDString:[name substringToIndex:36]] != nil);
            NSData *raw = [NSData dataWithContentsOfURL:wechattextreplace_storeManifestURL(root)];
            NSData *keyBytes = [unicode dataUsingEncoding:NSUTF8StringEncoding];
            WeChatTextReplaceStoreRequire([raw rangeOfData:keyBytes options:0 range:NSMakeRange(0, raw.length)].location == NSNotFound);
            return YES;
        });
        wechattextreplace_storeTest(@"malformed/unsupported/empty data never changes old bytes or manifest", ^BOOL(NSURL *root) {
            WeChatTextReplaceMediaStore *store = wechattextreplace_storeCreate(root);
            WeChatTextReplaceStoreRequire([store wechattextreplace_saveData:red forKey:key error:NULL]);
            NSData *before = [NSData dataWithContentsOfURL:wechattextreplace_storeManifestURL(root)];
            NSArray *inputs = @[[NSData data], [@"not an image" dataUsingEncoding:NSUTF8StringEncoding], [red subdataWithRange:NSMakeRange(0, red.length / 2)]];
            for (NSData *bad in inputs) {
                NSError *error = nil;
                WeChatTextReplaceStoreRequire(![store wechattextreplace_saveData:bad forKey:key error:&error] && error);
                WeChatTextReplaceStoreRequire([[store wechattextreplace_dataForKey:key] isEqual:red]);
                WeChatTextReplaceStoreRequire([[NSData dataWithContentsOfURL:wechattextreplace_storeManifestURL(root)] isEqual:before]);
                WeChatTextReplaceStoreRequire(wechattextreplace_storeFiles(root).count == 2);
            }
            return YES;
        });
        wechattextreplace_storeTest(@"delete is persistent and idempotent without touching another key", ^BOOL(NSURL *root) {
            WeChatTextReplaceMediaStore *store = wechattextreplace_storeCreate(root);
            WeChatTextReplaceStoreRequire([store wechattextreplace_saveData:red forKey:key error:NULL]);
            WeChatTextReplaceStoreRequire([store wechattextreplace_saveData:blue forKey:@"u|c|2" error:NULL]);
            NSURL *old = wechattextreplace_storeMediaURL(root, key);
            NSError *error = nil;
            WeChatTextReplaceStoreRequire([store wechattextreplace_removeForKey:key error:&error] && !error);
            WeChatTextReplaceStoreRequire([store wechattextreplace_removeForKey:key error:&error] && !error);
            WeChatTextReplaceStoreRequire(![NSFileManager.defaultManager fileExistsAtPath:old.path]);
            WeChatTextReplaceMediaStore *fresh = wechattextreplace_storeCreate(root);
            WeChatTextReplaceStoreRequire(![fresh wechattextreplace_dataForKey:key]);
            WeChatTextReplaceStoreRequire([[fresh wechattextreplace_dataForKey:@"u|c|2"] isEqual:blue]);
            return YES;
        });
        wechattextreplace_storeTest(@"entry 33 rejected; overwriting entry 32 and delete-then-add allowed", ^BOOL(NSURL *root) {
            WeChatTextReplaceMediaStore *store = wechattextreplace_storeCreate(root);
            for (NSUInteger i = 0; i < 32; i++) {
                NSString *item = [NSString stringWithFormat:@"u|c|%lu", (unsigned long)i];
                WeChatTextReplaceStoreRequire([store wechattextreplace_saveData:red forKey:item error:NULL]);
            }
            NSError *error = nil;
            WeChatTextReplaceStoreRequire(![store wechattextreplace_saveData:blue forKey:@"u|c|33" error:&error]);
            WeChatTextReplaceStoreRequire(error.code == WeChatTextReplaceMediaStoreErrorEntryLimit && [error.localizedDescription containsString:@"32"]);
            WeChatTextReplaceStoreRequire([store wechattextreplace_saveData:blue forKey:@"u|c|0" error:NULL]);
            WeChatTextReplaceStoreRequire(wechattextreplace_storeManifest(root).count == 32);
            WeChatTextReplaceStoreRequire([store wechattextreplace_removeForKey:@"u|c|0" error:NULL]);
            WeChatTextReplaceStoreRequire([store wechattextreplace_saveData:blue forKey:@"u|c|33" error:NULL]);
            WeChatTextReplaceStoreRequire(wechattextreplace_storeManifest(root).count == 32);
            return YES;
        });
        wechattextreplace_storeTest(@"8 MiB + 1 input rejected before decoding without overwriting old mapping", ^BOOL(NSURL *root) {
            WeChatTextReplaceMediaStore *store = wechattextreplace_storeCreate(root);
            WeChatTextReplaceStoreRequire([store wechattextreplace_saveData:red forKey:key error:NULL]);
            NSError *error = nil;
            NSData *large = [NSMutableData dataWithLength:8 * 1024 * 1024 + 1];
            WeChatTextReplaceStoreRequire(![store wechattextreplace_saveData:large forKey:key error:&error]);
            WeChatTextReplaceStoreRequire(error.code == WeChatTextReplaceMediaStoreErrorInputLimit);
            WeChatTextReplaceStoreRequire([[store wechattextreplace_dataForKey:key] isEqual:red]);
            return YES;
        });
        wechattextreplace_storeTest(@"64 MiB counts real sizes of unindexed orphan files", ^BOOL(NSURL *root) {
            WeChatTextReplaceMediaStore *store = wechattextreplace_storeCreate(root);
            WeChatTextReplaceStoreRequire([store wechattextreplace_saveData:red forKey:key error:NULL]);
            NSData *manifest = [NSData dataWithContentsOfURL:wechattextreplace_storeManifestURL(root)];
            NSUInteger remaining = 64 * 1024 * 1024 - red.length - manifest.length;
            for (NSUInteger i = 0; i < 8; i++) {
                NSUInteger size = MIN(remaining, (NSUInteger)8 * 1024 * 1024);
                NSURL *orphan = wechattextreplace_storeChild(wechattextreplace_storeTestDirectory(root), [NSUUID.UUID.UUIDString stringByAppendingString:@".bin"]);
                WeChatTextReplaceStoreRequire(wechattextreplace_storeSparse(orphan, (off_t)size));
                remaining -= size;
            }
            WeChatTextReplaceStoreRequire(remaining == 0);
            NSError *error = nil;
            WeChatTextReplaceStoreRequire(![store wechattextreplace_saveData:blue forKey:key error:&error]);
            WeChatTextReplaceStoreRequire(error.code == WeChatTextReplaceMediaStoreErrorByteLimit && [error.localizedDescription containsString:@"64 MiB"]);
            WeChatTextReplaceStoreRequire([[store wechattextreplace_dataForKey:key] isEqual:red]);
            WeChatTextReplaceStoreRequire([[NSData dataWithContentsOfURL:wechattextreplace_storeManifestURL(root)] isEqual:manifest]);
            return YES;
        });
        wechattextreplace_storeTest(@"manifest traversal/absolute names/wrong types rejected; outside guard unchanged", ^BOOL(NSURL *root) {
            WeChatTextReplaceMediaStore *store = wechattextreplace_storeCreate(root);
            WeChatTextReplaceStoreRequire([store wechattextreplace_saveData:red forKey:key error:NULL]);
            NSData *original = [NSData dataWithContentsOfURL:wechattextreplace_storeManifestURL(root)];
            NSURL *old = wechattextreplace_storeMediaURL(root, key);
            NSURL *guard = wechattextreplace_storeChild(root, @"outside.bin");
            WeChatTextReplaceStoreRequire([blue writeToURL:guard options:0 error:NULL]);
            NSArray *badNames = @[@"../outside.bin", guard.path, @"/tmp/escape.bin", @"not-a-uuid.bin", @"../../escape.bin", @42, @[], @{}];
            for (id name in badNames) {
                WeChatTextReplaceStoreRequire(wechattextreplace_storeWriteManifest(root, @{wechattextreplace_storeTestHash(key): name}));
                NSError *error = nil;
                WeChatTextReplaceStoreRequire(![store wechattextreplace_dataForKey:key]);
                WeChatTextReplaceStoreRequire(![store wechattextreplace_saveData:blue forKey:key error:&error] && error);
                WeChatTextReplaceStoreRequire(![store wechattextreplace_removeForKey:key error:&error] && error);
                WeChatTextReplaceStoreRequire([[NSData dataWithContentsOfURL:guard] isEqual:blue]);
                WeChatTextReplaceStoreRequire([[NSData dataWithContentsOfURL:old] isEqual:red]);
            }
            WeChatTextReplaceStoreRequire([original writeToURL:wechattextreplace_storeManifestURL(root) options:0 error:NULL]);
            WeChatTextReplaceStoreRequire([[store wechattextreplace_dataForKey:key] isEqual:red]);
            return YES;
        });
        wechattextreplace_storeTest(@"manifest wrong root types, invalid hash, duplicate filenames and corrupt plist rejected", ^BOOL(NSURL *root) {
            WeChatTextReplaceMediaStore *store = wechattextreplace_storeCreate(root);
            WeChatTextReplaceStoreRequire([store wechattextreplace_saveData:red forKey:key error:NULL]);
            NSString *name = wechattextreplace_storeMediaURL(root, key).lastPathComponent;
            NSArray *bad = @[@[], @"wrong", @42, @{key: name},
                @{wechattextreplace_storeTestHash(key): name, wechattextreplace_storeTestHash(@"other"): name}];
            for (id value in bad) {
                WeChatTextReplaceStoreRequire(wechattextreplace_storeWriteManifest(root, value));
                WeChatTextReplaceStoreRequire(![store wechattextreplace_dataForKey:key]);
                WeChatTextReplaceStoreRequire(![store wechattextreplace_removeForKey:key error:NULL]);
            }
            WeChatTextReplaceStoreRequire([red writeToURL:wechattextreplace_storeManifestURL(root) options:0 error:NULL]);
            WeChatTextReplaceStoreRequire(![store wechattextreplace_dataForKey:key]);
            WeChatTextReplaceStoreRequire(![store wechattextreplace_saveData:blue forKey:key error:NULL]);
            return YES;
        });
        wechattextreplace_storeTest(@"manifest symlink cannot read, overwrite or delete outside target", ^BOOL(NSURL *root) {
            WeChatTextReplaceMediaStore *store = wechattextreplace_storeCreate(root);
            WeChatTextReplaceStoreRequire([store wechattextreplace_saveData:red forKey:key error:NULL]);
            NSURL *index = wechattextreplace_storeManifestURL(root);
            NSData *original = [NSData dataWithContentsOfURL:index];
            NSURL *guard = wechattextreplace_storeChild(root, @"outside-index.plist");
            WeChatTextReplaceStoreRequire([original writeToURL:guard options:0 error:NULL]);
            WeChatTextReplaceStoreRequire(unlink(index.fileSystemRepresentation) == 0);
            WeChatTextReplaceStoreRequire(symlink(guard.fileSystemRepresentation, index.fileSystemRepresentation) == 0);
            WeChatTextReplaceStoreRequire(![store wechattextreplace_dataForKey:key]);
            WeChatTextReplaceStoreRequire(![store wechattextreplace_saveData:blue forKey:key error:NULL]);
            WeChatTextReplaceStoreRequire(![store wechattextreplace_removeForKey:key error:NULL]);
            WeChatTextReplaceStoreRequire([[NSData dataWithContentsOfURL:guard] isEqual:original]);
            WeChatTextReplaceStoreRequire(unlink(index.fileSystemRepresentation) == 0);
            WeChatTextReplaceStoreRequire([original writeToURL:index options:0 error:NULL]);
            WeChatTextReplaceStoreRequire([[store wechattextreplace_dataForKey:key] isEqual:red]);
            return YES;
        });
        wechattextreplace_storeTest(@"UUID media symlink cannot escape root", ^BOOL(NSURL *root) {
            WeChatTextReplaceMediaStore *store = wechattextreplace_storeCreate(root);
            WeChatTextReplaceStoreRequire([store wechattextreplace_saveData:red forKey:key error:NULL]);
            NSURL *media = wechattextreplace_storeMediaURL(root, key);
            NSURL *guard = wechattextreplace_storeChild(root, @"outside.bin");
            WeChatTextReplaceStoreRequire([blue writeToURL:guard options:0 error:NULL]);
            WeChatTextReplaceStoreRequire(unlink(media.fileSystemRepresentation) == 0);
            WeChatTextReplaceStoreRequire(symlink(guard.fileSystemRepresentation, media.fileSystemRepresentation) == 0);
            WeChatTextReplaceStoreRequire(![store wechattextreplace_dataForKey:key]);
            WeChatTextReplaceStoreRequire(![store wechattextreplace_saveData:red forKey:key error:NULL]);
            WeChatTextReplaceStoreRequire(![store wechattextreplace_removeForKey:key error:NULL]);
            WeChatTextReplaceStoreRequire([[NSData dataWithContentsOfURL:guard] isEqual:blue]);
            struct stat info;
            WeChatTextReplaceStoreRequire(lstat(media.fileSystemRepresentation, &info) == 0 && S_ISLNK(info.st_mode));
            return YES;
        });
        wechattextreplace_storeTest(@"hard-linked UUID files rejected to protect outside inode", ^BOOL(NSURL *root) {
            WeChatTextReplaceMediaStore *store = wechattextreplace_storeCreate(root);
            WeChatTextReplaceStoreRequire([store wechattextreplace_saveData:red forKey:key error:NULL]);
            NSURL *media = wechattextreplace_storeMediaURL(root, key);
            NSURL *guard = wechattextreplace_storeChild(root, @"outside.bin");
            WeChatTextReplaceStoreRequire([blue writeToURL:guard options:0 error:NULL]);
            WeChatTextReplaceStoreRequire(unlink(media.fileSystemRepresentation) == 0);
            WeChatTextReplaceStoreRequire(link(guard.fileSystemRepresentation, media.fileSystemRepresentation) == 0);
            WeChatTextReplaceStoreRequire(![store wechattextreplace_dataForKey:key]);
            WeChatTextReplaceStoreRequire(![store wechattextreplace_removeForKey:key error:NULL]);
            WeChatTextReplaceStoreRequire([[NSData dataWithContentsOfURL:guard] isEqual:blue]);
            return YES;
        });
        wechattextreplace_storeTest(@"root and ancestor symlinks rejected without creating outside children", ^BOOL(NSURL *root) {
            NSURL *outside = wechattextreplace_storeChild(root, @"outside");
            WeChatTextReplaceStoreRequire([NSFileManager.defaultManager createDirectoryAtURL:outside
                withIntermediateDirectories:NO attributes:nil error:NULL]);
            NSURL *linkURL = wechattextreplace_storeTestDirectory(root);
            WeChatTextReplaceStoreRequire(symlink(outside.fileSystemRepresentation, linkURL.fileSystemRepresentation) == 0);
            WeChatTextReplaceStoreRequire(!wechattextreplace_storeCreate(root));
            NSURL *nested = wechattextreplace_storeChild(linkURL, @"must-not-create");
            WeChatTextReplaceStoreRequire(![[WeChatTextReplaceMediaStore alloc] wechattextreplace_initWithDirectory:nested]);
            WeChatTextReplaceStoreRequire([NSFileManager.defaultManager contentsOfDirectoryAtPath:outside.path error:NULL].count == 0);
            return YES;
        });
        wechattextreplace_storeTest(@"live root replacement with a symlink fails closed", ^BOOL(NSURL *root) {
            WeChatTextReplaceMediaStore *store = wechattextreplace_storeCreate(root);
            WeChatTextReplaceStoreRequire([store wechattextreplace_saveData:red forKey:key error:NULL]);
            NSURL *directory = wechattextreplace_storeTestDirectory(root);
            NSURL *saved = wechattextreplace_storeChild(root, @"saved-root");
            WeChatTextReplaceStoreRequire([NSFileManager.defaultManager moveItemAtURL:directory toURL:saved error:NULL]);
            WeChatTextReplaceStoreRequire(symlink(saved.fileSystemRepresentation, directory.fileSystemRepresentation) == 0);
            NSError *error = nil;
            WeChatTextReplaceStoreRequire(![store wechattextreplace_dataForKey:key]);
            WeChatTextReplaceStoreRequire(![store wechattextreplace_saveData:blue forKey:key error:&error]);
            WeChatTextReplaceStoreRequire(error.code == WeChatTextReplaceMediaStoreErrorUnsafePath);
            WeChatTextReplaceStoreRequire(![store wechattextreplace_removeForKey:key error:NULL]);
            NSDictionary *manifest = [NSDictionary dictionaryWithContentsOfURL:wechattextreplace_storeChild(saved, @"manifest.plist")];
            NSURL *media = wechattextreplace_storeChild(saved, manifest[wechattextreplace_storeTestHash(key)]);
            WeChatTextReplaceStoreRequire([[NSData dataWithContentsOfURL:media] isEqual:red]);
            return YES;
        });
        wechattextreplace_storeTest(@"non-file URLs, dot traversal and regular-file roots rejected", ^BOOL(NSURL *root) {
            WeChatTextReplaceStoreRequire(![[WeChatTextReplaceMediaStore alloc] wechattextreplace_initWithDirectory:[NSURL URLWithString:@"https://example.invalid/media"]]);
            NSURL *file = wechattextreplace_storeTestDirectory(root);
            WeChatTextReplaceStoreRequire([red writeToURL:file options:0 error:NULL]);
            WeChatTextReplaceStoreRequire(!wechattextreplace_storeCreate(root));
            NSURL *traversal = [NSURL URLWithString:[root.absoluteString stringByAppendingString:@"/../escape"]];
            WeChatTextReplaceStoreRequire(![[WeChatTextReplaceMediaStore alloc] wechattextreplace_initWithDirectory:traversal]);
            return YES;
        });
        wechattextreplace_storeTest(@"bounded reads accept exactly 8 MiB and reject larger/sparse gigantic files", ^BOOL(NSURL *root) {
            WeChatTextReplaceMediaStore *store = wechattextreplace_storeCreate(root);
            WeChatTextReplaceStoreRequire([store wechattextreplace_saveData:red forKey:key error:NULL]);
            NSURL *media = wechattextreplace_storeMediaURL(root, key);
            // On-read behavior is byte retrieval, not a second decode of the stored image.
            WeChatTextReplaceStoreRequire(wechattextreplace_storeSparse(media, 8 * 1024 * 1024));
            WeChatTextReplaceStoreRequire([store wechattextreplace_dataForKey:key].length == 8 * 1024 * 1024);
            WeChatTextReplaceStoreRequire(wechattextreplace_storeSparse(media, 8 * 1024 * 1024 + 1));
            WeChatTextReplaceStoreRequire(![store wechattextreplace_dataForKey:key]);
            WeChatTextReplaceStoreRequire(wechattextreplace_storeSparse(media, (off_t)1 << 40));
            WeChatTextReplaceStoreRequire(![store wechattextreplace_dataForKey:key]);
            WeChatTextReplaceStoreRequire(![store wechattextreplace_saveData:blue forKey:key error:NULL]);
            return YES;
        });
        wechattextreplace_storeTest(@"oversized manifest is rejected before plist parsing", ^BOOL(NSURL *root) {
            WeChatTextReplaceMediaStore *store = wechattextreplace_storeCreate(root);
            WeChatTextReplaceStoreRequire([store wechattextreplace_saveData:red forKey:key error:NULL]);
            WeChatTextReplaceStoreRequire(wechattextreplace_storeSparse(wechattextreplace_storeManifestURL(root), 64 * 1024 + 1));
            WeChatTextReplaceStoreRequire(![store wechattextreplace_dataForKey:key]);
            WeChatTextReplaceStoreRequire(![store wechattextreplace_removeForKey:key error:NULL]);
            return YES;
        });
        wechattextreplace_storeTest(@"FIFO and directory masquerading as media are rejected without blocking", ^BOOL(NSURL *root) {
            WeChatTextReplaceMediaStore *store = wechattextreplace_storeCreate(root);
            WeChatTextReplaceStoreRequire([store wechattextreplace_saveData:red forKey:key error:NULL]);
            NSURL *media = wechattextreplace_storeMediaURL(root, key);
            WeChatTextReplaceStoreRequire(unlink(media.fileSystemRepresentation) == 0);
            WeChatTextReplaceStoreRequire(mkfifo(media.fileSystemRepresentation, 0600) == 0);
            WeChatTextReplaceStoreRequire(![store wechattextreplace_dataForKey:key]);
            WeChatTextReplaceStoreRequire(![store wechattextreplace_saveData:blue forKey:key error:NULL]);
            WeChatTextReplaceStoreRequire(unlink(media.fileSystemRepresentation) == 0);
            WeChatTextReplaceStoreRequire(mkdir(media.fileSystemRepresentation, 0700) == 0);
            WeChatTextReplaceStoreRequire(![store wechattextreplace_dataForKey:key]);
            WeChatTextReplaceStoreRequire(![store wechattextreplace_removeForKey:key error:NULL]);
            return YES;
        });
        wechattextreplace_storeTest(@"atomic-index failure rolls back new media and preserves exact old index", ^BOOL(NSURL *root) {
            WeChatTextReplaceMediaStore *store = wechattextreplace_storeCreate(root);
            WeChatTextReplaceStoreRequire([store wechattextreplace_saveData:red forKey:key error:NULL]);
            NSURL *index = wechattextreplace_storeManifestURL(root);
            NSData *before = [NSData dataWithContentsOfURL:index];
            WeChatTextReplaceStoreRequire(chflags(index.fileSystemRepresentation, UF_IMMUTABLE) == 0);
            @try {
                NSError *error = nil;
                WeChatTextReplaceStoreRequire(![store wechattextreplace_saveData:blue forKey:key error:&error] && error);
                WeChatTextReplaceStoreRequire(![store wechattextreplace_removeForKey:key error:&error] && error);
                WeChatTextReplaceStoreRequire([[store wechattextreplace_dataForKey:key] isEqual:red]);
                WeChatTextReplaceStoreRequire([[NSData dataWithContentsOfURL:index] isEqual:before]);
                WeChatTextReplaceStoreRequire(wechattextreplace_storeFiles(root).count == 2);
            } @finally { chflags(index.fileSystemRepresentation, 0); }
            WeChatTextReplaceStoreRequire([store wechattextreplace_saveData:blue forKey:key error:NULL]);
            return YES;
        });
        wechattextreplace_storeTest(@"media-create failure leaves old mapping untouched", ^BOOL(NSURL *root) {
            WeChatTextReplaceMediaStore *store = wechattextreplace_storeCreate(root);
            WeChatTextReplaceStoreRequire([store wechattextreplace_saveData:red forKey:key error:NULL]);
            NSURL *directory = wechattextreplace_storeTestDirectory(root);
            NSData *before = [NSData dataWithContentsOfURL:wechattextreplace_storeManifestURL(root)];
            WeChatTextReplaceStoreRequire(chflags(directory.fileSystemRepresentation, UF_IMMUTABLE) == 0);
            @try {
                NSError *error = nil;
                WeChatTextReplaceStoreRequire(![store wechattextreplace_saveData:blue forKey:key error:&error] && error);
                WeChatTextReplaceStoreRequire([[store wechattextreplace_dataForKey:key] isEqual:red]);
                WeChatTextReplaceStoreRequire([[NSData dataWithContentsOfURL:wechattextreplace_storeManifestURL(root)] isEqual:before]);
                WeChatTextReplaceStoreRequire(wechattextreplace_storeFiles(root).count == 2);
            } @finally { chflags(directory.fileSystemRepresentation, 0); }
            return YES;
        });
        wechattextreplace_storeTest(@"unowned names never deleted and directory scans are bounded", ^BOOL(NSURL *root) {
            WeChatTextReplaceMediaStore *store = wechattextreplace_storeCreate(root);
            WeChatTextReplaceStoreRequire([store wechattextreplace_saveData:red forKey:key error:NULL]);
            NSURL *unknown = wechattextreplace_storeChild(wechattextreplace_storeTestDirectory(root), @"keep-me.txt");
            WeChatTextReplaceStoreRequire([blue writeToURL:unknown options:0 error:NULL]);
            WeChatTextReplaceStoreRequire(![store wechattextreplace_removeForKey:key error:NULL]);
            WeChatTextReplaceStoreRequire([[NSData dataWithContentsOfURL:unknown] isEqual:blue]);
            WeChatTextReplaceStoreRequire(unlink(unknown.fileSystemRepresentation) == 0);
            for (NSUInteger i = 0; i < 127; i++) {
                NSURL *orphan = wechattextreplace_storeChild(wechattextreplace_storeTestDirectory(root), [NSUUID.UUID.UUIDString stringByAppendingString:@".bin"]);
                WeChatTextReplaceStoreRequire(wechattextreplace_storeSparse(orphan, 0));
            }
            NSError *error = nil;
            WeChatTextReplaceStoreRequire(![store wechattextreplace_saveData:blue forKey:key error:&error]);
            WeChatTextReplaceStoreRequire(error.code == WeChatTextReplaceMediaStoreErrorUnsafePath);
            WeChatTextReplaceStoreRequire(wechattextreplace_storeFiles(root).count == 129);
            return YES;
        });
        wechattextreplace_storeTest(@"untrusted manifest cannot bypass the 32-entry cap", ^BOOL(NSURL *root) {
            WeChatTextReplaceMediaStore *store = wechattextreplace_storeCreate(root);
            WeChatTextReplaceStoreRequire([store wechattextreplace_saveData:red forKey:key error:NULL]);
            NSString *name = wechattextreplace_storeMediaURL(root, key).lastPathComponent;
            NSMutableDictionary *manifest = [NSMutableDictionary dictionary];
            for (NSUInteger i = 0; i < 33; i++)
                manifest[wechattextreplace_storeTestHash([NSString stringWithFormat:@"u|c|%lu", (unsigned long)i])] = name;
            WeChatTextReplaceStoreRequire(wechattextreplace_storeWriteManifest(root, manifest));
            NSError *error = nil;
            WeChatTextReplaceStoreRequire(![store wechattextreplace_removeForKey:key error:&error]);
            WeChatTextReplaceStoreRequire(error.code == WeChatTextReplaceMediaStoreErrorEntryLimit);
            WeChatTextReplaceStoreRequire(![store wechattextreplace_dataForKey:key]);
            return YES;
        });
        wechattextreplace_storeTest(@"invalid argument types and keys fail without modifying storage", ^BOOL(NSURL *root) {
            WeChatTextReplaceMediaStore *store = wechattextreplace_storeCreate(root);
            NSError *error = nil;
            WeChatTextReplaceStoreRequire(![store wechattextreplace_saveData:red forKey:@"" error:&error] && error);
            WeChatTextReplaceStoreRequire(![store wechattextreplace_saveData:(id)@"wrong-type" forKey:key error:&error] && error);
            WeChatTextReplaceStoreRequire(![store wechattextreplace_dataForKey:(id)@42]);
            WeChatTextReplaceStoreRequire(![store wechattextreplace_removeForKey:@"" error:&error] && error);
            WeChatTextReplaceStoreRequire(wechattextreplace_storeFiles(root).count == 0);
            return YES;
        });
        wechattextreplace_storeTest(@"concurrent instances serialize writes without lost updates", ^BOOL(NSURL *root) {
            WeChatTextReplaceMediaStore *one = wechattextreplace_storeCreate(root);
            WeChatTextReplaceMediaStore *two = wechattextreplace_storeCreate(root);
            NSMutableArray *failures = [NSMutableArray array];
            dispatch_apply(16, dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^(size_t i) {
                @autoreleasepool {
                    NSString *item = [NSString stringWithFormat:@"u|c|%lu", (unsigned long)i];
                    BOOL ok = [(i % 2 ? one : two) wechattextreplace_saveData:red forKey:item error:NULL];
                    if (!ok) @synchronized (failures) { [failures addObject:item]; }
                }
            });
            WeChatTextReplaceStoreRequire(failures.count == 0 && wechattextreplace_storeManifest(root).count == 16);
            for (NSUInteger i = 0; i < 16; i++) {
                NSString *item = [NSString stringWithFormat:@"u|c|%lu", (unsigned long)i];
                WeChatTextReplaceStoreRequire([[one wechattextreplace_dataForKey:item] isEqual:red]);
            }
            return YES;
        });
        printf("WeChatTextReplaceMediaStore: %lu passed, %lu failed (real Apple-framework runtime)\n",
               (unsigned long)wechattextreplace_storePassed, (unsigned long)wechattextreplace_storeFailed);
        return wechattextreplace_storeFailed || !wechattextreplace_storePassed ? 1 : 0;
    }
}
