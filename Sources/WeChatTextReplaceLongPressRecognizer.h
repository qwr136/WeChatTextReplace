#import <UIKit/UILongPressGestureRecognizer.h>

NS_ASSUME_NONNULL_BEGIN

// Only replace the plugin-owned recognizer. All configuration and admission
// remain the caller's responsibility; use this class on UIKit's main thread.
@interface WeChatTextReplaceLongPressRecognizer : UILongPressGestureRecognizer

@property (nonatomic) NSUInteger wechattextreplace_traceID;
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
