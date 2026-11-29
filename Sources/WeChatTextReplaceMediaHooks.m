#import "WeChatTextReplaceMediaHooks.h"
#import "WeChatTextReplaceMediaDecoder.h"
#import "WeChatTextReplaceMediaOverlay.h"
#import "WeChatTextReplaceMediaStore.h"
#import "WeChatTextReplaceStore.h"
#import "WeChatTextReplaceHooks.h"
#import <PhotosUI/PhotosUI.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <objc/runtime.h>
#import <dispatch/dispatch.h>
#include <stdlib.h>
#include <string.h>

static NSString *const wechattextreplace_imageCellClassName = @"ImageMessageCellView";
static NSString *const wechattextreplace_emoticonCellClassName = @"EmoticonMessageCellView";
static NSString *const wechattextreplace_menuItemClassName = @"MMMenuItem";
static char wechattextreplace_mediaOverlayKey;
static char wechattextreplace_mediaMessageAssociationKey;
static char wechattextreplace_mediaPendingKey;
static char wechattextreplace_mediaMenuProxyKey;
static IMP wechattextreplace_originalFilteredMenuItems = NULL;
static IMP wechattextreplace_originalImageLayout = NULL;
static IMP wechattextreplace_originalEmoticonLayout = NULL;
static IMP wechattextreplace_originalImageReuse = NULL;
static IMP wechattextreplace_originalEmoticonReuse = NULL;
static dispatch_once_t wechattextreplace_mediaObserversOnce;
static NSMutableSet<NSString *> *wechattextreplace_mediaInstalledHooks;
static NSHashTable<UIView *> *wechattextreplace_visibleMediaCells;
static dispatch_queue_t wechattextreplace_mediaQueue;

static BOOL wechattextreplace_mediaMethodMatches(Method method, const char *returnType,
                                                   const char *const *argumentTypes, unsigned int count) {
    if (!method || method_getNumberOfArguments(method) != count) return NO;
    char *result = method_copyReturnType(method);
    BOOL matches = result && strcmp(result, returnType) == 0;
    free(result);
    for (unsigned int index = 0; matches && index < count; index++) {
        if (!argumentTypes[index]) continue;
        char *argument = method_copyArgumentType(method, index);
        matches = argument && strcmp(argument, argumentTypes[index]) == 0;
        free(argument);
    }
    return matches;
}

static BOOL wechattextreplace_mediaDirectMethod(Class cls, SEL selector, Method *output) {
    if (!cls || !selector) return NO;
    unsigned int count = 0;
    Method *methods = class_copyMethodList(cls, &count);
    BOOL found = NO;
    for (unsigned int index = 0; index < count; index++) {
        if (method_getName(methods[index]) == selector) {
            if (output) *output = methods[index];
            found = YES;
            break;
        }
    }
    free(methods);
    return found;
}

static id wechattextreplace_mediaObjectGetter(id object, NSString *name) {
    if (!object || !name.length) return nil;
    SEL selector = NSSelectorFromString(name);
    Method method = class_getInstanceMethod(object_getClass(object), selector);
    const char *arguments[] = {NULL, @encode(SEL)};
    if (!wechattextreplace_mediaMethodMatches(method, @encode(id), arguments, 2)) return nil;
    NSMethodSignature *signature = [NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(method)];
    if (!signature) return nil;
    NSInvocation *invocation = [NSInvocation invocationWithMethodSignature:signature];
    invocation.target = object;
    invocation.selector = selector;
    [invocation invoke];
    __unsafe_unretained id value = nil;
    [invocation getReturnValue:&value];
    return value;
}

static BOOL wechattextreplace_mediaUIntGetter(id object, NSString *name, uint32_t *result) {
    if (!object || !result) return NO;
    SEL selector = NSSelectorFromString(name);
    Method method = class_getInstanceMethod(object_getClass(object), selector);
    const char *arguments[] = {NULL, @encode(SEL)};
    if (!wechattextreplace_mediaMethodMatches(method, @encode(unsigned int), arguments, 2)) return NO;
    NSMethodSignature *signature = [NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(method)];
    if (!signature) return NO;
    NSInvocation *invocation = [NSInvocation invocationWithMethodSignature:signature];
    invocation.target = object;
    invocation.selector = selector;
    [invocation invoke];
    unsigned int value = 0;
    [invocation getReturnValue:&value];
    *result = value;
    return value != 0;
}

static BOOL wechattextreplace_mediaCellMatches(id cell) {
    Class image = NSClassFromString(wechattextreplace_imageCellClassName);
    Class emoticon = NSClassFromString(wechattextreplace_emoticonCellClassName);
    return (image && [cell isKindOfClass:image]) || (emoticon && [cell isKindOfClass:emoticon]);
}

static NSString *wechattextreplace_mediaMessageKey(UIView *cell) {
    if (!wechattextreplace_mediaCellMatches(cell)) return nil;
    id model = wechattextreplace_mediaObjectGetter(cell, @"viewModel");
    id wrap = wechattextreplace_mediaObjectGetter(model, @"messageWrap");
    id from = wechattextreplace_mediaObjectGetter(wrap, @"m_nsFromUsr");
    id to = wechattextreplace_mediaObjectGetter(wrap, @"m_nsToUsr");
    uint32_t localID = 0;
    if (![from isKindOfClass:NSString.class] || ![to isKindOfClass:NSString.class] ||
        ![from length] || ![to length] || [from length] > 512 || [to length] > 512 ||
        !wechattextreplace_mediaUIntGetter(wrap, @"m_uiMesLocalID", &localID)) return nil;
    return [NSString stringWithFormat:@"%@|%@|%@|%u", NSBundle.mainBundle.bundleIdentifier ?: @"unknown",
            (NSString *)from, (NSString *)to, localID];
}

static UIView *wechattextreplace_mediaHostView(UIView *cell) {
    Class emoticonClass = NSClassFromString(wechattextreplace_emoticonCellClassName);
    NSString *ivarName = emoticonClass && [cell isKindOfClass:emoticonClass] ? @"m_emoticonView" : @"m_imageView";
    Ivar ivar = class_getInstanceVariable(object_getClass(cell), ivarName.UTF8String);
    const char *encoding = ivar ? ivar_getTypeEncoding(ivar) : NULL;
    if (!encoding || encoding[0] != '@') return nil;
    id host = object_getIvar(cell, ivar);
    return [host isKindOfClass:UIView.class] ? host : nil;
}

static void wechattextreplace_clearMediaOverlay(UIView *cell);
static void wechattextreplace_refreshMediaCell(UIView *cell);

@interface WeChatTextReplaceMediaMenuProxy : NSObject
@property (nonatomic, weak) UIView *wechattextreplace_cell;
@property (nonatomic, copy) NSString *wechattextreplace_messageKey;
- (void)wechattextreplace_replaceMedia:(id)sender;
@end

@interface WeChatTextReplaceMediaPickerCoordinator : NSObject <PHPickerViewControllerDelegate>
@property (nonatomic, weak) UIView *wechattextreplace_pendingCell;
@property (nonatomic, copy) NSString *wechattextreplace_pendingKey;
@property (nonatomic, assign) BOOL wechattextreplace_isPresenting;
+ (instancetype)wechattextreplace_sharedCoordinator;
- (void)wechattextreplace_beginPickingForCell:(UIView *)cell messageKey:(NSString *)messageKey;
@end

@implementation WeChatTextReplaceMediaMenuProxy
- (void)wechattextreplace_replaceMedia:(id)sender {
    (void)sender;
    if (![[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_mediaEnabled]) return;
    UIView *cell = self.wechattextreplace_cell;
    NSString *currentKey = wechattextreplace_mediaMessageKey(cell);
    if (!cell || ![currentKey isEqualToString:self.wechattextreplace_messageKey]) return;
    [[WeChatTextReplaceMediaPickerCoordinator wechattextreplace_sharedCoordinator]
        wechattextreplace_beginPickingForCell:cell messageKey:currentKey];
}
@end

@implementation WeChatTextReplaceMediaPickerCoordinator
+ (instancetype)wechattextreplace_sharedCoordinator {
    static WeChatTextReplaceMediaPickerCoordinator *coordinator;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ coordinator = [[self alloc] init]; });
    return coordinator;
}

- (UIViewController *)wechattextreplace_presenterForCell:(UIView *)cell {
    for (UIResponder *responder = cell; responder; responder = responder.nextResponder) {
        if (![responder isKindOfClass:UIViewController.class]) continue;
        UIViewController *controller = (UIViewController *)responder;
        while (controller.presentedViewController && !controller.presentedViewController.isBeingDismissed)
            controller = controller.presentedViewController;
        return controller;
    }
    return nil;
}

- (void)wechattextreplace_beginPickingForCell:(UIView *)cell messageKey:(NSString *)messageKey {
    if (![NSThread isMainThread] || self.wechattextreplace_isPresenting || !cell ||
        ![[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_mediaEnabled]) return;
    UIViewController *presenter = [self wechattextreplace_presenterForCell:cell];
    if (!presenter || presenter.presentedViewController || !messageKey.length) return;
    self.wechattextreplace_pendingCell = cell;
    self.wechattextreplace_pendingKey = [messageKey copy];
    if (@available(iOS 14.0, *)) {
        PHPickerConfiguration *configuration = [[PHPickerConfiguration alloc] init];
        configuration.selectionLimit = 1;
        configuration.filter = [PHPickerFilter imagesFilter];
        PHPickerViewController *picker = [[PHPickerViewController alloc] initWithConfiguration:configuration];
        picker.delegate = self;
        self.wechattextreplace_isPresenting = YES;
        wechattextreplace_markInternalView(picker.view);
        [presenter presentViewController:picker animated:YES completion:nil];
    }
}

- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results API_AVAILABLE(ios(14.0)) {
    [picker dismissViewControllerAnimated:YES completion:nil];
    PHPickerResult *result = results.firstObject;
    UIView *cell = self.wechattextreplace_pendingCell;
    NSString *messageKey = self.wechattextreplace_pendingKey;
    self.wechattextreplace_pendingCell = nil;
    self.wechattextreplace_pendingKey = nil;
    self.wechattextreplace_isPresenting = NO;
    if (!result || !cell || ![wechattextreplace_mediaMessageKey(cell) isEqualToString:messageKey] ||
        ![[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_mediaEnabled]) return;

    NSItemProvider *provider = result.itemProvider;
    NSString *typeIdentifier = [provider hasItemConformingToTypeIdentifier:UTTypeGIF.identifier]
        ? UTTypeGIF.identifier : UTTypeImage.identifier;
    if (![provider hasItemConformingToTypeIdentifier:typeIdentifier]) return;
    __weak WeChatTextReplaceMediaPickerCoordinator *weakSelf = self;
    [provider loadFileRepresentationForTypeIdentifier:typeIdentifier completionHandler:^(NSURL *url, NSError *loadError) {
        if (loadError || !url.isFileURL) return;
        NSNumber *size = nil;
        [url getResourceValue:&size forKey:NSURLFileSizeKey error:nil];
        if (size.unsignedLongLongValue == 0 || size.unsignedLongLongValue > 8 * 1024 * 1024) return;
        // PHPicker's temporary URL is copied synchronously inside the provider callback.
        NSData *mediaData = [NSData dataWithContentsOfURL:url options:NSDataReadingMappedIfSafe error:nil];
        if (!mediaData.length || mediaData.length > 8 * 1024 * 1024) return;
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            NSError *saveError = nil;
            BOOL saved = [[WeChatTextReplaceMediaStore wechattextreplace_sharedStore]
                          wechattextreplace_saveData:mediaData forKey:messageKey error:&saveError];
            dispatch_async(dispatch_get_main_queue(), ^{
                WeChatTextReplaceMediaPickerCoordinator *coordinator = weakSelf;
                if (!saved || !coordinator || ![wechattextreplace_mediaMessageKey(cell) isEqualToString:messageKey]) return;
                wechattextreplace_refreshMediaCell(cell);
            });
        });
    }];
}
@end

static void wechattextreplace_clearMediaOverlay(UIView *cell) {
    WeChatTextReplaceMediaOverlayView *overlay = objc_getAssociatedObject(cell, &wechattextreplace_mediaOverlayKey);
    [overlay wechattextreplace_clear];
    [overlay removeFromSuperview];
    objc_setAssociatedObject(cell, &wechattextreplace_mediaOverlayKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(cell, &wechattextreplace_mediaMessageAssociationKey, nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
    objc_setAssociatedObject(cell, &wechattextreplace_mediaPendingKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void wechattextreplace_refreshMediaCell(UIView *cell) {
    if (![NSThread isMainThread]) {
        __weak UIView *weakCell = cell;
        dispatch_async(dispatch_get_main_queue(), ^{ wechattextreplace_refreshMediaCell(weakCell); });
        return;
    }
    if (!wechattextreplace_mediaCellMatches(cell)) return;
    [wechattextreplace_visibleMediaCells addObject:cell];
    WeChatTextReplaceStore *settings = [WeChatTextReplaceStore wechattextreplace_sharedStore];
    if (![settings wechattextreplace_mediaEnabled]) {
        wechattextreplace_clearMediaOverlay(cell);
        return;
    }
    NSString *messageKey = wechattextreplace_mediaMessageKey(cell);
    UIView *host = wechattextreplace_mediaHostView(cell);
    if (!messageKey.length || !host) {
        wechattextreplace_clearMediaOverlay(cell);
        return;
    }
    NSString *oldKey = objc_getAssociatedObject(cell, &wechattextreplace_mediaMessageAssociationKey);
    if (![oldKey isEqualToString:messageKey]) wechattextreplace_clearMediaOverlay(cell);
    objc_setAssociatedObject(cell, &wechattextreplace_mediaMessageAssociationKey, messageKey, OBJC_ASSOCIATION_COPY_NONATOMIC);
    WeChatTextReplaceMediaOverlayView *visibleOverlay = objc_getAssociatedObject(cell, &wechattextreplace_mediaOverlayKey);
    if ([visibleOverlay.wechattextreplace_messageKey isEqualToString:messageKey] && visibleOverlay.superview == host) return;
    NSString *pendingKey = objc_getAssociatedObject(cell, &wechattextreplace_mediaPendingKey);
    if ([pendingKey isEqualToString:messageKey]) return;
    objc_setAssociatedObject(cell, &wechattextreplace_mediaPendingKey, messageKey, OBJC_ASSOCIATION_COPY_NONATOMIC);
    dispatch_async(wechattextreplace_mediaQueue, ^{
        NSData *data = [[WeChatTextReplaceMediaStore wechattextreplace_sharedStore]
                        wechattextreplace_dataForKey:messageKey];
        NSError *decodeError = nil;
        WeChatTextReplaceDecodedMedia *decoded = data
            ? [WeChatTextReplaceMediaDecoder wechattextreplace_decodeData:data error:&decodeError] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            NSString *current = objc_getAssociatedObject(cell, &wechattextreplace_mediaMessageAssociationKey);
            NSString *pending = objc_getAssociatedObject(cell, &wechattextreplace_mediaPendingKey);
            if (![current isEqualToString:messageKey] || ![pending isEqualToString:messageKey]) return;
            objc_setAssociatedObject(cell, &wechattextreplace_mediaPendingKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            if (!settings.wechattextreplace_mediaEnabled) {
                wechattextreplace_clearMediaOverlay(cell);
                return;
            }
            UIView *currentHost = wechattextreplace_mediaHostView(cell);
            if (![wechattextreplace_mediaMessageKey(cell) isEqualToString:messageKey] || !decoded || !currentHost) {
                wechattextreplace_clearMediaOverlay(cell);
                return;
            }
            WeChatTextReplaceMediaOverlayView *overlay = objc_getAssociatedObject(cell, &wechattextreplace_mediaOverlayKey);
            if (!overlay) {
                overlay = [[WeChatTextReplaceMediaOverlayView alloc] initWithFrame:currentHost.bounds];
                objc_setAssociatedObject(cell, &wechattextreplace_mediaOverlayKey, overlay, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            if (overlay.superview != currentHost) {
                [overlay removeFromSuperview];
                [currentHost addSubview:overlay];
            }
            overlay.frame = currentHost.bounds;
            overlay.layer.cornerRadius = currentHost.layer.cornerRadius;
            [overlay wechattextreplace_applyDecodedMedia:decoded messageKey:messageKey];
        });
    });
}

static BOOL wechattextreplace_mediaMenuAlreadyHasReplace(NSArray *items) {
    for (id item in items) {
        id title = [item isKindOfClass:UIMenuItem.class] ? ((UIMenuItem *)item).title : nil;
        if ([title isEqualToString:@"替换"]) return YES;
    }
    return NO;
}

static id wechattextreplace_createMediaMenuItem(UIView *cell, NSString *messageKey) {
    Class itemClass = NSClassFromString(@"MMMenuItem");
    SEL initSelector = NSSelectorFromString(@"initWithTitle:icon:target:action:");
    Method method = itemClass ? class_getInstanceMethod(itemClass, initSelector) : NULL;
    const char *arguments[] = {NULL, @encode(SEL), @encode(id), @encode(id), @encode(id), @encode(SEL)};
    if (!wechattextreplace_mediaMethodMatches(method, @encode(id), arguments, 6)) return nil;
    WeChatTextReplaceMediaMenuProxy *proxy = [[WeChatTextReplaceMediaMenuProxy alloc] init];
    proxy.wechattextreplace_cell = cell;
    proxy.wechattextreplace_messageKey = [messageKey copy];
    objc_setAssociatedObject(cell, &wechattextreplace_mediaMenuProxyKey, proxy, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSMethodSignature *signature = [NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(method)];
    if (!signature) return nil;
    id allocatedItem = [itemClass alloc];
    if (!allocatedItem) return nil;
    NSInvocation *invocation = [NSInvocation invocationWithMethodSignature:signature];
    invocation.target = allocatedItem;
    invocation.selector = initSelector;
    NSString *title = @"替换";
    UIImage *icon = [UIImage systemImageNamed:@"arrow.triangle.2.circlepath"];
    __unsafe_unretained id titleArgument = title, iconArgument = icon, targetArgument = proxy;
    SEL action = @selector(wechattextreplace_replaceMedia:);
    [invocation setArgument:&titleArgument atIndex:2];
    [invocation setArgument:&iconArgument atIndex:3];
    [invocation setArgument:&targetArgument atIndex:4];
    [invocation setArgument:&action atIndex:5];
    [invocation invoke];
    __unsafe_unretained id result = nil;
    [invocation getReturnValue:&result];
    return result ? CFBridgingRelease((__bridge CFTypeRef)result) : nil;
}

static NSArray *wechattextreplace_appendReplacementMenuItem(NSArray *items, UIView *cell) {
    if (![items isKindOfClass:NSArray.class] || !wechattextreplace_mediaCellMatches(cell) ||
        ![[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_mediaEnabled]) return items;
    NSString *key = wechattextreplace_mediaMessageKey(cell);
    if (!key.length || !wechattextreplace_mediaHostView(cell) || wechattextreplace_mediaMenuAlreadyHasReplace(items)) return items;
    id replacement = wechattextreplace_createMediaMenuItem(cell, key);
    if (!replacement) return items;
    NSMutableArray *result = [items mutableCopy];
    [result addObject:replacement];
    return [result copy];
}

static BOOL wechattextreplace_installDirectMediaSelector(Class cls, SEL selector, const char *returnType,
        const char *const *argumentTypes, unsigned int argumentCount, IMP replacement, IMP *originalSlot) {
    Method method = NULL;
    if (!wechattextreplace_mediaDirectMethod(cls, selector, &method) ||
        !wechattextreplace_mediaMethodMatches(method, returnType, argumentTypes, argumentCount)) return NO;
    IMP original = method_getImplementation(method);
    if (!original || !replacement) return NO;
    NSString *key = [NSString stringWithFormat:@"%@|%@", NSStringFromClass(cls), NSStringFromSelector(selector)];
    if ([wechattextreplace_mediaInstalledHooks containsObject:key]) return YES;
    IMP previous = method_setImplementation(method, replacement);
    if (previous != original) {
        if (previous) method_setImplementation(method, previous);
        return NO;
    }
    if (originalSlot) *originalSlot = original;
    [wechattextreplace_mediaInstalledHooks addObject:key];
    return YES;
}

static id wechattextreplace_hookFilteredMenuItems(id self, SEL cmd, id items) {
    NSArray *(*original)(id, SEL, NSArray *) = (NSArray *(*)(id, SEL, NSArray *))wechattextreplace_originalFilteredMenuItems;
    NSArray *filtered = original ? original(self, cmd, (NSArray *)items) : items;
    return wechattextreplace_appendReplacementMenuItem(filtered, [self isKindOfClass:UIView.class] ? self : nil);
}

static void wechattextreplace_hookImageLayout(id self, SEL cmd) {
    void (*original)(id, SEL) = (void (*)(id, SEL))wechattextreplace_originalImageLayout;
    if (original) original(self, cmd);
    wechattextreplace_refreshMediaCell([self isKindOfClass:UIView.class] ? self : nil);
}

static void wechattextreplace_hookEmoticonLayout(id self, SEL cmd) {
    void (*original)(id, SEL) = (void (*)(id, SEL))wechattextreplace_originalEmoticonLayout;
    if (original) original(self, cmd);
    wechattextreplace_refreshMediaCell([self isKindOfClass:UIView.class] ? self : nil);
}

static void wechattextreplace_hookImageReuse(id self, SEL cmd) {
    void (*original)(id, SEL) = (void (*)(id, SEL))wechattextreplace_originalImageReuse;
    wechattextreplace_clearMediaOverlay([self isKindOfClass:UIView.class] ? self : nil);
    if (original) original(self, cmd);
}

static void wechattextreplace_hookEmoticonReuse(id self, SEL cmd) {
    void (*original)(id, SEL) = (void (*)(id, SEL))wechattextreplace_originalEmoticonReuse;
    wechattextreplace_clearMediaOverlay([self isKindOfClass:UIView.class] ? self : nil);
    if (original) original(self, cmd);
}

static void wechattextreplace_clearVisibleMediaCells(void) {
    for (UIView *cell in wechattextreplace_visibleMediaCells.allObjects) {
        wechattextreplace_clearMediaOverlay(cell);
    }
}

static BOOL wechattextreplace_installMediaHooksOnMain(void) {
    if (![NSThread isMainThread]) return NO;
    if (!wechattextreplace_mediaInstalledHooks) {
        wechattextreplace_mediaInstalledHooks = [NSMutableSet set];
        wechattextreplace_visibleMediaCells = [NSHashTable weakObjectsHashTable];
        wechattextreplace_mediaQueue = dispatch_queue_create("com.minis.wechattextreplace.media-decoder",
                                                              DISPATCH_QUEUE_SERIAL);
    }
    dispatch_once(&wechattextreplace_mediaObserversOnce, ^{
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        [center addObserverForName:WeChatTextReplaceMediaEnabledDidChangeNotification object:nil
                             queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
            if ([[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_mediaEnabled]) {
                for (UIView *cell in wechattextreplace_visibleMediaCells.allObjects) wechattextreplace_refreshMediaCell(cell);
            } else wechattextreplace_clearVisibleMediaCells();
        }];
        for (NSNotificationName name in @[UIApplicationDidBecomeActiveNotification, UIWindowDidBecomeVisibleNotification]) {
            [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue
                usingBlock:^(__unused NSNotification *note) { (void)wechattextreplace_installMediaHooksOnMain(); }];
        }
    });

    Class baseCell = NSClassFromString(@"BaseMessageCellView");
    Class imageCell = NSClassFromString(wechattextreplace_imageCellClassName);
    Class emoticonCell = NSClassFromString(wechattextreplace_emoticonCellClassName);
    SEL filterSelector = NSSelectorFromString(@"filteredMenuItems:");
    const char *filterArguments[] = {NULL, @encode(SEL), @encode(id)};
    BOOL menuInstalled = wechattextreplace_installDirectMediaSelector(baseCell, filterSelector,
        @encode(id), filterArguments, 3, (IMP)wechattextreplace_hookFilteredMenuItems,
        &wechattextreplace_originalFilteredMenuItems);

    SEL layoutSelector = NSSelectorFromString(@"layoutContentView");
    const char *voidArguments[] = {NULL, @encode(SEL)};
    BOOL imageLayoutInstalled = wechattextreplace_installDirectMediaSelector(imageCell, layoutSelector,
        @encode(void), voidArguments, 2, (IMP)wechattextreplace_hookImageLayout,
        &wechattextreplace_originalImageLayout);
    BOOL emoticonLayoutInstalled = wechattextreplace_installDirectMediaSelector(emoticonCell, layoutSelector,
        @encode(void), voidArguments, 2, (IMP)wechattextreplace_hookEmoticonLayout,
        &wechattextreplace_originalEmoticonLayout);
    (void)wechattextreplace_installDirectMediaSelector(imageCell, NSSelectorFromString(@"prepareForReuse"),
        @encode(void), voidArguments, 2, (IMP)wechattextreplace_hookImageReuse, &wechattextreplace_originalImageReuse);
    (void)wechattextreplace_installDirectMediaSelector(emoticonCell, NSSelectorFromString(@"prepareForReuse"),
        @encode(void), voidArguments, 2, (IMP)wechattextreplace_hookEmoticonReuse, &wechattextreplace_originalEmoticonReuse);
    return menuInstalled && (imageLayoutInstalled || emoticonLayoutInstalled);
}

BOOL wechattextreplace_installMediaHooks(void) {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ (void)wechattextreplace_installMediaHooksOnMain(); });
        return YES;
    }
    return wechattextreplace_installMediaHooksOnMain();
}
