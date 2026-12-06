#import <MetalKit/MetalKit.h>
@interface SceneView : MTKView
@property(nonatomic,copy) void (^onAction)(NSString *,NSString *);
@property(nonatomic,copy) void (^onFrame)(NSDictionary *,NSString *);
- (BOOL)openRoot:(NSURL *)root error:(NSError **)error;
- (void)showState:(NSDictionary *)state;
- (void)refreshTextCursorAtTime:(CFTimeInterval)time;
// Decode frontend images away from the main render/audio thread. Completion is on main.
- (void)loadChoiceImage:(NSString *)name language:(NSString *)language completion:(void (^)(UIImage *image))completion;
- (void)loadExtraImage:(NSString *)name language:(NSString *)language crop:(CGRect)crop maxSize:(CGFloat)maxSize completion:(void (^)(UIImage *image))completion;
@end
