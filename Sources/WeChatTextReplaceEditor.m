#import "WeChatTextReplaceEditor.h"
#import "WeChatTextReplaceHooks.h"

static NSString * const wechattextreplace_ruleCellIdentifier = @"WeChatTextReplaceRuleCell";

static NSInteger wechattextreplace_ruleIndex(NSArray<NSDictionary<NSString *, NSString *> *> *rules,
                                               NSString *source, NSString *replacement) {
    for (NSUInteger index = 0; index < rules.count; index += 1) {
        NSDictionary<NSString *, NSString *> *rule = rules[index];
        if ([rule[@"source"] isEqualToString:source] && [rule[@"replacement"] isEqualToString:replacement])
            return (NSInteger)index;
    }
    return NSNotFound;
}

static void wechattextreplace_focusReplacementField(UIAlertController *alert) {
    UITextField *field = alert.textFields.lastObject;
    if (field == nil || ![field becomeFirstResponder]) return;
    UITextPosition *end = field.endOfDocument;
    if (end != nil) field.selectedTextRange = [field textRangeFromPosition:end toPosition:end];
}

static void wechattextreplace_presentExistingRuleEditor(UIViewController *presenter,
                                                         NSDictionary<NSString *, NSString *> *expectedRule) {
    NSString *expectedSource = expectedRule[@"source"];
    NSString *expectedReplacement = expectedRule[@"replacement"];
    if (presenter == nil || expectedSource.length == 0 || expectedReplacement == nil ||
        presenter.presentedViewController != nil || [presenter isKindOfClass:UIAlertController.class]) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"编辑已有词句规则"
        message:@"保存后会更新原规则，不会新增替换链。" preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"原词"; field.text = expectedSource;
        field.clearButtonMode = UITextFieldViewModeWhileEditing; field.autocorrectionType = UITextAutocorrectionTypeNo;
    }];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"替换词（可留空删除命中词）"; field.text = expectedReplacement;
        field.clearButtonMode = UITextFieldViewModeWhileEditing; field.autocorrectionType = UITextAutocorrectionTypeNo;
    }];
    __weak UIAlertController *weakAlert = alert;
    __weak UIViewController *weakPresenter = presenter;
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"恢复原文" style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *action) {
        UIAlertController *strongAlert = weakAlert;
        UIViewController *strongPresenter = weakPresenter;
        if (strongAlert == nil || strongPresenter == nil) return;
        WeChatTextReplaceStore *store = WeChatTextReplaceStore.wechattextreplace_sharedStore;
        NSMutableArray<NSDictionary<NSString *,NSString *> *> *updated = [store.wechattextreplace_rules mutableCopy];
        NSInteger index = wechattextreplace_ruleIndex(updated, expectedSource, expectedReplacement);
        if (index == NSNotFound) {
            strongAlert.message = @"原规则已变化或删除，请取消后重新长按。";
            return;
        }
        [updated removeObjectAtIndex:(NSUInteger)index];
        if (![store wechattextreplace_saveRules:updated]) {
            strongAlert.message = @"无法恢复原文；原规则未删除。";
            return;
        }
        [strongPresenter dismissViewControllerAnimated:YES completion:^{ wechattextreplace_refreshVisibleLabels(); }];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        UIAlertController *strongAlert = weakAlert;
        if (strongAlert == nil) return;
        NSString *source = strongAlert.textFields.firstObject.text ?: @"";
        NSString *replacement = strongAlert.textFields.lastObject.text ?: @"";
        if (source.length == 0 || source.length > 256 || replacement.length > 256) {
            strongAlert.message = @"原词不能为空；每项最多256个字符。";
            return;
        }
        WeChatTextReplaceStore *store = WeChatTextReplaceStore.wechattextreplace_sharedStore;
        NSMutableArray<NSDictionary<NSString *,NSString *> *> *updated = [store.wechattextreplace_rules mutableCopy];
        NSInteger index = wechattextreplace_ruleIndex(updated, expectedSource, expectedReplacement);
        if (index == NSNotFound) {
            strongAlert.message = @"原规则已变化或删除，请取消后重新长按再编辑。";
            return;
        }
        updated[(NSUInteger)index] = @{ @"source": source, @"replacement": replacement };
        if (![store wechattextreplace_saveRules:updated]) {
            strongAlert.message = @"原词重复或规则数量已满；原规则没有更改。";
            return;
        }
        wechattextreplace_refreshVisibleLabels();
    }]];
    wechattextreplace_markInternalView(alert.view);
    [presenter presentViewController:alert animated:YES completion:^{
        wechattextreplace_focusReplacementField(alert);
    }];
}

@implementation WeChatTextReplaceRulesController

+ (void)wechattextreplace_presentQuickAddRuleFrom:(UIViewController *)presenter {
    [self wechattextreplace_presentQuickAddRuleFrom:presenter originalText:nil];
}

+ (void)wechattextreplace_presentQuickAddRuleFrom:(UIViewController *)presenter
                                  originalText:(NSString *)originalText {
    [self wechattextreplace_presentQuickAddRuleFrom:presenter originalText:originalText matchedRules:@[]];
}

+ (void)wechattextreplace_presentQuickAddRuleFrom:(UIViewController *)presenter
                                     originalText:(NSString *)originalText
                                      matchedRule:(NSDictionary<NSString *,NSString *> *)matchedRule {
    [self wechattextreplace_presentQuickAddRuleFrom:presenter originalText:originalText
                                         matchedRules:matchedRule != nil ? @[matchedRule] : @[]];
}

+ (void)wechattextreplace_presentQuickAddRuleFrom:(UIViewController *)presenter
                                     originalText:(NSString *)originalText
                                     matchedRules:(NSArray<NSDictionary<NSString *,NSString *> *> *)matchedRules {
    if (presenter == nil || presenter.presentedViewController != nil || [presenter isKindOfClass:UIAlertController.class]) return;
    if (matchedRules.count == 1) {
        wechattextreplace_presentExistingRuleEditor(presenter, matchedRules.firstObject);
        return;
    }
    if (matchedRules.count > 1) {
        if (matchedRules.count > 8) {
            UIAlertController *notice = [UIAlertController alertControllerWithTitle:@"无法唯一定位替换规则"
                message:@"这段文字同时命中多条规则。请到词句规则列表选择要修改的原词；未新增规则。"
                preferredStyle:UIAlertControllerStyleAlert];
            [notice addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleCancel handler:nil]];
            wechattextreplace_markInternalView(notice.view);
            [presenter presentViewController:notice animated:YES completion:nil];
            return;
        }
        UIAlertController *picker = [UIAlertController alertControllerWithTitle:@"选择要编辑的原规则"
            message:@"不会新增级联规则。" preferredStyle:UIAlertControllerStyleActionSheet];
        __weak UIViewController *weakPresenter = presenter;
        for (NSDictionary<NSString *, NSString *> *rule in matchedRules) {
            NSString *source = rule[@"source"] ?: @"";
            NSString *replacement = rule[@"replacement"] ?: @"";
            NSString *shortSource = source.length > 36 ? [[source substringToIndex:35] stringByAppendingString:@"…"] : source;
            NSString *shortReplacement = replacement.length > 36 ? [[replacement substringToIndex:35] stringByAppendingString:@"…"] : replacement;
            NSString *title = [NSString stringWithFormat:@"%@ → %@", shortSource, shortReplacement];
            [picker addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
                [weakPresenter dismissViewControllerAnimated:YES completion:^{
                    UIViewController *strongPresenter = weakPresenter;
                    if (strongPresenter != nil) wechattextreplace_presentExistingRuleEditor(strongPresenter, rule);
                }];
            }]];
        }
        [picker addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        UIPopoverPresentationController *popover = picker.popoverPresentationController;
        if (popover != nil) {
            popover.sourceView = presenter.view;
            popover.sourceRect = CGRectMake(CGRectGetMidX(presenter.view.bounds), CGRectGetMidY(presenter.view.bounds), 1, 1);
            popover.permittedArrowDirections = 0;
        }
        wechattextreplace_markInternalView(picker.view);
        [presenter presentViewController:picker animated:YES completion:nil];
        return;
    }
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"添加词句规则"
                                                                   message:@"原词命中时，只替换本机显示，不修改本地聊天记录或发送内容。"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"原词";
        field.text = originalText;
        field.clearButtonMode = UITextFieldViewModeWhileEditing;
        field.autocorrectionType = UITextAutocorrectionTypeNo;
    }];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"替换词（可留空删除命中词）";
        field.clearButtonMode = UITextFieldViewModeWhileEditing;
        field.autocorrectionType = UITextAutocorrectionTypeNo;
    }];

    __weak UIAlertController *weakAlert = alert;
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        UIAlertController *strongAlert = weakAlert;
        if (strongAlert == nil) {
            return;
        }
        NSString *source = strongAlert.textFields.firstObject.text ?: @"";
        NSString *replacement = strongAlert.textFields.lastObject.text ?: @"";
        if (source.length == 0 || source.length > 256 || replacement.length > 256) {
            strongAlert.message = @"原词不能为空；每项最多256个字符。";
            return;
        }

        WeChatTextReplaceStore *store = [WeChatTextReplaceStore wechattextreplace_sharedStore];
        NSMutableArray<NSDictionary<NSString *, NSString *> *> *updated = [store.wechattextreplace_rules mutableCopy];
        [updated addObject:@{@"source": source, @"replacement": replacement}];
        if (![store wechattextreplace_saveRules:updated]) {
            strongAlert.message = @"源词重复或规则数量已满。若这是替换后的文字，请编辑已有规则，而不是新增级联规则。";
            return;
        }
        wechattextreplace_refreshVisibleLabels();
    }]];
    wechattextreplace_markInternalView(alert.view);
    [presenter presentViewController:alert animated:YES completion:^{
        if (originalText.length > 0) wechattextreplace_focusReplacementField(alert);
    }];
}

- (instancetype)init {
    return [self initWithStyle:UITableViewStyleInsetGrouped];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"词句规则";
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 56.0;
    self.tableView.tableFooterView = [[UIView alloc] init];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemAdd target:self
        action:@selector(wechattextreplace_addRule:)];
    wechattextreplace_markInternalView(self.view);
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.tableView reloadData];
}

- (NSArray<NSDictionary<NSString *, NSString *> *> *)wechattextreplace_rules {
    return [[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_rules];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    (void)section;
    return (NSInteger)self.wechattextreplace_rules.count + 1;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:wechattextreplace_ruleCellIdentifier];
    if (cell == nil) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle
                                     reuseIdentifier:wechattextreplace_ruleCellIdentifier];
    }
    NSArray<NSDictionary<NSString *, NSString *> *> *rules = self.wechattextreplace_rules;
    if ((NSUInteger)indexPath.row < rules.count) {
        NSDictionary<NSString *, NSString *> *rule = rules[(NSUInteger)indexPath.row];
        cell.textLabel.text = rule[@"source"];
        cell.detailTextLabel.text = [NSString stringWithFormat:@"替换为：%@", rule[@"replacement"]];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.textLabel.textColor = UIColor.labelColor;
        cell.detailTextLabel.textColor = UIColor.secondaryLabelColor;
    } else {
        cell.textLabel.text = @"添加词句规则";
        cell.detailTextLabel.text = @"仅改变本机显示，不修改发送内容";
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.textLabel.textColor = self.view.tintColor;
        cell.detailTextLabel.textColor = UIColor.secondaryLabelColor;
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSUInteger index = (NSUInteger)indexPath.row;
    if (index >= self.wechattextreplace_rules.count) {
        [self wechattextreplace_editRuleAtIndex:NSNotFound];
    } else {
        [self wechattextreplace_editRuleAtIndex:index];
    }
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    (void)tableView;
    return (NSUInteger)indexPath.row < self.wechattextreplace_rules.count;
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle
forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (editingStyle != UITableViewCellEditingStyleDelete) {
        return;
    }
    NSMutableArray<NSDictionary<NSString *, NSString *> *> *rules = [self.wechattextreplace_rules mutableCopy];
    NSUInteger index = (NSUInteger)indexPath.row;
    if (index >= rules.count) {
        return;
    }
    [rules removeObjectAtIndex:index];
    if ([[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_saveRules:rules]) {
        [tableView deleteRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationAutomatic];
        wechattextreplace_refreshVisibleLabels();
    }
}

- (void)wechattextreplace_addRule:(id)sender {
    (void)sender;
    [self wechattextreplace_editRuleAtIndex:NSNotFound];
}

- (void)wechattextreplace_editRuleAtIndex:(NSUInteger)index {
    NSArray<NSDictionary<NSString *, NSString *> *> *rules = self.wechattextreplace_rules;
    BOOL isEditing = index != NSNotFound && index < rules.count;
    NSDictionary<NSString *, NSString *> *existing = isEditing ? rules[index] : nil;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:(isEditing ? @"编辑词句" : @"添加词句")
                                                                   message:@"匹配按原文大小写；同处多条命中时优先较长原词。"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"原词";
        field.text = existing[@"source"];
        field.clearButtonMode = UITextFieldViewModeWhileEditing;
        field.autocorrectionType = UITextAutocorrectionTypeNo;
    }];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"替换词（可留空删除命中词）";
        field.text = existing[@"replacement"];
        field.clearButtonMode = UITextFieldViewModeWhileEditing;
        field.autocorrectionType = UITextAutocorrectionTypeNo;
    }];

    __weak WeChatTextReplaceRulesController *weakSelf = self;
    __weak UIAlertController *weakAlert = alert;
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        UIAlertController *strongAlert = weakAlert;
        if (strongAlert == nil) {
            return;
        }
        NSString *source = strongAlert.textFields.firstObject.text ?: @"";
        NSString *replacement = strongAlert.textFields.lastObject.text ?: @"";
        if (source.length == 0) {
            strongAlert.message = @"原词不能为空。";
            return;
        }
        NSMutableArray<NSDictionary<NSString *, NSString *> *> *updated = [rules mutableCopy];
        NSDictionary<NSString *, NSString *> *newRule = @{@"source": source, @"replacement": replacement};
        if (isEditing) {
            updated[index] = newRule;
        } else {
            [updated addObject:newRule];
        }
        if (![[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_saveRules:updated]) {
            strongAlert.message = @"源词不能重复；最多100条，每项最多256个字符。";
            return;
        }
        [weakSelf.tableView reloadData];
        wechattextreplace_refreshVisibleLabels();
    }]];
    wechattextreplace_markInternalView(alert.view);
    [self presentViewController:alert animated:YES completion:nil];
}

@end
