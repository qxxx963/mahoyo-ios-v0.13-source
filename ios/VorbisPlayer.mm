#import "VorbisPlayer.h"
#include "VorbisStream.h"
#include <memory>
#include <stdexcept>
static NSError *AudioFailure(NSString *why){return [NSError errorWithDomain:@"MahoyoVorbis" code:1 userInfo:@{NSLocalizedDescriptionKey:why?:@"Vorbis error"}];}
@implementation VorbisPlayer {
 AVAudioEngine *_engine; AVAudioPlayerNode *_node; AVAudioFormat *_format;
 std::unique_ptr<woh_ios::VorbisStream> _stream;
 NSUInteger _pending; uint64_t _generation; BOOL _eof,_stopped,_paused;
}
- (instancetype)initWithEngine:(AVAudioEngine *)engine range:(const woh_ios::AssetRange&)range loop:(BOOL)loop region:(NSDictionary *)region error:(NSError **)error {
 if(!(self=[super init]))return nil;
 try {
  _stream=std::make_unique<woh_ios::VorbisStream>(range);
  if(region){
   for(NSString *key in @[@"sampleRate",@"startFrame",@"endFrame"])if(![region[key] isKindOfClass:NSNumber.class])throw std::runtime_error("Missing PCM loop metadata");
   if([region[@"sampleRate"] longValue]<=0)throw std::runtime_error("Invalid loop sample rate");
   _stream->configureLoop(loop,[region[@"startFrame"] longLongValue],[region[@"endFrame"] longLongValue],[region[@"sampleRate"] longValue]);
  }else _stream->configureLoop(loop);
  _format=[[AVAudioFormat alloc]initStandardFormatWithSampleRate:_stream->rate() channels:(AVAudioChannelCount)_stream->channels()];
  if(!_format)throw std::runtime_error("Cannot create PCM format");
 }catch(const std::exception& e){if(error)*error=AudioFailure([NSString stringWithUTF8String:e.what()]);return nil;}
 _engine=engine;_node=[AVAudioPlayerNode new];[_engine attachNode:_node];[_engine connect:_node to:_engine.mainMixerNode format:_format];return self;
}
- (float)volume{return _node.volume;}
- (void)setVolume:(float)v{if(_node&&_node.volume!=v)_node.volume=v;}
- (float)pan{return _node.pan;}
- (void)setPan:(float)v{if(_node&&_node.pan!=v)_node.pan=v;}
- (BOOL)isPlaying{return !_stopped&&!_paused&&_node.isPlaying&&_engine.isRunning;}
- (void)finished:(BOOL)success reason:(NSString *)why {if(_stopped)return;void (^callback)(BOOL,NSString *)=self.onFinished;[self stop];if(callback)callback(success,why);}
- (BOOL)refill:(NSError **)error {
 // Four 8192-frame buffers keep disk/decode work out of the audio render thread.
 while(!_stopped&&!_eof&&_pending<4){
  AVAudioPCMBuffer *buffer=[[AVAudioPCMBuffer alloc]initWithPCMFormat:_format frameCapacity:8192];
  if(!buffer||!buffer.floatChannelData){if(error)*error=AudioFailure(@"PCM allocation failed");return NO;}
  size_t frames=0;try{frames=_stream->fill(buffer.floatChannelData,8192);}catch(const std::exception& e){if(error)*error=AudioFailure([NSString stringWithUTF8String:e.what()]);return NO;}
  if(frames<8192)_eof=YES;if(!frames)break;buffer.frameLength=(AVAudioFrameCount)frames;
  ++_pending;uint64_t serial=_generation;__weak VorbisPlayer *weakSelf=self;
  [_node scheduleBuffer:buffer completionCallbackType:AVAudioPlayerNodeCompletionDataPlayedBack completionHandler:^(AVAudioPlayerNodeCompletionCallbackType type){
   dispatch_async(dispatch_get_main_queue(),^{VorbisPlayer *s=weakSelf;if(!s||s->_stopped||serial!=s->_generation)return;if(s->_pending)--s->_pending;
    NSError *failure=nil;if(![s refill:&failure]){[s finished:NO reason:failure.localizedDescription];return;}if(s->_eof&&!s->_pending)[s finished:YES reason:@""];});
  }];
 }
 return YES;
}
- (BOOL)play {
 if(_stopped||!_stream)return NO;
 NSError *error=nil;if(!_engine.isRunning&&![_engine startAndReturnError:&error])return NO;
 if(![self refill:&error]||!_pending)return NO;_paused=NO;if(!_node.isPlaying)[_node play];return YES;
}
- (void)pause{if(!_stopped){_paused=YES;[_node pause];}}
- (void)stop {if(_stopped)return;_stopped=YES;++_generation;[_node stop];if(_node){[_engine disconnectNodeOutput:_node];[_engine detachNode:_node];}_node=nil;_stream.reset();_pending=0;self.onFinished=nil;}
- (void)dealloc{[self stop];}
@end
