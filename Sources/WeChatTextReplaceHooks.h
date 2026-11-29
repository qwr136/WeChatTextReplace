#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT BOOL wechattextreplace_installHooks(void);
FOUNDATION_EXPORT void wechattextreplace_markInternalView(UIView *view);
FOUNDATION_EXPORT BOOL wechattextreplace_isInternalView(UIView *view);
FOUNDATION_EXPORT void wechattextreplace_refreshVisibleLabels(void);
FOUNDATION_EXPORT void wechattextreplace_installDoubleTapGestures(void);
FOUNDATION_EXPORT void wechattextreplace_installLongPressGestures(void);

NS_ASSUME_NONNULL_END
