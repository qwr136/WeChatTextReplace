#import <XCTest/XCTest.h>

@interface WeChatTextReplaceLongPressE2ETests : XCTestCase
@property(nonatomic, strong) XCUIApplication *wechattextreplace_app;
@end
@implementation WeChatTextReplaceLongPressE2ETests
- (void)setUp { [super setUp]; self.continueAfterFailure = NO; }
- (XCUIElement *)wechattextreplace_launch:(NSString *)mode {
    self.wechattextreplace_app = [[XCUIApplication alloc] initWithBundleIdentifier:@"com.minis.WeChatTextReplaceE2EHost"];
    self.wechattextreplace_app.launchEnvironment = @{@"WECHATTEXTREPLACE_E2E_CASE": mode};
    [self.wechattextreplace_app launch];
    XCUIElement *ready = self.wechattextreplace_app.staticTexts[@"WeChatTextReplaceE2EReady"];
    XCTAssertTrue([ready waitForExistenceWithTimeout:10]);
    NSPredicate *installed = [NSPredicate predicateWithFormat:@"label == 'ready'"];
    XCTNSPredicateExpectation *wait = [[XCTNSPredicateExpectation alloc] initWithPredicate:installed object:ready];
    XCTAssertEqual([XCTWaiter waitForExpectations:@[wait] timeout:5], XCTWaiterResultCompleted);
    XCUIElement *label = [mode isEqual:@"role_button"]
        ? self.wechattextreplace_app.buttons[@"WeChatTextReplaceE2ETarget"]
        : self.wechattextreplace_app.staticTexts[@"WeChatTextReplaceE2ETarget"];
    if (![mode isEqual:@"opaque"] && ![mode isEqual:@"role_wrapped_button"])
        XCTAssertTrue([label waitForExistenceWithTimeout:5]);
    return label;
}
- (void)wechattextreplace_verifyPopup:(NSString *)mode {
    XCUIElement *label = [self wechattextreplace_launch:mode];
    XCTAssertTrue(label.hittable);
    // XCUI sends real Simulator input; no delegate calls, touch doubles or fake states.
    [label pressForDuration:1.0];
    XCUIElement *alert = self.wechattextreplace_app.alerts[@"添加词句规则"];
    XCTAssertTrue([alert waitForExistenceWithTimeout:5]);
    XCTAssertEqual(alert.textFields.count, 2u);
    XCTAssertEqualObjects([alert.textFields elementBoundByIndex:0].value, @"WeChatTextReplace 原词预填验证");
    XCTAssertTrue(alert.buttons[@"取消"].exists);
    XCTAssertTrue(alert.buttons[@"保存"].exists);
}
- (void)wechattextreplace_assertNoPopup {
    // Observe the entire interval (not just one immediate exists check).
    XCTNSPredicateExpectation *appeared = [[XCTNSPredicateExpectation alloc]
        initWithPredicate:[NSPredicate predicateWithFormat:@"exists == YES"]
        object:self.wechattextreplace_app.alerts.firstMatch];
    appeared.inverted = YES;
    XCTAssertEqual([XCTWaiter waitForExpectations:@[appeared] timeout:2.0], XCTWaiterResultCompleted);
    XCTAssertEqual(self.wechattextreplace_app.alerts.count, 0u);
}
- (void)testWeChatTextReplacePlainLongPressPrefillsProductionEditor {
    [self wechattextreplace_verifyPopup:@"plain"];
}
- (void)testWeChatTextReplaceEmptyTransparentImageDoesNotBlock {
    [self wechattextreplace_verifyPopup:@"empty_image"];
}
- (void)testWeChatTextReplaceShortTapDoesNotPresent {
    XCUIElement *label = [self wechattextreplace_launch:@"short_tap"];
    [label tap];
    [self wechattextreplace_assertNoPopup];
    // A second real touch in the same process must start a fresh trace after reset.
    [label tap];
    [self wechattextreplace_assertNoPopup];
}
- (void)testWeChatTextReplaceOpaqueCoverDoesNotPresent {
    [self wechattextreplace_launch:@"opaque"];
    XCUIElement *cover = [self.wechattextreplace_app descendantsMatchingType:XCUIElementTypeAny][@"WeChatTextReplaceE2EOpaqueCover"];
    XCTAssertTrue([cover waitForExistenceWithTimeout:5]);
    [cover pressForDuration:1.0];
    [self wechattextreplace_assertNoPopup];
}
- (void)testWeChatTextReplaceDisabledSwitchDoesNotPresent {
    [[self wechattextreplace_launch:@"disabled"] pressForDuration:1.0];
    [self wechattextreplace_assertNoPopup];
}
- (void)wechattextreplace_waitForMutation:(NSString *)mode count:(NSUInteger)count {
    XCUIElement *status = self.wechattextreplace_app.staticTexts[@"WeChatTextReplaceE2EMutationStatus"];
    NSString *expected = [NSString stringWithFormat:@"%@#%lu", mode, (unsigned long)count];
    XCTNSPredicateExpectation *mutated = [[XCTNSPredicateExpectation alloc]
        initWithPredicate:[NSPredicate predicateWithFormat:@"label == %@", expected] object:status];
    XCTAssertEqual([XCTWaiter waitForExpectations:@[mutated] timeout:3], XCTWaiterResultCompleted);
}
- (void)testWeChatTextReplaceDriftRepeatsThreeTimesInOneProcess {
    // One launch, three real press/cancel cycles. Host records original UITouch.view
    // versus actual window hitTest after insertion, with no gesture manipulation.
    XCUIElement *label = [self wechattextreplace_launch:@"drift"];
    for (NSUInteger index = 1; index <= 3; index++) {
        XCTAssertTrue(label.hittable);
        [label pressForDuration:1.0];
        XCUIElement *alert = self.wechattextreplace_app.alerts[@"添加词句规则"];
        XCTAssertTrue([alert waitForExistenceWithTimeout:5]);
        XCTAssertEqual(alert.textFields.count, 2u);
        XCTAssertEqualObjects([alert.textFields elementBoundByIndex:0].value, @"WeChatTextReplace 原词预填验证");
        [alert.buttons[@"取消"] tap];
        XCTNSPredicateExpectation *dismissed = [[XCTNSPredicateExpectation alloc]
            initWithPredicate:[NSPredicate predicateWithFormat:@"exists == NO"] object:alert];
        XCTAssertEqual([XCTWaiter waitForExpectations:@[dismissed] timeout:5], XCTWaiterResultCompleted);
        [self wechattextreplace_waitForMutation:@"drift" count:index];
    }
}
- (void)testWeChatTextReplaceNearThresholdReleaseRepeatsThreeTimesInOneProcess {
    // Real XCUI down/up at 0.60 seconds against the 0.50-second threshold.
    XCUIElement *label = [self wechattextreplace_launch:@"release_boundary"];
    for (NSUInteger index = 0; index < 3; index++) {
        XCTAssertTrue(label.hittable);
        [label pressForDuration:0.60];
        XCUIElement *alert = self.wechattextreplace_app.alerts[@"添加词句规则"];
        XCTAssertTrue([alert waitForExistenceWithTimeout:5]);
        XCTAssertEqual(alert.textFields.count, 2u);
        XCTAssertEqualObjects([alert.textFields elementBoundByIndex:0].value, @"WeChatTextReplace 原词预填验证");
        [alert.buttons[@"取消"] tap];
        XCTNSPredicateExpectation *dismissed = [[XCTNSPredicateExpectation alloc]
            initWithPredicate:[NSPredicate predicateWithFormat:@"exists == NO"] object:alert];
        XCTAssertEqual([XCTWaiter waitForExpectations:@[dismissed] timeout:5], XCTWaiterResultCompleted);
    }
}
- (void)wechattextreplace_verifyLateRejection:(NSString *)mode {
    [[self wechattextreplace_launch:mode] pressForDuration:1.0];
    [self wechattextreplace_waitForMutation:mode count:1];
    [self wechattextreplace_assertNoPopup];
}
- (void)testWeChatTextReplaceTextChangedDuringPressDoesNotPresent {
    [self wechattextreplace_verifyLateRejection:@"late_text"];
}
- (void)testWeChatTextReplaceLabelRemovedDuringPressDoesNotPresent {
    [self wechattextreplace_verifyLateRejection:@"late_remove"];
}
- (void)testWeChatTextReplaceBlackCoverInsertedDuringPressDoesNotPresent {
    [self wechattextreplace_verifyLateRejection:@"late_black"];
}
- (void)testWeChatTextReplaceControlInsertedDuringPressDoesNotPresent {
    [self wechattextreplace_verifyLateRejection:@"late_control"];
}
- (void)testWeChatTextReplaceSwitchDisabledDuringPressDoesNotPresent {
    [self wechattextreplace_verifyLateRejection:@"late_disabled"];
}
- (void)testWeChatTextReplaceNavigationControlTitleRolePrefills {
    [self wechattextreplace_verifyPopup:@"role_nav"];
}
- (void)testWeChatTextReplaceExactMemberNicknameRolePrefills {
    [self wechattextreplace_verifyPopup:@"role_member"];
}
- (void)testWeChatTextReplaceSameTextBodyDoesNotGainNicknameRole {
    [[self wechattextreplace_launch:@"role_body"] pressForDuration:1.0];
    [self wechattextreplace_assertNoPopup];
}
- (void)wechattextreplace_assertProductionPopup {
    XCUIElement *alert = self.wechattextreplace_app.alerts[@"添加词句规则"];
    XCTAssertTrue([alert waitForExistenceWithTimeout:5]);
    XCTAssertEqual(alert.textFields.count, 2u);
    XCTAssertEqualObjects([alert.textFields elementBoundByIndex:0].value, @"WeChatTextReplace 原词预填验证");
    XCTAssertTrue(alert.buttons[@"取消"].exists);
    XCTAssertTrue(alert.buttons[@"保存"].exists);
}
- (void)testWeChatTextReplaceDiagnosticOffStillPrefillsProductionEditor {
    XCUIElement *label = [self wechattextreplace_launch:@"diagnostic_off"];
    XCTAssertEqualObjects(self.wechattextreplace_app.staticTexts[@"WeChatTextReplaceE2EDiagnosticStatus"].label, @"diagnostic=off");
    XCTAssertTrue(label.hittable);
    [label pressForDuration:0.60];
    // Empty traces never stand in for a successful real production popup.
    [self wechattextreplace_assertProductionPopup];
}
- (void)testWeChatTextReplaceDiagnosticReenabledInSameProcessPrefillsProductionEditor {
    XCUIElement *label = [self wechattextreplace_launch:@"diagnostic_reenabled"];
    XCUIElement *status = self.wechattextreplace_app.staticTexts[@"WeChatTextReplaceE2EDiagnosticStatus"];
    XCTAssertEqualObjects(status.label, @"diagnostic=off");
    XCUIElement *enable = self.wechattextreplace_app.buttons[@"WeChatTextReplaceE2EEnableDiagnostics"];
    XCTAssertTrue(enable.hittable);
    [enable tap];
    XCTNSPredicateExpectation *enabled = [[XCTNSPredicateExpectation alloc]
        initWithPredicate:[NSPredicate predicateWithFormat:@"label == 'diagnostic=on'"] object:status];
    XCTAssertEqual([XCTWaiter waitForExpectations:@[enabled] timeout:3], XCTWaiterResultCompleted);
    XCTAssertTrue(label.hittable);
    [label pressForDuration:0.60];
    [self wechattextreplace_assertProductionPopup];
}
- (void)testWeChatTextReplaceLongPressOnReplacementEditsExistingRuleWithoutCascade {
    XCUIElement *label = [self wechattextreplace_launch:@"replaced_rule_edit"];
    XCUIElement *effective = self.wechattextreplace_app.staticTexts[@"WeChatTextReplaceE2EEffectiveDisplay"];
    NSPredicate *initialDisplay = [NSPredicate predicateWithFormat:@"label == 'B'"];
    XCTNSPredicateExpectation *initial = [[XCTNSPredicateExpectation alloc] initWithPredicate:initialDisplay object:effective];
    XCTAssertEqual([XCTWaiter waitForExpectations:@[initial] timeout:5], XCTWaiterResultCompleted);
    [label pressForDuration:1.0];
    XCUIElement *alert = self.wechattextreplace_app.alerts[@"编辑已有词句规则"];
    XCTAssertTrue([alert waitForExistenceWithTimeout:5]);
    XCTAssertEqual(alert.textFields.count, 2u);
    XCTAssertEqualObjects([alert.textFields elementBoundByIndex:0].value, @"WeChatTextReplace 原词预填验证");
    XCTAssertEqualObjects([alert.textFields elementBoundByIndex:1].value, @"B");
    XCUIElement *replacement = [alert.textFields elementBoundByIndex:1];
    // The editor should place the caret at the end of the replacement field after presentation.
    // Do not tap the field here: typeText is the user-visible focus regression.
    [replacement typeText:[XCUIKeyboardKeyDelete stringByAppendingString:@"C"]];
    XCTAssertEqualObjects(replacement.value, @"C");
    [alert.buttons[@"保存"] tap];
    NSPredicate *updatedDisplay = [NSPredicate predicateWithFormat:@"label == 'C'"];
    XCTNSPredicateExpectation *updated = [[XCTNSPredicateExpectation alloc] initWithPredicate:updatedDisplay object:effective];
    XCTAssertEqual([XCTWaiter waitForExpectations:@[updated] timeout:5], XCTWaiterResultCompleted);
}

- (void)testWeChatTextReplaceLongPressEditorCanRestoreOriginalWithoutSettingsPage {
    XCUIElement *label = [self wechattextreplace_launch:@"replaced_rule_restore"];
    XCUIElement *effective = self.wechattextreplace_app.staticTexts[@"WeChatTextReplaceE2EEffectiveDisplay"];
    NSPredicate *replaced = [NSPredicate predicateWithFormat:@"label == 'B'"];
    XCTNSPredicateExpectation *initial = [[XCTNSPredicateExpectation alloc] initWithPredicate:replaced object:effective];
    XCTAssertEqual([XCTWaiter waitForExpectations:@[initial] timeout:5], XCTWaiterResultCompleted);
    [label pressForDuration:1.0];
    XCUIElement *alert = self.wechattextreplace_app.alerts[@"编辑已有词句规则"];
    XCTAssertTrue([alert waitForExistenceWithTimeout:5]);
    XCTAssertEqualObjects([alert.textFields elementBoundByIndex:0].value, @"WeChatTextReplace 原词预填验证");
    XCTAssertEqualObjects([alert.textFields elementBoundByIndex:1].value, @"B");
    XCTAssertTrue(self.wechattextreplace_app.buttons[@"WeChatTextReplaceRestoreOriginal"].exists);
    [self.wechattextreplace_app.buttons[@"WeChatTextReplaceRestoreOriginal"] tap];
    CFTimeInterval deadline = NSProcessInfo.processInfo.systemUptime + 5.0;
    while (self.wechattextreplace_app.alerts.count > 0 && NSProcessInfo.processInfo.systemUptime < deadline)
        [NSThread sleepForTimeInterval:0.1];
    XCTAssertEqual(self.wechattextreplace_app.alerts.count, 0u);
    NSPredicate *restored = [NSPredicate predicateWithFormat:@"label == %@", @"WeChatTextReplace 原词预填验证"];
    XCTNSPredicateExpectation *restoredDisplay = [[XCTNSPredicateExpectation alloc] initWithPredicate:restored object:effective];
    XCTAssertEqual([XCTWaiter waitForExpectations:@[restoredDisplay] timeout:5], XCTWaiterResultCompleted);
}

- (void)testWeChatTextReplaceExactButtonTitleRolePrefills {
    XCUIElement *button = [self wechattextreplace_launch:@"role_button"];
    XCTAssertTrue(button.hittable);
    XCUIElement *count = self.wechattextreplace_app.staticTexts[@"WeChatTextReplaceE2EButtonActions"];
    [button tap];
    XCTNSPredicateExpectation *clicked = [[XCTNSPredicateExpectation alloc]
        initWithPredicate:[NSPredicate predicateWithFormat:@"label == 'actions=1'"] object:count];
    XCTAssertEqual([XCTWaiter waitForExpectations:@[clicked] timeout:3], XCTWaiterResultCompleted);
    [self wechattextreplace_assertNoPopup];
    [button pressForDuration:0.60];
    [self wechattextreplace_assertProductionPopup];
    XCUIElement *alert = self.wechattextreplace_app.alerts[@"添加词句规则"];
    [alert.buttons[@"取消"] tap];
    XCTNSPredicateExpectation *dismissed = [[XCTNSPredicateExpectation alloc]
        initWithPredicate:[NSPredicate predicateWithFormat:@"exists == NO"] object:alert];
    XCTAssertEqual([XCTWaiter waitForExpectations:@[dismissed] timeout:5], XCTWaiterResultCompleted);
    XCTAssertEqualObjects(count.label, @"actions=1");
}
- (void)testWeChatTextReplaceWrappedButtonCellLabelRolePrefills {
    [self wechattextreplace_launch:@"role_wrapped_button"];
    XCUIElement *ready = self.wechattextreplace_app.staticTexts[@"WeChatTextReplaceE2EReady"];
    XCUIElement *status = self.wechattextreplace_app.staticTexts[@"WeChatTextReplaceE2EWrappedTouchStatus"];
    XCTAssertEqualObjects(status.label, @"content=pending");
    // UIKit button accessibility may group descendants. Hit the actual cell
    // content center (140pt below the ready label), not a button AX action.
    XCUICoordinate *cell = [[ready coordinateWithNormalizedOffset:CGVectorMake(0.5, 0.5)]
        coordinateWithOffset:CGVectorMake(0.0, 140.0)];
    [cell tap];
    XCTNSPredicateExpectation *ended = [[XCTNSPredicateExpectation alloc]
        initWithPredicate:[NSPredicate predicateWithFormat:@"label == 'content=ended'"] object:status];
    XCTAssertEqual([XCTWaiter waitForExpectations:@[ended] timeout:3], XCTWaiterResultCompleted);
    [self wechattextreplace_assertNoPopup];
    [cell pressForDuration:0.60];
    [self wechattextreplace_assertProductionPopup];
}
- (void)tearDown {
    if (self.wechattextreplace_app) {
        XCTAttachment *screen = [XCTAttachment attachmentWithScreenshot:self.wechattextreplace_app.screenshot];
        screen.name = @"WeChatTextReplaceE2EScreenshot";
        screen.lifetime = XCTAttachmentLifetimeKeepAlways;
        [self addAttachment:screen];
        XCTAttachment *tree = [XCTAttachment attachmentWithString:self.wechattextreplace_app.debugDescription];
        tree.name = @"WeChatTextReplaceE2EAccessibilityTree";
        tree.lifetime = XCTAttachmentLifetimeKeepAlways;
        [self addAttachment:tree];
        [self.wechattextreplace_app terminate];
    }
    [super tearDown];
}
@end
