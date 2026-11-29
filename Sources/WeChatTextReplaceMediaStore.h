#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
FOUNDATION_EXPORT NSErrorDomain const WeChatTextReplaceMediaStoreErrorDomain;
typedef NS_ERROR_ENUM(WeChatTextReplaceMediaStoreErrorDomain, WeChatTextReplaceMediaStoreError) {
    WeChatTextReplaceMediaStoreErrorInvalidArgument = 1,
    WeChatTextReplaceMediaStoreErrorUnsafePath,
    WeChatTextReplaceMediaStoreErrorInvalidManifest,
    WeChatTextReplaceMediaStoreErrorIO,
    WeChatTextReplaceMediaStoreErrorEntryLimit,
    WeChatTextReplaceMediaStoreErrorByteLimit,
    WeChatTextReplaceMediaStoreErrorInputLimit
};

/// Local-only, synchronous encoded-byte storage; call on a background serial queue.
/// Keys must already identify current user + conversation + local message ID.
/// Only SHA-256(key UTF-8) is persisted. All instances share an internal lock.
@interface WeChatTextReplaceMediaStore : NSObject
+ (nullable instancetype)wechattextreplace_sharedStore;
/// Rejects non-file URLs, traversal, symlinks (including ancestors), or a changed root.
/// Tests should pass a canonical temporary directory, not macOS's /var symlink.
- (nullable instancetype)wechattextreplace_initWithDirectory:(NSURL *)wechattextreplace_root
    __attribute__((objc_method_family(init)));
/// Validates with the production decoder, stores original bytes, never returns decoded frames.
/// Limits: 8 MiB/input, 32 mappings, 64 MiB including orphan and transaction files.
/// NO means no index commit: the previous mapping remains intact. Atomic index rename
/// is the commit point; later cleanup failures keep accounted orphan files, not errors.
/// Do not concurrently mutate mutable inputs while calling.
- (BOOL)wechattextreplace_saveData:(NSData *)wechattextreplace_data
                          forKey:(NSString *)wechattextreplace_key
                           error:(NSError * _Nullable * _Nullable)wechattextreplace_error;
- (nullable NSData *)wechattextreplace_dataForKey:(NSString *)wechattextreplace_key;
- (BOOL)wechattextreplace_removeForKey:(NSString *)wechattextreplace_key
                                error:(NSError * _Nullable * _Nullable)wechattextreplace_error;
- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;
@end
NS_ASSUME_NONNULL_END
