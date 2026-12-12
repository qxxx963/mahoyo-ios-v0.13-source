#import "MediaSession.h"
#import "VorbisPlayer.h"
#include "PackedAssets.h"
#include "HistoryFrontend.h"
#include "SettingsMath.h"
#include "FrontendUpdatePolicy.h"
#include "SystemSound.h"
#include <memory>
#import <AVFoundation/AVFoundation.h>
#import <QuartzCore/QuartzCore.h>
#include <cmath>
#include <cstdint>
static NSString *MS(id v){return [v isKindOfClass:NSString.class]?v:([v isKindOfClass:NSNumber.class]?[v stringValue]:@"");}
static NSDictionary *MD(id v){return [v isKindOfClass:NSDictionary.class]?v:nil;}
static double MN(id v,double f=0){if(![v isKindOfClass:NSNumber.class])return f;double n=[v doubleValue];return std::isfinite(n)?n:f;}
static float Gain(id v){return (float)MAX(0,MIN(1,MN(v,1)));}
static uint64_t Millis(CMTime t){double s=CMTimeGetSeconds(t);return std::isfinite(s)&&s>0&&s<=86400?(uint64_t)llround(s*1000):0;}
@interface MovieSurface : UIView
@end
@implementation MovieSurface
+ (Class)layerClass{return AVPlayerLayer.class;}
@end
@interface AudioTrack : NSObject { @public woh_ios::AudioCancel preparation; }
@property(nonatomic,copy) NSString *channel,*token,*path;
@property(nonatomic,strong) VorbisPlayer *player;
@property(nonatomic) BOOL finished;
@property(nonatomic) float baseGain,pan;
@end
@implementation AudioTrack
@end
@interface MediaSession ()
- (void)finishHistory:(BOOL)success;
- (void)nextHistoryClip;
- (void)clearSystemSounds;
- (void)cancelPreparation:(AudioTrack *)t;
- (void)bindPlayer:(VorbisPlayer *)p track:(AudioTrack *)t;
- (void)startTrackIfAllowed:(AudioTrack *)t;
@end
@implementation MediaSession {
    woh_ios::BgmDuck _bgmDuck;
    woh_ios::FrontendTiming _audioSetupTiming,_audioPlayTiming,_bgmWorkerTiming,_bgmAttachTiming,_bgmLatencyTiming,_bgmStartTiming;
    NSUInteger _bgmQueued,_bgmReady,_bgmCancelled,_bgmFailed;
    NSUInteger _voiceQueued,_voiceReady,_voiceCancelled,_voiceFailed;
    woh_ios::FrontendTiming _voiceWorkerTiming,_voiceAttachTiming,_voiceLatencyTiming,_voiceStartTiming;
    NSString *_audioSetupPeakChannel,*_audioPlayPeakChannel;
    NSDictionary<NSString *,NSNumber *> *_volumeSettings; float _historyBaseGain,_movieBaseGain; int _historyActorSlot;
    NSURL *_root; NSDictionary *_files; NSString *_language;
    NSMutableArray *_systemPlayers; NSUInteger _systemSlot; CFTimeInterval _lastSystemSoundTime; NSInteger _lastSystemSoundID; BOOL _systemSoundSuspended;
    woh_ios::FrontendTiming _enginePrewarmTiming;
    NSUInteger _enginePrewarmFailures;
    AVAudioEngine *_engine; std::unique_ptr<woh_ios::PackedAssets> _packed;
    NSMutableDictionary<NSString *,AudioTrack *> *_tracks;
    NSString *_historyPair; NSArray<NSDictionary *> *_historyClips; NSUInteger _historyIndex;
    VorbisPlayer *_historyPlayer; BOOL _historyReported;
    AudioTrack *_retiring; double _retireDuration,_retireElapsed,_retireGain;
    CFTimeInterval _lastPoll,_lastPosition;
    MovieSurface *_movieView; AVPlayer *_movie; NSString *_movieID,*_moviePath;
    uint64_t _generation,_seekDone,_seekRequested,_seekActive,_seekTarget,_movieDuration;
    BOOL _suspended,_interrupted,_prepared,_moviePaused,_movieFailed,_movieEnded,_seeking;
    id _endObserver,_failObserver,_interruptObserver;
}
- (instancetype)init {if((self=[super init])){
    _tracks=[NSMutableDictionary new];_systemPlayers=[NSMutableArray arrayWithArray:@[NSNull.null,NSNull.null,NSNull.null,NSNull.null]];_lastSystemSoundID=-1;_movieView=[MovieSurface new];_movieView.backgroundColor=UIColor.blackColor;_movieView.hidden=YES;
    ((AVPlayerLayer *)_movieView.layer).videoGravity=AVLayerVideoGravityResizeAspect;
    [_movieView addGestureRecognizer:[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(skipMovie)]];
    __weak MediaSession *weakSelf=self;
    _interruptObserver=[NSNotificationCenter.defaultCenter addObserverForName:AVAudioSessionInterruptionNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){[weakSelf interruption:n];}];
 }return self;}
- (UIView *)movieView{return _movieView;}
- (BOOL)allowed{return !_suspended&&!_interrupted;}
- (void)interruption:(NSNotification *)n {if([n.userInfo[AVAudioSessionInterruptionTypeKey] unsignedIntegerValue]==AVAudioSessionInterruptionTypeBegan){_interrupted=YES;[self clearSystemSounds];}else{_interrupted=NO;if(!_suspended&&_root)[AVAudioSession.sharedInstance setActive:YES error:NULL];}[self syncPlayback];}
- (void)setSuspended:(BOOL)suspended {_suspended=suspended;_lastPoll=0;if(!suspended&&_root){[AVAudioSession.sharedInstance setCategory:AVAudioSessionCategoryPlayback mode:AVAudioSessionModeDefault options:0 error:NULL];[AVAudioSession.sharedInstance setActive:YES error:NULL];}[self syncPlayback];}
- (void)syncPlayback {
    BOOL allow=[self allowed];for(AudioTrack *t in _tracks.allValues)if(t.player&&!t.finished){if(allow){if(!t.player.playing&&![t.player play])[self finishTrack:t success:NO reason:@"Cannot resume PCM playback"];}else [t.player pause];}
    if(_retiring.player){if(allow){if(!_retiring.player.playing&&![_retiring.player play])[self clearRetiring];}else [_retiring.player pause];}
    if(_historyPlayer){if(allow){if(!_historyPlayer.playing&&![_historyPlayer play])[self finishHistory:NO];}else [_historyPlayer pause];}
    if(_movie){if(allow&&_prepared&&!_moviePaused&&!_movieFailed&&!_movieEnded&&!_seeking&&_seekRequested==_seekDone){if(_movie.rate==0)[_movie play];}else [_movie pause];}
}
- (BOOL)openRoot:(NSURL *)root error:(NSError **)error {
    [self close];NSData *data=[NSData dataWithContentsOfURL:[root URLByAppendingPathComponent:@"meta/ios-media.json"] options:0 error:error];if(!data)return NO;
    id manifest=[NSJSONSerialization JSONObjectWithData:data options:0 error:error];if(!MD(manifest)||[manifest count]==0){if(error)*error=[NSError errorWithDomain:@"MahoyoMedia" code:1 userInfo:@{NSLocalizedDescriptionKey:@"Invalid media map; prepare resources with v0.4"}];return NO;}
    // Only the desktop tool's fixed directory/name convention is accepted.
    NSCharacterSet *safe=[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyz0123456789_ .-"];
    for(id key in manifest){NSString *name=MS(key),*value=MS(manifest[key]);BOOL audio=[name hasSuffix:@".hw"],video=[name hasSuffix:@".mp4"];
        NSString *expected=audio?[@"hfa/" stringByAppendingString:name]:[@"video/" stringByAppendingString:name];
        NSString *legacy=audio?[[ @"audio-ios/" stringByAppendingString:name] stringByAppendingString:@".m4a"]:expected;
        if((!audio&&!video)||[name hasPrefix:@"."]||[name rangeOfCharacterFromSet:safe.invertedSet].location!=NSNotFound||(![value isEqual:expected]&&![value isEqual:legacy])){if(error)*error=[NSError errorWithDomain:@"MahoyoMedia" code:2 userInfo:@{NSLocalizedDescriptionKey:@"Unsafe media map"}];return NO;}}
    try{_packed=std::make_unique<woh_ios::PackedAssets>(std::filesystem::path([root URLByAppendingPathComponent:@"archives"].fileSystemRepresentation));}catch(const std::exception& e){if(error)*error=[NSError errorWithDomain:@"MahoyoMedia" code:3 userInfo:@{NSLocalizedDescriptionKey:[NSString stringWithUTF8String:e.what()]}];return NO;}
    _engine=[AVAudioEngine new];_root=root;_files=manifest;_language=@"ja";[self setSuspended:NO];
    // Pay the first engine startup cost at resource open, before story frames.
    // No dummy audio, no worker graph mutation. Failure is nonfatal.
    if([self allowed]&&UIApplication.sharedApplication.applicationState!=UIApplicationStateBackground&&![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableAudioEnginePrewarm"]){
        CFTimeInterval started=CACurrentMediaTime();BOOL ok=NO;
        @try { (void)_engine.mainMixerNode;[_engine prepare];if(_engine.isRunning)ok=YES;else ok=[_engine startAndReturnError:NULL]; }
        @catch(NSException *exception){NSLog(@"Mahoyo audio prewarm: %@",exception.reason);}
        _enginePrewarmTiming.add((CACurrentMediaTime()-started)*1000.);if(!ok)++_enginePrewarmFailures;
    }
    return YES;
}
- (NSString *)mediaName:(NSString *)path {
    NSString *name=path.lowercaseString;if(name.length>=10&&[name hasPrefix:@"audio/"]&&[name hasSuffix:@".ogg"])name=[name substringWithRange:NSMakeRange(6,name.length-10)];else if([name hasPrefix:@"video/"])name=[name substringFromIndex:6];
    NSString *suffix=@{@"ja":@"ja",@"en":@"en",@"zh-Hans":@"zc",@"zh-Hant":@"zt"}[_language];
    if(suffix){NSRegularExpression *re=[NSRegularExpression regularExpressionWithPattern:@"_(ja|en|zc|zt)(?=[_.])" options:0 error:NULL];NSTextCheckingResult *m=[re firstMatchInString:name options:0 range:NSMakeRange(0,name.length)];if(m){NSString *candidate=[name stringByReplacingCharactersInRange:m.range withString:[@"_" stringByAppendingString:suffix]];if(_files[candidate])name=candidate;}}
    return _files[name]?name:nil;
}
- (NSURL *)file:(NSString *)path {
    NSString *name=[self mediaName:path];if(![name hasSuffix:@".mp4"])return nil;NSString *relative=MS(_files[name]);if(!relative.length)return nil;NSURL *url=[_root URLByAppendingPathComponent:relative];return [url checkResourceIsReachableAndReturnError:NULL]?url:nil;
}
- (void)emitAudio:(NSString *)type track:(AudioTrack *)track reason:(NSString *)reason {
    uint64_t generation=_generation;NSString *payload=[NSString stringWithFormat:@"%@ %@%@",track.channel,track.token,reason.length?[@" " stringByAppendingString:reason]:@""];
    __weak MediaSession *weakSelf=self;dispatch_async(dispatch_get_main_queue(),^{MediaSession *s=weakSelf;if(s&&s->_generation==generation&&s->_tracks[track.channel]==track&&s.onEvent)s.onEvent(type,payload);});
}
- (void)finishTrack:(AudioTrack *)t success:(BOOL)success reason:(NSString *)reason {
    if(t.finished)return;[self cancelPreparation:t];t.finished=YES;[t.player stop];t.player=nil;
    [self emitAudio:success?@"audioEnded":@"audioError" track:t reason:reason];
}
- (float)gain:(float)base category:(NSString *)category {
    NSNumber *channel=_volumeSettings[category];return woh_ios::configuredGain(base,100,channel?channel.intValue:100,[_volumeSettings[@"muted"] boolValue],[category isEqual:@"bgm"]?_bgmDuck.gain():1.f);
}
- (NSString *)categoryForChannel:(NSString *)channel {auto key=woh_ios::channelSetting(channel.UTF8String?:"");return [NSString stringWithUTF8String:key.data()];}
- (float)actorGain:(float)base slot:(int)slot {NSNumber *v=_volumeSettings[[NSString stringWithFormat:@"actorVolume%d",slot]],*e=_volumeSettings[[NSString stringWithFormat:@"actorEnabled%d",slot]];return woh_ios::actorSettingGain(base,v?v.intValue:100,e?e.boolValue:YES);}
- (int)actorSlot:(NSString *)path {return woh_ios::actorPathIndex(path.UTF8String?:"");}
- (void)markActorSeen:(int)slot {if(slot<0||slot>=15)return;NSString *key=[NSString stringWithFormat:@"%d",slot];NSUserDefaults *d=NSUserDefaults.standardUserDefaults;NSMutableDictionary *seen=[[d dictionaryForKey:@"woh.voiceSeen"] mutableCopy]?:[NSMutableDictionary new];if(![seen[key] boolValue]){seen[key]=@YES;[d setObject:seen forKey:@"woh.voiceSeen"];}}
- (float)trackGain:(AudioTrack *)t {NSString *cat=[self categoryForChannel:t.channel];float base=[self gain:t.baseGain category:cat];return [cat isEqual:@"voice"]?[self actorGain:base slot:[self actorSlot:t.path]]:base;}
- (float)historyVoiceGain {return [self actorGain:[self gain:_historyBaseGain category:@"voice"] slot:_historyActorSlot];}
- (void)clearSystemSounds {for(NSUInteger i=0;i<_systemPlayers.count;++i){id p=_systemPlayers[i];if(p!=NSNull.null)[(VorbisPlayer *)p stop];_systemPlayers[i]=NSNull.null;}_systemSlot=0;_lastSystemSoundID=-1;_lastSystemSoundTime=0;}
- (void)setSystemSoundSuspended:(BOOL)suspended {_systemSoundSuspended=suspended;if(suspended)[self clearSystemSounds];}
- (void)playSystemSound:(NSInteger)sound {
 if(!_engine||!_packed||_systemSoundSuspended||_interrupted||sound<0||sound>=7)return;
 float gain=[self gain:1 category:@"systemSE"];if(gain<=0)return;
 CFTimeInterval now=CACurrentMediaTime();if(_lastSystemSoundID==sound&&now-_lastSystemSoundTime<.06)return;
 auto name=woh_ios::systemSoundName((int)sound);VorbisPlayer *p=nil;
 try{if(!_packed->contains(std::string(name)))return;p=[[VorbisPlayer alloc]initWithEngine:_engine range:_packed->range(std::string(name)) loop:NO region:nil error:NULL];}catch(const std::exception&){return;}
 if(!p)return;NSUInteger slot=_systemSlot;id old=_systemPlayers[slot];if(old!=NSNull.null)[(VorbisPlayer *)old stop];_systemPlayers[slot]=p;
 __weak MediaSession *weakSelf=self;__weak VorbisPlayer *weakPlayer=p;p.onFinished=^(BOOL success,NSString *reason){MediaSession *s=weakSelf;VorbisPlayer *finished=weakPlayer;if(s&&finished&&s->_systemPlayers[slot]==finished)s->_systemPlayers[slot]=NSNull.null;};
 p.volume=gain;if(![p play]){[p stop];_systemPlayers[slot]=NSNull.null;return;}_systemSlot=(slot+1)%_systemPlayers.count;_lastSystemSoundTime=now;_lastSystemSoundID=sound;
}
- (void)setVolumeSettings:(NSDictionary<NSString *,NSNumber *> *)settings {
    _volumeSettings=[settings copy];for(id p in _systemPlayers)if(p!=NSNull.null)[(VorbisPlayer *)p setVolume:[self gain:1 category:@"systemSE"]];for(AudioTrack *t in _tracks.allValues)t.player.volume=[self trackGain:t];
    _retiring.player.volume=[self gain:woh_ios::fadeGain(_retireGain,_retireElapsed,_retireDuration) category:@"bgm"];
    _historyPlayer.volume=[self historyVoiceGain];_movie.volume=[self gain:_movieBaseGain category:@"movie"];
}
- (void)clearRetiring {[_retiring.player stop];_retiring=nil;}
- (void)retire:(AudioTrack *)t duration:(double)duration { [self cancelPreparation:t];[self clearRetiring];if(t.player&&duration>0){_retiring=t;_retireDuration=duration/1000.;_retireElapsed=0;_retireGain=t.baseGain;}else{[self cancelPreparation:t];[t.player stop];} }
- (void)cancelPreparation:(AudioTrack *)t {
    if(t&&t->preparation){woh_ios::cancelAudio(t->preparation);t->preparation.reset();if([t.channel isEqual:@"voice"])++_voiceCancelled;else ++_bgmCancelled;}
}
- (void)bindPlayer:(VorbisPlayer *)p track:(AudioTrack *)t {
    t.player=p;if([[self categoryForChannel:t.channel] isEqual:@"voice"])[self markActorSeen:[self actorSlot:t.path]];
    __weak MediaSession *weakSelf=self;__weak AudioTrack *weakTrack=t;
    p.onFinished=^(BOOL success,NSString *reason){MediaSession *s=weakSelf;AudioTrack *track=weakTrack;if(!s||!track)return;if(s->_retiring==track)[s clearRetiring];else if(s->_tracks[track.channel]==track)[s finishTrack:track success:success reason:reason];};
}
- (void)startTrackIfAllowed:(AudioTrack *)t {
    if(t.player&&[self allowed]&&!t.player.playing&&!t.finished){CFTimeInterval playStart=CACurrentMediaTime();BOOL ok=[t.player play];if(_audioPlayTiming.add((CACurrentMediaTime()-playStart)*1000.))_audioPlayPeakChannel=[t.channel copy];if(!ok)[self finishTrack:t success:NO reason:@"play audio failed"];}
}
- (void)updateAudio:(id)events {
    if(![events isKindOfClass:NSArray.class])return;
    for(id row in events){NSDictionary *a=MD(row);NSString *channel=MS(a[@"channel"]),*token=MS(a[@"id"]),*path=MS(a[@"path"]);if(!channel.length||!token.length)continue;
        AudioTrack *t=_tracks[channel];if(![t.token isEqual:token]){
            if([channel isEqual:@"bgm"])[self retire:t duration:MAX(0,MN(a[@"oldFadeOutMs"]))];else{[self cancelPreparation:t];[t.player stop];}
            t=[AudioTrack new];t.channel=channel;t.token=token;t.path=path;_tracks[channel]=t;
            if(path.length&&![a[@"stop"] boolValue]){
                CFTimeInterval setupStart=CACurrentMediaTime();NSError *error=nil;VorbisPlayer *p=nil;NSString *name=[self mediaName:path];
                BOOL queued=NO;
                try{if([name hasSuffix:@".hw"]&&_packed){
                    auto range=_packed->range(name.UTF8String);
                    BOOL voice=[channel isEqual:@"voice"];
                    if(woh_ios::asyncStoryAudio([channel isEqual:@"bgm"],voice,[[NSUserDefaults standardUserDefaults] boolForKey:@"woh.disableAsyncBGM"],[[NSUserDefaults standardUserDefaults] boolForKey:@"woh.disableAsyncVoice"])){
                        auto token=std::make_shared<std::atomic_bool>(false);t->preparation=token;queued=YES;++(voice?_voiceQueued:_bgmQueued);
                        uint64_t generation=_generation;__weak MediaSession *weakSelf=self;__weak AudioTrack *weakTrack=t;
                        [VorbisPlayer prepareWithEngine:_engine range:range loop:[a[@"loop"] boolValue] region:MD(a[@"loopRegion"]) voice:voice cancellation:token completion:^(VorbisPlayer *player,NSError *failure,double workerMs,double attachMs){
                            MediaSession *s=weakSelf;AudioTrack *track=weakTrack;
                            if(!s||!track||s->_generation!=generation||s->_tracks[track.channel]!=track||!woh_ios::canCommitAudio(track->preparation,token)||track.finished){[player stop];return;}
                            track->preparation.reset();(voice?s->_voiceWorkerTiming:s->_bgmWorkerTiming).add(workerMs);(voice?s->_voiceAttachTiming:s->_bgmAttachTiming).add(attachMs);(voice?s->_voiceLatencyTiming:s->_bgmLatencyTiming).add((CACurrentMediaTime()-setupStart)*1000.);
                            if(!player){++(voice?s->_voiceFailed:s->_bgmFailed);[s finishTrack:track success:NO reason:failure.localizedDescription?:@"Audio preparation failed"];return;}
                            ++(voice?s->_voiceReady:s->_bgmReady);[s bindPlayer:player track:track];player.volume=[s trackGain:track];player.pan=track.pan;if([s allowed]){CFTimeInterval start=CACurrentMediaTime();[s startTrackIfAllowed:track];(voice?s->_voiceStartTiming:s->_bgmStartTiming).add((CACurrentMediaTime()-start)*1000.);}
                        }];
                    }else p=[[VorbisPlayer alloc]initWithEngine:_engine range:range loop:[a[@"loop"] boolValue] region:MD(a[@"loopRegion"]) error:&error];
                }}catch(const std::exception& e){error=[NSError errorWithDomain:@"MahoyoMedia" code:4 userInfo:@{NSLocalizedDescriptionKey:[NSString stringWithUTF8String:e.what()]}];}
                if(_audioSetupTiming.add((CACurrentMediaTime()-setupStart)*1000.))_audioSetupPeakChannel=[channel copy];
                if(!queued){if(!p){[self finishTrack:t success:NO reason:error.localizedDescription?:@"Missing packed audio"];continue;}[self bindPlayer:p track:t];}
            }
        }
        // Approximate Android's cubic stereo pan with AVAudioPlayerNode balance.
        double q=(MAX(0,MIN(128,MN(a[@"pan"],64)))-64)/64.;double attenuation=pow(10.,-fabs(q*q*q)*5.);
        t.baseGain=Gain(a[@"volume"]);t.pan=(float)((q>=0?1:-1)*(1-attenuation));t.player.volume=[self trackGain:t];t.player.pan=t.pan;
        [self startTrackIfAllowed:t];
    }
}
- (void)stopMovie {
    if(_endObserver)[NSNotificationCenter.defaultCenter removeObserver:_endObserver];if(_failObserver)[NSNotificationCenter.defaultCenter removeObserver:_failObserver];_endObserver=nil;_failObserver=nil;
    [_movie pause];[_movie.currentItem cancelPendingSeeks];((AVPlayerLayer *)_movieView.layer).player=nil;_movie=nil;_movieID=nil;_moviePath=nil;_movieView.hidden=YES;
    _prepared=_movieFailed=_movieEnded=_seeking=NO;_seekDone=_seekRequested=_seekActive=_seekTarget=_movieDuration=0;_lastPosition=0;
}
- (NSString *)moviePayload {return [NSString stringWithFormat:@"%@ %llu %llu %llu",_movieID,(unsigned long long)Millis(_movie.currentTime),(unsigned long long)_movieDuration,(unsigned long long)_seekDone];}
- (void)emitMovie:(NSString *)type payload:(NSString *)payload {uint64_t generation=_generation;NSString *token=_movieID;AVPlayer *player=_movie;__weak MediaSession *weakSelf=self;dispatch_async(dispatch_get_main_queue(),^{MediaSession *s=weakSelf;if(s&&s->_generation==generation&&s->_movie==player&&[s->_movieID isEqual:token]&&s.onEvent)s.onEvent(type,payload);});}
- (void)movieError:(NSString *)reason {if(_movieFailed||!_movieID)return;_movieFailed=YES;[_movie pause];[self emitMovie:@"movieError" payload:[NSString stringWithFormat:@"%@ %@",_movieID,reason]];}
- (void)skipMovie {if(_movieID.length&&!_movieFailed&&!_movieEnded)[self emitMovie:@"movieSkip" payload:_movieID];}
- (void)updateMovie:(NSDictionary *)movie {
    NSString *token=MS(movie[@"id"]),*path=MS(movie[@"path"]);if(!token.length||!path.length){if(_movieID)[self stopMovie];return;}
    if(![_movieID isEqual:token]||![_moviePath isEqual:path]){
        [self stopMovie];_movieID=token;_moviePath=path;NSURL *url=[self file:path];if(!url){[self movieError:@"Missing local MP4"];return;}
        AVPlayerItem *item=[AVPlayerItem playerItemWithURL:url];_movie=[AVPlayer playerWithPlayerItem:item];((AVPlayerLayer *)_movieView.layer).player=_movie;_movieView.hidden=NO;
        __weak MediaSession *weakSelf=self;_endObserver=[NSNotificationCenter.defaultCenter addObserverForName:AVPlayerItemDidPlayToEndTimeNotification object:item queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){MediaSession *s=weakSelf;if(s&&s->_movie.currentItem==n.object&&!s->_movieEnded&&!s->_seeking&&s->_seekDone==s->_seekRequested){s->_movieEnded=YES;[s emitMovie:@"movieEnded" payload:[s moviePayload]];}}];
        _failObserver=[NSNotificationCenter.defaultCenter addObserverForName:AVPlayerItemFailedToPlayToEndTimeNotification object:item queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){MediaSession *s=weakSelf;if(s&&s->_movie.currentItem==n.object)[s movieError:MS([n.userInfo[AVPlayerItemFailedToPlayToEndTimeErrorKey] localizedDescription])];}];
    }
    _moviePaused=[movie[@"paused"] boolValue];_movieBaseGain=Gain(movie[@"volume"]);_movie.volume=[self gain:_movieBaseGain category:@"movie"];
    if(movie[@"seekToMs"]){uint64_t serial=[movie[@"seekSerial"] unsignedLongLongValue];if(serial>_seekRequested){_seekRequested=serial;_seekTarget=[movie[@"seekToMs"] unsignedLongLongValue];}}
    [self syncPlayback];
}
- (void)cancelHistory {
    [_historyPlayer stop];_historyPlayer=nil;_historyPair=nil;_historyClips=nil;_historyIndex=0;_historyReported=NO;
}
- (void)finishHistory:(BOOL)success {
    if(!_historyPair.length||_historyReported)return;_historyReported=YES;
    [_historyPlayer stop];_historyPlayer=nil;NSString *pair=_historyPair;uint64_t generation=_generation;
    __weak MediaSession *weakSelf=self;dispatch_async(dispatch_get_main_queue(),^{MediaSession *s=weakSelf;
        if(s&&s->_generation==generation&&[s->_historyPair isEqual:pair]&&s.onEvent)s.onEvent(success?@"historyReplayEnded":@"historyReplayFailed",pair);});
}
- (void)nextHistoryClip {
    if(_historyReported||!_historyPair.length)return;
    [_historyPlayer stop];_historyPlayer=nil;
    if(_historyIndex>=_historyClips.count){[self finishHistory:YES];return;}
    NSDictionary *clip=MD(_historyClips[_historyIndex]);NSString *path=MS(clip[@"path"]);
    NSRegularExpression *pattern=[NSRegularExpression regularExpressionWithPattern:@"^audio/[a-z0-9_-]+\\.hw\\.ogg$" options:0 error:NULL];
    if(!clip||path.length>512||![pattern numberOfMatchesInString:path options:0 range:NSMakeRange(0,path.length)]){[self finishHistory:NO];return;}
    NSString *name=[self mediaName:path];VorbisPlayer *player=nil;
    try{if(_packed&&[name hasSuffix:@".hw"])player=[[VorbisPlayer alloc]initWithEngine:_engine range:_packed->range(name.UTF8String) loop:NO region:nil error:NULL];}catch(const std::exception&){}
    if(!player){[self finishHistory:NO];return;}
    _historyBaseGain=woh_ios::historyGain((int)MAX(0,MIN(100,MN(clip[@"rowVolumePercent"],100))),(int)MAX(0,MIN(100,MN(clip[@"actorGainPercent"],100))));
    _historyActorSlot=[self actorSlot:path];[self markActorSeen:_historyActorSlot];player.volume=[self historyVoiceGain];
    double q=(MAX(0,MIN(128,MN(clip[@"pan"],64)))-64)/64.;player.pan=(float)((q>=0?1:-1)*(1-pow(10.,-fabs(q*q*q)*5.)));
    _historyPlayer=player;__weak MediaSession *weakSelf=self;__weak VorbisPlayer *weakPlayer=player;NSString *pair=_historyPair;
    player.onFinished=^(BOOL success,NSString *reason){MediaSession *s=weakSelf;VorbisPlayer *p=weakPlayer;
        if(!s||!p||s->_historyPlayer!=p||![s->_historyPair isEqual:pair])return;
        if(!success){[s finishHistory:NO];return;}++s->_historyIndex;[s nextHistoryClip];};
    if([self allowed]&&![player play])[self finishHistory:NO];
}
- (void)updateHistoryReplay:(NSDictionary *)request {
    NSString *gen=MS(request[@"generation"]),*idToken=MS(request[@"id"]);
    if(![request[@"status"] isEqual:@"playing"]||!woh_ios::historyToken(gen.UTF8String)||!woh_ios::historyToken(idToken.UTF8String)){[self cancelHistory];return;}
    NSString *pair=[NSString stringWithFormat:@"%@ %@",gen,idToken];if([_historyPair isEqual:pair])return;
    [self cancelHistory];_historyPair=pair;
    id clips=request[@"clips"];if(![clips isKindOfClass:NSArray.class]||[clips count]==0||[clips count]>512){[self finishHistory:NO];return;}
    _historyClips=[clips copy];[self nextHistoryClip];
}
- (NSString *)performanceDiagnostic {
 AudioTrack *bgm=_tracks[@"bgm"];
 NSString *base=[NSString stringWithFormat:@"Media audio setup: %llu / avg %.2f ms / peak %.2f ms (%@); play (incl initial refill): %llu / avg %.2f ms / peak %.2f ms (%@)\nBGM async: %@ / queued %lu / ready %lu / cancelled %lu / failed %lu / pending %@; worker avg/peak %.2f/%.2f ms; main attach avg/peak %.2f/%.2f ms; ready latency avg/peak %.2f/%.2f ms; main start avg/peak %.2f/%.2f ms", (unsigned long long)_audioSetupTiming.count,_audioSetupTiming.average(),_audioSetupTiming.peak,_audioSetupPeakChannel?:@"—",(unsigned long long)_audioPlayTiming.count,_audioPlayTiming.average(),_audioPlayTiming.peak,_audioPlayPeakChannel?:@"—",[[NSUserDefaults standardUserDefaults] boolForKey:@"woh.disableAsyncBGM"]?@"off":@"on",(unsigned long)_bgmQueued,(unsigned long)_bgmReady,(unsigned long)_bgmCancelled,(unsigned long)_bgmFailed,(bgm&&bgm->preparation)?@"yes":@"no",_bgmWorkerTiming.average(),_bgmWorkerTiming.peak,_bgmAttachTiming.average(),_bgmAttachTiming.peak,_bgmLatencyTiming.average(),_bgmLatencyTiming.peak,_bgmStartTiming.average(),_bgmStartTiming.peak];
 AudioTrack *voice=_tracks[@"voice"];
 base=[base stringByAppendingFormat:@"\nVoice async: %@ / queued %lu / ready %lu / cancelled %lu / failed %lu / pending %@; worker avg/peak %.2f/%.2f ms; main attach avg/peak %.2f/%.2f ms; ready latency avg/peak %.2f/%.2f ms; main start avg/peak %.2f/%.2f ms",[NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableAsyncVoice"]?@"off":@"on",(unsigned long)_voiceQueued,(unsigned long)_voiceReady,(unsigned long)_voiceCancelled,(unsigned long)_voiceFailed,(voice&&voice->preparation)?@"yes":@"no",_voiceWorkerTiming.average(),_voiceWorkerTiming.peak,_voiceAttachTiming.average(),_voiceAttachTiming.peak,_voiceLatencyTiming.average(),_voiceLatencyTiming.peak,_voiceStartTiming.average(),_voiceStartTiming.peak];
 base=[base stringByAppendingFormat:@"\n%@",[VorbisPlayer refillPerformanceDiagnostic]];
 base=[base stringByAppendingFormat:@"\nAudio engine prewarm: %llu / avg %.2f ms / peak %.2f ms / failed %lu / running %@",(unsigned long long)_enginePrewarmTiming.count,_enginePrewarmTiming.average(),_enginePrewarmTiming.peak,(unsigned long)_enginePrewarmFailures,_engine.isRunning?@"yes":@"no"];
 AVPlayerItem *item=_movie.currentItem;NSString *movieLine=@"Movie playback: inactive / surface AVPlayerLayer / independent from SceneView render resolution";
 if(_movie&&item){
  NSString *itemStatus=item.status==AVPlayerItemStatusReadyToPlay?@"ready":item.status==AVPlayerItemStatusFailed?@"failed":@"loading";
  NSString *control=_movie.timeControlStatus==AVPlayerTimeControlStatusPlaying?@"playing":_movie.timeControlStatus==AVPlayerTimeControlStatusWaitingToPlayAtSpecifiedRate?@"waiting":@"paused";
  CGSize size=item.presentationSize;CGRect videoRect=((AVPlayerLayer *)_movieView.layer).videoRect;CGSize bounds=_movieView.bounds.size;
  movieLine=[NSString stringWithFormat:@"Movie playback: %@ / item %@ / control %@ / readyForDisplay %@ / presentation %.0fx%.0f / videoRect %.0fx%.0f / view %.0fx%.0f / time %.2f/%.2f s / rate %.2f / buffer empty %@ likelyKeepUp %@ full %@ / seeking %@ / failed %@",_movieID?:@"—",itemStatus,control,((AVPlayerLayer *)_movieView.layer).readyForDisplay?@"yes":@"no",size.width,size.height,videoRect.size.width,videoRect.size.height,bounds.width,bounds.height,CMTimeGetSeconds(_movie.currentTime),CMTimeGetSeconds(item.duration),_movie.rate,item.isPlaybackBufferEmpty?@"yes":@"no",item.isPlaybackLikelyToKeepUp?@"yes":@"no",item.isPlaybackBufferFull?@"yes":@"no",_seeking?@"yes":@"no",_movieFailed?@"yes":@"no"];
 }
 return [base stringByAppendingFormat:@"\n%@",movieLine];
}
- (void)update:(NSDictionary *)snapshot {if(!_root)return;_language=MS(snapshot[@"language"]);[self updateAudio:snapshot[@"audio"]];[self updateHistoryReplay:[snapshot[@"scene"] isEqual:@"history"]?MD(snapshot[@"historyReplay"]):nil];[self updateMovie:MD(snapshot[@"movie"])];}
- (void)poll:(CFTimeInterval)time {
    BOOL allow=[self allowed];double dt=_lastPoll>0?MAX(0,MIN(0.25,time-_lastPoll)):0;_lastPoll=time;
    if(allow){AudioTrack *voice=_tracks[@"voice"];BOOL speaking=voice.player.playing&&!voice.finished;if(_bgmDuck.tick(dt,speaking,[_volumeSettings[@"bgmAuto"] boolValue])){AudioTrack *bgm=_tracks[@"bgm"];if(bgm.player)bgm.player.volume=[self trackGain:bgm];}}
    if(allow&&_retiring){_retireElapsed+=dt;if(_retireElapsed>=_retireDuration)[self clearRetiring];else _retiring.player.volume=[self gain:woh_ios::fadeGain(_retireGain,_retireElapsed,_retireDuration) category:@"bgm"];}
    if(!_movie||_movieFailed)return;AVPlayerItem *item=_movie.currentItem;
    if(item.status==AVPlayerItemStatusFailed||_movie.status==AVPlayerStatusFailed){[self movieError:item.error.localizedDescription?:_movie.error.localizedDescription?:@"AVPlayer failed"];return;}
    if(!_prepared&&item.status==AVPlayerItemStatusReadyToPlay){_movieDuration=Millis(item.duration);if(!_movieDuration){[self movieError:@"Invalid movie duration"];return;}_prepared=YES;[self emitMovie:@"moviePrepared" payload:[NSString stringWithFormat:@"%@ %llu",_movieID,(unsigned long long)_movieDuration]];return;}
    if(!_prepared||_movieEnded||!allow)return;
    if(_seekRequested>_seekDone&&!_seeking){_seeking=YES;_seekActive=_seekRequested;[_movie pause];AVPlayer *player=_movie;uint64_t serial=_seekActive;__weak MediaSession *weakSelf=self;
        [player seekToTime:CMTimeMake((int64_t)MIN(_seekTarget,_movieDuration),1000) toleranceBefore:kCMTimeZero toleranceAfter:kCMTimeZero completionHandler:^(BOOL done){dispatch_async(dispatch_get_main_queue(),^{MediaSession *s=weakSelf;if(!s||s->_movie!=player||s->_seekActive!=serial)return;s->_seeking=NO;if(!done){[s movieError:@"Movie seek failed"];return;}s->_seekDone=serial;if(serial==s->_seekRequested)[s emitMovie:@"movieSeeked" payload:[s moviePayload]];});}];return;}
    [self syncPlayback];if(!_seeking&&!_moviePaused&&_seekDone==_seekRequested&&time-_lastPosition>=0.1){_lastPosition=time;[self emitMovie:@"moviePosition" payload:[self moviePayload]];}
}
- (void)close {++_generation;[self clearSystemSounds];[self cancelHistory];[self stopMovie];[self clearRetiring];for(AudioTrack *t in _tracks.allValues){[self cancelPreparation:t];[t.player stop];}[_tracks removeAllObjects];[_engine stop];_engine=nil;_enginePrewarmTiming={};_enginePrewarmFailures=0;_packed.reset();_root=nil;_files=nil;_lastPoll=0;_bgmDuck=woh_ios::BgmDuck{};_audioSetupTiming={};_audioPlayTiming={};_audioSetupPeakChannel=nil;_audioPlayPeakChannel=nil;_bgmWorkerTiming={};_bgmAttachTiming={};_bgmLatencyTiming={};_bgmStartTiming={};_bgmQueued=_bgmReady=_bgmCancelled=_bgmFailed=0;_voiceQueued=_voiceReady=_voiceCancelled=_voiceFailed=0;_voiceWorkerTiming={};_voiceAttachTiming={};_voiceLatencyTiming={};_voiceStartTiming={};}
- (void)dealloc {if(_interruptObserver)[NSNotificationCenter.defaultCenter removeObserver:_interruptObserver];[self close];}
@end
