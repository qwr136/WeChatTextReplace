#import <UIKit/UILongPressGestureRecognizer.h>

@class UILabel, UIViewController;
NS_ASSUME_NONNULL_BEGIN

// The binding owns only a bounded text snapshot; every UIKit reference is weak.
// Reset clears it so another gesture can never reuse a previous target.
@interface WeChatTextReplaceLongPressCandidate : NSObject
@property (nonatomic, weak, nullable) UILabel *wechattextreplace_label;
@property (nonatomic, weak, nullable) UIView *wechattextreplace_root;
@property (nonatomic, weak, nullable) UIView *wechattextreplace_labelParent;
@property (nonatomic, weak, nullable) UIView *wechattextreplace_rootParent;
@property (nonatomic, weak, nullable) UIWindow *wechattextreplace_window;
@property (nonatomic, weak, nullable) UIViewController *wechattextreplace_presenter;
@property (nonatomic, copy) NSString *wechattextreplace_text;
@property (nonatomic, copy) NSArray<NSDictionary<NSString *, NSString *> *> *wechattextreplace_matchedRules;
@property (nonatomic) NSUInteger wechattextreplace_traceID;
@property (nonatomic) BOOL wechattextreplace_requested;
@property (nonatomic) NSUInteger wechattextreplace_roleKind;
@property (nonatomic, weak, nullable) UIView *wechattextreplace_roleOwner;
@property (nonatomic, weak, nullable) NSObject *wechattextreplace_roleIdentity;
@property (nonatomic, weak, nullable) UIView *wechattextreplace_roleTitleHost;
@end

// Only replace the plugin-owned recognizer. All configuration and admission
// remain the caller's responsibility; use this class on UIKit's main thread.
@interface WeChatTextReplaceLongPressRecognizer : UILongPressGestureRecognizer

@property (nonatomic) NSUInteger wechattextreplace_traceID;
@property (nonatomic, strong, nullable) WeChatTextReplaceLongPressCandidate *wechattextreplace_candidate;
// Delivered asynchronously on the main queue, at most eight events per trace.
// Keep this callback observational and use weak captures for UI/recognizer owners.
// Setting it to nil also drops pending deliveries. No touch/text/coordinates escape.
@property (nonatomic, copy, nullable) void (^wechattextreplace_traceSink)(NSUInteger traceID, NSString *event);
// Seconds since admission, frozen on the first observed terminal state; zero after reset.
@property (nonatomic, readonly) NSTimeInterval wechattextreplace_elapsed;
// Maximum sampled displacement of the first delivered touch, in window points.
@property (nonatomic, readonly) CGFloat wechattextreplace_maxMovement;

// Call immediately before returning YES for the first admitted touch in
// shouldReceiveTouch:, after installing the sink. Additional calls before reset
// are ignored so another finger cannot restart the trace. Does not change state.
- (void)wechattextreplace_prepareTrace:(NSUInteger)traceID;

@end

NS_ASSUME_NONNULL_END
