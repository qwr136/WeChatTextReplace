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
    XCUIElement *label = self.wechattextreplace_app.staticTexts[@"WeChatTextReplaceE2ETarget"];
    if (![mode isEqual:@"opaque"]) XCTAssertTrue([label waitForExistenceWithTimeout:5]);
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
