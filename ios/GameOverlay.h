#import <UIKit/UIKit.h>
// Custom-drawn game-space menu. Coordinates are in the same 1920x1080 space as Metal.
typedef void (^WOHOriginalArtLoader)(NSString *name, void (^completion)(UIImage *image));
@class SceneView;
@interface WOHGameOverlay : UIView
@property(nonatomic,weak) SceneView *metalScene;
@property(nonatomic,copy) NSString *heading;
// Runtime title actions preserve focus and disabled rows during the transition.
@property(nonatomic,copy) NSArray<NSDictionary *> *extraTitleActions;
@property(nonatomic) BOOL extraFromTitle;
@property(nonatomic,copy) NSString *textLanguage;
// Finite display-link driven presentation; callers need not wait to reopen.
- (void)playEntrance;
- (BOOL)acceptsMenuTouches;
- (void)mouseClickAt:(CGPoint)point;
- (void)mouseHoverAt:(CGPoint)point playSound:(BOOL)playSound;
- (void)mouseLeave;
- (void)selectWithSound:(NSString *)key;
- (BOOL)originalArtReady;
- (void)playExitWithCompletion:(void (^)(void))completion;
@property(nonatomic,strong) UIImage *originalTitle;
// For tea only: global and per-item opacity come from the runtime modal model.
@property(nonatomic) double runtimeOpacity;
// History scroll input remains TextKit; only its visible ink is uploaded.
@property(nonatomic,strong) UIImage *historyViewport;
@property(nonatomic,copy) void (^onHistoryGPU)(BOOL composited);
@property(nonatomic,copy) void (^onHistoryVisibility)(double alpha, BOOL ready);
// Original assets are decoded from the installed HFA, never bundled.
- (void)configureOriginalArt:(NSString *)style loader:(WOHOriginalArtLoader)loader;
@property(nonatomic,readonly,copy) NSString *originalArtStyle;
- (void)reloadOriginalArtWithLoader:(WOHOriginalArtLoader)loader;
@property(nonatomic,copy) NSString *subtitle;
@property(nonatomic,copy) NSArray<NSDictionary *> *items;
@property(nonatomic,copy) void (^onOriginalArtFailure)(NSString *reason);
@property(nonatomic,copy) void (^onSelect)(NSString *key);
@property(nonatomic,copy) void (^onAdjust)(NSString *key,double value);
@end
NSDictionary *WOHMenuItem(NSString *key, NSString *label, CGRect rect, BOOL enabled);
NSDictionary *WOHSliderItem(NSString *key,NSString *label,CGRect rect,double value,double low,double high,NSString *caption);
