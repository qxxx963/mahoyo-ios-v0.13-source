#import "VorbisPlayer.h"
#include "VorbisStream.h"
#include "FrontendUpdatePolicy.h"
#include <memory>
#include <stdexcept>
#include <cstring>
#import <QuartzCore/QuartzCore.h>
static NSError *AudioFailure(NSString *why){return [NSError errorWithDomain:@"MahoyoVorbis" code:1 userInfo:@{NSLocalizedDescriptionKey:why?:@"Vorbis error"}];}
namespace {
// Updated only on main. Counts are process-wide (including retired BGM and story voice).
struct RefillStats {
 uint64_t queued=0,ready=0,cancelled=0,failed=0,drained=0,buffers=0;
 woh_ios::FrontendTiming worker,mainSchedule,latency;
};
static RefillStats refillStats[2];
static woh_ios::FrontendTiming engineStartTiming,initialScheduleTiming,nodeStartTiming;
struct PreparedAudio { std::unique_ptr<woh_ios::VorbisStream> stream; __strong AVAudioFormat *format=nil; __strong NSArray<AVAudioPCMBuffer *> *buffers=nil; bool eof=false; };
static NSArray<AVAudioPCMBuffer *> *MakeAudioBuffers(const woh_ios::InitialPCM& pcm,AVAudioFormat *format){
 if(!format)throw std::runtime_error("Cannot create PCM format");NSMutableArray<AVAudioPCMBuffer *> *buffers=[NSMutableArray arrayWithCapacity:pcm.buffers.size()];
 for(const auto& b:pcm.buffers){AVAudioPCMBuffer *buffer=[[AVAudioPCMBuffer alloc]initWithPCMFormat:format frameCapacity:(AVAudioFrameCount)b.frames];if(!buffer||!buffer.floatChannelData)throw std::runtime_error("PCM allocation failed");for(AVAudioChannelCount c=0;c<format.channelCount;++c)std::memcpy(buffer.floatChannelData[c],b.channels[c].data(),b.frames*sizeof(float));buffer.frameLength=(AVAudioFrameCount)b.frames;[buffers addObject:buffer];}return [buffers copy];
}
static std::unique_ptr<woh_ios::VorbisStream> OpenStream(const woh_ios::AssetRange& range,BOOL loop,NSDictionary *region){
 auto stream=std::make_unique<woh_ios::VorbisStream>(range);
 if(region){
  for(NSString *key in @[@"sampleRate",@"startFrame",@"endFrame"])if(![region[key] isKindOfClass:NSNumber.class])throw std::runtime_error("Missing PCM loop metadata");
  if([region[@"sampleRate"] longValue]<=0)throw std::runtime_error("Invalid loop sample rate");
  stream->configureLoop(loop,[region[@"startFrame"] longLongValue],[region[@"endFrame"] longLongValue],[region[@"sampleRate"] longValue]);
 }else stream->configureLoop(loop);
 return stream;
}
}
@interface VorbisPlayer ()
- (instancetype)initWithEngine:(AVAudioEngine *)engine prepared:(const std::shared_ptr<PreparedAudio>&)prepared voice:(BOOL)voice error:(NSError **)error;
- (BOOL)attachEngine:(AVAudioEngine *)engine error:(NSError **)error;
- (void)schedulePCM:(AVAudioPCMBuffer *)buffer;
- (void)requestAsyncRefill;
- (void)completeAsyncRefill:(NSArray<AVAudioPCMBuffer *> *)buffers eof:(BOOL)eof token:(const woh_ios::AudioCancel&)token failure:(NSError *)failure workerMs:(double)workerMs started:(CFTimeInterval)started;
@end
@implementation VorbisPlayer {
 AVAudioEngine *_engine; AVAudioPlayerNode *_node; AVAudioFormat *_format;
 std::shared_ptr<woh_ios::VorbisStream> _stream;
 woh_ios::AudioCancel _refillToken;
 BOOL _asyncRefill,_refillBusy,_voice;
 NSArray<AVAudioPCMBuffer *> *_initialBuffers; BOOL _initialEOF;
 NSUInteger _pending; uint64_t _generation; BOOL _eof,_stopped,_paused;
}
- (instancetype)initWithEngine:(AVAudioEngine *)engine range:(const woh_ios::AssetRange&)range loop:(BOOL)loop region:(NSDictionary *)region error:(NSError **)error {
 if(!(self=[super init]))return nil;
 try {_stream=OpenStream(range,loop,region);}catch(const std::exception& e){if(error)*error=AudioFailure([NSString stringWithUTF8String:e.what()]);return nil;}
 return [self attachEngine:engine error:error]?self:nil;
}
- (BOOL)attachEngine:(AVAudioEngine *)engine error:(NSError **)error {
 if(!_format)_format=[[AVAudioFormat alloc]initStandardFormatWithSampleRate:_stream->rate() channels:(AVAudioChannelCount)_stream->channels()];
 if(!_format){if(error)*error=AudioFailure(@"Cannot create PCM format");return NO;}
 _engine=engine;_node=[AVAudioPlayerNode new];[_engine attachNode:_node];[_engine connect:_node to:_engine.mainMixerNode format:_format];return YES;
}
- (instancetype)initWithEngine:(AVAudioEngine *)engine prepared:(const std::shared_ptr<PreparedAudio>&)prepared voice:(BOOL)voice error:(NSError **)error {
 if(!(self=[super init]))return nil;
 _stream=std::move(prepared->stream);_format=prepared->format;_initialBuffers=prepared->buffers;_initialEOF=prepared->eof;
 _voice=voice;
 _asyncRefill=voice||![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableAsyncBGMRefill"];
 if(_asyncRefill)_refillToken=std::make_shared<std::atomic_bool>(false);
 return [self attachEngine:engine error:error]?self:nil;
}
+ (void)prepareWithEngine:(AVAudioEngine *)engine range:(const woh_ios::AssetRange&)range loop:(BOOL)loop region:(NSDictionary *)region voice:(BOOL)voice cancellation:(woh_ios::AudioCancel)token completion:(void (^)(VorbisPlayer *,NSError *,double,double))completion {
 static dispatch_queue_t bgmQueue,voiceQueue;static dispatch_once_t once;
 dispatch_once(&once,^{bgmQueue=dispatch_queue_create("woh.bgm.prepare",dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL,QOS_CLASS_USER_INITIATED,0));voiceQueue=dispatch_queue_create("woh.voice.prepare",dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL,QOS_CLASS_USER_INITIATED,0));});
 dispatch_queue_t queue=voice?voiceQueue:bgmQueue;
 const woh_ios::AssetRange source=range;NSDictionary *metadata=[region copy];
 dispatch_async(queue,^{@autoreleasepool {
  if(woh_ios::audioCancelled(token))return;
  CFTimeInterval started=CACurrentMediaTime();auto prepared=std::make_shared<PreparedAudio>();NSError *failure=nil;
  try{prepared->stream=OpenStream(source,loop,metadata);auto pcm=woh_ios::prepareInitialPCM(*prepared->stream,token);if(!woh_ios::audioCancelled(token)){if(pcm.buffers.empty())throw std::runtime_error("Empty initial PCM");prepared->format=[[AVAudioFormat alloc]initStandardFormatWithSampleRate:prepared->stream->rate() channels:(AVAudioChannelCount)prepared->stream->channels()];prepared->buffers=MakeAudioBuffers(pcm,prepared->format);prepared->eof=pcm.eof;}}
  catch(const std::exception& e){failure=AudioFailure([NSString stringWithUTF8String:e.what()]);}
  if(woh_ios::audioCancelled(token))return;
  double workerMs=(CACurrentMediaTime()-started)*1000.;
  dispatch_async(dispatch_get_main_queue(),^{
   if(woh_ios::audioCancelled(token))return;
   CFTimeInterval attachStart=CACurrentMediaTime();NSError *error=failure;VorbisPlayer *player=nil;
   if(!error)player=[[VorbisPlayer alloc]initWithEngine:engine prepared:prepared voice:voice error:&error];
   completion(player,error,workerMs,(CACurrentMediaTime()-attachStart)*1000.);
  });
 }});
}
- (float)volume{return _node.volume;}
- (void)setVolume:(float)v{if(_node&&_node.volume!=v)_node.volume=v;}
- (float)pan{return _node.pan;}
- (void)setPan:(float)v{if(_node&&_node.pan!=v)_node.pan=v;}
- (BOOL)isPlaying{return !_stopped&&!_paused&&_engine.isRunning&&(_node.isPlaying||(_asyncRefill&&_refillBusy&&!_pending));}
+ (NSString *)refillPerformanceDiagnostic {
 NSMutableArray<NSString *> *lines=[NSMutableArray new];
 for(int i=0;i<2;++i){const auto& r=refillStats[i];NSString *key=i?@"woh.disableAsyncVoice":@"woh.disableAsyncBGMRefill";
 [lines addObject:[NSString stringWithFormat:@"%@ async refill: %@ / queued %llu / ready %llu / cancelled %llu / failed %llu / drained %llu / buffers %llu; worker avg/peak %.2f/%.2f ms; main schedule avg/peak %.2f/%.2f ms; latency avg/peak %.2f/%.2f ms",i?@"Voice":@"BGM",[NSUserDefaults.standardUserDefaults boolForKey:key]?@"off":@"on",(unsigned long long)r.queued,(unsigned long long)r.ready,(unsigned long long)r.cancelled,(unsigned long long)r.failed,(unsigned long long)r.drained,(unsigned long long)r.buffers,r.worker.average(),r.worker.peak,r.mainSchedule.average(),r.mainSchedule.peak,r.latency.average(),r.latency.peak]];}
 [lines addObject:[NSString stringWithFormat:@"Audio start breakdown (process): engine start %llu avg/peak %.2f/%.2f ms / initial schedule %llu avg/peak %.2f/%.2f ms / node play %llu avg/peak %.2f/%.2f ms",(unsigned long long)engineStartTiming.count,engineStartTiming.average(),engineStartTiming.peak,(unsigned long long)initialScheduleTiming.count,initialScheduleTiming.average(),initialScheduleTiming.peak,(unsigned long long)nodeStartTiming.count,nodeStartTiming.average(),nodeStartTiming.peak]];
 return [lines componentsJoinedByString:@"\n"];
}
- (void)finished:(BOOL)success reason:(NSString *)why {if(_stopped)return;void (^callback)(BOOL,NSString *)=self.onFinished;[self stop];if(callback)callback(success,why);}
- (BOOL)refill:(NSError **)error {
 // Four 8192-frame buffers keep disk/decode work out of the audio render thread.
 while(!_stopped&&!_eof&&_pending<4){
  AVAudioPCMBuffer *buffer=[[AVAudioPCMBuffer alloc]initWithPCMFormat:_format frameCapacity:8192];
  if(!buffer||!buffer.floatChannelData){if(error)*error=AudioFailure(@"PCM allocation failed");return NO;}
  size_t frames=0;try{frames=_stream->fill(buffer.floatChannelData,8192);}catch(const std::exception& e){if(error)*error=AudioFailure([NSString stringWithUTF8String:e.what()]);return NO;}
  if(frames<8192)_eof=YES;if(!frames)break;buffer.frameLength=(AVAudioFrameCount)frames;
  [self schedulePCM:buffer];
 }
 return YES;
}
- (void)schedulePCM:(AVAudioPCMBuffer *)buffer {
 ++_pending;uint64_t serial=_generation;__weak VorbisPlayer *weakSelf=self;
 [_node scheduleBuffer:buffer completionCallbackType:AVAudioPlayerNodeCompletionDataPlayedBack completionHandler:^(AVAudioPlayerNodeCompletionCallbackType type){
  dispatch_async(dispatch_get_main_queue(),^{VorbisPlayer *s=weakSelf;if(!s||s->_stopped||serial!=s->_generation)return;if(s->_pending)--s->_pending;
   if(s->_asyncRefill){
    if(!s->_pending&&!s->_eof&&!s->_paused)++refillStats[s->_voice?1:0].drained;
    [s requestAsyncRefill];
   }else{NSError *failure=nil;if(![s refill:&failure]){[s finished:NO reason:failure.localizedDescription];return;}}
   if(s->_eof&&!s->_pending)[s finished:YES reason:@""];});
 }];
}
- (BOOL)queueInitialPCM {
 if(!_initialBuffers.count)return YES;
 for(AVAudioPCMBuffer *buffer in _initialBuffers)[self schedulePCM:buffer];
 _eof=_initialEOF;_initialBuffers=nil;return YES;
}
- (void)requestAsyncRefill {
 const size_t count=woh_ios::refillBufferCount(_pending,_stopped,_paused,_eof,_refillBusy);
 if(!_asyncRefill||!count||!_stream||woh_ios::audioCancelled(_refillToken))return;
 _refillBusy=YES;++refillStats[_voice?1:0].queued;
 // No main-thread reads or seeks of this stream while the batch owns it.
 // Stop cancels the token and drops the player's reference, not the worker's.
 const auto stream=_stream;const auto token=_refillToken;AVAudioFormat *format=_format;
 __weak VorbisPlayer *weakSelf=self;const CFTimeInterval started=CACurrentMediaTime();
 dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{@autoreleasepool {
  if(woh_ios::audioCancelled(token))return;
  const CFTimeInterval workStart=CACurrentMediaTime();
  NSArray<AVAudioPCMBuffer *> *buffers=nil;BOOL eof=NO;NSError *failure=nil;
  try{auto pcm=woh_ios::preparePCM(*stream,token,count);if(!woh_ios::audioCancelled(token)){buffers=MakeAudioBuffers(pcm,format);eof=pcm.eof;}}
  catch(const std::exception& e){failure=AudioFailure([NSString stringWithUTF8String:e.what()]);}
  if(woh_ios::audioCancelled(token))return;
  const double workerMs=(CACurrentMediaTime()-workStart)*1000.;
  dispatch_async(dispatch_get_main_queue(),^{VorbisPlayer *s=weakSelf;
   if(s)[s completeAsyncRefill:buffers eof:eof token:token failure:failure workerMs:workerMs started:started];
  });
 }});
}
- (void)completeAsyncRefill:(NSArray<AVAudioPCMBuffer *> *)buffers eof:(BOOL)eof token:(const woh_ios::AudioCancel&)token failure:(NSError *)failure workerMs:(double)workerMs started:(CFTimeInterval)started {
 if(_stopped||!_refillBusy||!woh_ios::canCommitAudio(_refillToken,token))return;
 _refillBusy=NO;refillStats[_voice?1:0].worker.add(workerMs);refillStats[_voice?1:0].latency.add((CACurrentMediaTime()-started)*1000.);
 const CFTimeInterval scheduleStart=CACurrentMediaTime();
 if(failure||!buffers){++refillStats[_voice?1:0].failed;[self finished:NO reason:failure.localizedDescription?:@"PCM refill allocation failed"];return;}
 for(AVAudioPCMBuffer *buffer in buffers)[self schedulePCM:buffer];_eof=eof;
 ++refillStats[_voice?1:0].ready;refillStats[_voice?1:0].buffers+=buffers.count;
 // Pause may arrive while the worker is decoding. Keep the decoded samples,
 // but never restart the node until the main-thread owner calls play again.
 if(_eof&&!_pending){[self finished:YES reason:@""];return;}
 if(!_paused&&_pending&&_engine.isRunning&&!_node.isPlaying)[_node play];
 refillStats[_voice?1:0].mainSchedule.add((CACurrentMediaTime()-scheduleStart)*1000.);
 [self requestAsyncRefill];
}
- (BOOL)play {
 if(_stopped||!_stream)return NO;
 NSError *error=nil;if(!_engine.isRunning){CFTimeInterval t=CACurrentMediaTime();BOOL ok=[_engine startAndReturnError:&error];engineStartTiming.add((CACurrentMediaTime()-t)*1000.);if(!ok)return NO;}
 if(_initialBuffers.count){CFTimeInterval t=CACurrentMediaTime();BOOL ok=[self queueInitialPCM];initialScheduleTiming.add((CACurrentMediaTime()-t)*1000.);if(!ok)return NO;}
 if(_asyncRefill){
  _paused=NO;[self requestAsyncRefill];
  if(!_pending)return _refillBusy;
 }else{if(![self refill:&error]||!_pending)return NO;_paused=NO;}
 if(!_node.isPlaying){CFTimeInterval t=CACurrentMediaTime();[_node play];nodeStartTiming.add((CACurrentMediaTime()-t)*1000.);}return YES;
}
- (void)pause{if(!_stopped){_paused=YES;[_node pause];}}
- (void)stop {if(_stopped)return;_stopped=YES;++_generation;if(_refillBusy)++refillStats[_voice?1:0].cancelled;woh_ios::cancelAudio(_refillToken);_refillToken.reset();_refillBusy=NO;[_node stop];if(_node){[_engine disconnectNodeOutput:_node];[_engine detachNode:_node];}_node=nil;_stream.reset();_initialBuffers=nil;_initialEOF=NO;_pending=0;self.onFinished=nil;}
- (void)dealloc{[self stop];}
@end
