#import "WeChatTextReplaceRules.h"

NSString * const WeChatTextReplaceRuleSourceKey = @"source";
NSString * const WeChatTextReplaceRuleReplacementKey = @"replacement";

static NSArray<NSDictionary<NSString *, id> *> *wechattextreplace_matches(NSString *input,
                                                                          NSArray<NSDictionary<NSString *, id> *> *rules) {
    NSMutableArray<NSDictionary<NSString *, id> *> *matches = [NSMutableArray array];
    NSUInteger cursor = 0;

    while (cursor < input.length) {
        NSString *bestSource = nil;
        NSString *bestReplacement = nil;
        NSUInteger bestLength = 0;

        for (id candidate in rules) {
            if (![candidate isKindOfClass:NSDictionary.class]) {
                continue;
            }
            id sourceValue = candidate[WeChatTextReplaceRuleSourceKey];
            id replacementValue = candidate[WeChatTextReplaceRuleReplacementKey];
            if (![sourceValue isKindOfClass:NSString.class] ||
                ![replacementValue isKindOfClass:NSString.class]) {
                continue;
            }

            NSString *source = sourceValue;
            NSUInteger length = source.length;
            if (length == 0 || length <= bestLength || cursor + length > input.length) {
                continue;
            }

            NSRange candidateRange = NSMakeRange(cursor, length);
            NSRange composedRange = [input rangeOfComposedCharacterSequencesForRange:candidateRange];
            if (!NSEqualRanges(candidateRange, composedRange) ||
                [input compare:source options:NSLiteralSearch range:candidateRange] != NSOrderedSame) {
                continue;
            }
            bestSource = source;
            bestReplacement = replacementValue;
            bestLength = length;
        }

        if (bestSource != nil) {
            [matches addObject:@{ @"range": [NSValue valueWithRange:NSMakeRange(cursor, bestLength)],
                                  WeChatTextReplaceRuleSourceKey: bestSource,
                                  WeChatTextReplaceRuleReplacementKey: bestReplacement }];
            cursor += bestLength;
        } else {
            NSRange composedRange = [input rangeOfComposedCharacterSequenceAtIndex:cursor];
            cursor = NSMaxRange(composedRange);
        }
    }
    return matches;
}

@implementation WeChatTextReplaceRules

+ (NSArray<NSDictionary<NSString *, NSString *> *> *)wechattextreplace_matchedRulesForString:(NSString *)input
                                                                                         rules:(NSArray<NSDictionary<NSString *, id> *> *)rules {
    if (input.length == 0 || rules.count == 0) return @[];
    NSMutableArray<NSDictionary<NSString *, NSString *> *> *result = [NSMutableArray array];
    NSMutableSet<NSString *> *seenSources = [NSMutableSet set];
    for (NSDictionary<NSString *, id> *match in wechattextreplace_matches(input, rules)) {
        NSString *source = match[WeChatTextReplaceRuleSourceKey];
        NSString *replacement = match[WeChatTextReplaceRuleReplacementKey];
        if (source.length == 0 || replacement == nil || [seenSources containsObject:source]) continue;
        [seenSources addObject:source];
        [result addObject:@{WeChatTextReplaceRuleSourceKey: source,
                            WeChatTextReplaceRuleReplacementKey: replacement}];
    }
    return [result copy];
}

+ (NSString *)wechattextreplace_replacingString:(NSString *)input
                                           rules:(NSArray<NSDictionary<NSString *, id> *> *)rules {
    if (input == nil || rules.count == 0 || input.length == 0) {
        return input;
    }

    NSArray<NSDictionary<NSString *, id> *> *matches = wechattextreplace_matches(input, rules);
    if (matches.count == 0) {
        return input;
    }

    NSMutableString *result = [NSMutableString stringWithCapacity:input.length];
    NSUInteger cursor = 0;
    for (NSDictionary<NSString *, id> *match in matches) {
        NSRange range = [match[@"range"] rangeValue];
        if (range.location > cursor) {
            [result appendString:[input substringWithRange:NSMakeRange(cursor, range.location - cursor)]];
        }
        [result appendString:match[@"replacement"]];
        cursor = NSMaxRange(range);
    }
    if (cursor < input.length) {
        [result appendString:[input substringFromIndex:cursor]];
    }
    return result;
}

+ (NSAttributedString *)wechattextreplace_replacingAttributedString:(NSAttributedString *)input
                                                              rules:(NSArray<NSDictionary<NSString *, id> *> *)rules {
    if (input == nil || rules.count == 0 || input.length == 0) {
        return input;
    }

    NSArray<NSDictionary<NSString *, id> *> *matches = wechattextreplace_matches(input.string, rules);
    if (matches.count == 0) {
        return input;
    }

    NSMutableAttributedString *result = [input mutableCopy];
    for (NSDictionary<NSString *, id> *match in matches.reverseObjectEnumerator) {
        NSRange range = [match[@"range"] rangeValue];
        NSDictionary<NSAttributedStringKey, id> *attributes = [input attributesAtIndex:range.location
                                                                      effectiveRange:nil];
        NSAttributedString *replacement = [[NSAttributedString alloc]
                                           initWithString:match[@"replacement"]
                                           attributes:attributes];
        [result replaceCharactersInRange:range withAttributedString:replacement];
    }
    return result;
}

@end
