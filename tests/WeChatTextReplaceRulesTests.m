#import <Foundation/Foundation.h>
#import "../Sources/WeChatTextReplaceRules.h"

static NSDictionary<NSString *, id> *wechattextreplace_testRule(NSString *source, NSString *replacement) {
    return @{WeChatTextReplaceRuleSourceKey: source,
             WeChatTextReplaceRuleReplacementKey: replacement};
}

#define WTR_ASSERT(condition, label) do { \
    if (!(condition)) { \
        fprintf(stderr, "FAIL: %s\n", label); \
        return 1; \
    } \
    passed += 1; \
} while (0)

int main(void) {
    @autoreleasepool {
        NSUInteger passed = 0;
        NSArray *rules = @[wechattextreplace_testRule(@"cat", @"dog")];
        WTR_ASSERT([[WeChatTextReplaceRules wechattextreplace_replacingString:@"a cat!" rules:rules]
                    isEqualToString:@"a dog!"], "substring mapping");
        WTR_ASSERT([[WeChatTextReplaceRules wechattextreplace_replacingString:@"none" rules:rules]
                    isEqualToString:@"none"], "no-match passthrough");
        WTR_ASSERT([[WeChatTextReplaceRules wechattextreplace_replacingString:@"cat" rules:nil]
                    isEqualToString:@"cat"], "nil-rules passthrough");
        WTR_ASSERT([[WeChatTextReplaceRules wechattextreplace_replacingString:@"cat" rules:@[]]
                    isEqualToString:@"cat"], "empty-rules passthrough");
        WTR_ASSERT([[WeChatTextReplaceRules wechattextreplace_replacingString:@"" rules:rules]
                    isEqualToString:@""], "empty-input passthrough");
        NSArray *invalidRules = @[@"not-a-dictionary",
                                  @{WeChatTextReplaceRuleSourceKey: @1, WeChatTextReplaceRuleReplacementKey: @"X"},
                                  @{WeChatTextReplaceRuleSourceKey: @"missing-target"},
                                  @{WeChatTextReplaceRuleSourceKey: @"wrong-target", WeChatTextReplaceRuleReplacementKey: @2},
                                  wechattextreplace_testRule(@"b", @"B")];
        WTR_ASSERT([[WeChatTextReplaceRules wechattextreplace_replacingString:@"abc" rules:invalidRules]
                    isEqualToString:@"aBc"], "malformed rules are ignored and valid rules still apply");

        NSArray *overlap = @[wechattextreplace_testRule(@"ab", @"short"),
                             wechattextreplace_testRule(@"abc", @"long")];
        WTR_ASSERT([[WeChatTextReplaceRules wechattextreplace_replacingString:@"abc" rules:overlap]
                    isEqualToString:@"long"], "longest overlapping source wins");

        NSArray *sameLength = @[wechattextreplace_testRule(@"a", @"x"),
                                wechattextreplace_testRule(@"a", @"y")];
        WTR_ASSERT([[WeChatTextReplaceRules wechattextreplace_replacingString:@"aa" rules:sameLength]
                    isEqualToString:@"xx"], "first equal-length rule wins");

        NSArray *nonCascading = @[wechattextreplace_testRule(@"A", @"B"),
                                  wechattextreplace_testRule(@"B", @"C")];
        WTR_ASSERT([[WeChatTextReplaceRules wechattextreplace_replacingString:@"A" rules:nonCascading]
                    isEqualToString:@"B"], "replacement output is not rematched");
        NSArray *derivedOnce = [WeChatTextReplaceRules wechattextreplace_matchedRulesForString:@"A" rules:nonCascading];
        WTR_ASSERT(derivedOnce.count == 1 && [derivedOnce[0][@"source"] isEqualToString:@"A"] &&
                   [derivedOnce[0][@"replacement"] isEqualToString:@"B"], "provenance uses only the rule matched on original input");
        NSArray *repeatedSource = [WeChatTextReplaceRules wechattextreplace_matchedRulesForString:@"A A" rules:nonCascading];
        WTR_ASSERT(repeatedSource.count == 1 && [repeatedSource[0][@"source"] isEqualToString:@"A"],
                   "repeated instances identify one unique editable rule");
        NSArray *multipleSources = [WeChatTextReplaceRules wechattextreplace_matchedRulesForString:@"A B" rules:nonCascading];
        WTR_ASSERT(multipleSources.count == 2 && [multipleSources[0][@"source"] isEqualToString:@"A"] &&
                   [multipleSources[1][@"source"] isEqualToString:@"B"], "multiple effective rules remain explicitly ambiguous");
        NSArray *effectiveOverlap = [WeChatTextReplaceRules wechattextreplace_matchedRulesForString:@"ABC" rules:@[
            wechattextreplace_testRule(@"A", @"x"), wechattextreplace_testRule(@"AB", @"y"), wechattextreplace_testRule(@"B", @"z")]];
        WTR_ASSERT(effectiveOverlap.count == 1 && [effectiveOverlap[0][@"source"] isEqualToString:@"AB"],
                   "provenance respects longest non-overlapping winning match");
        WTR_ASSERT([WeChatTextReplaceRules wechattextreplace_matchedRulesForString:@"none" rules:nonCascading].count == 0,
                   "unmatched original does not claim an edit source");
        WTR_ASSERT([[WeChatTextReplaceRules wechattextreplace_replacingString:@"Ab" rules:@[
                    wechattextreplace_testRule(@"ab", @"X")]] isEqualToString:@"Ab"], "literal case-sensitive match");
        WTR_ASSERT([[WeChatTextReplaceRules wechattextreplace_replacingString:@"abc" rules:@[
                    wechattextreplace_testRule(@"ab", @"")]] isEqualToString:@"c"], "empty replacement deletes match");
        WTR_ASSERT(([[WeChatTextReplaceRules wechattextreplace_replacingString:@"abc" rules:@[
                    wechattextreplace_testRule(@"", @"X"), wechattextreplace_testRule(@"b", @"B")]]
                    isEqualToString:@"aBc"]), "empty source is ignored");

        NSString *combined = @"e\u0301";
        WTR_ASSERT([[WeChatTextReplaceRules wechattextreplace_replacingString:combined rules:@[
                    wechattextreplace_testRule(@"e", @"X")]] isEqualToString:combined],
                   "match does not split a composed character");
        NSString *family = @"👨‍👩‍👧‍👦";
        WTR_ASSERT([[WeChatTextReplaceRules wechattextreplace_replacingString:family rules:@[
                    wechattextreplace_testRule(@"👨", @"X")]] isEqualToString:family],
                   "match does not split an emoji sequence");

        NSMutableAttributedString *attributed = [[NSMutableAttributedString alloc] initWithString:@"abc"];
        [attributed addAttribute:@"marker" value:@"first" range:NSMakeRange(0, 1)];
        [attributed addAttribute:@"marker" value:@"last" range:NSMakeRange(2, 1)];
        NSAttributedString *changed = [WeChatTextReplaceRules
            wechattextreplace_replacingAttributedString:attributed
            rules:@[wechattextreplace_testRule(@"ab", @"X")]];
        WTR_ASSERT([changed.string isEqualToString:@"Xc"], "attributed-string mapping");
        WTR_ASSERT([[changed attribute:@"marker" atIndex:0 effectiveRange:nil] isEqual:@"first"],
                   "replacement inherits first matched attributes");
        WTR_ASSERT([[changed attribute:@"marker" atIndex:1 effectiveRange:nil] isEqual:@"last"],
                   "unmatched attributes remain intact");
        WTR_ASSERT([[attributed.string description] isEqualToString:@"abc"], "input attributed string remains unchanged");

        printf("固定词句规则测试：%lu 项通过\n", (unsigned long)passed);
    }
    return 0;
}
