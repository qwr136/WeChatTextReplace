#import "WeChatTextReplaceStore.h"
#import <dispatch/dispatch.h>

NSNotificationName const WeChatTextReplaceLongPressAddEnabledDidChangeNotification = @"com.minis.wechattextreplace.long-press-add-enabled-changed";
NSNotificationName const WeChatTextReplaceLongPressDiagnosticEnabledDidChangeNotification = @"com.minis.wechattextreplace.long-press-diagnostic-enabled-changed";
static NSString * const wechattextreplace_longPressDiagnosticEnabledDefaultsKey = @"com.minis.wechattextreplace.long-press-diagnostic-enabled";
static NSString * const wechattextreplace_longPressAddEnabledDefaultsKey = @"com.minis.wechattextreplace.long-press-add-enabled";
static NSString * const wechattextreplace_longPressDiagnosticDefaultsKey = @"com.minis.wechattextreplace.long-press-diagnostic-stages";
static NSString * const wechattextreplace_rulesDefaultsKey = @"com.minis.wechattextreplace.rules";
static NSString * const wechattextreplace_quickAddEnabledDefaultsKey = @"com.minis.wechattextreplace.quick-add-enabled";
static NSUInteger const wechattextreplace_maximumRuleCount = 100;
static NSUInteger const wechattextreplace_maximumTermLength = 256;

@interface WeChatTextReplaceStore ()
@property (nonatomic, copy) NSArray<NSDictionary<NSString *, NSString *> *> *wechattextreplace_cachedRules;
// Both diagnostic preference fields are protected by @synchronized (self).
@property (nonatomic, assign) BOOL wechattextreplace_diagnosticPreferenceLoaded;
@property (nonatomic, assign) BOOL wechattextreplace_cachedDiagnosticEnabled;
@end

@implementation WeChatTextReplaceStore

+ (instancetype)wechattextreplace_sharedStore {
    static WeChatTextReplaceStore *store;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        store = [[self alloc] init];
    });
    return store;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        [self wechattextreplace_loadRules];
    }
    return self;
}

- (NSArray<NSDictionary<NSString *, NSString *> *> *)wechattextreplace_rules {
    @synchronized (self) {
        return [self.wechattextreplace_cachedRules copy] ?: @[];
    }
}

- (BOOL)wechattextreplace_saveRules:(NSArray<NSDictionary<NSString *, NSString *> *> *)rules {
    if (![rules isKindOfClass:NSArray.class] || rules.count > wechattextreplace_maximumRuleCount) {
        return NO;
    }

    NSMutableArray<NSDictionary<NSString *, NSString *> *> *normalized = [NSMutableArray array];
    NSMutableSet<NSString *> *sources = [NSMutableSet set];
    for (id candidate in rules) {
        if (![candidate isKindOfClass:NSDictionary.class]) {
            return NO;
        }
        id source = candidate[@"source"];
        id replacement = candidate[@"replacement"];
        if (![source isKindOfClass:NSString.class] || ![replacement isKindOfClass:NSString.class] ||
            [source length] == 0 || [source length] > wechattextreplace_maximumTermLength ||
            [replacement length] > wechattextreplace_maximumTermLength || [sources containsObject:source]) {
            return NO;
        }
        [sources addObject:source];
        [normalized addObject:@{@"source": [source copy], @"replacement": [replacement copy]}];
    }

    NSArray<NSDictionary<NSString *, NSString *> *> *snapshot = [normalized copy];
    @synchronized (self) {
        self.wechattextreplace_cachedRules = snapshot;
        [[NSUserDefaults standardUserDefaults] setObject:snapshot forKey:wechattextreplace_rulesDefaultsKey];
    }
    return YES;
}

- (void)wechattextreplace_loadRules {
    id stored = [[NSUserDefaults standardUserDefaults] objectForKey:wechattextreplace_rulesDefaultsKey];
    NSMutableArray<NSDictionary<NSString *, NSString *> *> *valid = [NSMutableArray array];
    NSMutableSet<NSString *> *sources = [NSMutableSet set];
    if ([stored isKindOfClass:NSArray.class]) {
        for (id candidate in stored) {
            if (valid.count >= wechattextreplace_maximumRuleCount) {
                break;
            }
            if (![candidate isKindOfClass:NSDictionary.class]) {
                continue;
            }
            id source = candidate[@"source"];
            id replacement = candidate[@"replacement"];
            if (![source isKindOfClass:NSString.class] || ![replacement isKindOfClass:NSString.class] ||
                [source length] == 0 || [source length] > wechattextreplace_maximumTermLength ||
                [replacement length] > wechattextreplace_maximumTermLength || [sources containsObject:source]) {
                continue;
            }
            [sources addObject:source];
            [valid addObject:@{@"source": [source copy], @"replacement": [replacement copy]}];
        }
    }
    self.wechattextreplace_cachedRules = [valid copy];
}

- (BOOL)wechattextreplace_quickAddEnabled {
    id value = [[NSUserDefaults standardUserDefaults] objectForKey:wechattextreplace_quickAddEnabledDefaultsKey];
    return value == nil ? YES : [value boolValue];
}

- (void)wechattextreplace_setQuickAddEnabled:(BOOL)enabled {
    [[NSUserDefaults standardUserDefaults] setBool:enabled forKey:wechattextreplace_quickAddEnabledDefaultsKey];
}

- (BOOL)wechattextreplace_longPressAddEnabled {
    id value = [[NSUserDefaults standardUserDefaults] objectForKey:wechattextreplace_longPressAddEnabledDefaultsKey];
    return [value isKindOfClass:NSNumber.class] && [value boolValue];
}

- (BOOL)wechattextreplace_longPressDiagnosticEnabled {
    @synchronized (self) {
        if (!self.wechattextreplace_diagnosticPreferenceLoaded) {
            id value = [NSUserDefaults.standardUserDefaults objectForKey:wechattextreplace_longPressDiagnosticEnabledDefaultsKey];
            self.wechattextreplace_cachedDiagnosticEnabled = [value isKindOfClass:NSNumber.class] && [value boolValue];
            self.wechattextreplace_diagnosticPreferenceLoaded = YES;
        }
        return self.wechattextreplace_cachedDiagnosticEnabled;
    }
}

- (void)wechattextreplace_setLongPressDiagnosticEnabled:(BOOL)enabled {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self wechattextreplace_setLongPressDiagnosticEnabled:enabled]; });
        return;
    }
    enabled = enabled ? YES : NO;
    BOOL previous;
    @synchronized (self) {
        previous = [self wechattextreplace_longPressDiagnosticEnabled];
        [NSUserDefaults.standardUserDefaults setBool:enabled forKey:wechattextreplace_longPressDiagnosticEnabledDefaultsKey];
        self.wechattextreplace_cachedDiagnosticEnabled = enabled;
    }
    if (previous != enabled) {
        [NSNotificationCenter.defaultCenter postNotificationName:WeChatTextReplaceLongPressDiagnosticEnabledDidChangeNotification object:self];
    }
}

- (void)wechattextreplace_recordLongPressDiagnosticStage:(NSString *)stage {
    if (![self wechattextreplace_longPressDiagnosticEnabled]) return;
    if (stage.length == 0 || stage.length > 224) return;
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    @synchronized (self) {
        // A disable may have run after the fast guard; never append after it completes.
        if (!self.wechattextreplace_cachedDiagnosticEnabled) return;
        id stored = [defaults objectForKey:wechattextreplace_longPressDiagnosticDefaultsKey];
        NSMutableArray<NSString *> *stages = [stored isKindOfClass:NSArray.class]
            ? [stored mutableCopy] : [NSMutableArray array];
        [stages addObject:[NSString stringWithFormat:@"%.3f %@", NSDate.date.timeIntervalSince1970, stage]];
        if (stages.count > 96) [stages removeObjectsInRange:NSMakeRange(0, stages.count - 96)];
        [defaults setObject:[stages copy] forKey:wechattextreplace_longPressDiagnosticDefaultsKey];
    }
}

- (NSArray<NSString *> *)wechattextreplace_longPressDiagnosticStages {
    id stored = [NSUserDefaults.standardUserDefaults objectForKey:wechattextreplace_longPressDiagnosticDefaultsKey];
    if (![stored isKindOfClass:NSArray.class]) return @[];
    NSMutableArray<NSString *> *stages = [NSMutableArray array];
    for (id item in stored) {
        if ([item isKindOfClass:NSString.class] && [item length] <= 256) [stages addObject:item];
    }
    return [stages copy];
}

- (void)wechattextreplace_setLongPressAddEnabled:(BOOL)enabled {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self wechattextreplace_setLongPressAddEnabled:enabled]; });
        return;
    }
    BOOL previous = [self wechattextreplace_longPressAddEnabled];
    [[NSUserDefaults standardUserDefaults] setBool:enabled forKey:wechattextreplace_longPressAddEnabledDefaultsKey];
    if (previous != enabled) {
        [[NSNotificationCenter defaultCenter] postNotificationName:WeChatTextReplaceLongPressAddEnabledDidChangeNotification object:self];
    }
}

@end
