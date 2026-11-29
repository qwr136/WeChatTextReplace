#import "WeChatTextReplaceEditor.h"
#import "WeChatTextReplaceHooks.h"
#import "WeChatTextReplaceMediaDecoder.h"
#import <PhotosUI/PhotosUI.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <QuartzCore/QuartzCore.h>

static NSString * const wechattextreplace_settingsCellIdentifier = @"WeChatTextReplaceSettingsCell";
static NSInteger const wechattextreplace_quickSwitchTag = 601;
static NSInteger const wechattextreplace_mediaSwitchTag = 602;

@interface WeChatTextReplaceSettingsController ()
- (void)wechattextreplace_switchChanged:(UISwitch *)sender;
- (void)wechattextreplace_openRules;
- (void)wechattextreplace_openMediaDemo;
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
    return 3;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    return section == 0 ? 2 : 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    (void)tableView;
    switch (section) {
        case 0: return @"快捷操作";
        case 1: return @"词句替换";
        case 2: return @"图片替换演示";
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
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;

    if (indexPath.section == 0) {
        BOOL isMedia = indexPath.row == 1;
        cell.textLabel.text = isMedia ? @"启用图片替换" : @"启用双击添加";
        cell.detailTextLabel.text = isMedia ? @"长按图片或 GIF 表情，在原菜单选择“替换”" : @"双击微信窗口快速添加词句规则";
        UISwitch *toggle = [[UISwitch alloc] init];
        toggle.tag = isMedia ? wechattextreplace_mediaSwitchTag : wechattextreplace_quickSwitchTag;
        toggle.on = isMedia ? [[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_mediaEnabled]
                            : [[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_quickAddEnabled];
        toggle.accessibilityLabel = cell.textLabel.text;
        [toggle addTarget:self action:@selector(wechattextreplace_switchChanged:)
         forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = toggle;
        wechattextreplace_markInternalView(toggle);
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    } else if (indexPath.section == 1) {
        cell.textLabel.text = @"词句规则";
        cell.detailTextLabel.text = [NSString stringWithFormat:@"管理原词与替换词 · %lu 条",
                                     (unsigned long)[WeChatTextReplaceStore wechattextreplace_sharedStore].wechattextreplace_rules.count];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    } else {
        cell.textLabel.text = @"长按图片示例";
        cell.detailTextLabel.text = @"演示开启后如何从原菜单替换普通图片或 GIF";
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 1) {
        [self wechattextreplace_openRules];
    } else if (indexPath.section == 2) {
        [self wechattextreplace_openMediaDemo];
    }
}

- (void)wechattextreplace_switchChanged:(UISwitch *)sender {
    WeChatTextReplaceStore *store = [WeChatTextReplaceStore wechattextreplace_sharedStore];
    if (sender.tag == wechattextreplace_quickSwitchTag) {
        [store wechattextreplace_setQuickAddEnabled:sender.isOn];
    } else if (sender.tag == wechattextreplace_mediaSwitchTag) {
        [store wechattextreplace_setMediaEnabled:sender.isOn];
    }
}

- (void)wechattextreplace_openRules {
    WeChatTextReplaceRulesController *rules = [[WeChatTextReplaceRulesController alloc] init];
    [self.navigationController pushViewController:rules animated:YES];
}

- (void)wechattextreplace_openMediaDemo {
    WeChatTextReplaceMediaDemoController *demo = [[WeChatTextReplaceMediaDemoController alloc] init];
    [self.navigationController pushViewController:demo animated:YES];
}

@end

@interface WeChatTextReplaceMediaDemoController () <PHPickerViewControllerDelegate>
@property (nonatomic, strong) UIImageView *wechattextreplace_demoImageView;
@end

@implementation WeChatTextReplaceMediaDemoController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"长按图片示例";
    self.view.backgroundColor = UIColor.systemGroupedBackgroundColor;

    UILabel *steps = [[UILabel alloc] init];
    steps.text = @"开启图片替换后：\n\n1. 在聊天中长按一张普通图片或 GIF 表情包\n2. 在微信原长按菜单中点“替换”\n3. 从相册选择新图片或 GIF\n4. 此消息只在本机显示为替换图；数据库与发送内容不变";
    steps.numberOfLines = 0;
    steps.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    steps.translatesAutoresizingMaskIntoConstraints = NO;

    UIImageView *demoImage = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"photo.on.rectangle"]];
    demoImage.contentMode = UIViewContentModeScaleAspectFit;
    demoImage.clipsToBounds = YES;
    demoImage.backgroundColor = UIColor.secondarySystemGroupedBackgroundColor;
    demoImage.layer.cornerRadius = 12.0;
    demoImage.translatesAutoresizingMaskIntoConstraints = NO;
    self.wechattextreplace_demoImageView = demoImage;
    wechattextreplace_markInternalView(demoImage);

    UIButton *chooseReplacement = [UIButton buttonWithType:UIButtonTypeSystem];
    [chooseReplacement setTitle:@"选择替换图片 / GIF" forState:UIControlStateNormal];
    [chooseReplacement addTarget:self action:@selector(wechattextreplace_chooseDemoReplacement:)
                forControlEvents:UIControlEventTouchUpInside];
    chooseReplacement.translatesAutoresizingMaskIntoConstraints = NO;

    UIButton *restoreOriginal = [UIButton buttonWithType:UIButtonTypeSystem];
    [restoreOriginal setTitle:@"恢复示例" forState:UIControlStateNormal];
    [restoreOriginal addTarget:self action:@selector(wechattextreplace_restoreDemo:)
              forControlEvents:UIControlEventTouchUpInside];
    restoreOriginal.translatesAutoresizingMaskIntoConstraints = NO;

    UIStackView *buttons = [[UIStackView alloc] initWithArrangedSubviews:@[chooseReplacement, restoreOriginal]];
    buttons.axis = UILayoutConstraintAxisHorizontal;
    buttons.distribution = UIStackViewDistributionFillEqually;
    buttons.spacing = 12.0;
    buttons.translatesAutoresizingMaskIntoConstraints = NO;

    UIButton *menuDemo = [UIButton buttonWithType:UIButtonTypeSystem];
    menuDemo.translatesAutoresizingMaskIntoConstraints = NO;
    menuDemo.backgroundColor = UIColor.secondarySystemGroupedBackgroundColor;
    menuDemo.layer.cornerRadius = 12.0;
    [menuDemo setTitle:@"长按演示图片查看“替换”" forState:UIControlStateNormal];
    [menuDemo addTarget:self action:@selector(wechattextreplace_showDemoMenu:)
       forControlEvents:UIControlEventTouchUpInside];
    menuDemo.translatesAutoresizingMaskIntoConstraints = NO;

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[demoImage, buttons, menuDemo, steps]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 22.0;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:self.view.layoutMarginsGuide.leadingAnchor],
        [stack.trailingAnchor constraintEqualToAnchor:self.view.layoutMarginsGuide.trailingAnchor],
        [stack.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:28.0],
        [demoImage.heightAnchor constraintEqualToConstant:220.0],
        [chooseReplacement.heightAnchor constraintEqualToConstant:44.0],
        [menuDemo.heightAnchor constraintEqualToConstant:44.0]
    ]];
    wechattextreplace_markInternalView(self.view);
}

- (void)wechattextreplace_chooseDemoReplacement:(id)sender {
    (void)sender;
    if (@available(iOS 14.0, *)) {
        PHPickerConfiguration *configuration = [[PHPickerConfiguration alloc] init];
        configuration.selectionLimit = 1;
        configuration.filter = [PHPickerFilter imagesFilter]; // 静态图与 GIF
        PHPickerViewController *picker = [[PHPickerViewController alloc] initWithConfiguration:configuration];
        picker.delegate = self;
        wechattextreplace_markInternalView(picker.view);
        [self presentViewController:picker animated:YES completion:nil];
    }
}

- (void)wechattextreplace_restoreDemo:(id)sender {
    (void)sender;
    self.wechattextreplace_demoImageView.image = [UIImage systemImageNamed:@"photo.on.rectangle"];
    [self.wechattextreplace_demoImageView.layer removeAnimationForKey:@"wechattextreplace.demoGIF"];
}

- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    [picker dismissViewControllerAnimated:YES completion:nil];
    PHPickerResult *result = results.firstObject;
    if (!result || self.wechattextreplace_demoImageView == nil) return;
    NSItemProvider *provider = result.itemProvider;
    NSString *type = [provider hasItemConformingToTypeIdentifier:UTTypeGIF.identifier]
        ? UTTypeGIF.identifier : UTTypeImage.identifier;
    __weak typeof(self) weakSelf = self;
    [provider loadFileRepresentationForTypeIdentifier:type completionHandler:^(NSURL *url, NSError *error) {
        if (!url || error) return;
        NSNumber *size = nil;
        [url getResourceValue:&size forKey:NSURLFileSizeKey error:nil];
        if (size.unsignedLongLongValue == 0 || size.unsignedLongLongValue > WeChatTextReplaceMediaMaximumInputBytes) return;
        NSData *data = [NSData dataWithContentsOfURL:url options:NSDataReadingMappedIfSafe error:nil];
        if (!data || data.length > WeChatTextReplaceMediaMaximumInputBytes) return;
        NSError *decodeError = nil;
        WeChatTextReplaceDecodedMedia *decoded = [WeChatTextReplaceMediaDecoder wechattextreplace_decodeData:data error:&decodeError];
        if (!decoded) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            WeChatTextReplaceMediaDemoController *strongSelf = weakSelf;
            if (!strongSelf.wechattextreplace_demoImageView) return;
            UIImageView *view = strongSelf.wechattextreplace_demoImageView;
            [view.layer removeAnimationForKey:@"wechattextreplace.demoGIF"];
            CGImageRef first = [decoded wechattextreplace_frameAtIndex:0];
            if (!first) return;
            view.image = [UIImage imageWithCGImage:first];
            if (!decoded.wechattextreplace_isStatic && decoded.wechattextreplace_frames.count > 1) {
                CAKeyframeAnimation *animation = [CAKeyframeAnimation animationWithKeyPath:@"contents"];
                animation.values = decoded.wechattextreplace_frames;
                NSMutableArray *times = [NSMutableArray array];
                NSTimeInterval elapsed = 0;
                for (NSNumber *duration in decoded.wechattextreplace_durations) {
                    [times addObject:@(elapsed / decoded.wechattextreplace_totalDuration)];
                    elapsed += duration.doubleValue;
                }
                animation.keyTimes = times;
                animation.duration = decoded.wechattextreplace_totalDuration;
                animation.calculationMode = kCAAnimationDiscrete;
                animation.repeatCount = HUGE_VALF;
                animation.removedOnCompletion = NO;
                view.layer.contents = decoded.wechattextreplace_frames.firstObject;
                [view.layer addAnimation:animation forKey:@"wechattextreplace.demoGIF"];
            }
        });
    }];
}

- (void)wechattextreplace_showDemoMenu:(id)sender {
    (void)sender;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"微信长按菜单预览"
        message:@"图片替换启用时，微信图片/GIF原菜单会增加“替换”。本原型页只演示流程。"
        preferredStyle:UIAlertControllerStyleActionSheet];
    [alert addAction:[UIAlertAction actionWithTitle:@"替换" style:UIAlertActionStyleDefault handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    wechattextreplace_markInternalView(alert.view);
    if (alert.popoverPresentationController) {
        alert.popoverPresentationController.sourceView = self.view;
        alert.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(self.view.bounds),
            CGRectGetMidY(self.view.bounds), 1.0, 1.0);
    }
    [self presentViewController:alert animated:YES completion:nil];
}

@end
