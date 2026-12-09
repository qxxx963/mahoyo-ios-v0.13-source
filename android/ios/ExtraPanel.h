#import <UIKit/UIKit.h>
@class SceneView;
@interface ExtraPanel : UIView
@property(nonatomic,copy) void (^onAction)(NSString *,NSString *);
@property(nonatomic,copy) void (^onSave)(void);
// Optional scene-level exit curtain; the nested archive/CG Back paths stay local.
@property(nonatomic,copy) BOOL (^onExitToExtra)(void (^swap)(void));
- (BOOL)sceneArtReady;
- (void)playGallerySceneEntrance;
- (void)playGallerySceneExit;
- (void)finishSceneFade;
- (instancetype)initWithScene:(SceneView *)scene;
- (void)update:(NSDictionary *)state;
- (BOOL)closeFullCG;
// Handles the app-wide two-finger Back gesture for archive/gallery/music views.
- (BOOL)handleBackGesture;
- (void)prioritizeBackGesture:(UIGestureRecognizer *)gesture;
- (void)setModalCovered:(BOOL)covered;
@end
