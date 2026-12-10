#import <MetalKit/MetalKit.h>
#ifdef __cplusplus
#include "PCSystemMenu.h"
#include "PCFrontendSprites.h"
#endif
@interface SceneView : MTKView
@property(nonatomic,copy) void (^onAction)(NSString *,NSString *);
@property(nonatomic,copy) void (^onFrame)(NSDictionary *,NSString *);
- (BOOL)openRoot:(NSURL *)root error:(NSError **)error;
- (void)mouseClickAt:(CGPoint)point;
- (void)mouseHoverAt:(CGPoint)point playSound:(BOOL)playSound;
- (void)mouseLeave;
- (void)showState:(NSDictionary *)state;
// Ordinary preset plus an independent, capped animation preset.
- (void)setRenderPreset:(NSInteger)preset;
- (void)setAnimationRenderPreset:(NSInteger)preset;
- (void)setAnimationRenderLock:(BOOL)enabled;
// Advisory prefetch cache budget, adjustable from the launcher tools drawer.
- (NSUInteger)warmImageLimitMiB;
- (void)setWarmImageLimitMiB:(NSUInteger)limitMiB;
- (NSUInteger)warmCacheBudgetMiB;
- (void)setWarmCacheBudgetMiB:(NSUInteger)budgetMiB;
- (void)refreshImageLookahead;
// Hide the six native title-menu layers while the iOS extra-menu overlay is active.
- (void)setTitleMenuSuppressed:(BOOL)suppressed;
- (void)refreshFont;
- (void)setTextPreferences:(NSDictionary<NSString *,NSNumber *> *)values;
#ifdef __cplusplus
// Compose original menu sprites in the final display pass, not in save thumbnails.
- (BOOL)showPCMenuFrame:(const woh_ios::PCMenuFrame &)frame window:(UIImage *)window title:(UIImage *)title atlas:(UIImage *)atlas owner:(id)owner;
- (BOOL)showFrontendSprites:(const std::vector<woh_ios::FrontendSprite> &)sprites images:(NSArray<UIImage *> *)images style:(NSString *)style owner:(id)owner;
- (void)clearPCMenuForOwner:(id)owner;
#endif
// Capture the last composed game frame, excluding iOS overlays. Main-thread, save only.
- (UIImage *)saveThumbnail;
- (BOOL)captureHistoryThumbnail:(void (^)(UIImage *image))completion;
- (NSDictionary<NSString *,NSNumber *> *)takePerformanceSample;
- (void)retryFrame;
- (void)retryFailedImages;
- (NSString *)imageLoadDiagnostic;
- (NSString *)sessionPerformanceDiagnostic;
- (NSString *)pipelineTimingDiagnostic;
- (void)recordDisplayCallbackAt:(CFTimeInterval)time;
- (void)recordRuntimeTickAt:(CFTimeInterval)time;
- (void)recordRuntimeClockSkip;
- (NSString *)textPerformanceDiagnostic;
- (void)refreshTextCursorAtTime:(CFTimeInterval)time;
- (void)suspendTextCursor;
// Decode frontend images away from the main render/audio thread. Completion is on main.
- (void)loadChoiceImage:(NSString *)name language:(NSString *)language completion:(void (^)(UIImage *image))completion;
- (void)loadExtraImage:(NSString *)name language:(NSString *)language crop:(CGRect)crop maxSize:(CGFloat)maxSize completion:(void (^)(UIImage *image))completion;
@end
