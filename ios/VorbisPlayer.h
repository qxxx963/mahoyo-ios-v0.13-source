#import <AVFoundation/AVFoundation.h>
#include "HwRange.h"
#include "AudioPreparation.h"
// Main-thread owned audio node. Prepared BGM and story voice may decode on a worker; never in the real-time render callback.
@interface VorbisPlayer : NSObject
@property(nonatomic) float volume,pan;
@property(nonatomic,readonly,getter=isPlaying) BOOL playing;
@property(nonatomic,copy) void (^onFinished)(BOOL success,NSString *reason);
- (instancetype)initWithEngine:(AVAudioEngine *)engine range:(const woh_ios::AssetRange&)range loop:(BOOL)loop region:(NSDictionary *)region error:(NSError **)error;
// Background work owns only the stream and PCM. Completion and AV nodes stay on main.
+ (void)prepareWithEngine:(AVAudioEngine *)engine range:(const woh_ios::AssetRange&)range loop:(BOOL)loop region:(NSDictionary *)region voice:(BOOL)voice cancellation:(woh_ios::AudioCancel)token completion:(void (^)(VorbisPlayer *player,NSError *error,double workerMs,double attachMs))completion;
+ (NSString *)refillPerformanceDiagnostic;
- (BOOL)play;
- (void)pause;
- (void)stop;
@end
