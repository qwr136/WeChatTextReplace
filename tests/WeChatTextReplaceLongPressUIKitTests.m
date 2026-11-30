// Real UIKit fixtures; the search/delegate implementation is imported, never copied.
// Store/editor/internal-view are explicit test doubles. No WeChat binary is loaded.
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
// This standalone test translation unit imports production implementations only once.
#import "../Sources/WeChatTextReplaceLongPressRecognizer.m"
#import "../Sources/WeChatTextReplaceRules.m"
#import "../Sources/WeChatTextReplaceLongPress.m"

NSNotificationName const WeChatTextReplaceLongPressAddEnabledDidChangeNotification =
    @"WeChatTextReplaceLongPressAddEnabledDidChangeNotification";
NSNotificationName const WeChatTextReplaceLongPressDiagnosticEnabledDidChangeNotification =
    @"WeChatTextReplaceLongPressDiagnosticEnabledDidChangeNotification";
static BOOL WeChatTextReplaceTestDiagnosticEnabled = YES;
static BOOL WeChatTextReplaceTestEnabled = YES;
static char WeChatTextReplaceTestInternalKey;

@implementation WeChatTextReplaceStore
+ (instancetype)wechattextreplace_sharedStore {
    static WeChatTextReplaceStore *store;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ store = [self new]; });
    return store;
}
- (BOOL)wechattextreplace_longPressAddEnabled { return WeChatTextReplaceTestEnabled; }
- (void)wechattextreplace_setLongPressAddEnabled:(BOOL)enabled { WeChatTextReplaceTestEnabled = enabled; }
- (BOOL)wechattextreplace_longPressDiagnosticEnabled { return WeChatTextReplaceTestDiagnosticEnabled; }
- (void)wechattextreplace_setLongPressDiagnosticEnabled:(BOOL)enabled {
    WeChatTextReplaceTestDiagnosticEnabled = enabled;
    [NSNotificationCenter.defaultCenter postNotificationName:WeChatTextReplaceLongPressDiagnosticEnabledDidChangeNotification object:nil];
}
- (void)wechattextreplace_recordLongPressDiagnosticStage:(NSString *)stage { (void)stage; }
- (NSArray<NSString *> *)wechattextreplace_longPressDiagnosticStages { return @[]; }
- (NSArray *)wechattextreplace_rules { return @[]; }
- (BOOL)wechattextreplace_saveRules:(NSArray *)rules { (void)rules; return NO; }
- (BOOL)wechattextreplace_quickAddEnabled { return NO; }
- (void)wechattextreplace_setQuickAddEnabled:(BOOL)enabled { (void)enabled; }
@end

@implementation WeChatTextReplaceRulesController
+ (void)wechattextreplace_presentQuickAddRuleFrom:(UIViewController *)presenter {
    [self wechattextreplace_presentQuickAddRuleFrom:presenter originalText:nil];
}
+ (void)wechattextreplace_presentQuickAddRuleFrom:(UIViewController *)presenter
                                     originalText:(NSString *)text
                                      matchedRule:(NSDictionary<NSString *,NSString *> *)matchedRule {
    (void)matchedRule;
    [self wechattextreplace_presentQuickAddRuleFrom:presenter originalText:text];
}
+ (void)wechattextreplace_presentQuickAddRuleFrom:(UIViewController *)presenter
                                     originalText:(NSString *)text
                                     matchedRules:(NSArray<NSDictionary<NSString *,NSString *> *> *)matchedRules {
    (void)matchedRules;
    [self wechattextreplace_presentQuickAddRuleFrom:presenter originalText:text];
}
+ (void)wechattextreplace_presentQuickAddRuleFrom:(UIViewController *)presenter originalText:(NSString *)text {
    (void)presenter; (void)text;
    [NSException raise:@"WeChatTextReplaceUnexpectedEditor" format:@"Search tests must not open the editor"];
}
@end

void wechattextreplace_markInternalView(UIView *view) {
    objc_setAssociatedObject(view, &WeChatTextReplaceTestInternalKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
BOOL wechattextreplace_isInternalView(UIView *view) {
    return [objc_getAssociatedObject(view, &WeChatTextReplaceTestInternalKey) boolValue];
}

@interface WeChatTextReplacePointInsideNoView : UIView @end
@implementation WeChatTextReplacePointInsideNoView
- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event { (void)point; (void)event; return NO; }
@end
// Class-name exclusion is deliberately exercised, including subclasses.
@interface WeChatTextReplaceMessageCell : UIView @end
@implementation WeChatTextReplaceMessageCell @end
@interface WeChatTextReplaceDerivedMessageCell : WeChatTextReplaceMessageCell @end
@implementation WeChatTextReplaceDerivedMessageCell @end
@interface WeChatTextReplaceMMCPLabel : UILabel @end
@implementation WeChatTextReplaceMMCPLabel @end

// Unknown image/layer subclasses stay fail-closed, even if apparently empty.
@interface WeChatTextReplaceUnknownImageView : UIImageView @end
@implementation WeChatTextReplaceUnknownImageView @end
@interface WeChatTextReplaceDrawingImageView : UIImageView @end
@implementation WeChatTextReplaceDrawingImageView
- (void)drawRect:(CGRect)rect {
    [UIColor.blackColor setFill];
    UIRectFill(rect);
}
@end
@interface WeChatTextReplaceDisplayingImageView : UIImageView @end
@implementation WeChatTextReplaceDisplayingImageView
- (void)displayLayer:(CALayer *)layer { (void)layer; }
@end
@interface WeChatTextReplaceLayerDrawingImageView : UIImageView @end
@implementation WeChatTextReplaceLayerDrawingImageView
- (void)drawLayer:(CALayer *)layer inContext:(CGContextRef)context {
    CGContextSetRGBFillColor(context, 0, 0, 0, 1);
    CGContextFillRect(context, layer.bounds);
}
@end
@interface WeChatTextReplaceTestImageLayer : CALayer @end
@implementation WeChatTextReplaceTestImageLayer @end
@interface WeChatTextReplaceCustomLayerImageView : UIImageView @end
@implementation WeChatTextReplaceCustomLayerImageView
+ (Class)layerClass { return WeChatTextReplaceTestImageLayer.class; }
@end

// A public-getter-only touch double; geometry and hierarchy still belong to UIKit.
// This checks delegate dispatch, not HID events or native gesture recognition.
@interface WeChatTextReplaceTestTouch : UITouch
@property(nonatomic, strong) UIView *wechattextreplace_testView;
@property(nonatomic, strong) UIWindow *wechattextreplace_testWindow;
@property(nonatomic) CGPoint wechattextreplace_testPoint;
@end
@implementation WeChatTextReplaceTestTouch
- (UIView *)view { return self.wechattextreplace_testView; }
- (UIWindow *)window { return self.wechattextreplace_testWindow; }
- (CGPoint)locationInView:(UIView *)view {
    return [view convertPoint:self.wechattextreplace_testPoint fromView:self.wechattextreplace_testWindow];
}
@end

static NSMutableArray<NSDictionary *> *WeChatTextReplaceResults;
static void WeChatTextReplaceRequire(BOOL condition, NSString *message) {
    if (!condition) [NSException raise:@"WeChatTextReplaceAssertion" format:@"%@", message];
}
static UILabel *WeChatTextReplaceLabel(UIView *parent, CGRect frame) {
    UILabel *label = [[WeChatTextReplaceMMCPLabel alloc] initWithFrame:frame];
    label.text = @"First line\n第二行";
    label.numberOfLines = 0;
    label.font = [UIFont systemFontOfSize:18];
    [parent addSubview:label];
    return label;
}
static CGPoint WeChatTextReplacePoint(UIView *root) {
    return [root convertPoint:CGPointMake(60, 60) toView:root.window];
}
static void WeChatTextReplaceExpect(UIView *root, UILabel *expected) {
    UILabel *actual = wechattextreplace_findTextLabelInView(root, WeChatTextReplacePoint(root));
    WeChatTextReplaceRequire(actual == expected,
        [NSString stringWithFormat:@"Expected label identity %@, got %@", expected, actual]);
}
static UIView *WeChatTextReplaceCover(UIView *root, BOOL image, CGRect frame) {
    UIView *view = image ? [[UIImageView alloc] initWithFrame:frame] : [[UIView alloc] initWithFrame:frame];
    view.backgroundColor = UIColor.blackColor;
    view.opaque = YES;
    [root addSubview:view];
    return view;
}
static void WeChatTextReplaceCase(UIWindow *window, NSString *name, void (^body)(UIView *)) {
    UIView *root = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 440)];
    root.backgroundColor = UIColor.clearColor;
    [window.rootViewController.view addSubview:root];
    BOOL passed = YES;
    NSString *detail = @"";
    @try {
        WeChatTextReplaceRequire(NSThread.isMainThread && root.window == window, @"Must run in a live window on main thread");
        body(root);
    } @catch (NSException *exception) {
        passed = NO;
        detail = [NSString stringWithFormat:@"%@: %@", exception.name, exception.reason];
    }
    [root removeFromSuperview];
    WeChatTextReplaceTestEnabled = YES;
    WeChatTextReplaceTestDiagnosticEnabled = YES;
    [WeChatTextReplaceResults addObject:@{@"name": name, @"passed": @(passed), @"detail": detail}];
    NSLog(@"WeChatTextReplace %@ %@ %@", passed ? @"PASS" : @"FAIL", name, detail);
}
// These fixtures deliberately use real UIImage objects, never image mocks.
// An all-clear bitmap must STILL block: this suite does not promise pixel-alpha testing.
static UIImage *WeChatTextReplaceTinyImage(BOOL transparent) {
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat defaultFormat];
    format.scale = 1;
    format.opaque = NO;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(2, 2) format:format];
    UIImage *image = [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        CGContextClearRect(context.CGContext, CGRectMake(0, 0, 2, 2));
        if (!transparent) {
            [UIColor.blackColor setFill];
            [context fillRect:CGRectMake(0, 0, 2, 2)];
        }
    }];
    WeChatTextReplaceRequire(image != nil && image.CGImage != NULL, @"Renderer must produce an actual bitmap");
    return image;
}
static UIView *WeChatTextReplaceImageSearchRoot(UIView *root, BOOL external) {
    if (!external) return root;
    UIView *searchRoot = [[UIView alloc] initWithFrame:root.bounds];
    searchRoot.backgroundColor = UIColor.clearColor;
    [root addSubview:searchRoot];
    return searchRoot;
}
static UIImageView *WeChatTextReplaceEmptyImageCover(UIView *root, Class cls) {
    UIImageView *cover = [[cls alloc] initWithFrame:CGRectMake(40, 40, 80, 80)];
    cover.userInteractionEnabled = NO;
    [root addSubview:cover];
    return cover;
}
static void WeChatTextReplaceExpectAtPoint(UIView *searchRoot, UIView *root, CGPoint point, UILabel *expected) {
    CGPoint windowPoint = [root convertPoint:point toView:root.window];
    UILabel *actual = wechattextreplace_findTextLabelInView(searchRoot, windowPoint);
    WeChatTextReplaceRequire(actual == expected,
        [NSString stringWithFormat:@"Point %@ expected %@, got %@", NSStringFromCGPoint(point), expected, actual]);
}
static void WeChatTextReplaceExpectImageCover(UIView *root, UIView *searchRoot, UILabel *label, BOOL blocks) {
    if (searchRoot != root) {
        UIView *hit = [root hitTest:CGPointMake(60, 60) withEvent:nil];
        WeChatTextReplaceRequire(hit == searchRoot, @"External noninteractive image must be outside the UIKit hit subtree");
    }
    WeChatTextReplaceExpectAtPoint(searchRoot, root, CGPointMake(60, 60), blocks ? nil : label);
    // Starting at the label also exercises foreground siblings outside the search root.
    WeChatTextReplaceExpectAtPoint(label, root, CGPointMake(60, 60), blocks ? nil : label);
}
static void WeChatTextReplaceRunImageGeometryTests(UIWindow *window) {
    for (NSNumber *externalNumber in @[@NO, @YES]) {
        BOOL external = externalNumber.boolValue;
        NSString *scope = external ? @"external" : @"same_subtree";
        for (NSString *mode in @[@"default", @"clear_backgrounds", @"empty_arrays"]) {
            WeChatTextReplaceCase(window, [NSString stringWithFormat:@"empty_image_%@_%@", scope, mode], ^(UIView *root) {
                UIView *searchRoot = WeChatTextReplaceImageSearchRoot(root, external);
                UILabel *label = WeChatTextReplaceLabel(searchRoot, CGRectMake(20, 40, 240, 80));
                UIImageView *cover = WeChatTextReplaceEmptyImageCover(root, UIImageView.class);
                if ([mode isEqual:@"clear_backgrounds"]) {
                    cover.backgroundColor = UIColor.clearColor;
                    cover.layer.backgroundColor = UIColor.clearColor.CGColor;
                }
                if ([mode isEqual:@"empty_arrays"]) {
                    cover.animationImages = @[];
                    cover.highlightedAnimationImages = @[];
                }
                WeChatTextReplaceRequire(object_getClass(cover) == UIImageView.class &&
                    object_getClass(cover.layer) == CALayer.class, @"Empty fixture must use exact UIKit classes");
                WeChatTextReplaceRequire(cover.image == nil && cover.highlightedImage == nil &&
                    cover.animationImages.count == 0 && cover.highlightedAnimationImages.count == 0 &&
                    cover.layer.contents == nil && cover.layer.sublayers.count == 0 &&
                    cover.layer.animationKeys.count == 0, @"Empty fixture must have no rendering payload");
                WeChatTextReplaceExpectImageCover(root, searchRoot, label, NO);
            });
        }
        NSArray<NSString *> *blockingModes = @[@"image", @"transparent_bitmap", @"highlighted_image",
            @"animation_images", @"highlighted_animation_images", @"black_background", @"translucent_background",
            @"layer_background", @"border", @"shadow", @"layer_contents", @"sublayer", @"layer_animation",
            @"unknown_subclass", @"drawRect_override", @"displayLayer_override", @"drawLayer_override", @"custom_layer"];
        for (NSString *mode in blockingModes) {
            WeChatTextReplaceCase(window, [NSString stringWithFormat:@"image_blocks_%@_%@", scope, mode], ^(UIView *root) {
                UIView *searchRoot = WeChatTextReplaceImageSearchRoot(root, external);
                UILabel *label = WeChatTextReplaceLabel(searchRoot, CGRectMake(20, 40, 240, 80));
                Class cls = UIImageView.class;
                if ([mode isEqual:@"unknown_subclass"]) cls = WeChatTextReplaceUnknownImageView.class;
                if ([mode isEqual:@"drawRect_override"]) cls = WeChatTextReplaceDrawingImageView.class;
                if ([mode isEqual:@"displayLayer_override"]) cls = WeChatTextReplaceDisplayingImageView.class;
                if ([mode isEqual:@"drawLayer_override"]) cls = WeChatTextReplaceLayerDrawingImageView.class;
                if ([mode isEqual:@"custom_layer"]) cls = WeChatTextReplaceCustomLayerImageView.class;
                UIImageView *cover = WeChatTextReplaceEmptyImageCover(root, cls);
                if ([mode isEqual:@"image"] || [mode isEqual:@"transparent_bitmap"])
                    cover.image = WeChatTextReplaceTinyImage([mode isEqual:@"transparent_bitmap"]);
                if ([mode isEqual:@"highlighted_image"]) cover.highlightedImage = WeChatTextReplaceTinyImage(NO);
                if ([mode isEqual:@"animation_images"]) cover.animationImages = @[WeChatTextReplaceTinyImage(NO)];
                if ([mode isEqual:@"highlighted_animation_images"]) cover.highlightedAnimationImages = @[WeChatTextReplaceTinyImage(NO)];
                // No startAnimating / highlighted=YES: payload existence alone must fail closed.
                if ([mode isEqual:@"black_background"]) cover.backgroundColor = UIColor.blackColor;
                if ([mode isEqual:@"translucent_background"]) cover.backgroundColor = [UIColor.blackColor colorWithAlphaComponent:0.25];
                if ([mode isEqual:@"layer_background"]) cover.layer.backgroundColor = UIColor.blackColor.CGColor;
                if ([mode isEqual:@"border"]) {
                    cover.layer.borderWidth = 2;
                    cover.layer.borderColor = UIColor.blackColor.CGColor;
                }
                if ([mode isEqual:@"shadow"]) {
                    cover.layer.shadowOpacity = 0.5;
                    cover.layer.shadowColor = UIColor.blackColor.CGColor;
                    cover.layer.shadowRadius = 3;
                    cover.layer.shadowPath = [UIBezierPath bezierPathWithRect:cover.bounds].CGPath;
                }
                if ([mode isEqual:@"layer_contents"]) cover.layer.contents = (__bridge id)WeChatTextReplaceTinyImage(NO).CGImage;
                if ([mode isEqual:@"sublayer"]) {
                    CALayer *layer = [CALayer layer];
                    layer.frame = cover.bounds;
                    layer.backgroundColor = UIColor.blackColor.CGColor;
                    [cover.layer addSublayer:layer];
                }
                if ([mode isEqual:@"layer_animation"]) {
                    CABasicAnimation *animation = [CABasicAnimation animationWithKeyPath:@"opacity"];
                    animation.fromValue = @1;
                    animation.toValue = @0.8;
                    animation.duration = 60;
                    animation.removedOnCompletion = NO;
                    [cover.layer addAnimation:animation forKey:@"wechattextreplace_fixture"];
                    WeChatTextReplaceRequire(cover.layer.animationKeys.count > 0, @"Animation fixture must be installed");
                }
                WeChatTextReplaceExpectImageCover(root, searchRoot, label, YES);
            });
        }
        for (NSString *mode in @[@"hidden", @"zero_alpha"]) {
            WeChatTextReplaceCase(window, [NSString stringWithFormat:@"real_image_invisible_%@_%@", scope, mode], ^(UIView *root) {
                UIView *searchRoot = WeChatTextReplaceImageSearchRoot(root, external);
                UILabel *label = WeChatTextReplaceLabel(searchRoot, CGRectMake(20, 40, 240, 80));
                UIImageView *cover = WeChatTextReplaceEmptyImageCover(root, UIImageView.class);
                cover.image = WeChatTextReplaceTinyImage(NO);
                if ([mode isEqual:@"hidden"]) cover.hidden = YES;
                if ([mode isEqual:@"zero_alpha"]) cover.alpha = 0;
                WeChatTextReplaceExpectImageCover(root, searchRoot, label, NO);
            });
        }
        for (NSNumber *hasImage in @[@NO, @YES]) {
            WeChatTextReplaceCase(window, [NSString stringWithFormat:@"image_geometry_%@_%@", scope,
                hasImage.boolValue ? @"bitmap" : @"empty"], ^(UIView *root) {
                UIView *searchRoot = WeChatTextReplaceImageSearchRoot(root, external);
                UILabel *label = WeChatTextReplaceLabel(searchRoot, CGRectMake(20, 40, 240, 80));
                UIImageView *cover = WeChatTextReplaceEmptyImageCover(root, UIImageView.class);
                if (hasImage.boolValue) cover.image = WeChatTextReplaceTinyImage(NO);
                // Same hierarchy, distinct points; repeat the first point to catch stale/cached verdicts.
                WeChatTextReplaceExpectAtPoint(searchRoot, root, CGPointMake(60, 60), hasImage.boolValue ? nil : label);
                WeChatTextReplaceExpectAtPoint(searchRoot, root, CGPointMake(180, 60), label);
                WeChatTextReplaceExpectAtPoint(searchRoot, root, CGPointMake(300, 200), nil);
                WeChatTextReplaceExpectAtPoint(searchRoot, root, CGPointMake(60, 60), hasImage.boolValue ? nil : label);
                // Conversion must use actual bounds/transform, not a stale frame in root coordinates.
                cover.bounds = CGRectMake(10, 15, 80, 80);
                cover.transform = CGAffineTransformMakeTranslation(100, 0);
                WeChatTextReplaceExpectAtPoint(searchRoot, root, CGPointMake(60, 60), label);
                WeChatTextReplaceExpectAtPoint(searchRoot, root, CGPointMake(180, 60), hasImage.boolValue ? nil : label);
                WeChatTextReplaceExpectAtPoint(label, root, CGPointMake(180, 60), hasImage.boolValue ? nil : label);
            });
        }
    }
}

// Candidate tests use live UIKit views and the real admission delegate/recognizer.
// Calling the helper or reset directly is NOT HID delivery, a state transition,
// native long-press recognition, or proof that the editor was presented.
static WeChatTextReplaceLongPressRecognizer *WeChatTextReplaceCandidateRecognizer(UIWindow *window) {
    WeChatTextReplaceLongPressRecognizer *recognizer = [[WeChatTextReplaceLongPressRecognizer alloc]
                                                       initWithTarget:nil action:NULL];
    // Match production installation; UIKit's bare recognizer default is YES.
    recognizer.cancelsTouchesInView = NO;
    recognizer.wechattextreplace_traceSink = ^(NSUInteger traceID, NSString *event) {
        wechattextreplace_traceEvent(traceID, event);
    };
    [window addGestureRecognizer:recognizer];
    return recognizer;
}
static WeChatTextReplaceLongPressCandidate *WeChatTextReplaceAdmitCandidate(
    WeChatTextReplaceLongPressRecognizer *recognizer, UIView *touchRoot, CGPoint windowPoint) {
    WeChatTextReplaceTestTouch *touch = [WeChatTextReplaceTestTouch new];
    touch.wechattextreplace_testView = touchRoot;
    touch.wechattextreplace_testWindow = touchRoot.window;
    touch.wechattextreplace_testPoint = windowPoint;
    WeChatTextReplaceLongPressDelegate *delegate = [WeChatTextReplaceLongPressDelegate new];
    BOOL accepted = [delegate gestureRecognizer:recognizer shouldReceiveTouch:touch];
    WeChatTextReplaceRequire(accepted, @"Real production delegate must admit the candidate fixture");
    WeChatTextReplaceRequire(recognizer.wechattextreplace_candidate != nil && recognizer.wechattextreplace_traceID != 0,
        @"Admission must establish a candidate and trace without setting recognizer state");
    return recognizer.wechattextreplace_candidate;
}
static void WeChatTextReplaceExpectCandidate(WeChatTextReplaceLongPressRecognizer *recognizer,
    WeChatTextReplaceLongPressCandidate *candidate, CGPoint point, UILabel *expected) {
    for (NSString *phase in @[@"began", @"present"]) {
        UILabel *actual = wechattextreplace_revalidateCandidate(recognizer, candidate, point, phase);
        WeChatTextReplaceRequire(actual == expected,
            [NSString stringWithFormat:@"Helper phase %@ expected original label %@, got %@", phase, expected, actual]);
    }
}
static void WeChatTextReplaceCandidateCase(UIWindow *window, NSString *name,
    void (^body)(UIView *, UILabel *, WeChatTextReplaceLongPressRecognizer *, WeChatTextReplaceLongPressCandidate *)) {
    WeChatTextReplaceCase(window, name, ^(UIView *root) {
        UIView *holder = [[UIView alloc] initWithFrame:root.bounds];
        [root addSubview:holder];
        UIView *touchRoot = [[UIView alloc] initWithFrame:holder.bounds];
        [holder addSubview:touchRoot];
        UILabel *label = WeChatTextReplaceLabel(touchRoot, CGRectMake(20, 40, 240, 80));
        WeChatTextReplaceLongPressRecognizer *recognizer = WeChatTextReplaceCandidateRecognizer(window);
        @try {
            WeChatTextReplaceLongPressCandidate *candidate = WeChatTextReplaceAdmitCandidate(
                recognizer, touchRoot, WeChatTextReplacePoint(root));
            WeChatTextReplaceRequire(candidate.wechattextreplace_label == label &&
                candidate.wechattextreplace_root == touchRoot && candidate.wechattextreplace_labelParent == touchRoot &&
                candidate.wechattextreplace_rootParent == holder && candidate.wechattextreplace_window == window &&
                candidate.wechattextreplace_presenter == window.rootViewController &&
                [candidate.wechattextreplace_text isEqualToString:label.text] &&
                candidate.wechattextreplace_traceID == recognizer.wechattextreplace_traceID &&
                !candidate.wechattextreplace_requested, @"Admission must bind the exact label, ancestry, presenter, text and trace");
            WeChatTextReplaceExpectCandidate(recognizer, candidate, WeChatTextReplacePoint(root), label);
            body(root, label, recognizer, candidate);
        } @finally {
            recognizer.wechattextreplace_traceSink = nil;
            [window removeGestureRecognizer:recognizer];
        }
    });
}
static void WeChatTextReplaceRunCandidateTests(UIWindow *window) {
    WeChatTextReplaceCandidateCase(window, @"candidate_admission_binds_exact_target", ^(UIView *root, UILabel *label,
        WeChatTextReplaceLongPressRecognizer *recognizer, WeChatTextReplaceLongPressCandidate *candidate) {
        WeChatTextReplaceRequire([window hitTest:WeChatTextReplacePoint(root) withEvent:nil] == candidate.wechattextreplace_root,
            @"Initial UIKit hit must be the admitted touch root");
        WeChatTextReplaceExpectCandidate(recognizer, candidate, WeChatTextReplacePoint(root), label);
    });
    WeChatTextReplaceCandidateCase(window, @"candidate_transparent_interactive_hit_drift_preserves_label", ^(UIView *root, UILabel *label,
        WeChatTextReplaceLongPressRecognizer *recognizer, WeChatTextReplaceLongPressCandidate *candidate) {
        UIView *overlay = [[UIView alloc] initWithFrame:root.bounds];
        overlay.backgroundColor = UIColor.clearColor;
        overlay.userInteractionEnabled = YES;
        [root addSubview:overlay];
        CGPoint point = WeChatTextReplacePoint(root);
        WeChatTextReplaceRequire([window hitTest:point withEvent:nil] == overlay, @"Fresh UIKit hit must drift to the new transparent leaf");
        WeChatTextReplaceRequire(wechattextreplace_findTextLabelInView(overlay, point) == nil,
            @"New hit subtree must not contain an alternative target");
        WeChatTextReplaceExpectCandidate(recognizer, candidate, point, label);
        WeChatTextReplaceRequire(candidate.wechattextreplace_label == label, @"Hit drift must not rebind the candidate");
    });
    for (NSString *mode in @[@"black_image", @"black_view", @"control"]) {
        WeChatTextReplaceCandidateCase(window, [@"candidate_new_foreground_rejects_" stringByAppendingString:mode],
            ^(UIView *root, UILabel *label, WeChatTextReplaceLongPressRecognizer *recognizer, WeChatTextReplaceLongPressCandidate *candidate) {
            (void)label;
            UIView *cover;
            if ([mode isEqual:@"control"]) {
                cover = [[UIControl alloc] initWithFrame:CGRectMake(40, 40, 80, 80)];
                [root addSubview:cover];
            } else cover = WeChatTextReplaceCover(root, [mode isEqual:@"black_image"], CGRectMake(40, 40, 80, 80));
            if ([mode isEqual:@"black_image"]) ((UIImageView *)cover).image = WeChatTextReplaceTinyImage(NO);
            cover.userInteractionEnabled = YES;
            WeChatTextReplaceRequire([window hitTest:WeChatTextReplacePoint(root) withEvent:nil] == cover,
                @"New foreground fixture must receive UIKit's current hit");
            WeChatTextReplaceExpectCandidate(recognizer, candidate, WeChatTextReplacePoint(root), nil);
        });
    }
    // Unlike siblings, these overlays are children of the bound UILabel itself.
    for (NSString *mode in @[@"black_view", @"control", @"image", @"transparent", @"hidden", @"off_point"]) {
        WeChatTextReplaceCase(window, [@"candidate_label_child_" stringByAppendingString:mode], ^(UIView *root) {
            UILabel *label = WeChatTextReplaceLabel(root, CGRectMake(20, 40, 240, 80));
            label.userInteractionEnabled = YES;
            CGPoint point = WeChatTextReplacePoint(root);
            WeChatTextReplaceLongPressRecognizer *recognizer = WeChatTextReplaceCandidateRecognizer(window);
            @try {
                WeChatTextReplaceRequire([window hitTest:point withEvent:nil] == label,
                    @"Child fixture must initially hit the interactive label itself");
                WeChatTextReplaceLongPressCandidate *candidate = WeChatTextReplaceAdmitCandidate(recognizer, label, point);
                WeChatTextReplaceRequire(candidate.wechattextreplace_root == label && candidate.wechattextreplace_label == label,
                    @"Delegate must bind the label as both the touch root and original target");
                WeChatTextReplaceExpectCandidate(recognizer, candidate, point, label);
                UIView *child;
                if ([mode isEqual:@"control"]) child = [[UIControl alloc] initWithFrame:label.bounds];
                else if ([mode isEqual:@"image"]) {
                    UIImageView *image = [[UIImageView alloc] initWithFrame:label.bounds];
                    image.image = WeChatTextReplaceTinyImage(NO);
                    child = image;
                } else {
                    child = [[UIView alloc] initWithFrame:label.bounds];
                    child.backgroundColor = [mode isEqual:@"transparent"] ? UIColor.clearColor : UIColor.blackColor;
                }
                child.userInteractionEnabled = YES;
                if ([mode isEqual:@"hidden"]) child.hidden = YES;
                if ([mode isEqual:@"off_point"]) child.frame = CGRectMake(150, 40, 30, 30);
                [label addSubview:child];
                BOOL nonHit = [mode isEqual:@"hidden"] || [mode isEqual:@"off_point"];
                WeChatTextReplaceRequire([window hitTest:point withEvent:nil] == (nonHit ? label : child),
                    @"Visible on-point child must become the real hit leaf; hidden/off-point child must not");
                BOOL allowed = nonHit || [mode isEqual:@"transparent"];
                WeChatTextReplaceExpectCandidate(recognizer, candidate, point, allowed ? label : nil);
                WeChatTextReplaceRequire(candidate.wechattextreplace_label == label && candidate.wechattextreplace_root == label,
                    @"Child revalidation must never select or bind a replacement target");
            } @finally {
                recognizer.wechattextreplace_traceSink = nil;
                [window removeGestureRecognizer:recognizer];
            }
        });
    }
    for (NSString *mode in @[@"label_removed", @"other_window", @"text_changed", @"label_reparented",
                             @"root_reparented", @"control_ancestor", @"root_removed"]) {
        WeChatTextReplaceCandidateCase(window, [@"candidate_mutation_rejects_" stringByAppendingString:mode],
            ^(UIView *root, UILabel *label, WeChatTextReplaceLongPressRecognizer *recognizer, WeChatTextReplaceLongPressCandidate *candidate) {
            UIWindow *otherWindow = nil;
            NSString *snapshot = [candidate.wechattextreplace_text copy];
            @try {
                if ([mode isEqual:@"label_removed"]) [label removeFromSuperview];
                if ([mode isEqual:@"other_window"]) {
                    otherWindow = window.windowScene != nil ? [[UIWindow alloc] initWithWindowScene:window.windowScene] :
                        [[UIWindow alloc] initWithFrame:window.bounds];
                    otherWindow.rootViewController = [UIViewController new];
                    // A hidden window need not attach its root controller's view.
                    // Make the fixture live before asserting a real window transfer.
                    [otherWindow makeKeyAndVisible];
                    [otherWindow layoutIfNeeded];
                    [otherWindow.rootViewController.view addSubview:label];
                    WeChatTextReplaceRequire(label.window == otherWindow && label.window != window,
                        @"Candidate must actually move into another UIKit window");
                }
                if ([mode isEqual:@"text_changed"]) {
                    label.text = @"Reused cell now displays different text";
                    WeChatTextReplaceRequire([candidate.wechattextreplace_text isEqualToString:snapshot],
                        @"Candidate's copied text must remain the admission snapshot");
                }
                if ([mode isEqual:@"label_reparented"] || [mode isEqual:@"root_reparented"]) {
                    UIView *newParent = [[UIView alloc] initWithFrame:root.bounds];
                    UIView *oldParent = [mode isEqual:@"label_reparented"] ? candidate.wechattextreplace_root :
                        candidate.wechattextreplace_rootParent;
                    [oldParent addSubview:newParent];
                    [newParent addSubview:[mode isEqual:@"label_reparented"] ? label : candidate.wechattextreplace_root];
                    WeChatTextReplaceRequire(label.window == window, @"Reparent fixture must remain in the original window");
                }
                if ([mode isEqual:@"control_ancestor"]) {
                    UIControl *control = [[UIControl alloc] initWithFrame:root.bounds];
                    [root addSubview:control];
                    [control addSubview:candidate.wechattextreplace_rootParent];
                    WeChatTextReplaceRequire(label.superview == candidate.wechattextreplace_labelParent &&
                        candidate.wechattextreplace_root.superview == candidate.wechattextreplace_rootParent,
                        @"Control ancestor test must preserve both recorded immediate parents");
                }
                if ([mode isEqual:@"root_removed"]) [candidate.wechattextreplace_root removeFromSuperview];
                WeChatTextReplaceExpectCandidate(recognizer, candidate, WeChatTextReplacePoint(root), nil);
            } @finally {
                if (otherWindow != nil) {
                    [label removeFromSuperview];
                    otherWindow.hidden = YES;
                    [window makeKeyAndVisible];
                }
            }
        });
    }
    WeChatTextReplaceCandidateCase(window, @"candidate_reset_clears_binding_and_rejects_old_candidate", ^(UIView *root, UILabel *label,
        WeChatTextReplaceLongPressRecognizer *recognizer, WeChatTextReplaceLongPressCandidate *candidate) {
        (void)label;
        // reset is tested only as cleanup. No setter/KVC/subclass fabricates a gesture state.
        [recognizer reset];
        WeChatTextReplaceRequire(recognizer.wechattextreplace_candidate == nil && recognizer.wechattextreplace_traceID == 0,
            @"Production reset must clear both the strong candidate and trace identity");
        WeChatTextReplaceExpectCandidate(recognizer, candidate, WeChatTextReplacePoint(root), nil);
    });
    WeChatTextReplaceCase(window, @"candidate_weak_label_does_not_prevent_deallocation", ^(UIView *root) {
        UIView *touchRoot = [[UIView alloc] initWithFrame:root.bounds];
        [root addSubview:touchRoot];
        WeChatTextReplaceLongPressRecognizer *recognizer = WeChatTextReplaceCandidateRecognizer(window);
        __weak UILabel *weakLabel = nil;
        WeChatTextReplaceLongPressCandidate *candidate = nil;
        CGPoint point = WeChatTextReplacePoint(root);
        @try {
            @autoreleasepool {
                UILabel *label = WeChatTextReplaceLabel(touchRoot, CGRectMake(20, 40, 240, 80));
                weakLabel = label;
                candidate = WeChatTextReplaceAdmitCandidate(recognizer, touchRoot, point);
                WeChatTextReplaceRequire(candidate.wechattextreplace_label == label, @"Weak fixture must first bind a real label");
                [label removeFromSuperview];
            }
            WeChatTextReplaceRequire(weakLabel == nil && candidate.wechattextreplace_label == nil,
                @"A live recognizer and candidate must not keep a removed label alive after autorelease drainage");
            WeChatTextReplaceRequire(recognizer.wechattextreplace_candidate == candidate && candidate.wechattextreplace_text.length > 0,
                @"Recognizer should retain only the binding and its text snapshot, not the label");
            WeChatTextReplaceExpectCandidate(recognizer, candidate, point, nil);
        } @finally {
            recognizer.wechattextreplace_traceSink = nil;
            [window removeGestureRecognizer:recognizer];
        }
    });
    WeChatTextReplaceCandidateCase(window, @"candidate_same_trace_second_touch_cannot_replace_first", ^(UIView *root, UILabel *label,
        WeChatTextReplaceLongPressRecognizer *recognizer, WeChatTextReplaceLongPressCandidate *candidate) {
        NSUInteger traceID = recognizer.wechattextreplace_traceID;
        NSString *text = [candidate.wechattextreplace_text copy];
        UIView *secondRoot = [[UIView alloc] initWithFrame:CGRectMake(20, 180, 240, 100)];
        [root addSubview:secondRoot];
        UILabel *secondLabel = WeChatTextReplaceLabel(secondRoot, CGRectMake(0, 0, 220, 80));
        secondLabel.text = @"A separate eligible second target";
        CGPoint secondPoint = [secondRoot convertPoint:CGPointMake(30, 30) toView:window];
        WeChatTextReplaceRequire(wechattextreplace_findTextLabelInView(secondRoot, secondPoint) == secondLabel,
            @"Second touch must independently satisfy the original admission search");
        WeChatTextReplaceLongPressCandidate *after = WeChatTextReplaceAdmitCandidate(recognizer, secondRoot, secondPoint);
        WeChatTextReplaceRequire(after == candidate && recognizer.wechattextreplace_traceID == traceID &&
            candidate.wechattextreplace_traceID == traceID && candidate.wechattextreplace_label == label &&
            candidate.wechattextreplace_root != secondRoot && [candidate.wechattextreplace_text isEqualToString:text],
            @"Second admitted touch must preserve the first candidate object, label, root, text and trace");
        WeChatTextReplaceExpectCandidate(recognizer, candidate, WeChatTextReplacePoint(root), label);
        WeChatTextReplaceExpectCandidate(recognizer, candidate, secondPoint, nil);
    });
}

// Role fixtures model UIKit/runtime structure only; they do not load a WeChat binary.
static CGPoint WeChatTextReplaceRolePoint(UIView *view) {
    return [view convertPoint:CGPointMake(CGRectGetMidX(view.bounds), CGRectGetMidY(view.bounds)) toView:view.window];
}
static void WeChatTextReplaceRejectRoleTouch(WeChatTextReplaceLongPressRecognizer *recognizer, UIView *view, CGPoint point) {
    WeChatTextReplaceTestTouch *touch = [WeChatTextReplaceTestTouch new];
    touch.wechattextreplace_testView = view;
    touch.wechattextreplace_testWindow = view.window;
    touch.wechattextreplace_testPoint = point;
    WeChatTextReplaceLongPressDelegate *delegate = [WeChatTextReplaceLongPressDelegate new];
    WeChatTextReplaceRequire(![delegate gestureRecognizer:recognizer shouldReceiveTouch:touch], @"Non-role/unsafe touch must be rejected by production admission");
    WeChatTextReplaceRequire(recognizer.wechattextreplace_candidate == nil, @"Rejected touch must not create a candidate");
}
static void WeChatTextReplaceAssertBoundRole(WeChatTextReplaceLongPressRecognizer *recognizer,
    WeChatTextReplaceLongPressCandidate *candidate, UILabel *label, UIView *owner, NSObject *identity, NSUInteger kind, CGPoint point) {
    WeChatTextReplaceRequire(candidate.wechattextreplace_label == label && candidate.wechattextreplace_root == owner &&
        candidate.wechattextreplace_roleKind == kind && candidate.wechattextreplace_roleOwner == owner &&
        candidate.wechattextreplace_roleIdentity == identity, @"Admission must bind only the role's exact label/owner/identity/kind");
    WeChatTextReplaceExpectCandidate(recognizer, candidate, point, label);
}
static Class WeChatTextReplaceRuntimeFixtureClass(const char *name, Class parent, const char *field, const char *type) {
    Class cls = objc_getClass(name);
    if (cls == Nil) {
        cls = objc_allocateClassPair(parent, name, 0);
        WeChatTextReplaceRequire(cls != Nil, @"Runtime fixture class allocation failed");
        if (field != NULL) {
            uint8_t alignment = sizeof(id) == 8 ? 3 : 2;
            WeChatTextReplaceRequire(class_addIvar(cls, field, sizeof(id), alignment, type), @"Runtime fixture ivar allocation failed");
        }
        objc_registerClassPair(cls);
    }
    WeChatTextReplaceRequire(class_getSuperclass(cls) == parent, @"Existing fixture name must have the expected superclass; never replace it");
    if (field != NULL) {
        Ivar ivar = class_getInstanceVariable(cls, field);
        WeChatTextReplaceRequire(ivar != NULL && strcmp(ivar_getTypeEncoding(ivar), type) == 0, @"Existing fixture must expose the exact typed object ivar");
    }
    return cls;
}
static void WeChatTextReplaceSetRoleIvar(UIView *cell, const char *field, id value) {
    Ivar ivar = class_getInstanceVariable(object_getClass(cell), field);
    WeChatTextReplaceRequire(ivar != NULL, @"Role fixture ivar must exist");
    object_setIvar(cell, ivar, value);
}
@interface WeChatTextReplaceMemberRoleFixture : NSObject
@property(nonatomic, strong) UIView *cell;
@property(nonatomic, strong) UIView *content;
@property(nonatomic, strong) UILabel *nameLabel;
@property(nonatomic, strong) UILabel *bodyLabel;
@property(nonatomic, strong) UIImageView *avatar;
@end
@implementation WeChatTextReplaceMemberRoleFixture @end
static WeChatTextReplaceMemberRoleFixture *WeChatTextReplaceMakeMemberFixture(UIView *root) {
    Class base = WeChatTextReplaceRuntimeFixtureClass("BaseChatCellView", UIView.class, NULL, NULL);
    Class message = WeChatTextReplaceRuntimeFixtureClass("BaseMessageCellView", base, "m_contentView", "@\"UIView\"");
    Class common = WeChatTextReplaceRuntimeFixtureClass("CommonMessageCellView", message, "m_chatRoomNameLabel", "@\"UILabel\"");
    WeChatTextReplaceMemberRoleFixture *fixture = [WeChatTextReplaceMemberRoleFixture new];
    fixture.cell = [[common alloc] initWithFrame:root.bounds];
    [root addSubview:fixture.cell];
    fixture.content = [[UIView alloc] initWithFrame:CGRectMake(20, 150, 260, 180)];
    [fixture.cell addSubview:fixture.content];
    UIView *nameHolder = [[UIView alloc] initWithFrame:CGRectMake(70, 40, 180, 50)];
    nameHolder.userInteractionEnabled = NO;
    [fixture.cell addSubview:nameHolder];
    fixture.nameLabel = WeChatTextReplaceLabel(nameHolder, nameHolder.bounds);
    fixture.nameLabel.text = @"同名群成员";
    fixture.bodyLabel = WeChatTextReplaceLabel(fixture.content, CGRectMake(10, 20, 230, 50));
    fixture.bodyLabel.text = fixture.nameLabel.text;
    fixture.avatar = [[UIImageView alloc] initWithFrame:CGRectMake(10, 40, 40, 40)];
    fixture.avatar.image = WeChatTextReplaceTinyImage(NO);
    [fixture.cell addSubview:fixture.avatar];
    WeChatTextReplaceSetRoleIvar(fixture.cell, "m_contentView", fixture.content);
    WeChatTextReplaceSetRoleIvar(fixture.cell, "m_chatRoomNameLabel", fixture.nameLabel);
    return fixture;
}
static void WeChatTextReplaceMemberRoleCase(UIWindow *window, NSString *name,
    void (^body)(UIView *, WeChatTextReplaceMemberRoleFixture *, WeChatTextReplaceLongPressRecognizer *)) {
    WeChatTextReplaceCase(window, name, ^(UIView *root) {
        WeChatTextReplaceMemberRoleFixture *fixture = WeChatTextReplaceMakeMemberFixture(root);
        WeChatTextReplaceLongPressRecognizer *recognizer = WeChatTextReplaceCandidateRecognizer(window);
        @try { body(root, fixture, recognizer); }
        @finally {
            WeChatTextReplaceSetRoleIvar(fixture.cell, "m_chatRoomNameLabel", nil);
            WeChatTextReplaceSetRoleIvar(fixture.cell, "m_contentView", nil);
            recognizer.wechattextreplace_traceSink = nil;
            [window removeGestureRecognizer:recognizer];
        }
    });
}

static void WeChatTextReplaceRunMemberRoleTests(UIWindow *window) {
    WeChatTextReplaceMemberRoleCase(window, @"role_member_parent_cell_admits_only_owned_nickname",
        ^(UIView *root, WeChatTextReplaceMemberRoleFixture *f, WeChatTextReplaceLongPressRecognizer *r) {
        (void)root;
        CGPoint point = WeChatTextReplaceRolePoint(f.nameLabel);
        WeChatTextReplaceRequire([window hitTest:point withEvent:nil] == f.cell, @"Noninteractive nickname must yield an actual parent-cell hit");
        WeChatTextReplaceRequire([f.bodyLabel.text isEqualToString:f.nameLabel.text] && ![f.nameLabel isDescendantOfView:f.content],
            @"Nickname must sit outside content even when body text is identical");
        WeChatTextReplaceLongPressCandidate *c = WeChatTextReplaceAdmitCandidate(r, f.cell, point);
        WeChatTextReplaceAssertBoundRole(r, c, f.nameLabel, f.cell, f.cell, 2, point);
    });
    for (NSString *mode in @[@"body", @"avatar", @"nil_name", @"wrong_name", @"nil_content", @"wrong_content", @"name_in_content", @"name_in_control"]) {
        WeChatTextReplaceMemberRoleCase(window, [@"role_member_admission_rejects_" stringByAppendingString:mode],
            ^(UIView *root, WeChatTextReplaceMemberRoleFixture *f, WeChatTextReplaceLongPressRecognizer *r) {
            (void)root;
            if ([mode isEqual:@"nil_name"]) WeChatTextReplaceSetRoleIvar(f.cell, "m_chatRoomNameLabel", nil);
            if ([mode isEqual:@"wrong_name"]) WeChatTextReplaceSetRoleIvar(f.cell, "m_chatRoomNameLabel", f.content);
            if ([mode isEqual:@"nil_content"]) WeChatTextReplaceSetRoleIvar(f.cell, "m_contentView", nil);
            if ([mode isEqual:@"wrong_content"]) WeChatTextReplaceSetRoleIvar(f.cell, "m_contentView", @"not a view");
            if ([mode isEqual:@"name_in_content"]) {
                [f.content addSubview:f.nameLabel];
                f.nameLabel.frame = CGRectMake(10, 90, 180, 50);
            }
            if ([mode isEqual:@"name_in_control"]) {
                UIControl *control = [[UIControl alloc] initWithFrame:CGRectMake(70, 40, 180, 50)];
                [f.cell addSubview:control];
                [control addSubview:f.nameLabel];
                f.nameLabel.frame = control.bounds;
            }
            CGPoint point = WeChatTextReplaceRolePoint([mode isEqual:@"body"] ? f.bodyLabel :
                ([mode isEqual:@"avatar"] ? f.avatar : f.nameLabel));
            WeChatTextReplaceRejectRoleTouch(r, f.cell, point);
        });
    }
    WeChatTextReplaceCase(window, @"role_member_unknown_message_cell_does_not_generalize", ^(UIView *root) {
        UIView *unknown = [[WeChatTextReplaceMessageCell alloc] initWithFrame:root.bounds];
        [root addSubview:unknown];
        UILabel *label = WeChatTextReplaceLabel(unknown, CGRectMake(70, 40, 180, 50));
        label.text = @"同名群成员";
        WeChatTextReplaceLongPressRecognizer *r = WeChatTextReplaceCandidateRecognizer(window);
        @try {
            WeChatTextReplaceRequire(wechattextreplace_roleAtPoint(unknown, WeChatTextReplaceRolePoint(label)) == nil,
                @"A similar cell name/text without the known runtime ownership fields is not a member role");
            WeChatTextReplaceRejectRoleTouch(r, unknown, WeChatTextReplaceRolePoint(label));
        } @finally { r.wechattextreplace_traceSink = nil; [window removeGestureRecognizer:r]; }
    });
    for (NSString *mode in @[@"other_label", @"enter_content", @"opaque_overlay", @"control_overlay", @"transparent_overlay", @"hidden_overlay", @"off_point_overlay"]) {
        WeChatTextReplaceMemberRoleCase(window, [@"role_member_revalidation_" stringByAppendingString:mode],
            ^(UIView *root, WeChatTextReplaceMemberRoleFixture *f, WeChatTextReplaceLongPressRecognizer *r) {
            CGPoint point = WeChatTextReplaceRolePoint(f.nameLabel);
            WeChatTextReplaceLongPressCandidate *c = WeChatTextReplaceAdmitCandidate(r, f.cell, point);
            WeChatTextReplaceAssertBoundRole(r, c, f.nameLabel, f.cell, f.cell, 2, point);
            BOOL allowed = [mode isEqual:@"transparent_overlay"] || [mode isEqual:@"hidden_overlay"] || [mode isEqual:@"off_point_overlay"];
            if ([mode isEqual:@"other_label"]) {
                UILabel *other = WeChatTextReplaceLabel(f.cell, CGRectMake(70, 100, 180, 30));
                other.text = f.nameLabel.text;
                WeChatTextReplaceSetRoleIvar(f.cell, "m_chatRoomNameLabel", other);
            } else if ([mode isEqual:@"enter_content"]) {
                // Move the owning content region around the nickname's parent without
                // changing labelParent/rootParent: only the semantic role has changed.
                UIView *nameParent = f.nameLabel.superview;
                [f.content addSubview:nameParent];
                nameParent.frame = CGRectMake(10, 90, 180, 50);
                WeChatTextReplaceRequire(f.nameLabel.superview == c.wechattextreplace_labelParent &&
                    f.cell.superview == c.wechattextreplace_rootParent, @"Entering content must invalidate the role even with unchanged immediate parents");
                point = WeChatTextReplaceRolePoint(f.nameLabel);
            } else {
                CGRect frame = [f.nameLabel convertRect:f.nameLabel.bounds toView:root];
                UIView *overlay = [mode isEqual:@"control_overlay"] ? [[UIControl alloc] initWithFrame:frame] : [[UIView alloc] initWithFrame:frame];
                overlay.backgroundColor = [mode isEqual:@"transparent_overlay"] ? UIColor.clearColor : UIColor.blackColor;
                if ([mode isEqual:@"hidden_overlay"]) overlay.hidden = YES;
                if ([mode isEqual:@"off_point_overlay"]) overlay.frame = CGRectMake(280, 350, 20, 20);
                [root addSubview:overlay];
            }
            WeChatTextReplaceExpectCandidate(r, c, point, allowed ? f.nameLabel : nil);
            WeChatTextReplaceRequire(c.wechattextreplace_label == f.nameLabel, @"Role revalidation must never retarget the original candidate");
        });
    }
}

static void WeChatTextReplaceNavigationRoleCase(UIWindow *window, NSString *name,
    void (^body)(UIView *, UINavigationBar *, UINavigationItem *, UIControl *, UILabel *, WeChatTextReplaceLongPressRecognizer *)) {
    WeChatTextReplaceCase(window, name, ^(UIView *root) {
        UINavigationBar *bar = [[UINavigationBar alloc] initWithFrame:CGRectMake(0, 20, 320, 44)];
        UINavigationItem *item = [[UINavigationItem alloc] initWithTitle:@"同名群成员"];
        UIControl *host = [[UIControl alloc] initWithFrame:CGRectMake(0, 0, 140, 36)];
        UILabel *label = WeChatTextReplaceLabel(host, CGRectInset(host.bounds, 4, 4));
        label.text = item.title;
        label.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        item.titleView = host;
        [bar setItems:@[item] animated:NO];
        [root addSubview:bar];
        [root layoutIfNeeded];
        [bar layoutIfNeeded];
        WeChatTextReplaceRequire([host isDescendantOfView:bar] && label.window == window,
            @"Fixture must use UINavigationBar's actual installed topItem.titleView");
        WeChatTextReplaceLongPressRecognizer *r = WeChatTextReplaceCandidateRecognizer(window);
        @try { body(root, bar, item, host, label, r); }
        @finally { r.wechattextreplace_traceSink = nil; [window removeGestureRecognizer:r]; }
    });
}
static void WeChatTextReplaceRunNavigationRoleTests(UIWindow *window) {
    WeChatTextReplaceCase(window, @"role_navigation_title_host_replaced_reuses_label_subtree", ^(UIView *root) {
        UINavigationBar *bar = [[UINavigationBar alloc] initWithFrame:CGRectMake(0, 20, 320, 44)];
        UINavigationItem *item = [[UINavigationItem alloc] initWithTitle:@"群名"];
        UIView *oldHost = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 140, 36)];
        UILabel *label = WeChatTextReplaceLabel(oldHost, oldHost.bounds);
        item.titleView = oldHost;
        [bar setItems:@[item] animated:NO];
        [root addSubview:bar]; [bar layoutIfNeeded];
        WeChatTextReplaceLongPressRecognizer *r = WeChatTextReplaceCandidateRecognizer(window);
        @try {
            WeChatTextReplaceLongPressCandidate *c = WeChatTextReplaceAdmitCandidate(r, oldHost, WeChatTextReplaceRolePoint(label));
            WeChatTextReplaceRequire(c.wechattextreplace_roleTitleHost == oldHost, @"Title host must be bound at admission");
            UIView *newHost = [[UIView alloc] initWithFrame:oldHost.bounds];
            item.titleView = newHost; [bar layoutIfNeeded];
            oldHost.frame = newHost.bounds; [newHost addSubview:oldHost];
            WeChatTextReplaceRequire(label.superview == oldHost && bar.topItem == item && label.window == window,
                @"Only title host identity changes, not label's direct parent/item/window");
            WeChatTextReplaceExpectCandidate(r, c, WeChatTextReplaceRolePoint(label), nil);
        } @finally { r.wechattextreplace_traceSink = nil; [window removeGestureRecognizer:r]; }
    });
    WeChatTextReplaceNavigationRoleCase(window, @"role_navigation_control_title_view_admits_exact_label",
        ^(UIView *root, UINavigationBar *bar, UINavigationItem *item, UIControl *host, UILabel *label, WeChatTextReplaceLongPressRecognizer *r) {
        (void)root;
        CGPoint point = WeChatTextReplaceRolePoint(label);
        WeChatTextReplaceRequire([window hitTest:point withEvent:nil] == host, @"Actual title UIControl must receive the hit");
        WeChatTextReplaceLongPressCandidate *c = WeChatTextReplaceAdmitCandidate(r, host, point);
        WeChatTextReplaceAssertBoundRole(r, c, label, bar, item, 1, point);
    });
    for (NSString *mode in @[@"back_button", @"search_field", @"nested_button", @"same_word_body"]) {
        WeChatTextReplaceNavigationRoleCase(window, [@"role_navigation_rejects_" stringByAppendingString:mode],
            ^(UIView *root, UINavigationBar *bar, UINavigationItem *item, UIControl *host, UILabel *label, WeChatTextReplaceLongPressRecognizer *r) {
            UIView *touchView = nil;
            UIView *pointView = nil;
            if ([mode isEqual:@"back_button"]) {
                UIButton *back = [UIButton buttonWithType:UIButtonTypeSystem];
                back.frame = CGRectMake(0, 0, 64, 32);
                [back setTitle:label.text forState:UIControlStateNormal];
                item.leftBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:back];
                [bar layoutIfNeeded];
                touchView = back;
                pointView = back;
            } else if ([mode isEqual:@"search_field"]) {
                UITextField *field = [[UITextField alloc] initWithFrame:CGRectMake(0, 0, 140, 36)];
                field.text = label.text;
                item.titleView = field;
                [bar layoutIfNeeded];
                touchView = field;
                pointView = field;
            } else if ([mode isEqual:@"nested_button"]) {
                UIButton *button = [[UIButton alloc] initWithFrame:host.bounds];
                [host addSubview:button];
                [button addSubview:label];
                label.frame = CGRectInset(button.bounds, 4, 4);
                touchView = host; // Even starting above the button must not bless its nested label.
                pointView = label;
            } else {
                UIView *body = [[WeChatTextReplaceMessageCell alloc] initWithFrame:CGRectMake(0, 120, 300, 180)];
                [root addSubview:body];
                UILabel *sameText = WeChatTextReplaceLabel(body, CGRectMake(20, 30, 220, 60));
                sameText.text = label.text;
                touchView = body;
                pointView = sameText;
            }
            WeChatTextReplaceRequire(touchView.window == window && pointView.window == window, @"Negative role fixture must remain in the live window");
            WeChatTextReplaceRejectRoleTouch(r, touchView, WeChatTextReplaceRolePoint(pointView));
        });
    }
    for (NSString *mode in @[@"top_item", @"title_view"]) {
        WeChatTextReplaceNavigationRoleCase(window, [@"role_navigation_identity_rejects_replaced_" stringByAppendingString:mode],
            ^(UIView *root, UINavigationBar *bar, UINavigationItem *item, UIControl *host, UILabel *label, WeChatTextReplaceLongPressRecognizer *r) {
            (void)root;
            CGPoint point = WeChatTextReplaceRolePoint(label);
            WeChatTextReplaceLongPressCandidate *c = WeChatTextReplaceAdmitCandidate(r, host, point);
            WeChatTextReplaceAssertBoundRole(r, c, label, bar, item, 1, point);
            if ([mode isEqual:@"top_item"]) {
                UINavigationItem *replacement = [[UINavigationItem alloc] initWithTitle:item.title];
                item.titleView = nil;
                replacement.titleView = host;
                [bar setItems:@[replacement] animated:NO];
                [bar layoutIfNeeded];
                WeChatTextReplaceRequire(bar.topItem != item && [label isDescendantOfView:bar],
                    @"Top-item identity must change while the original label remains under the bar");
                point = WeChatTextReplaceRolePoint(label);
            } else {
                UIControl *replacement = [[UIControl alloc] initWithFrame:host.bounds];
                UILabel *sameText = WeChatTextReplaceLabel(replacement, CGRectInset(replacement.bounds, 4, 4));
                sameText.text = label.text;
                item.titleView = replacement;
                [bar layoutIfNeeded];
                WeChatTextReplaceRequire(item.titleView != host, @"Top-item title host must actually change");
            }
            WeChatTextReplaceExpectCandidate(r, c, point, nil);
        });
    }
    for (NSString *mode in @[@"opaque", @"control", @"transparent", @"hidden", @"off_point", @"clipped", @"hidden_label"]) {
        WeChatTextReplaceNavigationRoleCase(window, [@"role_navigation_geometry_revalidation_" stringByAppendingString:mode],
            ^(UIView *root, UINavigationBar *bar, UINavigationItem *item, UIControl *host, UILabel *label, WeChatTextReplaceLongPressRecognizer *r) {
            CGPoint point = WeChatTextReplaceRolePoint(label);
            WeChatTextReplaceLongPressCandidate *c = WeChatTextReplaceAdmitCandidate(r, host, point);
            WeChatTextReplaceAssertBoundRole(r, c, label, bar, item, 1, point);
            BOOL allowed = [mode isEqual:@"transparent"] || [mode isEqual:@"hidden"] || [mode isEqual:@"off_point"];
            if ([mode isEqual:@"clipped"]) {
                host.clipsToBounds = YES;
                label.frame = CGRectOffset(label.frame, host.bounds.size.width + 20, 0);
                point = WeChatTextReplaceRolePoint(label);
                WeChatTextReplaceRequire(!CGRectContainsPoint(host.bounds, [host convertPoint:point fromView:window]),
                    @"Clipping fixture must keep the label's hit point outside the title host bounds");
            }
            else if ([mode isEqual:@"hidden_label"]) label.hidden = YES;
            else {
                CGRect frame = [label convertRect:label.bounds toView:root];
                UIView *overlay = [mode isEqual:@"control"] ? [[UIControl alloc] initWithFrame:frame] : [[UIView alloc] initWithFrame:frame];
                overlay.backgroundColor = [mode isEqual:@"transparent"] ? UIColor.clearColor : UIColor.blackColor;
                if ([mode isEqual:@"hidden"]) overlay.hidden = YES;
                if ([mode isEqual:@"off_point"]) overlay.frame = CGRectMake(280, 350, 20, 20);
                [root addSubview:overlay];
            }
            WeChatTextReplaceExpectCandidate(r, c, point, allowed ? label : nil);
        });
    }
}

// Public-getter test double: real UIKit hierarchy/UILabel, independently controlled
// title content and visibility. Native UIButton positive cases below remain unchanged.
@interface WeChatTextReplaceControlledTitleButton : UIButton
@property(nonatomic, strong) UILabel *wechattextreplace_fixtureLabel;
@property(nonatomic, copy) NSString *wechattextreplace_fixtureTitle;
@end
@implementation WeChatTextReplaceControlledTitleButton
- (UILabel *)titleLabel { return self.wechattextreplace_fixtureLabel ?: [super titleLabel]; }
- (NSString *)currentTitle { return self.wechattextreplace_fixtureTitle; }
- (NSAttributedString *)currentAttributedTitle { return nil; }
- (void)layoutSubviews { /* Explicit fixture geometry; no UIKit title synchronization. */ }
@end
static UIButton *WeChatTextReplaceControlledButton(UIView *parent) {
    WeChatTextReplaceControlledTitleButton *b = [[WeChatTextReplaceControlledTitleButton alloc] initWithFrame:CGRectMake(30, 40, 260, 80)];
    b.wechattextreplace_fixtureTitle = @"fixture-title";
    b.wechattextreplace_fixtureLabel = [[UILabel alloc] initWithFrame:CGRectMake(30, 20, 200, 40)];
    b.wechattextreplace_fixtureLabel.text = b.wechattextreplace_fixtureTitle;
    [b addSubview:b.wechattextreplace_fixtureLabel]; [parent addSubview:b];
    return b;
}
// 0.83 probes must observe the original getter path, including its attributed-title
// double read, without synchronizing or repairing deliberately invalid UIKit labels.
@interface WeChatTextReplaceCountingTitleButton : WeChatTextReplaceControlledTitleButton
@property(nonatomic) NSUInteger wechattextreplace_labelReads;
@property(nonatomic) NSUInteger wechattextreplace_currentReads;
@property(nonatomic) NSUInteger wechattextreplace_attributedReads;
@property(nonatomic, strong) NSAttributedString *wechattextreplace_fixtureAttributedTitle;
@property(nonatomic, strong) id wechattextreplace_fixtureTitleObject;
@end
@implementation WeChatTextReplaceCountingTitleButton
- (UILabel *)titleLabel {
    self.wechattextreplace_labelReads++;
    return self.wechattextreplace_fixtureTitleObject ?: [super titleLabel];
}
- (NSString *)currentTitle { self.wechattextreplace_currentReads++; return [super currentTitle]; }
- (NSAttributedString *)currentAttributedTitle {
    self.wechattextreplace_attributedReads++;
    return self.wechattextreplace_fixtureAttributedTitle;
}
@end
static WeChatTextReplaceCountingTitleButton *WeChatTextReplaceCountingButton(UIView *parent) {
    WeChatTextReplaceCountingTitleButton *b = [[WeChatTextReplaceCountingTitleButton alloc] initWithFrame:CGRectMake(30, 40, 260, 80)];
    b.wechattextreplace_fixtureTitle = @"fixture-title";
    b.wechattextreplace_fixtureLabel = [[UILabel alloc] initWithFrame:CGRectMake(30, 20, 200, 40)];
    b.wechattextreplace_fixtureLabel.text = b.wechattextreplace_fixtureTitle;
    [b addSubview:b.wechattextreplace_fixtureLabel]; [parent addSubview:b];
    return b;
}
static void WeChatTextReplaceResetTitleReads(WeChatTextReplaceCountingTitleButton *b) {
    b.wechattextreplace_labelReads = 0;
    b.wechattextreplace_currentReads = 0;
    b.wechattextreplace_attributedReads = 0;
}
static NSArray<NSNumber *> *WeChatTextReplaceTitleReads(WeChatTextReplaceCountingTitleButton *b) {
    return @[@(b.wechattextreplace_labelReads), @(b.wechattextreplace_currentReads), @(b.wechattextreplace_attributedReads)];
}
static void WeChatTextReplaceProbeRequire(BOOL condition, NSString *mode, NSString *message) {
    WeChatTextReplaceRequire(condition, [NSString stringWithFormat:@"mode=%@ %@", mode, message]);
}
static BOOL WeChatTextReplaceSameRole(WeChatTextReplaceLabelRole *a, WeChatTextReplaceLabelRole *b) {
    return (a == nil) == (b == nil) && a.wechattextreplace_kind == b.wechattextreplace_kind &&
        a.wechattextreplace_label == b.wechattextreplace_label && a.wechattextreplace_owner == b.wechattextreplace_owner &&
        a.wechattextreplace_identity == b.wechattextreplace_identity && a.wechattextreplace_titleHost == b.wechattextreplace_titleHost;
}
static NSMutableArray<NSString *> *WeChatTextReplaceFixtureObservations;
static NSString *WeChatTextReplaceTitleSnapshot(UILabel *label, NSString *expected) {
    NSString *visible = label.attributedText != nil ? label.attributedText.string : label.text;
    return [NSString stringWithFormat:@"label=%p match=%d hidden=%d", (__bridge void *)label,
        [visible isEqualToString:expected], label.hidden];
}
static NSString *WeChatTextReplaceProbeTitleGetters(UIButton *b, UILabel *held, NSString *expected, NSString *mode) {
    NSString *before = WeChatTextReplaceTitleSnapshot(held, expected);
    UILabel *fetched = b.titleLabel;
    NSString *afterLabel = WeChatTextReplaceTitleSnapshot(held, expected);
    NSString *fetchedState = WeChatTextReplaceTitleSnapshot(fetched, expected);
    NSString *current = b.currentTitle;
    NSString *afterCurrent = WeChatTextReplaceTitleSnapshot(held, current);
    NSString *detail = [NSString stringWithFormat:@"mode=%@ before{%@} afterTitleLabel{%@} fetched{%@} afterCurrentTitle{%@} getterLabel=%p same=%d currentSame=%d enabled=%d buttonHidden=%d ancestorHidden=%d",
        mode, before, afterLabel, fetchedState, afterCurrent, (__bridge void *)fetched, fetched == held,
        [current isEqualToString:expected], b.enabled, b.hidden, b.superview.hidden];
    if (WeChatTextReplaceFixtureObservations == nil) WeChatTextReplaceFixtureObservations = [NSMutableArray array];
    [WeChatTextReplaceFixtureObservations addObject:detail];
    NSLog(@"WeChatTextReplace fixture_getters %@", detail); // identities/booleans only; never title text.
    return detail;
}
static void WeChatTextReplaceRejectButtonMode(WeChatTextReplaceLongPressRecognizer *r, UIButton *b,
    UIView *touch, CGPoint point, NSString *mode, UILabel *held, NSString *expected) {
    NSString *detail = WeChatTextReplaceProbeTitleGetters(b, held, expected, mode);
    @try { WeChatTextReplaceRejectRoleTouch(r, touch, point); }
    @catch (NSException *e) {
        [NSException raise:e.name format:@"%@; %@; afterDelegate{%@}", e.reason, detail,
            WeChatTextReplaceTitleSnapshot(held, expected)];
    }
}
static UIButton *WeChatTextReplaceMakeButton(UIView *root) {
    UIView *holder = [[UIView alloc] initWithFrame:root.bounds];
    [root addSubview:holder];
    Class cls = WeChatTextReplaceRuntimeFixtureClass("MMUIButton", UIButton.class, NULL, NULL);
    UIButton *button = [[cls alloc] initWithFrame:CGRectMake(30, 40, 260, 80)];
    [button setTitle:@"当前按钮标题" forState:UIControlStateNormal];
    [holder addSubview:button];
    [button layoutIfNeeded];
    WeChatTextReplaceRequire(button.titleLabel.window == root.window && !CGRectIsEmpty(button.titleLabel.bounds),
        @"Button fixture must expose UIKit's actual laid-out titleLabel");
    return button;
}
static void WeChatTextReplaceButtonRoleCase(UIWindow *window, NSString *name,
    void (^body)(UIView *, UIButton *, WeChatTextReplaceLongPressRecognizer *)) {
    WeChatTextReplaceCase(window, name, ^(UIView *root) {
        UIButton *button = WeChatTextReplaceMakeButton(root);
        WeChatTextReplaceLongPressRecognizer *r = WeChatTextReplaceCandidateRecognizer(window);
        @try { body(root, button, r); }
        @finally { r.wechattextreplace_traceSink = nil; [window removeGestureRecognizer:r]; }
    });
}
@interface WeChatTextReplaceShouldBeginProbe : WeChatTextReplaceLongPressRecognizer
@property(nonatomic) BOOL wechattextreplace_forceDisabled;
@property(nonatomic) NSUInteger wechattextreplace_locationReads;
@end
@implementation WeChatTextReplaceShouldBeginProbe
- (BOOL)isEnabled { return !self.wechattextreplace_forceDisabled && [super isEnabled]; }
- (CGPoint)locationInView:(UIView *)view {
    self.wechattextreplace_locationReads++;
    return [super locationInView:view];
}
@end
// Runtime names model WeChat's structure; every view and hit-test is real UIKit.
// The title getter override is opt-in per synthetic MMUIButton, not a UIKit swizzle.
static char WeChatTextReplaceTemplateTitleKey;
static UILabel *(*WeChatTextReplaceUIKitTitleGetter)(UIButton *, SEL);
static UILabel *WeChatTextReplaceTemplateTitleGetter(UIButton *button, SEL sel) {
    UILabel *held = objc_getAssociatedObject(button, &WeChatTextReplaceTemplateTitleKey);
    return held ?: WeChatTextReplaceUIKitTitleGetter(button, sel);
}
static void WeChatTextReplaceBindTemplateTitle(UIButton *button, UILabel *label) {
    Class cls = WeChatTextReplaceRuntimeFixtureClass("MMUIButton", UIButton.class, NULL, NULL);
    WeChatTextReplaceRequire(object_getClass(button) == cls, @"Title override must target only the exact synthetic MMUIButton");
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        SEL sel = @selector(titleLabel);
        Method method = class_getInstanceMethod(UIButton.class, sel);
        WeChatTextReplaceUIKitTitleGetter = (UILabel *(*)(UIButton *, SEL))method_getImplementation(method);
        WeChatTextReplaceRequire(class_addMethod(cls, sel, (IMP)WeChatTextReplaceTemplateTitleGetter, method_getTypeEncoding(method)),
            @"Install the opt-in getter exactly once on the synthetic class only");
    });
    objc_setAssociatedObject(button, &WeChatTextReplaceTemplateTitleKey, label, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
@interface WeChatTextReplaceTemplateFixture : NSObject
@property(nonatomic, strong) UIView *wrapper;
@property(nonatomic, strong) UIButton *button;
@property(nonatomic, strong) UITableViewCell *cell;
@property(nonatomic, strong) UIView *content;
@property(nonatomic, strong) UILabel *hiddenTitle;
@property(nonatomic, strong) UILabel *label;
@end
@implementation WeChatTextReplaceTemplateFixture @end
static UITableViewCell *WeChatTextReplaceMakeTemplateCell(UIView *parent, CGRect frame) {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.frame = frame;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    cell.backgroundColor = UIColor.clearColor;
    cell.contentView.backgroundColor = UIColor.clearColor;
    [parent addSubview:cell];
    [cell layoutIfNeeded];
    return cell;
}
static WeChatTextReplaceTemplateFixture *WeChatTextReplaceMakeTemplateFixture(UIView *root, NSString *mode) {
    WeChatTextReplaceTemplateFixture *f = [WeChatTextReplaceTemplateFixture new];
    Class wrapperClass = [mode isEqual:@"different_wrapper"] ? UIView.class :
        WeChatTextReplaceRuntimeFixtureClass("MMUIHookView", UIView.class, NULL, NULL);
    Class buttonClass = [mode isEqual:@"plain_button"] ? UIButton.class :
        WeChatTextReplaceRuntimeFixtureClass("MMUIButton", UIButton.class, NULL, NULL);
    f.wrapper = [[wrapperClass alloc] initWithFrame:CGRectMake(10, 34, 300, 160)]; [root addSubview:f.wrapper];
    f.button = [[buttonClass alloc] initWithFrame:CGRectMake(10, 8, 270, 140)]; [f.wrapper addSubview:f.button];
    f.cell = WeChatTextReplaceMakeTemplateCell(f.button, CGRectMake(5, 5, 250, 90));
    f.content = f.cell.contentView;
    f.label = [[UILabel alloc] initWithFrame:CGRectMake(36, 24, 154, 36)];
    f.label.text = @"visible template title";
    [f.content addSubview:f.label];
    f.hiddenTitle = [[UILabel alloc] initWithFrame:[f.content convertRect:f.label.frame toView:f.button]];
    f.hiddenTitle.text = @"hidden native fixture";
    f.hiddenTitle.hidden = YES;
    [f.button insertSubview:f.hiddenTitle atIndex:0];
    if (buttonClass != UIButton.class) WeChatTextReplaceBindTemplateTitle(f.button, f.hiddenTitle);
    [f.button layoutIfNeeded]; [f.cell layoutIfNeeded];
    CGPoint point = WeChatTextReplaceRolePoint(f.label);
    UIView *hit = [root.window hitTest:point withEvent:nil];
    WeChatTextReplaceProbeRequire(f.content == f.cell.contentView && f.content.window == root.window &&
        f.button.superview == f.wrapper && [f.cell isDescendantOfView:f.button] && object_getClass(f.label) == UILabel.class &&
        (hit == f.content || [hit isDescendantOfView:f.content]), mode, @"must hit a real UITableViewCell content subtree with exact UILabel");
    return f;
}
@interface WeChatTextReplaceTemplateRecognizer : WeChatTextReplaceLongPressRecognizer
@property(nonatomic) CGPoint wechattextreplace_testWindowPoint;
@end
@implementation WeChatTextReplaceTemplateRecognizer
- (CGPoint)locationInView:(UIView *)view {
    return [view convertPoint:self.wechattextreplace_testWindowPoint fromView:self.view];
}
@end
static BOOL WeChatTextReplaceTemplateAdmission(WeChatTextReplaceLongPressRecognizer *r, UIView *root, CGPoint point) {
    WeChatTextReplaceTestTouch *touch = [WeChatTextReplaceTestTouch new];
    touch.wechattextreplace_testView = root;
    touch.wechattextreplace_testWindow = root.window;
    touch.wechattextreplace_testPoint = point;
    return [[WeChatTextReplaceLongPressDelegate new] gestureRecognizer:r shouldReceiveTouch:touch];
}
static void WeChatTextReplaceTemplateMode(UIView *root, NSString *mode,
    void (^body)(UIView *, WeChatTextReplaceTemplateFixture *, WeChatTextReplaceTemplateRecognizer *, CGPoint)) {
    UIView *stage = [[UIView alloc] initWithFrame:root.bounds]; [root addSubview:stage];
    WeChatTextReplaceTemplateRecognizer *r = [[WeChatTextReplaceTemplateRecognizer alloc] initWithTarget:nil action:NULL];
    r.cancelsTouchesInView = NO;
    [root.window addGestureRecognizer:r];
    @try {
        WeChatTextReplaceTemplateFixture *f = WeChatTextReplaceMakeTemplateFixture(stage, mode);
        r.wechattextreplace_testWindowPoint = WeChatTextReplaceRolePoint(f.label);
        body(stage, f, r, r.wechattextreplace_testWindowPoint);
    } @finally {
        [root.window removeGestureRecognizer:r];
        [stage removeFromSuperview];
    }
}
static WeChatTextReplaceLongPressCandidate *WeChatTextReplaceRequireTemplateAdmission(WeChatTextReplaceTemplateRecognizer *r,
    WeChatTextReplaceTemplateFixture *f, CGPoint point, NSString *mode) {
    WeChatTextReplaceProbeRequire(!r.cancelsTouchesInView && WeChatTextReplaceTemplateAdmission(r, f.content, point),
        mode, @"production delegate must admit the actual contentView, starting with normal tap policy");
    WeChatTextReplaceLongPressCandidate *c = r.wechattextreplace_candidate;
    WeChatTextReplaceProbeRequire(c.wechattextreplace_roleKind == 4 && c.wechattextreplace_root == f.content &&
        c.wechattextreplace_rootParent == f.content.superview && c.wechattextreplace_label == f.label &&
        c.wechattextreplace_labelParent == f.label.superview && c.wechattextreplace_roleOwner == f.button &&
        c.wechattextreplace_roleIdentity == f.hiddenTitle && c.wechattextreplace_roleTitleHost == f.wrapper &&
        c.wechattextreplace_window == f.content.window && c.wechattextreplace_traceID != 0 &&
        [c.wechattextreplace_text isEqual:f.label.text] && !c.wechattextreplace_requested,
        mode, @"must bind the exact content root, searched label, hidden title, wrapper, window and text");
    WeChatTextReplaceProbeRequire(r.state == UIGestureRecognizerStatePossible && r.cancelsTouchesInView,
        mode, @"eligible hold may cancel on recognition, but admission cannot recognize or request the editor");
    return c;
}
static void WeChatTextReplaceRequireTemplateRejected(WeChatTextReplaceTemplateRecognizer *r,
    UIView *touchRoot, CGPoint p, NSString *mode) {
    WeChatTextReplaceProbeRequire(!WeChatTextReplaceTemplateAdmission(r, touchRoot, p) &&
        r.wechattextreplace_candidate == nil && !r.cancelsTouchesInView && r.state == UIGestureRecognizerStatePossible,
        mode, @"unsafe fixture must not create a candidate or change native tap policy");
}
static void WeChatTextReplaceCheckTemplateRevalidation(WeChatTextReplaceTemplateRecognizer *r,
    WeChatTextReplaceLongPressCandidate *c, CGPoint point, UILabel *expected, NSString *mode) {
    WeChatTextReplaceLongPressDelegate *delegate = [WeChatTextReplaceLongPressDelegate new];
    WeChatTextReplaceProbeRequire([delegate gestureRecognizerShouldBegin:r] == (expected != nil),
        mode, @"actual shouldBegin must agree with held template validity");
    for (NSString *phase in @[@"began", @"present"]) {
        WeChatTextReplaceProbeRequire(wechattextreplace_revalidateCandidate(r, c, point, phase) == expected,
            [NSString stringWithFormat:@"%@/%@", mode, phase], @"production hold/re-presentation check returned wrong label identity");
    }
    WeChatTextReplaceProbeRequire(r.wechattextreplace_candidate == c && !c.wechattextreplace_requested,
        mode, @"revalidation must not rebind the candidate or request the editor");
}
static void WeChatTextReplaceRunTemplateRoleTests(UIWindow *window) {
    WeChatTextReplaceCase(window, @"role_template_083_failure_shape_binds_role4_and_revalidates", ^(UIView *root) {
        for (NSString *mode in @[@"diagnostic_on", @"diagnostic_off"]) {
            WeChatTextReplaceTemplateMode(root, mode, ^(UIView *stage, WeChatTextReplaceTemplateFixture *f, WeChatTextReplaceTemplateRecognizer *r, CGPoint p) {
                (void)stage;
                WeChatTextReplaceButtonProbe *probe = [WeChatTextReplaceButtonProbe new];
                WeChatTextReplaceRequire(wechattextreplace_roleAtPointWithProbe(f.content, p, probe) == nil &&
                    [probe.wechattextreplace_reason isEqual:@"title_hidden"] && probe.wechattextreplace_titleRead &&
                    probe.wechattextreplace_button == f.button && probe.wechattextreplace_titleObject == f.hiddenTitle && f.hiddenTitle != f.label,
                    @"mode=083_shape original role3 must fail exactly at the distinct hidden public titleLabel");
                WeChatTextReplaceHitAudit *audit = [WeChatTextReplaceHitAudit new];
                WeChatTextReplaceRequire(wechattextreplace_findTextLabelInViewAudited(f.content, p, audit) == nil &&
                    audit.wechattextreplace_role == nil && audit.wechattextreplace_view == f.button &&
                    audit.wechattextreplace_visibilitySubject == f.label && [audit.wechattextreplace_gate isEqual:@"control"] &&
                    audit.wechattextreplace_decisive && audit.wechattextreplace_visited > 1 && !audit.wechattextreplace_frontSibling &&
                    [wechattextreplace_ancestorProbeSummary(audit, probe) containsString:@"gate=control c=MMUIButton super=UIButton ctl=1 btn=1 subject=UILabel title_known=1 same=0"],
                    @"mode=083_shape initial ordinary search must encounter the logged, distinct UILabel/control gate");
                WeChatTextReplaceTestDiagnosticEnabled = [mode isEqual:@"diagnostic_on"];
                WeChatTextReplaceLongPressCandidate *c = WeChatTextReplaceRequireTemplateAdmission(r, f, p, mode);
                WeChatTextReplaceCheckTemplateRevalidation(r, c, p, f.label, mode);
            });
        }
    });
    for (NSString *mode in @[@"plain_button", @"different_wrapper"]) {
        WeChatTextReplaceCase(window, [@"role_template_rejects_" stringByAppendingString:mode], ^(UIView *root) {
            WeChatTextReplaceTemplateMode(root, mode, ^(UIView *stage, WeChatTextReplaceTemplateFixture *f, WeChatTextReplaceTemplateRecognizer *r, CGPoint p) {
                (void)stage;
                WeChatTextReplaceHitAudit *audit = [WeChatTextReplaceHitAudit new];
                WeChatTextReplaceProbeRequire(wechattextreplace_findTextLabelInViewAudited(f.content, p, audit) == nil &&
                    [audit.wechattextreplace_gate isEqual:@"control"] && audit.wechattextreplace_view == f.button &&
                    audit.wechattextreplace_visibilitySubject == f.label, mode, @"negative must retain the same subject/control search shape");
                if ([mode isEqual:@"different_wrapper"]) WeChatTextReplaceProbeRequire(f.button.titleLabel == f.hiddenTitle && f.hiddenTitle.hidden,
                    mode, @"only the direct wrapper differs; hidden native title remains bound");
                WeChatTextReplaceRequireTemplateRejected(r, f.content, p, mode);
            });
        });
    }
    WeChatTextReplaceCase(window, @"role_template_requires_exact_contentview_touch_root", ^(UIView *root) {
        for (NSString *mode in @[@"content_child", @"different_content_view"]) {
            WeChatTextReplaceTemplateMode(root, mode, ^(UIView *stage, WeChatTextReplaceTemplateFixture *f, WeChatTextReplaceTemplateRecognizer *r, CGPoint p) {
                (void)stage;
                UIView *touch;
                if ([mode isEqual:@"content_child"]) {
                    touch = [[UIView alloc] initWithFrame:f.content.bounds]; [f.content addSubview:touch]; [touch addSubview:f.label];
                } else {
                    UITableViewCell *other = WeChatTextReplaceMakeTemplateCell(f.button, f.cell.frame);
                    touch = other.contentView;
                    WeChatTextReplaceProbeRequire(touch != f.content && ![f.label isDescendantOfView:touch], mode,
                        @"second real cell content is not the searched label's subtree");
                }
                WeChatTextReplaceProbeRequire([window hitTest:p withEvent:nil] == touch, mode,
                    @"wrong-root fixture must actually hit the alternate UIKit entry point");
                WeChatTextReplaceRequireTemplateRejected(r, touch, p, mode);
            });
        }
    });
    WeChatTextReplaceCase(window, @"role_template_nested_control_chat_and_internal_stay_excluded", ^(UIView *root) {
        for (NSString *mode in @[@"inner_control", @"outer_control", @"chat", @"internal"]) {
            WeChatTextReplaceTemplateMode(root, mode, ^(UIView *stage, WeChatTextReplaceTemplateFixture *f, WeChatTextReplaceTemplateRecognizer *r, CGPoint p) {
                if ([mode isEqual:@"inner_control"]) {
                    UIControl *control = [[UIControl alloc] initWithFrame:f.content.bounds];
                    [f.content addSubview:control]; [control addSubview:f.label];
                } else if ([mode isEqual:@"internal"]) {
                    wechattextreplace_markInternalView(f.wrapper);
                } else {
                    Class cls = [mode isEqual:@"chat"] ? WeChatTextReplaceMessageCell.class : UIControl.class;
                    UIView *parent = [[cls alloc] initWithFrame:stage.bounds]; [stage addSubview:parent]; [parent addSubview:f.wrapper];
                }
                WeChatTextReplaceRequireTemplateRejected(r, f.content, p, mode);
            });
        }
    });
    WeChatTextReplaceCase(window, @"role_template_first_search_does_not_bypass_noninteractive_covers", ^(UIView *root) {
        for (NSString *mode in @[@"external_image", @"inside_black_view"]) {
            WeChatTextReplaceTemplateMode(root, mode, ^(UIView *stage, WeChatTextReplaceTemplateFixture *f, WeChatTextReplaceTemplateRecognizer *r, CGPoint p) {
                BOOL image = [mode isEqual:@"external_image"];
                UIView *parent = image ? stage : f.content;
                UIView *cover = WeChatTextReplaceCover(parent, image, [f.label convertRect:f.label.bounds toView:parent]);
                if (image) ((UIImageView *)cover).image = WeChatTextReplaceTinyImage(NO);
                cover.userInteractionEnabled = NO;
                UIView *hit = [window hitTest:p withEvent:nil];
                WeChatTextReplaceProbeRequire(hit == f.content || [hit isDescendantOfView:f.content], mode,
                    @"noninteractive visual cover must leave the UIKit hit inside the original content");
                WeChatTextReplaceRequireTemplateRejected(r, f.content, p, mode);
            });
        }
    });
    WeChatTextReplaceCase(window, @"role_template_held_hidden_title_must_remain_bound_and_hidden", ^(UIView *root) {
        for (NSString *mode in @[@"title_unbound", @"title_removed", @"title_visible", @"title_replaced"]) {
            WeChatTextReplaceTemplateMode(root, mode, ^(UIView *stage, WeChatTextReplaceTemplateFixture *f, WeChatTextReplaceTemplateRecognizer *r, CGPoint p) {
                (void)stage;
                WeChatTextReplaceLongPressCandidate *c = WeChatTextReplaceRequireTemplateAdmission(r, f, p, mode);
                if ([mode isEqual:@"title_unbound"]) WeChatTextReplaceBindTemplateTitle(f.button, nil);
                if ([mode isEqual:@"title_removed"]) [f.hiddenTitle removeFromSuperview];
                if ([mode isEqual:@"title_visible"]) f.hiddenTitle.hidden = NO;
                if ([mode isEqual:@"title_replaced"]) {
                    UILabel *other = [[UILabel alloc] initWithFrame:f.hiddenTitle.frame];
                    other.text = f.hiddenTitle.text; other.hidden = YES;
                    [f.button insertSubview:other atIndex:0]; WeChatTextReplaceBindTemplateTitle(f.button, other);
                }
                WeChatTextReplaceProbeRequire(f.button.titleLabel != f.hiddenTitle || !f.hiddenTitle.hidden || f.hiddenTitle.window == nil,
                    mode, @"fixture must actually break native title identity, visibility, or attachment");
                WeChatTextReplaceCheckTemplateRevalidation(r, c, p, nil, mode);
            });
        }
    });
    WeChatTextReplaceCase(window, @"role_template_held_root_label_and_current_hit_cannot_drift", ^(UIView *root) {
        for (NSString *mode in @[@"root_replaced", @"label_replaced", @"current_hit_outside_root"]) {
            WeChatTextReplaceTemplateMode(root, mode, ^(UIView *stage, WeChatTextReplaceTemplateFixture *f, WeChatTextReplaceTemplateRecognizer *r, CGPoint p) {
                WeChatTextReplaceLongPressCandidate *c = WeChatTextReplaceRequireTemplateAdmission(r, f, p, mode);
                if ([mode isEqual:@"root_replaced"]) {
                    UITableViewCell *other = WeChatTextReplaceMakeTemplateCell(f.button, f.cell.frame);
                    [other.contentView addSubview:f.label]; [f.cell removeFromSuperview];
                    WeChatTextReplaceProbeRequire(c.wechattextreplace_root == f.content && f.content.window == nil && f.label.window == window,
                        mode, @"same exact label must now belong to a different real contentView");
                } else if ([mode isEqual:@"label_replaced"]) {
                    UILabel *other = [[UILabel alloc] initWithFrame:f.label.frame]; other.text = f.label.text;
                    [f.label removeFromSuperview]; [f.content addSubview:other];
                    WeChatTextReplaceProbeRequire(c.wechattextreplace_label == f.label && f.label.window == nil && other.window == window,
                        mode, @"same visible text/geometry must not hide a label identity swap");
                } else {
                    UIView *newHit = [[UIView alloc] initWithFrame:[f.label convertRect:f.label.bounds toView:stage]];
                    newHit.backgroundColor = UIColor.clearColor; [stage addSubview:newHit];
                    WeChatTextReplaceProbeRequire([window hitTest:p withEvent:nil] == newHit && ![newHit isDescendantOfView:f.content],
                        mode, @"transparent interactive hit has left the root even though the original label is visually unobscured");
                }
                WeChatTextReplaceCheckTemplateRevalidation(r, c, p, nil, mode);
            });
        }
    });
    WeChatTextReplaceCase(window, @"role_template_hold_rejects_new_foreground_image_or_view", ^(UIView *root) {
        for (NSString *mode in @[@"late_image", @"late_black_view"]) {
            WeChatTextReplaceTemplateMode(root, mode, ^(UIView *stage, WeChatTextReplaceTemplateFixture *f, WeChatTextReplaceTemplateRecognizer *r, CGPoint p) {
                WeChatTextReplaceLongPressCandidate *c = WeChatTextReplaceRequireTemplateAdmission(r, f, p, mode);
                BOOL image = [mode isEqual:@"late_image"];
                UIView *cover = WeChatTextReplaceCover(stage, image, [f.label convertRect:f.label.bounds toView:stage]);
                if (image) ((UIImageView *)cover).image = WeChatTextReplaceTinyImage(NO);
                cover.userInteractionEnabled = NO;
                UIView *hit = [window hitTest:p withEvent:nil];
                WeChatTextReplaceProbeRequire(hit == f.content || [hit isDescendantOfView:f.content], mode,
                    @"late noninteractive cover must preserve the original UIKit hit and exercise the visual audit");
                WeChatTextReplaceCheckTemplateRevalidation(r, c, p, nil, mode);
            });
        }
    });
}
static void WeChatTextReplaceRunPreciseProbeTests(UIWindow *window) {
    WeChatTextReplaceCase(window, @"probe_no_button_ancestor_keeps_title_unknown", ^(UIView *root) {
        UIControl *control = [[UIControl alloc] initWithFrame:root.bounds]; [root addSubview:control];
        UILabel *label = WeChatTextReplaceLabel(control, CGRectMake(30, 40, 200, 40));
        CGPoint p = WeChatTextReplaceRolePoint(label);
        WeChatTextReplaceButtonProbe *probe = [WeChatTextReplaceButtonProbe new];
        WeChatTextReplaceRequire(wechattextreplace_roleAtPointWithProbe(label, p, probe) == nil &&
            probe.wechattextreplace_attempted && [probe.wechattextreplace_reason isEqual:@"no_button_ancestor"] &&
            !probe.wechattextreplace_titleRead && probe.wechattextreplace_titleObject == nil && probe.wechattextreplace_button == nil,
            @"mode=no_button_ancestor nil identities must not imply a known title or a title match");
        WeChatTextReplaceHitAudit *audit = [WeChatTextReplaceHitAudit new];
        WeChatTextReplaceRequire(!wechattextreplace_longPressViewIsVisibleAtPoint(label, p, audit) &&
            [audit.wechattextreplace_gate isEqual:@"control"] && audit.wechattextreplace_view == control && audit.wechattextreplace_visibilitySubject == label,
            @"mode=no_button_ancestor generic control must remain excluded with exact control subject");
    });
    WeChatTextReplaceCase(window, @"probe_button_and_title_first_failure_reasons", ^(UIView *root) {
        for (NSString *mode in @[@"button_disabled", @"button_hidden", @"button_low_alpha", @"button_detached", @"button_outside",
                                 @"title_hidden", @"title_low_alpha", @"title_empty", @"title_too_long", @"title_outside",
                                 @"current_title_empty", @"title_mismatch", @"matched"]) {
            WeChatTextReplaceCountingTitleButton *b = WeChatTextReplaceCountingButton(root);
            UILabel *label = b.wechattextreplace_fixtureLabel;
            CGPoint p = WeChatTextReplaceRolePoint(label);
            if ([mode isEqual:@"button_disabled"]) { b.enabled = NO; label.hidden = YES; }
            if ([mode isEqual:@"button_hidden"]) { b.hidden = YES; b.alpha = 0; }
            if ([mode isEqual:@"button_low_alpha"]) b.alpha = 0;
            if ([mode isEqual:@"button_detached"]) [b removeFromSuperview];
            if ([mode isEqual:@"button_outside"]) p = [root convertPoint:CGPointMake(310, 300) toView:window];
            if ([mode isEqual:@"title_hidden"]) { label.hidden = YES; label.text = @"mismatch"; }
            if ([mode isEqual:@"title_low_alpha"]) label.alpha = 0;
            if ([mode isEqual:@"title_empty"]) label.text = @"";
            if ([mode isEqual:@"title_too_long"]) label.text = [@"x" stringByPaddingToLength:257 withString:@"x" startingAtIndex:0];
            if ([mode isEqual:@"title_outside"]) p = [b convertPoint:CGPointMake(2, 2) toView:window];
            if ([mode isEqual:@"current_title_empty"]) b.wechattextreplace_fixtureTitle = @"";
            if ([mode isEqual:@"title_mismatch"]) label.text = @"mismatch";
            WeChatTextReplaceResetTitleReads(b);
            WeChatTextReplaceButtonProbe *probe = [WeChatTextReplaceButtonProbe new];
            WeChatTextReplaceLabelRole *role = wechattextreplace_buttonTitleRoleWithProbe(b, p, probe);
            BOOL known = ![mode hasPrefix:@"button_"];
            WeChatTextReplaceProbeRequire([probe.wechattextreplace_reason isEqual:mode] &&
                probe.wechattextreplace_attempted && probe.wechattextreplace_button == b &&
                probe.wechattextreplace_titleRead == known && probe.wechattextreplace_titleObject == (known ? label : nil),
                mode, @"first failure / title-known / captured identities differ");
            WeChatTextReplaceProbeRequire((role != nil) == [mode isEqual:@"matched"] &&
                b.wechattextreplace_labelReads == (known ? 1U : 0U), mode, @"unexpected role or speculative titleLabel getter");
            if (role) WeChatTextReplaceProbeRequire(role.wechattextreplace_label == label && role.wechattextreplace_owner == b &&
                role.wechattextreplace_identity == label && role.wechattextreplace_kind == 3, mode, @"matched role identity changed");
            [b removeFromSuperview];
        }
    });
    WeChatTextReplaceCase(window, @"probe_title_object_type_and_descendant_reasons", ^(UIView *root) {
        for (NSString *mode in @[@"title_not_label", @"title_not_descendant"]) {
            WeChatTextReplaceCountingTitleButton *b = WeChatTextReplaceCountingButton(root);
            CGPoint p = WeChatTextReplaceRolePoint(b.wechattextreplace_fixtureLabel);
            id object = [mode isEqual:@"title_not_label"] ? [UIView new] : [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 30, 30)];
            b.wechattextreplace_fixtureTitleObject = object;
            WeChatTextReplaceResetTitleReads(b);
            WeChatTextReplaceButtonProbe *probe = [WeChatTextReplaceButtonProbe new];
            WeChatTextReplaceProbeRequire(wechattextreplace_buttonTitleRoleWithProbe(b, p, probe) == nil &&
                [probe.wechattextreplace_reason isEqual:mode] && probe.wechattextreplace_titleRead &&
                probe.wechattextreplace_titleObject == object && [WeChatTextReplaceTitleReads(b) isEqual:@[@1, @0, @0]],
                mode, @"invalid public title object must be known, rejected, and never read as current title");
            [b removeFromSuperview];
        }
    });
    WeChatTextReplaceCase(window, @"probe_chat_input_and_bar_contexts_stay_rejected", ^(UIView *root) {
        NSArray *classes = @[WeChatTextReplaceMessageCell.class, UINavigationBar.class, UITabBar.class,
                             UITextField.class, UITextView.class, UIView.class];
        NSArray *reasons = @[@"chat_context", @"nav_bar", @"tab_bar", @"text_field", @"text_view", @"internal"];
        for (NSUInteger i = 0; i < classes.count; i++) {
            NSString *mode = reasons[i];
            UIView *ancestor = [[classes[i] alloc] initWithFrame:root.bounds]; [root addSubview:ancestor];
            if ([mode isEqual:@"internal"]) wechattextreplace_markInternalView(ancestor);
            WeChatTextReplaceCountingTitleButton *b = WeChatTextReplaceCountingButton(ancestor);
            CGPoint p = WeChatTextReplaceRolePoint(b.wechattextreplace_fixtureLabel);
            WeChatTextReplaceResetTitleReads(b);
            WeChatTextReplaceButtonProbe *probe = [WeChatTextReplaceButtonProbe new];
            WeChatTextReplaceProbeRequire(wechattextreplace_roleAtPointWithProbe(b, p, probe) == nil &&
                [probe.wechattextreplace_reason isEqual:mode] && !probe.wechattextreplace_titleRead &&
                probe.wechattextreplace_titleObject == nil && [WeChatTextReplaceTitleReads(b) isEqual:@[@0, @0, @0]],
                mode, @"excluded context must reject before public title getters");
            if (![mode isEqual:@"chat_context"]) WeChatTextReplaceProbeRequire(probe.wechattextreplace_barrier == ancestor,
                mode, @"barrier must identify the actual excluded ancestor");
            [ancestor removeFromSuperview];
        }
    });
}
static void WeChatTextReplaceRunProbeInvariantTests(UIWindow *window) {
    WeChatTextReplaceCase(window, @"probe_ancestor_visibility_gate_first_fail_subject", ^(UIView *root) {
        for (NSString *mode in @[@"hidden", @"hidden_control", @"low_alpha", @"internal", @"control", @"text_view"]) {
            WeChatTextReplaceCountingTitleButton *b = WeChatTextReplaceCountingButton(root);
            UILabel *label = b.wechattextreplace_fixtureLabel;
            CGPoint p = WeChatTextReplaceRolePoint(label);
            WeChatTextReplaceLabelRole *role = wechattextreplace_buttonTitleRole(b, p);
            WeChatTextReplaceProbeRequire(role != nil, mode, @"visible fixture must first match role3");
            Class cls = [mode isEqual:@"text_view"] ? UITextView.class : ([mode isEqual:@"hidden"] ? UIView.class : UIControl.class);
            UIView *ancestor = [[cls alloc] initWithFrame:root.bounds]; [root addSubview:ancestor]; [ancestor addSubview:b];
            if ([mode hasPrefix:@"hidden"]) { ancestor.hidden = YES; ancestor.alpha = 0; }
            if ([mode isEqual:@"low_alpha"]) { ancestor.alpha = 0; wechattextreplace_markInternalView(ancestor); }
            if ([mode isEqual:@"internal"]) wechattextreplace_markInternalView(ancestor);
            NSString *gate = [mode isEqual:@"hidden_control"] ? @"hidden" : mode;
            WeChatTextReplaceHitAudit *audit = [WeChatTextReplaceHitAudit new]; audit.wechattextreplace_role = role;
            WeChatTextReplaceProbeRequire(!wechattextreplace_longPressViewIsVisibleAtPoint(label, p, audit) &&
                [audit.wechattextreplace_gate isEqual:gate] && audit.wechattextreplace_view == ancestor &&
                audit.wechattextreplace_visibilitySubject == label && audit.wechattextreplace_decisive, mode, @"hidden/alpha/internal/control/text-view must not be conflated");
            if ([mode hasPrefix:@"hidden"] || [mode isEqual:@"control"]) {
                WeChatTextReplaceButtonProbe *probe = [WeChatTextReplaceButtonProbe new];
                WeChatTextReplaceProbeRequire(wechattextreplace_buttonTitleRoleWithProbe(b, p, probe) != nil &&
                    [probe.wechattextreplace_reason isEqual:@"matched"], mode, @"role identity may match while non-owner ancestor still blocks");
            }
            [ancestor removeFromSuperview];
        }
    });
    WeChatTextReplaceCase(window, @"probe_nil_and_enabled_getter_counts_role_identity_equal", ^(UIView *root) {
        for (NSString *mode in @[@"plain", @"attributed", @"disabled", @"hidden_title", @"mismatch"]) {
            WeChatTextReplaceCountingTitleButton *b = WeChatTextReplaceCountingButton(root);
            UILabel *label = b.wechattextreplace_fixtureLabel;
            if ([mode isEqual:@"attributed"]) {
                b.wechattextreplace_fixtureAttributedTitle = [[NSAttributedString alloc] initWithString:@"attributed-fixture"];
                label.attributedText = b.wechattextreplace_fixtureAttributedTitle;
            }
            if ([mode isEqual:@"disabled"]) b.enabled = NO;
            if ([mode isEqual:@"hidden_title"]) label.hidden = YES;
            if ([mode isEqual:@"mismatch"]) label.text = @"mismatch";
            CGPoint p = WeChatTextReplaceRolePoint(label);
            for (NSNumber *combined in @[@NO, @YES]) {
                NSString *context = [NSString stringWithFormat:@"%@/%@", mode, combined.boolValue ? @"roleAtPoint" : @"buttonTitleRole"];
                WeChatTextReplaceTestDiagnosticEnabled = NO;
                WeChatTextReplaceResetTitleReads(b);
                WeChatTextReplaceLabelRole *off = combined.boolValue ? wechattextreplace_roleAtPointWithProbe(b, p, nil) : wechattextreplace_buttonTitleRoleWithProbe(b, p, nil);
                NSArray *offReads = WeChatTextReplaceTitleReads(b);
                WeChatTextReplaceTestDiagnosticEnabled = YES;
                WeChatTextReplaceResetTitleReads(b);
                WeChatTextReplaceButtonProbe *probe = [WeChatTextReplaceButtonProbe new];
                WeChatTextReplaceLabelRole *on = combined.boolValue ? wechattextreplace_roleAtPointWithProbe(b, p, probe) : wechattextreplace_buttonTitleRoleWithProbe(b, p, probe);
                WeChatTextReplaceProbeRequire(WeChatTextReplaceSameRole(off, on) && [offReads isEqual:WeChatTextReplaceTitleReads(b)],
                    context, @"ON probe must preserve OFF nil-probe getter counts and every role identity");
                WeChatTextReplaceHitAudit *snapshot = [WeChatTextReplaceHitAudit new];
                snapshot.wechattextreplace_gate = @"control";
                snapshot.wechattextreplace_view = b;
                snapshot.wechattextreplace_visibilitySubject = label;
                NSString *roleLine = wechattextreplace_roleProbeSummary(b, on, probe);
                NSString *ancestorLine = wechattextreplace_ancestorProbeSummary(snapshot, probe);
                WeChatTextReplaceProbeRequire([offReads isEqual:WeChatTextReplaceTitleReads(b)] &&
                    [ancestorLine containsString:probe.wechattextreplace_titleRead ? @"title_known=1 same=1" : @"title_known=0 same=-1"] &&
                    roleLine.length <= 210 && ancestorLine.length <= 210 &&
                    ![roleLine containsString:@"attributed-fixture"] && ![ancestorLine containsString:@"attributed-fixture"],
                    context, @"summary must not call title getters, confuse unknown identity, expose text or overflow the log limit");
                if (WeChatTextReplaceFixtureObservations == nil) WeChatTextReplaceFixtureObservations = [NSMutableArray array];
                [WeChatTextReplaceFixtureObservations addObject:roleLine];
                [WeChatTextReplaceFixtureObservations addObject:ancestorLine];
                WeChatTextReplaceResetTitleReads(b);
                WeChatTextReplaceLabelRole *wrapped = combined.boolValue ? wechattextreplace_roleAtPoint(b, p) : wechattextreplace_buttonTitleRole(b, p);
                NSArray *expected = [mode isEqual:@"disabled"] ? @[@0, @0, @0] :
                    ([mode isEqual:@"hidden_title"] ? @[@1, @0, @0] : ([mode isEqual:@"attributed"] ? @[@1, @0, @2] : @[@1, @1, @1]));
                WeChatTextReplaceProbeRequire(WeChatTextReplaceSameRole(off, wrapped) && [offReads isEqual:WeChatTextReplaceTitleReads(b)] && [offReads isEqual:expected],
                    context, @"wrapper must preserve baseline short-circuit getter counts, not merely agree after a shared regression");
                WeChatTextReplaceProbeRequire(label.hidden == [mode isEqual:@"hidden_title"] &&
                    (![mode isEqual:@"mismatch"] || ![label.text isEqual:b.wechattextreplace_fixtureTitle]), context, @"diagnostics must not repair negative fixture state");
            }
            [b removeFromSuperview];
        }
    });
    WeChatTextReplaceCase(window, @"probe_role_nil_ordinary_search_preserves_n_gt_one_front_zero", ^(UIView *root) {
        UIView *wrapper = [[UIView alloc] initWithFrame:root.bounds]; [root addSubview:wrapper];
        UILabel *label = WeChatTextReplaceLabel(wrapper, CGRectMake(30, 40, 200, 40));
        CGPoint p = WeChatTextReplaceRolePoint(label);
        WeChatTextReplaceButtonProbe *probe = [WeChatTextReplaceButtonProbe new];
        WeChatTextReplaceRequire(wechattextreplace_roleAtPointWithProbe(wrapper, p, probe) == nil &&
            [probe.wechattextreplace_reason isEqual:@"no_button_ancestor"], @"mode=ordinary label must not become a button role");
        WeChatTextReplaceHitAudit *audit = [WeChatTextReplaceHitAudit new];
        WeChatTextReplaceRequire(wechattextreplace_findTextLabelInViewAudited(wrapper, p, audit) == label &&
            audit.wechattextreplace_role == nil && audit.wechattextreplace_visited > 1 && !audit.wechattextreplace_frontSibling &&
            !audit.wechattextreplace_decisive && audit.wechattextreplace_gate == nil && audit.wechattextreplace_visibilitySubject == nil,
            @"mode=ordinary preserve role=nil identity, n>1, front=0, and no fabricated visibility failure");
        [label removeFromSuperview];
        UIControl *blocked = [[UIControl alloc] initWithFrame:wrapper.bounds]; [wrapper addSubview:blocked];
        WeChatTextReplaceLabel(blocked, CGRectMake(30, 40, 200, 40));
        audit = [WeChatTextReplaceHitAudit new];
        WeChatTextReplaceRequire(wechattextreplace_findTextLabelInViewAudited(wrapper, p, audit) == nil &&
            audit.wechattextreplace_role == nil && audit.wechattextreplace_visited > 1 && !audit.wechattextreplace_frontSibling &&
            audit.wechattextreplace_decisive && [audit.wechattextreplace_reason isEqual:@"excluded_view"],
            @"mode=ordinary_control preserve rejected role=nil search n>1/front=0 without widening UIControl");
    });
    WeChatTextReplaceCase(window, @"probe_role_point_reason_wrapper_preserves_original_thresholds", ^(UIView *root) {
        for (NSString *mode in @[@"title_hidden", @"title_low_alpha", @"title_empty", @"title_too_long", @"title_outside", @"exact_256", @"alpha_above_cutoff"]) {
            UILabel *label = WeChatTextReplaceLabel(root, CGRectMake(30, 40, 200, 40));
            CGPoint p = WeChatTextReplaceRolePoint(label);
            if ([mode isEqual:@"title_hidden"]) label.hidden = YES;
            if ([mode isEqual:@"title_low_alpha"]) label.alpha = 0;
            if ([mode isEqual:@"alpha_above_cutoff"]) label.alpha = 0.02;
            if ([mode isEqual:@"title_empty"]) label.text = @"";
            if ([mode isEqual:@"title_too_long"] || [mode isEqual:@"exact_256"]) label.text = [@"x" stringByPaddingToLength:[mode isEqual:@"exact_256"] ? 256 : 257 withString:@"x" startingAtIndex:0];
            if ([mode isEqual:@"title_outside"]) p = [root convertPoint:CGPointMake(310, 300) toView:window];
            NSString *reason = nil;
            BOOL actual = wechattextreplace_rolePointContainsWithReason(label, p, window, &reason);
            BOOL expected = [mode isEqual:@"exact_256"] || [mode isEqual:@"alpha_above_cutoff"];
            WeChatTextReplaceProbeRequire(actual == expected && actual == wechattextreplace_rolePointContains(label, p, window) &&
                (actual || [reason isEqual:mode]), mode, @"shared point predicate must preserve thresholds and exact first rejection");
            [label removeFromSuperview];
        }
    });
}
static void WeChatTextReplaceRunButtonRoleTests(UIWindow *window) {
    for (NSString *mode in @[@"recognizer_disabled", @"switch_off"]) {
        WeChatTextReplaceCase(window, [@"role_button_should_begin_early_rejects_" stringByAppendingString:mode], ^(UIView *root) {
            UIButton *b = WeChatTextReplaceMakeButton(root);
            WeChatTextReplaceShouldBeginProbe *r = [[WeChatTextReplaceShouldBeginProbe alloc] initWithTarget:nil action:NULL];
            r.cancelsTouchesInView = NO; [window addGestureRecognizer:r];
            @try {
                WeChatTextReplaceLongPressCandidate *c = WeChatTextReplaceAdmitCandidate(r, b, WeChatTextReplaceRolePoint(b.titleLabel));
                WeChatTextReplaceRequire(c.wechattextreplace_roleKind == 3 && r.enabled, @"Guard fixture must first bind enabled role3");
                UIGestureRecognizerState before = r.state;
                if ([mode isEqual:@"recognizer_disabled"]) r.wechattextreplace_forceDisabled = YES;
                else WeChatTextReplaceTestEnabled = NO;
                WeChatTextReplaceLongPressDelegate *delegate = [WeChatTextReplaceLongPressDelegate new];
                WeChatTextReplaceRequire(![delegate gestureRecognizerShouldBegin:r],
                    [NSString stringWithFormat:@"mode=%@ shouldBegin must reject", mode]);
                WeChatTextReplaceRequire(r.state == before && r.wechattextreplace_candidate == c && r.wechattextreplace_locationReads == 0,
                    [NSString stringWithFormat:@"mode=%@ must return before location/revalidation without mutating recognizer state or candidate", mode]);
            } @finally { r.wechattextreplace_traceSink = nil; [window removeGestureRecognizer:r]; }
        });
    }
    WeChatTextReplaceCase(window, @"diagnostic_sink_stale_generation_refreshes_block", ^(UIView *root) {
        (void)root;
        NSUInteger originalGeneration = wechattextreplace_diagnosticGeneration;
        WeChatTextReplaceLongPressRecognizer *r = [[WeChatTextReplaceLongPressRecognizer alloc] initWithTarget:nil action:NULL];
        @try {
            WeChatTextReplaceTestDiagnosticEnabled = YES;
            wechattextreplace_configureDiagnosticSink(r);
            id oldBlock = r.wechattextreplace_traceSink;
            WeChatTextReplaceRequire(oldBlock != nil, @"Enabled diagnostics must install an initial sink");
            wechattextreplace_configureDiagnosticSink(r);
            WeChatTextReplaceRequire(r.wechattextreplace_traceSink == oldBlock, @"Same generation must preserve sink identity");
            ++wechattextreplace_diagnosticGeneration;
            wechattextreplace_configureDiagnosticSink(r);
            WeChatTextReplaceRequire(r.wechattextreplace_traceSink != nil && r.wechattextreplace_traceSink != oldBlock &&
                [objc_getAssociatedObject(r, &wechattextreplace_sinkGenerationKey) unsignedIntegerValue] == wechattextreplace_diagnosticGeneration,
                @"Stale nonnil sink must be replaced with a new block capturing the current generation");
        } @finally { r.wechattextreplace_traceSink = nil; wechattextreplace_diagnosticGeneration = originalGeneration; }
    });
    WeChatTextReplaceButtonRoleCase(window, @"role_button_current_title_identity_admits_button_and_label",
        ^(UIView *root, UIButton *b, WeChatTextReplaceLongPressRecognizer *r) {
        (void)root;
        CGPoint p = WeChatTextReplaceRolePoint(b.titleLabel);
        WeChatTextReplaceRequire(!r.cancelsTouchesInView && [window hitTest:p withEvent:nil] == b,
            @"First candidate must start uncancelled and hit the real button");
        WeChatTextReplaceLongPressCandidate *c = WeChatTextReplaceAdmitCandidate(r, b, p);
        WeChatTextReplaceAssertBoundRole(r, c, b.titleLabel, b, b.titleLabel, 3, p);
        WeChatTextReplaceRequire(r.cancelsTouchesInView, @"First accepted role3 must cancel only a recognized hold");
        [r reset];
        c = WeChatTextReplaceAdmitCandidate(r, b.titleLabel, p);
        WeChatTextReplaceAssertBoundRole(r, c, b.titleLabel, b, b.titleLabel, 3, p);
    });
    WeChatTextReplaceButtonRoleCase(window, @"role_button_current_attributed_state_title_admits",
        ^(UIView *root, UIButton *b, WeChatTextReplaceLongPressRecognizer *r) {
        (void)root;
        [b setAttributedTitle:[[NSAttributedString alloc] initWithString:@"选中富文本" attributes:@{NSForegroundColorAttributeName: UIColor.redColor}]
                     forState:UIControlStateSelected];
        b.selected = YES; [b layoutIfNeeded];
        CGPoint p = WeChatTextReplaceRolePoint(b.titleLabel);
        WeChatTextReplaceLongPressCandidate *c = WeChatTextReplaceAdmitCandidate(r, b, p);
        WeChatTextReplaceAssertBoundRole(r, c, b.titleLabel, b, b.titleLabel, 3, p);
        WeChatTextReplaceRequire([c.wechattextreplace_text isEqualToString:b.currentAttributedTitle.string],
            @"Visible attributed text must match the current state, not normal title");
    });
    WeChatTextReplaceButtonRoleCase(window, @"role_button_extra_label_and_visible_title_mismatch_reject",
        ^(UIView *root, UIButton *b, WeChatTextReplaceLongPressRecognizer *r) {
        (void)root;
        UILabel *extra = WeChatTextReplaceLabel(b, CGRectMake(2, 2, 60, 18));
        extra.text = b.currentTitle;
        CGPoint p = WeChatTextReplaceRolePoint(extra);
        WeChatTextReplaceRequire(!CGRectContainsPoint(b.titleLabel.bounds, [b.titleLabel convertPoint:p fromView:window]),
            @"Extra MMUIButton label must lie outside the actual title label");
        WeChatTextReplaceRejectButtonMode(r, b, extra, p, @"extra_label_off_title", b.titleLabel, b.currentTitle);
        WeChatTextReplaceRequire(!r.cancelsTouchesInView, @"mode=extra_label_off_title rejected extra label must not cancel native taps");
        extra.frame = b.titleLabel.frame;
        WeChatTextReplaceLabelRole *role = wechattextreplace_roleAtPoint(extra, WeChatTextReplaceRolePoint(extra));
        WeChatTextReplaceRequire(role == nil || role.wechattextreplace_label == b.titleLabel,
            @"Matching extra text must never be selected instead of titleLabel identity");
        [extra removeFromSuperview];
        UILabel *nativeLabel = b.titleLabel;
        NSString *nativeTitle = b.currentTitle;
        nativeLabel.attributedText = nil; nativeLabel.text = @"fixture-mismatch";
        WeChatTextReplaceProbeTitleGetters(b, nativeLabel, nativeTitle, @"native_mismatch_observation");
        // The native probe is evidence, not an assumption about getter side effects.
        // Keep the mismatch rejection unconditional on a stable public-getter fixture.
        b.hidden = YES;
        UIButton *controlled = WeChatTextReplaceControlledButton(root);
        UILabel *held = controlled.titleLabel;
        NSString *expected = controlled.currentTitle;
        CGPoint cp = WeChatTextReplaceRolePoint(held);
        WeChatTextReplaceLongPressCandidate *positive = WeChatTextReplaceAdmitCandidate(r, controlled, cp);
        WeChatTextReplaceAssertBoundRole(r, positive, held, controlled, held, 3, cp);
        [r reset]; r.cancelsTouchesInView = NO;
        held.text = @"fixture-mismatch";
        WeChatTextReplaceRejectButtonMode(r, controlled, controlled, cp, @"controlled_title_mismatch", held, expected);
        WeChatTextReplaceRequire(![held.text isEqualToString:controlled.currentTitle],
            @"mode=controlled_title_mismatch must remain mismatched after admission getters");
    });
    WeChatTextReplaceCase(window, @"role_button_generic_control_label_stays_rejected", ^(UIView *root) {
        UIControl *control = [[UIControl alloc] initWithFrame:root.bounds]; [root addSubview:control];
        UILabel *label = WeChatTextReplaceLabel(control, CGRectMake(30, 40, 260, 80));
        WeChatTextReplaceLongPressRecognizer *r = WeChatTextReplaceCandidateRecognizer(window);
        @try {
            WeChatTextReplaceRejectRoleTouch(r, control, WeChatTextReplaceRolePoint(label));
            WeChatTextReplaceRejectRoleTouch(r, label, WeChatTextReplaceRolePoint(label));
            WeChatTextReplaceRequire(!r.cancelsTouchesInView, @"Generic control rejection must preserve taps");
        } @finally { r.wechattextreplace_traceSink = nil; [window removeGestureRecognizer:r]; }
    });
    WeChatTextReplaceButtonRoleCase(window, @"role_button_disabled_hidden_label_and_ancestor_reject",
        ^(UIView *root, UIButton *b, WeChatTextReplaceLongPressRecognizer *r) {
        (void)root;
        CGPoint p = WeChatTextReplaceRolePoint(b.titleLabel);
        for (NSString *mode in @[@"disabled", @"button_hidden", @"label_hidden", @"ancestor_hidden"]) {
            b.enabled = ![mode isEqual:@"disabled"]; b.hidden = [mode isEqual:@"button_hidden"];
            UILabel *held = b.titleLabel;
            NSString *expected = b.currentTitle;
            held.hidden = [mode isEqual:@"label_hidden"]; b.superview.hidden = [mode isEqual:@"ancestor_hidden"];
            if ([mode isEqual:@"label_hidden"]) {
                WeChatTextReplaceProbeTitleGetters(b, held, expected, @"native_label_hidden_observation");
                b.hidden = YES;
                UIButton *controlled = WeChatTextReplaceControlledButton(root);
                held = controlled.titleLabel; expected = controlled.currentTitle;
                CGPoint cp = WeChatTextReplaceRolePoint(held);
                WeChatTextReplaceLongPressCandidate *positive = WeChatTextReplaceAdmitCandidate(r, controlled, cp);
                WeChatTextReplaceAssertBoundRole(r, positive, held, controlled, held, 3, cp);
                [r reset]; r.cancelsTouchesInView = NO;
                held.hidden = YES;
                WeChatTextReplaceRejectButtonMode(r, controlled, controlled, cp, @"controlled_label_hidden", held, expected);
                WeChatTextReplaceRequire(held.hidden, @"mode=controlled_label_hidden must stay hidden after getters");
                [controlled removeFromSuperview];
            } else {
                WeChatTextReplaceRejectButtonMode(r, b, b, p, mode, held, expected);
            }
            WeChatTextReplaceRequire(!r.cancelsTouchesInView,
                [NSString stringWithFormat:@"mode=%@ unavailable button must not consume native actions", mode]);
        }
    });
    WeChatTextReplaceButtonRoleCase(window, @"role_button_icon_and_outside_button_bounds_reject",
        ^(UIView *root, UIButton *b, WeChatTextReplaceLongPressRecognizer *r) {
        (void)root;
        [b setImage:WeChatTextReplaceTinyImage(NO) forState:UIControlStateNormal]; [b layoutIfNeeded];
        CGPoint p = WeChatTextReplaceRolePoint(b.imageView);
        WeChatTextReplaceRequire(!CGRectContainsPoint(b.titleLabel.bounds, [b.titleLabel convertPoint:p fromView:window]),
            @"Real icon center must be outside title geometry");
        WeChatTextReplaceRejectRoleTouch(r, b, p);
        WeChatTextReplaceRejectRoleTouch(r, b.imageView, p);
        b.titleLabel.frame = CGRectMake(-100, 20, 60, 30);
        p = WeChatTextReplaceRolePoint(b.titleLabel);
        WeChatTextReplaceRequire(!CGRectContainsPoint(b.bounds, [b convertPoint:p fromView:window]), @"Title overflow must be outside button bounds");
        WeChatTextReplaceRejectRoleTouch(r, b.titleLabel, p);
    });
    WeChatTextReplaceButtonRoleCase(window, @"role_button_chat_internal_navigation_tab_ancestors_reject",
        ^(UIView *root, UIButton *b, WeChatTextReplaceLongPressRecognizer *r) {
        for (Class cls in @[WeChatTextReplaceMessageCell.class, UIView.class, UINavigationBar.class, UITabBar.class]) {
            UIView *ancestor = [[cls alloc] initWithFrame:root.bounds]; [root addSubview:ancestor];
            if (cls == UIView.class) wechattextreplace_markInternalView(ancestor);
            [ancestor addSubview:b]; [b layoutIfNeeded];
            CGPoint p = WeChatTextReplaceRolePoint(b.titleLabel);
            WeChatTextReplaceRejectRoleTouch(r, b, p);
            WeChatTextReplaceRejectRoleTouch(r, b.titleLabel, p);
            WeChatTextReplaceRequire(!r.cancelsTouchesInView, @"Excluded ancestry must retain button actions");
            [ancestor removeFromSuperview];
        }
    });
    for (NSString *mode in @[@"disabled", @"title_changed", @"reparented"]) {
        WeChatTextReplaceButtonRoleCase(window, [@"role_button_held_revalidation_rejects_" stringByAppendingString:mode],
            ^(UIView *root, UIButton *b, WeChatTextReplaceLongPressRecognizer *r) {
            CGPoint p = WeChatTextReplaceRolePoint(b.titleLabel);
            WeChatTextReplaceLongPressCandidate *c = WeChatTextReplaceAdmitCandidate(r, b, p);
            WeChatTextReplaceAssertBoundRole(r, c, b.titleLabel, b, b.titleLabel, 3, p);
            if ([mode isEqual:@"disabled"]) b.enabled = NO;
            if ([mode isEqual:@"title_changed"]) { [b setTitle:@"已变更的新标题" forState:UIControlStateNormal]; [b layoutIfNeeded]; }
            if ([mode isEqual:@"reparented"]) {
                UIView *other = [[UIView alloc] initWithFrame:root.bounds]; [root addSubview:other]; [other addSubview:b];
                WeChatTextReplaceRequire(b.superview != c.wechattextreplace_rootParent, @"Button owner must actually change parent");
            }
            WeChatTextReplaceExpectCandidate(r, c, p, nil);
            WeChatTextReplaceRequire(c.wechattextreplace_roleIdentity == c.wechattextreplace_label,
                @"Invalidating a held title must never rebind its identity");
        });
    }
    WeChatTextReplaceButtonRoleCase(window, @"role_button_outer_ancestor_image_black_cover_rejects_admission_and_hold",
        ^(UIView *root, UIButton *b, WeChatTextReplaceLongPressRecognizer *r) {
        for (NSNumber *image in @[@YES, @NO]) {
            CGPoint p = WeChatTextReplaceRolePoint(b.titleLabel);
            WeChatTextReplaceLongPressCandidate *c = WeChatTextReplaceAdmitCandidate(r, b, p);
            WeChatTextReplaceAssertBoundRole(r, c, b.titleLabel, b, b.titleLabel, 3, p);
            CGRect frame = [b.titleLabel convertRect:b.titleLabel.bounds toView:root];
            UIView *cover = WeChatTextReplaceCover(root, image.boolValue, frame);
            if (image.boolValue) ((UIImageView *)cover).image = WeChatTextReplaceTinyImage(NO);
            cover.userInteractionEnabled = NO;
            WeChatTextReplaceRequire(cover.superview != b.superview && [window hitTest:p withEvent:nil] == b,
                @"Noninteractive cover must be outside button parent while real hit remains button");
            WeChatTextReplaceExpectCandidate(r, c, p, nil);
            [r reset]; r.cancelsTouchesInView = NO;
            WeChatTextReplaceRejectRoleTouch(r, b, p);
            WeChatTextReplaceRequire(!r.cancelsTouchesInView, @"Obscured admission must leave taps uncancelled");
            [cover removeFromSuperview];
        }
    });
    WeChatTextReplaceButtonRoleCase(window, @"role_button_install_defaults_and_nonrole_first_candidate_preserve_taps",
        ^(UIView *root, UIButton *b, WeChatTextReplaceLongPressRecognizer *r) {
        UIWindow *probe = [[UIWindow alloc] initWithFrame:window.bounds];
        wechattextreplace_installLongPressOnWindow(probe);
        WeChatTextReplaceLongPressRecognizer *installed = nil;
        for (UIGestureRecognizer *gesture in probe.gestureRecognizers)
            if ([gesture isKindOfClass:WeChatTextReplaceLongPressRecognizer.class]) installed = (id)gesture;
        WeChatTextReplaceRequire(installed != nil && fabs(installed.minimumPressDuration - 0.50) < 0.001 &&
            !installed.cancelsTouchesInView && !installed.delaysTouchesBegan && !installed.delaysTouchesEnded,
            @"Production defaults must use .50 seconds without delaying or cancelling ordinary taps");
        [probe removeGestureRecognizer:installed];
        UILabel *plain = WeChatTextReplaceLabel(root, CGRectMake(30, 200, 260, 40));
        WeChatTextReplaceLongPressCandidate *c = WeChatTextReplaceAdmitCandidate(r, plain, WeChatTextReplaceRolePoint(plain));
        WeChatTextReplaceRequire(c.wechattextreplace_roleKind == 0 && !r.cancelsTouchesInView,
            @"Accepted ordinary text must not turn on button cancellation");
        WeChatTextReplaceLongPressCandidate *again = WeChatTextReplaceAdmitCandidate(r, b, WeChatTextReplaceRolePoint(b.titleLabel));
        WeChatTextReplaceRequire(again == c && c.wechattextreplace_label == plain && !r.cancelsTouchesInView,
            @"A later role3 touch must not replace the first non-role candidate or its cancellation policy");
        [r reset];
        [b addTarget:b action:@selector(setNeedsLayout) forControlEvents:UIControlEventTouchUpInside];
        b.enabled = NO;
        WeChatTextReplaceRejectRoleTouch(r, b, WeChatTextReplaceRolePoint(b.titleLabel));
        WeChatTextReplaceRequire(!r.cancelsTouchesInView && [b.allTargets containsObject:b] &&
            [[b actionsForTarget:b forControlEvent:UIControlEventTouchUpInside] containsObject:NSStringFromSelector(@selector(setNeedsLayout))],
            @"Unaccepted button must not have tap policy or native target wiring changed");
    });
}

static void WeChatTextReplaceRunTests(UIWindow *window) {
    WeChatTextReplaceResults = [NSMutableArray array];
    WeChatTextReplaceCase(window, @"plain_multiline", ^(UIView *root) {
        WeChatTextReplaceExpect(root, WeChatTextReplaceLabel(root, CGRectMake(20, 40, 240, 80)));
    });
    WeChatTextReplaceCase(window, @"attributed_multiline", ^(UIView *root) {
        UILabel *label = WeChatTextReplaceLabel(root, CGRectMake(20, 40, 240, 80));
        label.attributedText = [[NSAttributedString alloc] initWithString:@"Rich text\n富文本" attributes:@{NSForegroundColorAttributeName: UIColor.redColor}];
        WeChatTextReplaceExpect(root, label);
    });
    for (NSNumber *imageNumber in @[@YES, @NO]) {
        BOOL image = imageNumber.boolValue;
        NSString *kind = image ? @"image" : @"opaque";
        WeChatTextReplaceCase(window, [@"off_point_front_" stringByAppendingString:kind], ^(UIView *root) {
            UILabel *label = WeChatTextReplaceLabel(root, CGRectMake(20, 40, 240, 80));
            WeChatTextReplaceCover(root, image, CGRectMake(270, 200, 30, 30));
            WeChatTextReplaceExpect(root, label);
        });
        WeChatTextReplaceCase(window, [@"on_point_front_" stringByAppendingString:kind], ^(UIView *root) {
            WeChatTextReplaceLabel(root, CGRectMake(20, 40, 240, 80));
            WeChatTextReplaceCover(root, image, CGRectMake(40, 40, 80, 80));
            WeChatTextReplaceExpect(root, nil);
        });
        WeChatTextReplaceCase(window, [@"hidden_front_" stringByAppendingString:kind], ^(UIView *root) {
            UILabel *label = WeChatTextReplaceLabel(root, CGRectMake(20, 40, 240, 80));
            WeChatTextReplaceCover(root, image, CGRectMake(40, 40, 80, 80)).hidden = YES;
            WeChatTextReplaceExpect(root, label);
        });
        WeChatTextReplaceCase(window, [@"zero_alpha_front_" stringByAppendingString:kind], ^(UIView *root) {
            UILabel *label = WeChatTextReplaceLabel(root, CGRectMake(20, 40, 240, 80));
            WeChatTextReplaceCover(root, image, CGRectMake(40, 40, 80, 80)).alpha = 0;
            WeChatTextReplaceExpect(root, label);
        });
    }
    WeChatTextReplaceCase(window, @"wrapper_pointInside_NO_geometry_inside", ^(UIView *root) {
        UIView *wrapper = [[WeChatTextReplacePointInsideNoView alloc] initWithFrame:root.bounds];
        wrapper.clipsToBounds = YES;
        [root addSubview:wrapper];
        UILabel *label = WeChatTextReplaceLabel(wrapper, CGRectMake(20, 40, 240, 80));
        WeChatTextReplaceRequire(![wrapper pointInside:CGPointMake(60, 60) withEvent:nil], @"Fixture must reject pointInside");
        WeChatTextReplaceExpect(root, label);
    });
    for (NSNumber *clipped in @[@YES, @NO]) {
        WeChatTextReplaceCase(window, clipped.boolValue ? @"ancestor_clip_rejects_overflow" : @"unclipped_overflow_visible", ^(UIView *root) {
            UIView *ancestor = [[UIView alloc] initWithFrame:CGRectMake(10, 10, 20, 20)];
            ancestor.clipsToBounds = clipped.boolValue;
            [root addSubview:ancestor];
            UIView *wrapper = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 280, 150)];
            [ancestor addSubview:wrapper];
            UILabel *label = WeChatTextReplaceLabel(wrapper, CGRectMake(10, 30, 240, 80));
            WeChatTextReplaceExpect(root, clipped.boolValue ? nil : label);
            // Direct search must still honor clipping by ancestors outside its search root.
            UILabel *direct = wechattextreplace_findTextLabelInView(label, WeChatTextReplacePoint(root));
            WeChatTextReplaceRequire(direct == (clipped.boolValue ? nil : label), @"Ancestor geometry must apply to direct label search");
        });
    }
    WeChatTextReplaceCase(window, @"nested_image_containers", ^(UIView *root) {
        UIView *parent = root;
        for (NSUInteger depth = 0; depth < 3; depth++) {
            UIImageView *image = [[UIImageView alloc] initWithFrame:parent.bounds];
            image.backgroundColor = UIColor.blackColor;
            image.userInteractionEnabled = YES;
            [parent addSubview:image];
            parent = image;
        }
        WeChatTextReplaceExpect(root, WeChatTextReplaceLabel(parent, CGRectMake(20, 40, 240, 80)));
    });
    for (NSString *mode in @[@"covered", @"hidden", @"off_point"]) {
        WeChatTextReplaceCase(window, [@"hit_subtree_external_overlay_" stringByAppendingString:mode], ^(UIView *root) {
            UIView *touchRoot = [[UIView alloc] initWithFrame:root.bounds];
            [root addSubview:touchRoot];
            UILabel *label = WeChatTextReplaceLabel(touchRoot, CGRectMake(20, 40, 240, 80));
            UIView *cover = WeChatTextReplaceCover(root, YES, CGRectMake(40, 40, 80, 80));
            cover.userInteractionEnabled = NO;
            if ([mode isEqual:@"hidden"]) cover.hidden = YES;
            if ([mode isEqual:@"off_point"]) cover.frame = CGRectMake(270, 200, 30, 30);
            UIView *hit = [root hitTest:CGPointMake(60, 60) withEvent:nil];
            WeChatTextReplaceRequire(hit == touchRoot, @"UIKit must skip the noninteractive overlay");
            UILabel *actual = wechattextreplace_findTextLabelInView(hit, WeChatTextReplacePoint(root));
            WeChatTextReplaceRequire(actual == ([mode isEqual:@"covered"] ? nil : label), @"External foreground obstruction must be checked");
        });
    }
    WeChatTextReplaceCase(window, @"nested_front_obstruction_propagates", ^(UIView *root) {
        WeChatTextReplaceLabel(root, CGRectMake(20, 40, 240, 80));
        UIView *front = [[UIView alloc] initWithFrame:root.bounds];
        [root addSubview:front];
        WeChatTextReplaceCover(front, YES, CGRectMake(40, 40, 80, 80));
        WeChatTextReplaceExpect(root, nil);
    });
    for (NSString *mode in @[@"hidden", @"alpha", @"empty", @"over_256", @"exact_256", @"internal"]) {
        WeChatTextReplaceCase(window, [@"label_" stringByAppendingString:mode], ^(UIView *root) {
            UILabel *label = WeChatTextReplaceLabel(root, CGRectMake(20, 40, 240, 80));
            if ([mode isEqual:@"hidden"]) label.hidden = YES;
            if ([mode isEqual:@"alpha"]) label.alpha = 0;
            if ([mode isEqual:@"empty"]) label.text = @"";
            if ([mode isEqual:@"over_256"] || [mode isEqual:@"exact_256"])
                label.text = [@"x" stringByPaddingToLength:[mode isEqual:@"exact_256"] ? 256 : 257 withString:@"x" startingAtIndex:0];
            if ([mode isEqual:@"internal"]) wechattextreplace_markInternalView(label);
            WeChatTextReplaceExpect(root, [mode isEqual:@"exact_256"] ? label : nil);
        });
    }
    for (Class cls in @[UIControl.class, UITextField.class, UITextView.class, WeChatTextReplaceMessageCell.class, WeChatTextReplaceDerivedMessageCell.class]) {
        WeChatTextReplaceCase(window, [@"excluded_" stringByAppendingString:NSStringFromClass(cls)], ^(UIView *root) {
            UIView *excluded = [[cls alloc] initWithFrame:root.bounds];
            [root addSubview:excluded];
            WeChatTextReplaceLabel(excluded, CGRectMake(20, 40, 240, 80));
            WeChatTextReplaceExpect(root, nil);
        });
    }
    for (NSString *mode in @[@"hidden", @"alpha", @"internal"]) {
        WeChatTextReplaceCase(window, [@"ancestor_" stringByAppendingString:mode], ^(UIView *root) {
            UIView *wrapper = [[UIView alloc] initWithFrame:root.bounds];
            [root addSubview:wrapper];
            UILabel *label = WeChatTextReplaceLabel(wrapper, CGRectMake(20, 40, 240, 80));
            if ([mode isEqual:@"hidden"]) wrapper.hidden = YES;
            if ([mode isEqual:@"alpha"]) wrapper.alpha = 0;
            if ([mode isEqual:@"internal"]) wechattextreplace_markInternalView(wrapper);
            WeChatTextReplaceExpect(root, nil);
            WeChatTextReplaceRequire(wechattextreplace_findTextLabelInView(label, WeChatTextReplacePoint(root)) == nil, @"Direct search must reject invisible/internal ancestors");
        });
    }
    for (NSNumber *hasOwnLabel in @[@YES, @NO]) {
        WeChatTextReplaceCase(window, hasOwnLabel.boolValue ? @"delegate_accepts_touch_subtree_label" : @"delegate_rejects_unrelated_sibling_label", ^(UIView *root) {
            WeChatTextReplaceLabel(root, CGRectMake(20, 40, 240, 80));
            UIView *touchRoot = [[UIView alloc] initWithFrame:root.bounds];
            touchRoot.backgroundColor = UIColor.clearColor;
            [root addSubview:touchRoot];
            if (hasOwnLabel.boolValue) WeChatTextReplaceLabel(touchRoot, CGRectMake(20, 40, 240, 80));
            WeChatTextReplaceTestTouch *touch = [WeChatTextReplaceTestTouch new];
            touch.wechattextreplace_testView = touchRoot;
            touch.wechattextreplace_testWindow = window;
            touch.wechattextreplace_testPoint = WeChatTextReplacePoint(root);
            WeChatTextReplaceLongPressRecognizer *gesture = [[WeChatTextReplaceLongPressRecognizer alloc] initWithTarget:nil action:NULL];
            [window addGestureRecognizer:gesture];
            @try {
                WeChatTextReplaceLongPressDelegate *delegate = [WeChatTextReplaceLongPressDelegate new];
                BOOL accepted = [delegate gestureRecognizer:gesture shouldReceiveTouch:touch];
                WeChatTextReplaceRequire(accepted == hasOwnLabel.boolValue, @"Delegate must search the touched subtree, not unrelated siblings");
                WeChatTextReplaceTestEnabled = NO;
                WeChatTextReplaceRequire(![delegate gestureRecognizer:gesture shouldReceiveTouch:touch], @"Disabled switch must reject");
            } @finally { [window removeGestureRecognizer:gesture]; }
        });
    }
    WeChatTextReplaceRunImageGeometryTests(window);
    WeChatTextReplaceRunCandidateTests(window);
    WeChatTextReplaceRunNavigationRoleTests(window);
    WeChatTextReplaceRunMemberRoleTests(window);
    WeChatTextReplaceRunButtonRoleTests(window);
    WeChatTextReplaceRunPreciseProbeTests(window);
    WeChatTextReplaceRunProbeInvariantTests(window);
    WeChatTextReplaceRunTemplateRoleTests(window);
    NSUInteger failed = 0;
    NSMutableString *text = [NSMutableString string];
    for (NSDictionary *result in WeChatTextReplaceResults) {
        if (![result[@"passed"] boolValue]) failed++;
        [text appendFormat:@"%@ %@ %@\n", [result[@"passed"] boolValue] ? @"PASS" : @"FAIL", result[@"name"], result[@"detail"]];
    }
    [text appendFormat:@"%@ total=%lu failed=%lu\n", failed ? @"FAIL" : @"PASS", (unsigned long)WeChatTextReplaceResults.count, (unsigned long)failed];
    NSDictionary *report = @{@"suite": @"WeChatTextReplaceLongPressUIKit", @"schema": @1,
        @"completed": @YES, @"main_thread": @(NSThread.isMainThread),
        @"total": @(WeChatTextReplaceResults.count), @"failed": @(failed),
        @"passed": @(WeChatTextReplaceResults.count - failed), @"cases": WeChatTextReplaceResults,
        @"runtime": UIDevice.currentDevice.systemVersion,
        @"fixture_observations": WeChatTextReplaceFixtureObservations ?: @[],
        @"scope": @"Real Simulator UIKit geometry and production search/delegate/recognizer candidate binding; navigation UIKit and synthetic runtime member-role fixtures; direct revalidation helper/reset calls; test-double Store/editor/internal-view/touch; no HID, native long-press recognition, popup presentation or WeChat device validation"};
    NSURL *documents = [NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject;
    NSError *error = nil;
    BOOL textOK = [text writeToURL:[documents URLByAppendingPathComponent:@"WeChatTextReplaceLongPressUIKit.txt"] atomically:YES encoding:NSUTF8StringEncoding error:&error];
    NSData *json = [NSJSONSerialization dataWithJSONObject:report options:NSJSONWritingPrettyPrinted error:&error];
    BOOL jsonOK = [json writeToURL:[documents URLByAppendingPathComponent:@"WeChatTextReplaceLongPressUIKit.json"] options:NSDataWritingAtomic error:&error];
    if (!textOK || !jsonOK) NSLog(@"WeChatTextReplace FAIL report write: %@", error);
}

@interface WeChatTextReplaceUIKitAppDelegate : UIResponder <UIApplicationDelegate>
@property(nonatomic, strong) UIWindow *window;
@end
@implementation WeChatTextReplaceUIKitAppDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    (void)application; (void)options;
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [UIViewController new];
    self.window.rootViewController.view.backgroundColor = UIColor.whiteColor;
    [self.window makeKeyAndVisible];
    dispatch_async(dispatch_get_main_queue(), ^{ WeChatTextReplaceRunTests(self.window); });
    return YES;
}
@end
int main(int argc, char **argv) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass(WeChatTextReplaceUIKitAppDelegate.class)); }
}
