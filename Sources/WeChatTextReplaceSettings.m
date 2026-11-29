#import "WeChatTextReplaceEditor.h"
#import "WeChatTextReplaceHooks.h"


static NSString * const wechattextreplace_settingsCellIdentifier = @"WeChatTextReplaceSettingsCell";
static NSInteger const wechattextreplace_quickSwitchTag = 601;
static NSInteger const wechattextreplace_longPressSwitchTag = 602;
static NSInteger const wechattextreplace_diagnosticSwitchTag = 603;

@interface WeChatTextReplaceSettingsController ()
- (void)wechattextreplace_switchChanged:(UISwitch *)sender;
- (void)wechattextreplace_openRules;
- (void)wechattextreplace_copyLongPressDiagnostic;
@end

@implementation WeChatTextReplaceSettingsController

- (instancetype)init {
    return [self initWithStyle:UITableViewStyleInsetGrouped];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"微信文字替换";
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 62.0;
    self.tableView.tableFooterView = [[UIView alloc] init];
    wechattextreplace_markInternalView(self.view);
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return 2;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    return section == 0 ? 2 : 3;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    (void)tableView;
    switch (section) {
        case 0: return @"快捷操作";
        case 1: return @"词句替换";
        default: return nil;
    }
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:wechattextreplace_settingsCellIdentifier];
    if (cell == nil) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle
                                     reuseIdentifier:wechattextreplace_settingsCellIdentifier];
    }
    cell.detailTextLabel.textColor = UIColor.secondaryLabelColor;
    cell.detailTextLabel.numberOfLines = 0;
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;

    if (indexPath.section == 0) {
        BOOL isLongPress = indexPath.row == 1;
        cell.textLabel.text = isLongPress ? @"启用长按添加" : @"启用双击添加";
        cell.detailTextLabel.text = isLongPress ? @"长按界面文字，自动填入原词" : @"双击微信窗口快速添加词句规则";
        UISwitch *toggle = [[UISwitch alloc] init];
        toggle.tag = isLongPress ? wechattextreplace_longPressSwitchTag : wechattextreplace_quickSwitchTag;
        toggle.on = isLongPress ? [[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_longPressAddEnabled]
                            : [[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_quickAddEnabled];
        toggle.accessibilityLabel = cell.textLabel.text;
        [toggle addTarget:self action:@selector(wechattextreplace_switchChanged:)
         forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = toggle;
        wechattextreplace_markInternalView(toggle);
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    } else if (indexPath.section == 1 && indexPath.row == 0) {
        cell.textLabel.text = @"词句规则";
        cell.detailTextLabel.text = [NSString stringWithFormat:@"管理原词与替换词 · %lu 条",
                                     (unsigned long)[WeChatTextReplaceStore wechattextreplace_sharedStore].wechattextreplace_rules.count];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    } else if (indexPath.section == 1 && indexPath.row == 1) {
        BOOL enabled = [[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_longPressDiagnosticEnabled];
        cell.textLabel.text = @"启用诊断日志";
        cell.detailTextLabel.text = enabled
            ? @"已开启：只记录阶段码，不含文字或聊天内容；不改变长按添加开关"
            : @"已关闭（默认）：不新增日志，历史记录保留；不影响长按添加";
        UISwitch *toggle = [[UISwitch alloc] init];
        toggle.tag = wechattextreplace_diagnosticSwitchTag;
        toggle.on = enabled;
        toggle.accessibilityLabel = cell.textLabel.text;
        [toggle addTarget:self action:@selector(wechattextreplace_switchChanged:)
         forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = toggle;
        wechattextreplace_markInternalView(toggle);
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    } else {
        cell.textLabel.text = @"复制长按诊断";
        cell.detailTextLabel.text = [[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_longPressDiagnosticEnabled]
            ? @"诊断已开启 · 只含阶段码，不含文字或聊天内容"
            : @"诊断已关闭 · 可复制历史记录；新记录需先开启";
        cell.accessoryType = UITableViewCellAccessoryNone;
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 1 && indexPath.row == 0) {
        [self wechattextreplace_openRules];
    } else if (indexPath.section == 1 && indexPath.row == 2) {
        [self wechattextreplace_copyLongPressDiagnostic];
    }
}

- (void)wechattextreplace_switchChanged:(UISwitch *)sender {
    WeChatTextReplaceStore *store = [WeChatTextReplaceStore wechattextreplace_sharedStore];
    if (sender.tag == wechattextreplace_quickSwitchTag) {
        [store wechattextreplace_setQuickAddEnabled:sender.isOn];
    } else if (sender.tag == wechattextreplace_longPressSwitchTag) {
        [store wechattextreplace_setLongPressAddEnabled:sender.isOn];
    } else if (sender.tag == wechattextreplace_diagnosticSwitchTag) {
        [store wechattextreplace_setLongPressDiagnosticEnabled:sender.isOn];
        [self.tableView reloadData];
    }
}

- (void)wechattextreplace_copyLongPressDiagnostic {
    WeChatTextReplaceStore *store = [WeChatTextReplaceStore wechattextreplace_sharedStore];
    NSArray<NSString *> *stages = [store wechattextreplace_longPressDiagnosticStages];
    if (stages.count == 0 && ![store wechattextreplace_longPressDiagnosticEnabled]) {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"诊断日志未开启"
            message:@"请先开启「启用诊断日志」，复现问题后再复制；该开关不会启用或关闭长按添加。"
            preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
        wechattextreplace_markInternalView(alert.view);
        [self presentViewController:alert animated:YES completion:nil];
        return;
    }
    NSString *diagnostic = stages.count > 0
        ? [stages componentsJoinedByString:@"\n"]
        : @"无诊断阶段记录：请复现长按操作后再复制。";
    UIPasteboard.generalPasteboard.string = diagnostic;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"诊断已复制" message:@"请将剪贴板内容发给开发者；记录不含你长按的文字。" preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    wechattextreplace_markInternalView(alert.view);
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)wechattextreplace_openRules {
    WeChatTextReplaceRulesController *rules = [[WeChatTextReplaceRulesController alloc] init];
    [self.navigationController pushViewController:rules animated:YES];
}

@end
