// Real UIKit fixtures; the search/delegate implementation is imported, never copied.
// Store/editor/internal-view are explicit test doubles. No WeChat binary is loaded.
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
// This standalone test translation unit imports production implementations only once.
#import "../Sources/WeChatTextReplaceLongPressRecognizer.m"
#import "../Sources/WeChatTextReplaceLongPress.m"

NSNotificationName const WeChatTextReplaceLongPressAddEnabledDidChangeNotification =
    @"WeChatTextReplaceLongPressAddEnabledDidChangeNotification";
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
            UILongPressGestureRecognizer *gesture = [[UILongPressGestureRecognizer alloc] initWithTarget:nil action:NULL];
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
        @"scope": @"Real Simulator UIKit geometry and production search/delegate; test-double Store/editor/internal-view/touch; not WeChat device validation"};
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
