#import <UIKit/UIKit.h>
@class SceneView;
// Original PC WIK sprites, in original 1920x1080 coordinates, without mobile grid chrome.
@interface PCChoiceView : UIView
@property(nonatomic,copy) void (^onSelect)(NSInteger ordinal);
@property(nonatomic,copy) void (^onError)(NSString *message);
- (void)showChoice:(NSDictionary *)choice language:(NSString *)language scene:(SceneView *)scene;
- (void)clearChoice;
- (void)mouseClickAt:(CGPoint)point;
- (void)mouseHoverAt:(CGPoint)point playSound:(BOOL)playSound;
- (void)mouseLeave;
@end
