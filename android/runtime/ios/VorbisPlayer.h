#import <AVFoundation/AVFoundation.h>
#include "HwRange.h"
// Main-thread owned audio node. Decode/refill is outside the real-time render callback.
@interface VorbisPlayer : NSObject
@property(nonatomic) float volume,pan;
@property(nonatomic,readonly,getter=isPlaying) BOOL playing;
@property(nonatomic,copy) void (^onFinished)(BOOL success,NSString *reason);
- (instancetype)initWithEngine:(AVAudioEngine *)engine range:(const woh_ios::AssetRange&)range loop:(BOOL)loop region:(NSDictionary *)region error:(NSError **)error;
- (BOOL)play;
- (void)pause;
- (void)stop;
@end
