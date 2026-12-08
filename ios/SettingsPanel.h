#import <UIKit/UIKit.h>
#import "GameOverlay.h"
NS_ASSUME_NONNULL_BEGIN
NSDictionary<NSString *,NSNumber *> *WOHLoadSettings(void);
void WOHSaveSettings(NSDictionary<NSString *,NSNumber *> *values);
@interface WOHSettingsPanel : UIViewController
@property(nonatomic,copy,nullable) WOHOriginalArtLoader originalArtLoader;
@property(nonatomic,weak,nullable) SceneView *metalScene;
@property(nonatomic) NSInteger languageIndex; // updated and persisted as edits occur
- (BOOL)handleBackGesture;
- (instancetype)initWithValues:(NSDictionary<NSString *,NSNumber *> *)values;
@property(nonatomic,copy,nullable) void (^onChange)(NSDictionary<NSString *,NSNumber *> *values);
@property(nonatomic,copy,nullable) void (^onFinish)(void);
@property(nonatomic,copy,nullable) void (^onConfirmReset)(NSInteger tab,void (^answer)(BOOL));
@end
NS_ASSUME_NONNULL_END
