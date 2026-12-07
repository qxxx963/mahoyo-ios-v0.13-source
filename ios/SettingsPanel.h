#import <UIKit/UIKit.h>
#import "GameOverlay.h"
NS_ASSUME_NONNULL_BEGIN
NSDictionary<NSString *,NSNumber *> *WOHLoadSettings(void);
void WOHSaveSettings(NSDictionary<NSString *,NSNumber *> *values);
@interface WOHSettingsPanel : UIViewController
@property(nonatomic,copy,nullable) WOHOriginalArtLoader originalArtLoader;
@property(nonatomic,weak,nullable) SceneView *metalScene;
- (instancetype)initWithValues:(NSDictionary<NSString *,NSNumber *> *)values;
@property(nonatomic,copy,nullable) void (^onFinish)(NSDictionary<NSString *,NSNumber *> * _Nullable values);
@end
NS_ASSUME_NONNULL_END
