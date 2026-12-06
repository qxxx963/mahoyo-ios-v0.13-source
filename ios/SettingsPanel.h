#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
NSDictionary<NSString *,NSNumber *> *WOHLoadSettings(void);
void WOHSaveSettings(NSDictionary<NSString *,NSNumber *> *values);
@interface WOHSettingsPanel : UIViewController
- (instancetype)initWithValues:(NSDictionary<NSString *,NSNumber *> *)values;
@property(nonatomic,copy,nullable) void (^onFinish)(NSDictionary<NSString *,NSNumber *> * _Nullable values);
@end
NS_ASSUME_NONNULL_END
