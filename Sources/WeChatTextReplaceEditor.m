#import "WeChatTextReplaceEditor.h"
#import "WeChatTextReplaceHooks.h"

static NSString * const wechattextreplace_ruleCellIdentifier = @"WeChatTextReplaceRuleCell";

@implementation WeChatTextReplaceRulesController

+ (void)wechattextreplace_presentQuickAddRuleFrom:(UIViewController *)presenter {
    [self wechattextreplace_presentQuickAddRuleFrom:presenter originalText:nil];
}

+ (void)wechattextreplace_presentQuickAddRuleFrom:(UIViewController *)presenter
                                  originalText:(NSString *)originalText {
    if (presenter == nil || presenter.presentedViewController != nil ||
        [presenter isKindOfClass:UIAlertController.class]) {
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
            return;
        }

        WeChatTextReplaceStore *store = [WeChatTextReplaceStore wechattextreplace_sharedStore];
        NSMutableArray<NSDictionary<NSString *, NSString *> *> *updated = [store.wechattextreplace_rules mutableCopy];
        [updated addObject:@{@"source": source, @"replacement": replacement}];
        if (![store wechattextreplace_saveRules:updated]) {
            return;
        }
        wechattextreplace_refreshVisibleLabels();
    }]];
    wechattextreplace_markInternalView(alert.view);
    [presenter presentViewController:alert animated:YES completion:nil];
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
