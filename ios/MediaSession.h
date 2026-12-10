#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
// Main-thread adapter for the runtime snapshot's audio and movie protocols.
@interface MediaSession : NSObject
@property(nonatomic,readonly) UIView *movieView;
@property(nonatomic,copy,nullable) void (^onEvent)(NSString *type, NSString *payload);
- (BOOL)openRoot:(NSURL *)root error:(NSError **)error;
- (void)update:(NSDictionary *)snapshot;
- (NSString *)performanceDiagnostic;
- (void)setVolumeSettings:(NSDictionary<NSString *,NSNumber *> *)settings;
- (void)setSuspended:(BOOL)suspended;
- (void)playSystemSound:(NSInteger)sound;
- (void)setSystemSoundSuspended:(BOOL)suspended;
- (void)poll:(CFTimeInterval)time;
- (void)close;
@end
NS_ASSUME_NONNULL_END
