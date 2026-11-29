#import "WeChatTextReplaceMediaStore.h"
#import "WeChatTextReplaceMediaDecoder.h"
#import <CommonCrypto/CommonDigest.h>
#import <dispatch/dispatch.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <unistd.h>
#include <dirent.h>
#include <errno.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

NSErrorDomain const WeChatTextReplaceMediaStoreErrorDomain = @"WeChatTextReplaceMediaStore";
static const NSUInteger wechattextreplace_storeInputLimit = 8 * 1024 * 1024;
static const NSUInteger wechattextreplace_storeDiskLimit = 64 * 1024 * 1024;
static const NSUInteger wechattextreplace_storeIndexLimit = 64 * 1024;
static NSString *const wechattextreplace_storeIndex = @"manifest.plist";

static BOOL wechattextreplace_storeFail(NSError **error, WeChatTextReplaceMediaStoreError code,
                                       NSString *message) {
    if (error) *error = [NSError errorWithDomain:WeChatTextReplaceMediaStoreErrorDomain
                                         code:code userInfo:@{NSLocalizedDescriptionKey: message}];
    return NO;
}

static BOOL wechattextreplace_storeUUID(id name) {
    if (![name isKindOfClass:NSString.class] || [name length] != 40 || ![name hasSuffix:@".bin"])
        return NO;
    NSString *stem = [name substringToIndex:36];
    NSUUID *uuid = [[NSUUID alloc] initWithUUIDString:stem];
    return uuid && [uuid.UUIDString isEqualToString:stem];
}

static BOOL wechattextreplace_storeDigest(id key) {
    if (![key isKindOfClass:NSString.class] || [key length] != CC_SHA256_DIGEST_LENGTH * 2) return NO;
    return [key rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:
        @"0123456789abcdef"] invertedSet]].location == NSNotFound;
}

static NSString *wechattextreplace_storeHash(id key, NSError **error) {
    if (![key isKindOfClass:NSString.class] || ![key length] || [key length] > 16384) {
        wechattextreplace_storeFail(error, WeChatTextReplaceMediaStoreErrorInvalidArgument,
                                   @"媒体映射键为空或过长。");
        return nil;
    }
    NSData *bytes = [key dataUsingEncoding:NSUTF8StringEncoding allowLossyConversion:NO];
    if (!bytes.length) {
        wechattextreplace_storeFail(error, WeChatTextReplaceMediaStoreErrorInvalidArgument,
                                   @"媒体映射键不能无损编码为 UTF-8。");
        return nil;
    }
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(bytes.bytes, (CC_LONG)bytes.length, digest);
    char hex[CC_SHA256_DIGEST_LENGTH * 2 + 1];
    for (NSUInteger i = 0; i < sizeof(digest); i++) snprintf(hex + i * 2, 3, "%02x", digest[i]);
    return [NSString stringWithUTF8String:hex];
}

// Walk from an already-open directory; never resolve a caller-controlled symlink.
static int wechattextreplace_storeOpenRoot(NSString *path, BOOL create) {
    int current = open("/", O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    if (current < 0) return -1;
    NSArray<NSString *> *parts = [path componentsSeparatedByString:@"/"];
    for (NSUInteger i = 1; i < parts.count; i++) {
        const char *component = parts[i].fileSystemRepresentation;
        int next = openat(current, component, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
        if (next < 0 && errno == ENOENT && create) {
            if (mkdirat(current, component, 0700) == 0 || errno == EEXIST)
                next = openat(current, component, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
        }
        close(current);
        if (next < 0) return -1;
        current = next;
    }
    return current;
}

static BOOL wechattextreplace_storeRegular(int root, NSString *name, struct stat *info) {
    return fstatat(root, name.fileSystemRepresentation, info, AT_SYMLINK_NOFOLLOW) == 0 &&
        S_ISREG(info->st_mode) && info->st_nlink == 1 && info->st_size >= 0;
}

// Never NSData(contentsOfURL:): inspect the opened descriptor, cap allocations and reads,
// and reject size/identity changes. O_NONBLOCK also prevents a malicious FIFO from hanging.
static NSData *wechattextreplace_storeRead(int root, NSString *name, NSUInteger cap, NSError **error) {
    int fd = openat(root, name.fileSystemRepresentation, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
    struct stat before, after, entry;
    if (fd < 0 || fstat(fd, &before) || !S_ISREG(before.st_mode) || before.st_nlink != 1 || before.st_size < 0) {
        if (fd >= 0) close(fd);
        wechattextreplace_storeFail(error, WeChatTextReplaceMediaStoreErrorUnsafePath, @"媒体文件不是安全的普通文件。");
        return nil;
    }
    if ((uint64_t)before.st_size > cap) {
        close(fd);
        wechattextreplace_storeFail(error, WeChatTextReplaceMediaStoreErrorInputLimit, @"媒体文件超过 8 MiB 或索引大小限制。");
        return nil;
    }
    NSUInteger size = (NSUInteger)before.st_size, used = 0;
    NSMutableData *data = [NSMutableData dataWithLength:size + 1];
    BOOL ok = YES;
    while (used < size + 1) {
        ssize_t count = read(fd, (uint8_t *)data.mutableBytes + used, size + 1 - used);
        if (count < 0 && errno == EINTR) continue;
        if (count < 0) { ok = NO; break; }
        if (!count) break;
        used += (NSUInteger)count;
    }
    ok = ok && used == size && !fstat(fd, &after) && after.st_size == before.st_size &&
        after.st_nlink == 1 && after.st_mtimespec.tv_sec == before.st_mtimespec.tv_sec &&
        after.st_mtimespec.tv_nsec == before.st_mtimespec.tv_nsec &&
        wechattextreplace_storeRegular(root, name, &entry) && entry.st_dev == before.st_dev &&
        entry.st_ino == before.st_ino;
    close(fd);
    if (!ok) {
        wechattextreplace_storeFail(error, WeChatTextReplaceMediaStoreErrorIO, @"媒体文件在读取期间发生变化。");
        return nil;
    }
    data.length = used;
    return [data copy];
}

// Bounded directory walk, including orphan files left by an interrupted transaction.
// Unknown names/types are not removed. Their presence makes this private store fail closed.
static BOOL wechattextreplace_storeUsage(int root, NSUInteger *bytes, NSError **error) {
    int scan = openat(root, ".", O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    DIR *directory = scan < 0 ? NULL : fdopendir(scan);
    if (!directory) {
        if (scan >= 0) close(scan);
        return wechattextreplace_storeFail(error, WeChatTextReplaceMediaStoreErrorIO, @"无法读取媒体目录。");
    }
    NSUInteger total = 0, count = 0;
    BOOL ok = YES;
    for (;;) {
        errno = 0;
        struct dirent *entry = readdir(directory);
        if (!entry) { if (errno) ok = NO; break; }
        if (!strcmp(entry->d_name, ".") || !strcmp(entry->d_name, "..")) continue;
        if (++count > 128) { ok = NO; break; }
        NSString *name = [NSString stringWithUTF8String:entry->d_name];
        BOOL index = [name isEqualToString:wechattextreplace_storeIndex];
        struct stat info;
        if ((!index && !wechattextreplace_storeUUID(name)) ||
            !wechattextreplace_storeRegular(root, name, &info)) { ok = NO; break; }
        if ((uint64_t)info.st_size > (index ? wechattextreplace_storeIndexLimit : wechattextreplace_storeInputLimit)) {
            closedir(directory);
            return wechattextreplace_storeFail(error, WeChatTextReplaceMediaStoreErrorInputLimit,
                                               @"媒体文件超过 8 MiB 或索引大小限制。");
        }
        if ((uint64_t)info.st_size > wechattextreplace_storeDiskLimit - total) {
            closedir(directory);
            return wechattextreplace_storeFail(error, WeChatTextReplaceMediaStoreErrorByteLimit,
                                               @"本地媒体总磁盘限额为 64 MiB（含事务临时文件）。");
        }
        total += (NSUInteger)info.st_size;
    }
    closedir(directory);
    if (!ok) return wechattextreplace_storeFail(error, WeChatTextReplaceMediaStoreErrorUnsafePath,
        @"媒体目录含不安全文件，或超过 128 个目录项的安全扫描限制。");
    *bytes = total;
    return YES;
}

static NSMutableDictionary *wechattextreplace_storeLoad(int root, NSError **error) {
    struct stat info;
    if (fstatat(root, wechattextreplace_storeIndex.UTF8String, &info, AT_SYMLINK_NOFOLLOW)) {
        if (errno == ENOENT) return [NSMutableDictionary dictionary];
        wechattextreplace_storeFail(error, WeChatTextReplaceMediaStoreErrorIO, @"无法读取媒体索引。");
        return nil;
    }
    NSData *data = wechattextreplace_storeRead(root, wechattextreplace_storeIndex,
                                              wechattextreplace_storeIndexLimit, error);
    if (!data) return nil;
    id value = [NSPropertyListSerialization propertyListWithData:data options:NSPropertyListImmutable
                                                         format:NULL error:NULL];
    if (![value isKindOfClass:NSDictionary.class]) {
        wechattextreplace_storeFail(error, WeChatTextReplaceMediaStoreErrorInvalidManifest, @"媒体索引类型无效。");
        return nil;
    }
    NSDictionary *index = value;
    if (index.count > 32) {
        wechattextreplace_storeFail(error, WeChatTextReplaceMediaStoreErrorEntryLimit, @"本地媒体最多保存 32 条映射。");
        return nil;
    }
    NSMutableSet *names = [NSMutableSet set];
    for (id key in index) {
        id name = index[key];
        if (!wechattextreplace_storeDigest(key) || !wechattextreplace_storeUUID(name) ||
            [names containsObject:name] || !wechattextreplace_storeRegular(root, name, &info) ||
            info.st_size == 0 || (uint64_t)info.st_size > wechattextreplace_storeInputLimit) {
            wechattextreplace_storeFail(error, WeChatTextReplaceMediaStoreErrorInvalidManifest,
                                       @"媒体索引含无效键、文件名、文件类型或大小。");
            return nil;
        }
        [names addObject:name];
    }
    return [index mutableCopy];
}

static void wechattextreplace_storeUnlink(int root, NSString *name) {
    struct stat info;
    if (wechattextreplace_storeUUID(name) && wechattextreplace_storeRegular(root, name, &info))
        (void)unlinkat(root, name.fileSystemRepresentation, 0);
}

static NSString *wechattextreplace_storeStage(int root, NSData *data, NSError **error) {
    NSString *name = [NSUUID.UUID.UUIDString stringByAppendingString:@".bin"];
    int fd = openat(root, name.fileSystemRepresentation,
                    O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (fd < 0) {
        wechattextreplace_storeFail(error, WeChatTextReplaceMediaStoreErrorIO, @"无法创建媒体事务文件；旧映射未更改。");
        return nil;
    }
    NSUInteger written = 0;
    BOOL ok = YES;
    while (written < data.length) {
        ssize_t count = write(fd, (const uint8_t *)data.bytes + written, data.length - written);
        if (count < 0 && errno == EINTR) continue;
        if (count <= 0) { ok = NO; break; }
        written += (NSUInteger)count;
    }
    if (ok && fsync(fd)) ok = NO;
    if (close(fd)) ok = NO;
    if (!ok) {
        wechattextreplace_storeUnlink(root, name);
        wechattextreplace_storeFail(error, WeChatTextReplaceMediaStoreErrorIO, @"媒体写入失败；旧映射未更改。");
        return nil;
    }
    return name;
}

static BOOL wechattextreplace_storeCommit(int root, NSData *index, BOOL *durable, NSError **error) {
    *durable = NO;
    NSString *stage = wechattextreplace_storeStage(root, index, error);
    if (!stage) return NO;
    struct stat info;
    int result = fstatat(root, wechattextreplace_storeIndex.UTF8String, &info, AT_SYMLINK_NOFOLLOW);
    BOOL safe = result == 0 ? (S_ISREG(info.st_mode) && info.st_nlink == 1) : errno == ENOENT;
    if (!safe || renameat(root, stage.fileSystemRepresentation, root, wechattextreplace_storeIndex.UTF8String)) {
        wechattextreplace_storeUnlink(root, stage);
        return wechattextreplace_storeFail(error, WeChatTextReplaceMediaStoreErrorIO,
                                           @"媒体索引提交失败；旧映射未更改。");
    }
    // Rename is the commit point. Never report failure after this point. If the
    // directory flush fails, preserve the old media as well: a crash may expose
    // either index. GC failures leave bounded/accounted orphans, not lost data.
    *durable = fsync(root) == 0;
    return YES;
}

@interface WeChatTextReplaceMediaStore () {
    NSString *_wechattextreplace_directory;
    dev_t _wechattextreplace_device;
    ino_t _wechattextreplace_inode;
}
- (int)wechattextreplace_openDirectory:(NSError **)wechattextreplace_error;
@end

@implementation WeChatTextReplaceMediaStore
+ (instancetype)wechattextreplace_sharedStore {
    static WeChatTextReplaceMediaStore *wechattextreplace_shared;
    static dispatch_once_t wechattextreplace_once;
    dispatch_once(&wechattextreplace_once, ^{
        // Only the OS-provided sandbox anchor is canonicalized (/var -> /private/var).
        // No caller-controlled root, Library child, or store child is ever resolved.
        char canonical[PATH_MAX];
        if (realpath(NSHomeDirectory().fileSystemRepresentation, canonical)) {
            NSString *home = [NSString stringWithUTF8String:canonical];
            NSURL *root = [NSURL fileURLWithPath:[home stringByAppendingPathComponent:
                @"Library/Application Support/com.minis.wechattextreplace/media06"] isDirectory:YES];
            wechattextreplace_shared = [[self alloc] wechattextreplace_initWithDirectory:root];
        }
    });
    return wechattextreplace_shared;
}

- (instancetype)wechattextreplace_initWithDirectory:(NSURL *)root {
    self = [super init];
    if (!self) return nil;
    if (![root isKindOfClass:NSURL.class] || !root.isFileURL || root.host.length ||
        root.query.length || root.fragment.length) return nil;
    NSString *path = root.path;
    // NSURL's isDirectory:YES canonicalizes file URLs with a trailing slash.
    // Remove only terminal separators; interior empty, dot and dot-dot components
    // are still rejected below without resolving any caller-controlled symlink.
    while (path.length > 1 && [path hasSuffix:@"/"]) {
        path = [path substringToIndex:path.length - 1];
    }
    if (!path.length || ![path hasPrefix:@"/"] || path.length >= PATH_MAX ||
        [path rangeOfString:[NSString stringWithFormat:@"%C", (unichar)0]].location != NSNotFound) return nil;
    NSArray *parts = [path componentsSeparatedByString:@"/"];
    if (parts.count < 2) return nil;
    for (NSUInteger i = 1; i < parts.count; i++) {
        NSString *part = parts[i];
        if (!part.length || [part isEqualToString:@"."] || [part isEqualToString:@".."] ||
            !part.fileSystemRepresentation || strlen(part.fileSystemRepresentation) > NAME_MAX) return nil;
    }
    @synchronized (WeChatTextReplaceMediaStore.class) {
        int fd = wechattextreplace_storeOpenRoot(path, YES);
        struct stat info;
        if (fd < 0) return nil;
        BOOL ok = fstat(fd, &info) == 0 && S_ISDIR(info.st_mode);
        close(fd);
        if (!ok) return nil;
        _wechattextreplace_directory = [path copy];
        _wechattextreplace_device = info.st_dev;
        _wechattextreplace_inode = info.st_ino;
    }
    return self;
}

- (int)wechattextreplace_openDirectory:(NSError **)error {
    int fd = wechattextreplace_storeOpenRoot(_wechattextreplace_directory, NO);
    struct stat info;
    if (fd < 0 || fstat(fd, &info) || info.st_dev != _wechattextreplace_device ||
        info.st_ino != _wechattextreplace_inode) {
        if (fd >= 0) close(fd);
        wechattextreplace_storeFail(error, WeChatTextReplaceMediaStoreErrorUnsafePath,
                                   @"媒体目录无效、已替换或含符号链接。");
        return -1;
    }
    return fd;
}

- (BOOL)wechattextreplace_saveData:(NSData *)data forKey:(NSString *)key error:(NSError **)error {
    if (error) *error = nil;
    NSString *digest = wechattextreplace_storeHash(key, error);
    if (!digest) return NO;
    if (![data isKindOfClass:NSData.class] || !data.length)
        return wechattextreplace_storeFail(error, WeChatTextReplaceMediaStoreErrorInvalidArgument, @"媒体数据为空。");
    if (data.length > wechattextreplace_storeInputLimit)
        return wechattextreplace_storeFail(error, WeChatTextReplaceMediaStoreErrorInputLimit, @"原始媒体不能超过 8 MiB。");
    NSData *snapshot = [data copy];
    @synchronized (WeChatTextReplaceMediaStore.class) {
        NSError *decoderError = nil;
        BOOL valid = NO;
        @autoreleasepool {
            valid = [WeChatTextReplaceMediaDecoder wechattextreplace_decodeData:snapshot error:&decoderError] != nil;
        }
        if (!valid) {
            if (error) *error = decoderError;
            return NO;
        }
        int fd = [self wechattextreplace_openDirectory:error];
        if (fd < 0) return NO;
        BOOL ok = NO;
        NSString *created = nil;
        do {
            NSUInteger bytes = 0;
            if (!wechattextreplace_storeUsage(fd, &bytes, error)) break;
            NSMutableDictionary *index = wechattextreplace_storeLoad(fd, error);
            if (!index) break;
            NSString *old = index[digest];
            if (!old && index.count >= 32) {
                wechattextreplace_storeFail(error, WeChatTextReplaceMediaStoreErrorEntryLimit,
                                           @"本地媒体最多保存 32 条映射；请先删除一条。");
                break;
            }
            NSString *name = [NSUUID.UUID.UUIDString stringByAppendingString:@".bin"];
            index[digest] = name;
            NSData *encoded = [NSPropertyListSerialization dataWithPropertyList:index
                format:NSPropertyListBinaryFormat_v1_0 options:0 error:error];
            if (!encoded) break;
            // Include the old mapping, new media, and both indexes during the transaction.
            // Reserve a bounded index allowance so normal deletes can always be committed.
            NSUInteger available = wechattextreplace_storeDiskLimit - bytes;
            if (snapshot.length > available || encoded.length > available - snapshot.length ||
                wechattextreplace_storeIndexLimit > available - snapshot.length - encoded.length) {
                wechattextreplace_storeFail(error, WeChatTextReplaceMediaStoreErrorByteLimit,
                                           @"本地媒体总磁盘限额为 64 MiB（含原子替换临时空间）。");
                break;
            }
            created = wechattextreplace_storeStage(fd, snapshot, error);
            if (!created) break;
            if (renameatx_np(fd, created.fileSystemRepresentation, fd, name.fileSystemRepresentation, RENAME_EXCL)) {
                wechattextreplace_storeFail(error, WeChatTextReplaceMediaStoreErrorIO, @"媒体文件原子发布失败；旧映射未更改。");
                break;
            }
            created = name;
            // Flush the media directory entry before publishing its index reference.
            if (fsync(fd)) {
                wechattextreplace_storeFail(error, WeChatTextReplaceMediaStoreErrorIO, @"媒体目录同步失败；旧映射未更改。");
                break;
            }
            BOOL durable = NO;
            if (!wechattextreplace_storeCommit(fd, encoded, &durable, error)) break;
            ok = YES;
            if (durable && old) wechattextreplace_storeUnlink(fd, old);
        } while (NO);
        if (!ok && created) wechattextreplace_storeUnlink(fd, created);
        close(fd);
        return ok;
    }
}

- (NSData *)wechattextreplace_dataForKey:(NSString *)key {
    NSString *digest = wechattextreplace_storeHash(key, NULL);
    if (!digest) return nil;
    @synchronized (WeChatTextReplaceMediaStore.class) {
        int fd = [self wechattextreplace_openDirectory:NULL];
        if (fd < 0) return nil;
        NSUInteger bytes = 0;
        NSDictionary *index = wechattextreplace_storeUsage(fd, &bytes, NULL)
            ? wechattextreplace_storeLoad(fd, NULL) : nil;
        NSString *name = index[digest];
        NSData *data = name ? wechattextreplace_storeRead(fd, name, wechattextreplace_storeInputLimit, NULL) : nil;
        close(fd);
        return data;
    }
}

- (BOOL)wechattextreplace_removeForKey:(NSString *)key error:(NSError **)error {
    if (error) *error = nil;
    NSString *digest = wechattextreplace_storeHash(key, error);
    if (!digest) return NO;
    @synchronized (WeChatTextReplaceMediaStore.class) {
        int fd = [self wechattextreplace_openDirectory:error];
        if (fd < 0) return NO;
        BOOL ok = NO;
        do {
            NSUInteger bytes = 0;
            if (!wechattextreplace_storeUsage(fd, &bytes, error)) break;
            NSMutableDictionary *index = wechattextreplace_storeLoad(fd, error);
            if (!index) break;
            NSString *old = index[digest];
            if (!old) { ok = YES; break; }
            [index removeObjectForKey:digest];
            NSData *encoded = [NSPropertyListSerialization dataWithPropertyList:index
                format:NSPropertyListBinaryFormat_v1_0 options:0 error:error];
            if (!encoded) break;
            if (encoded.length > wechattextreplace_storeDiskLimit - bytes) {
                wechattextreplace_storeFail(error, WeChatTextReplaceMediaStoreErrorByteLimit,
                                           @"本地媒体总磁盘限额为 64 MiB；没有索引事务空间。");
                break;
            }
            BOOL durable = NO;
            if (!wechattextreplace_storeCommit(fd, encoded, &durable, error)) break;
            ok = YES;
            if (durable) wechattextreplace_storeUnlink(fd, old);
        } while (NO);
        close(fd);
        return ok;
    }
}
@end
