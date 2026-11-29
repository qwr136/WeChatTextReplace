#import "WeChatTextReplaceLongPressRecognizer.h"
#import <UIKit/UIGestureRecognizerSubclass.h>
#import <UIKit/UITouch.h>
#import <UIKit/UIWindow.h>
#import <dispatch/dispatch.h>
#import <math.h>

static NSString *wechattextreplace_stateName(UIGestureRecognizerState state) {
    switch (state) {
        case UIGestureRecognizerStatePossible: return @"possible";
        case UIGestureRecognizerStateBegan: return @"began";
        case UIGestureRecognizerStateChanged: return @"changed";
        case UIGestureRecognizerStateEnded: return @"ended";
        case UIGestureRecognizerStateCancelled: return @"cancelled";
        case UIGestureRecognizerStateFailed: return @"failed";
    }
    return @"unknown";
}

@interface WeChatTextReplaceLongPressRecognizer () {
    __weak UITouch *_wechattextreplace_firstTouch;
    __weak UIWindow *_wechattextreplace_coordinateWindow;
    CGPoint _wechattextreplace_origin;
    NSTimeInterval _wechattextreplace_startUptime;
    NSTimeInterval _wechattextreplace_terminalElapsed;
    CGFloat _wechattextreplace_maxMovement;
    UIGestureRecognizerState _wechattextreplace_lastState;
    NSUInteger _wechattextreplace_eventCount;
    BOOL _wechattextreplace_active;
    BOOL _wechattextreplace_resetting;
    BOOL _wechattextreplace_firstTouchChosen;
    BOOL _wechattextreplace_hasOrigin;
    BOOL _wechattextreplace_beganRecorded;
    BOOL _wechattextreplace_movedRecorded;
    BOOL _wechattextreplace_terminalRecorded;
}
@end

@implementation WeChatTextReplaceLongPressCandidate @end

@implementation WeChatTextReplaceLongPressRecognizer

- (NSTimeInterval)wechattextreplace_elapsed {
    if (!_wechattextreplace_active) return 0;
    if (_wechattextreplace_terminalRecorded) return _wechattextreplace_terminalElapsed;
    return MAX(0.0, NSProcessInfo.processInfo.systemUptime - _wechattextreplace_startUptime);
}

- (CGFloat)wechattextreplace_maxMovement {
    return _wechattextreplace_maxMovement;
}

- (void)wechattextreplace_clearTrace {
    _wechattextreplace_candidate = nil;
    _wechattextreplace_active = NO;
    _wechattextreplace_resetting = NO;
    _wechattextreplace_firstTouch = nil;
    _wechattextreplace_coordinateWindow = nil;
    _wechattextreplace_origin = CGPointZero;
    _wechattextreplace_startUptime = 0;
    _wechattextreplace_terminalElapsed = 0;
    _wechattextreplace_maxMovement = 0;
    _wechattextreplace_lastState = UIGestureRecognizerStatePossible;
    _wechattextreplace_eventCount = 0;
    _wechattextreplace_firstTouchChosen = NO;
    _wechattextreplace_hasOrigin = NO;
    _wechattextreplace_beganRecorded = NO;
    _wechattextreplace_movedRecorded = NO;
    _wechattextreplace_terminalRecorded = NO;
    _wechattextreplace_traceID = 0;
}

- (void)wechattextreplace_prepareTrace:(NSUInteger)traceID {
    if (_wechattextreplace_active) return;
    [self wechattextreplace_clearTrace];
    _wechattextreplace_traceID = traceID;
    if (_wechattextreplace_traceSink == nil) return;
    _wechattextreplace_startUptime = NSProcessInfo.processInfo.systemUptime;
    _wechattextreplace_lastState = self.state;
    _wechattextreplace_active = YES;
    [self wechattextreplace_emitEvent:@"prepare" source:@"admission"
                              state:self.state reserved:NO];
}

- (void)wechattextreplace_emitEvent:(NSString *)event
                            source:(NSString *)source
                             state:(UIGestureRecognizerState)state
                          reserved:(BOOL)reserved {
    if (!_wechattextreplace_active || _wechattextreplace_traceSink == nil) return;
    // Ordinary events cannot consume the terminal + reset slots.
    if (_wechattextreplace_eventCount >= (reserved ? 8U : 6U)) return;
    ++_wechattextreplace_eventCount;
    NSString *message = [NSString stringWithFormat:
        @"lifecycle_%@ source=%@ state=%@ elapsed=%.3f maxDistance=%.2f "
         "allowableMovement=%.2f minimumPressDuration=%.3f movementSampled=%u terminalObserved=%u",
        event, source, wechattextreplace_stateName(state),
        (double)self.wechattextreplace_elapsed, (double)_wechattextreplace_maxMovement,
        (double)self.allowableMovement, (double)self.minimumPressDuration,
        (unsigned)_wechattextreplace_hasOrigin, (unsigned)_wechattextreplace_terminalRecorded];
    NSUInteger traceID = _wechattextreplace_traceID;
    void (^sink)(NSUInteger, NSString *) = _wechattextreplace_traceSink;
    __weak WeChatTextReplaceLongPressRecognizer *weakSelf = self;
    // Never execute client code on the superclass's touch/state/reset stack.
    // Snapshot the ID and metrics, not the touch, window or a strong recognizer.
    dispatch_async(dispatch_get_main_queue(), ^{
        WeChatTextReplaceLongPressRecognizer *strongSelf = weakSelf;
        if (strongSelf != nil && strongSelf.wechattextreplace_traceSink == sink) {
            sink(traceID, message);
        }
    });
}

- (void)wechattextreplace_observeState:(NSString *)source {
    if (!_wechattextreplace_active || _wechattextreplace_resetting ||
        _wechattextreplace_traceSink == nil) return;
    UIGestureRecognizerState state = self.state;
    BOOL terminal = state == UIGestureRecognizerStateFailed ||
                    state == UIGestureRecognizerStateCancelled ||
                    state == UIGestureRecognizerStateEnded;
    if (terminal && !_wechattextreplace_terminalRecorded) {
        _wechattextreplace_terminalElapsed = self.wechattextreplace_elapsed;
        _wechattextreplace_terminalRecorded = YES;
        [self wechattextreplace_emitEvent:@"terminal" source:source state:state reserved:YES];
    } else if (!terminal && !_wechattextreplace_terminalRecorded &&
               state != _wechattextreplace_lastState) {
        [self wechattextreplace_emitEvent:@"state" source:source state:state reserved:NO];
    }
    _wechattextreplace_lastState = state;
}

- (void)wechattextreplace_sampleTouches:(NSSet<UITouch *> *)touches selectFirst:(BOOL)selectFirst {
    if (selectFirst && !_wechattextreplace_firstTouchChosen) {
        UITouch *first = touches.anyObject;
        if (first != nil) {
            _wechattextreplace_firstTouchChosen = YES;
            _wechattextreplace_firstTouch = first;
            UIWindow *window = first.window;
            _wechattextreplace_coordinateWindow = window;
            if (window != nil) {
                _wechattextreplace_origin = [first locationInView:window];
                _wechattextreplace_hasOrigin = YES;
            }
        }
    }
    // Promote weak references only for this sample. Never replace a vanished
    // first touch with another finger; never retain touches across callbacks.
    UITouch *touch = _wechattextreplace_firstTouch;
    UIWindow *window = _wechattextreplace_coordinateWindow;
    if (!_wechattextreplace_hasOrigin || touch == nil || window == nil ||
        touch.window != window || ![touches containsObject:touch]) return;
    CGPoint point = [touch locationInView:window];
    CGFloat distance = (CGFloat)hypot((double)(point.x - _wechattextreplace_origin.x),
                                     (double)(point.y - _wechattextreplace_origin.y));
    if (isfinite(distance)) {
        _wechattextreplace_maxMovement = MAX(_wechattextreplace_maxMovement, distance);
    }
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (_wechattextreplace_active && _wechattextreplace_traceSink != nil) {
        [self wechattextreplace_sampleTouches:touches selectFirst:YES];
        if (!_wechattextreplace_beganRecorded) {
            _wechattextreplace_beganRecorded = YES;
            [self wechattextreplace_emitEvent:@"touches_began" source:@"before_super"
                                      state:self.state reserved:NO];
        }
    }
    [super touchesBegan:touches withEvent:event];
    if (_wechattextreplace_active && _wechattextreplace_traceSink != nil) {
        [self wechattextreplace_observeState:@"touches_began_after_super"];
    }
}

- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (_wechattextreplace_active && _wechattextreplace_traceSink != nil) {
        [self wechattextreplace_sampleTouches:touches selectFirst:NO];
        if (!_wechattextreplace_movedRecorded) {
            _wechattextreplace_movedRecorded = YES;
            [self wechattextreplace_emitEvent:@"touches_moved" source:@"before_super"
                                      state:self.state reserved:NO];
        }
    }
    [super touchesMoved:touches withEvent:event];
    if (_wechattextreplace_active && _wechattextreplace_traceSink != nil) {
        [self wechattextreplace_observeState:@"touches_moved_after_super"];
    }
}

- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (_wechattextreplace_active && _wechattextreplace_traceSink != nil) {
        [self wechattextreplace_sampleTouches:touches selectFirst:NO];
        [self wechattextreplace_emitEvent:@"touches_ended" source:@"before_super"
                                  state:self.state reserved:NO];
    }
    [super touchesEnded:touches withEvent:event];
    if (_wechattextreplace_active && _wechattextreplace_traceSink != nil) {
        [self wechattextreplace_observeState:@"touches_ended_after_super"];
    }
}

- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (_wechattextreplace_active && _wechattextreplace_traceSink != nil) {
        [self wechattextreplace_sampleTouches:touches selectFirst:NO];
        [self wechattextreplace_emitEvent:@"touches_cancelled" source:@"before_super"
                                  state:self.state reserved:NO];
    }
    [super touchesCancelled:touches withEvent:event];
    if (_wechattextreplace_active && _wechattextreplace_traceSink != nil) {
        [self wechattextreplace_observeState:@"touches_cancelled_after_super"];
    }
}

- (void)setState:(UIGestureRecognizerState)state {
    // The protected header permits direct recognizer subclasses to *change*
    // state. This UILongPress subclass never initiates a state change: it only
    // forwards the exact UIKit request, once, and reads the resulting state.
    // Observing the setter also covers timer transitions without touchesMoved.
    // UIKit is not documented to route every internal transition through it;
    // touch callbacks and the pre-super reset snapshot remain necessary.
    [super setState:state];
    if (_wechattextreplace_active && _wechattextreplace_traceSink != nil) {
        [self wechattextreplace_observeState:@"set_state_after_super"];
    }
}

- (void)reset {
    if (_wechattextreplace_active && _wechattextreplace_traceSink != nil) {
        // Failed never sends an action. Read it before super can erase it.
        [self wechattextreplace_observeState:@"reset_before_super"];
        [self wechattextreplace_emitEvent:@"reset" source:@"before_super"
                                  state:self.state reserved:YES];
    }
    _wechattextreplace_resetting = YES;
    [super reset];
    [self wechattextreplace_clearTrace];
}

@end
