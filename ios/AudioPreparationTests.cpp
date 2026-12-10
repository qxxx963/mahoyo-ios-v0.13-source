#include "AudioPreparation.h"
#include <algorithm>
#include <iostream>
using namespace woh_ios;
static void check(bool ok){if(!ok)throw std::runtime_error("audio preparation regression");}
struct FakeStream {
 int count=2; size_t remaining=0,position=0,calls=0,cancelAt=0; AudioCancel token;
 int channels()const{return count;}
 size_t fill(float* const* dst,size_t capacity){++calls;size_t n=std::min(remaining,capacity);for(int c=0;c<count;++c)for(size_t i=0;i<n;++i)dst[c][i]=float(position+i+c);position+=n;remaining-=n;if(cancelAt==calls)cancelAudio(token);return n;}
};
int main(){size_t cases=0;
 for(int channels:{1,2})for(size_t length:{0u,1u,8191u,8192u,8193u,16384u,24576u,32767u,32768u,32769u,100000u}){
  auto t=std::make_shared<std::atomic_bool>(false);FakeStream s{channels,length,0,0,0,t};auto p=prepareInitialPCM(s,t);size_t consumed=0;
  for(const auto& b:p.buffers){check(b.frames>0&&b.frames<=8192);for(int c=0;c<channels;++c)for(size_t i=0;i<b.frames;++i)check(b.channels[c][i]==float(consumed+i+c));consumed+=b.frames;}
  check(consumed==std::min<size_t>(length,32768));check(s.position==consumed);check(p.eof==(length<32768));check(p.buffers.size()<=4);check(canCommitAudio(t,t));++cases;
 }
 for(size_t cancelAt=0;cancelAt<=4;++cancelAt){auto t=std::make_shared<std::atomic_bool>(false);FakeStream s{2,100000,0,0,cancelAt,t};if(!cancelAt)cancelAudio(t);auto p=prepareInitialPCM(s,t);check(p.buffers.empty()&&s.calls==cancelAt);check(!canCommitAudio(t,t));++cases;}
 auto old=std::make_shared<std::atomic_bool>(false),fresh=std::make_shared<std::atomic_bool>(false);check(!canCommitAudio(fresh,old));cancelAudio(old);check(!canCommitAudio(old,old)&&canCommitAudio(fresh,fresh)&&!canCommitAudio({},fresh));++cases;
 bool bad=false;try{FakeStream s{3,100,0,0,0,fresh};prepareInitialPCM(s,fresh);}catch(const std::runtime_error&){bad=true;}check(bad);++cases;

 size_t voiceCases=0;
 for(int channel=0;channel<4;++channel)for(unsigned flags=0;flags<4;++flags){
  // BGM, ordinary voice, effects and history replay are distinct routes.
  check(asyncStoryAudio(channel==0,channel==1,flags&1,flags&2)==((channel==0&&!(flags&1))||(channel==1&&!(flags&2))));++voiceCases;
 }
 // A pending voice is replaced, even while the independent BGM token is live.
 for(size_t cancelAt=0;cancelAt<=4;++cancelAt){
  auto bgm=std::make_shared<std::atomic_bool>(false),voice=std::make_shared<std::atomic_bool>(false),next=std::make_shared<std::atomic_bool>(false);
  FakeStream clip{1,50000,0,0,cancelAt,voice};if(!cancelAt)cancelAudio(voice);
  auto discarded=prepareInitialPCM(clip,voice);check(discarded.buffers.empty()&&!canCommitAudio(next,voice));check(canCommitAudio(bgm,bgm)&&canCommitAudio(next,next));++voiceCases;
 }
 std::cout<<voiceCases<<" voice route and cancellation cases passed\n";
 size_t refillCases=0;
 for(size_t pending=0;pending<=6;++pending)for(unsigned flags=0;flags<16;++flags){
  bool stopped=flags&1,paused=flags&2,eof=flags&4,busy=flags&8;
  size_t n=refillBufferCount(pending,stopped,paused,eof,busy);
  check(n==((flags||pending>=4)?0:4-pending));++refillCases;
 }
 // Simulate initial handoff, staggered playback callbacks and refill completion.
 // Exercise EOF at exact boundaries and while a batch is partially filled.
 for(int channels:{1,2})for(size_t length:{1u,8192u,8193u,32768u,32769u,65536u,65537u,100000u})for(size_t drain:{0u,1u,2u,3u,4u}){
  auto t=std::make_shared<std::atomic_bool>(false);FakeStream s{channels,length,0,0,0,t};
  size_t pending=0,decoded=0;bool eof=false;
  auto accept=[&](const InitialPCM& p){
   for(const auto& b:p.buffers){for(int c=0;c<channels;++c)for(size_t i=0;i<b.frames;++i)check(b.channels[c][i]==float(decoded+i+c));decoded+=b.frames;++pending;}
   eof=p.eof;check(pending<=4);
  };
  accept(prepareInitialPCM(s,t));size_t turns=0;
  while(!eof||pending){
   check(++turns<100);if(pending)--pending;
   const size_t n=refillBufferCount(pending,false,false,eof,false);
   if(!n)continue;
   check(!refillBufferCount(pending,false,false,eof,true));
   auto p=preparePCM(s,t,n);check(p.buffers.size()<=n);
   pending-=std::min(pending,drain); // callbacks delivered while worker runs
   check(canCommitAudio(t,t));accept(p);
  }
  check(decoded==length&&s.position==length);++refillCases;
 }
 // Cancel at each possible point within a refill, after initial PCM handoff.
 for(size_t cancelAt=0;cancelAt<=4;++cancelAt){
  auto t=std::make_shared<std::atomic_bool>(false);FakeStream s{2,100000,0,0,0,t};
  prepareInitialPCM(s,t);s.cancelAt=s.calls+cancelAt;if(!cancelAt)cancelAudio(t);
  auto p=preparePCM(s,t,4);check(p.buffers.empty()&&!canCommitAudio(t,t));check(s.calls==4+cancelAt);++refillCases;
 }
 // A paused player may accept a completed batch, but cannot request more work.
 // A fresh track must not accept results from the old track.
 check(!refillBufferCount(0,false,true,false,false));
 check(!canCommitAudio(fresh,old));++refillCases;
 std::cout<<refillCases<<" async refill cases passed (capacity, callback interleavings, EOF, cancellation)\n";
 std::cout<<cases<<" audio preparation cases passed (PCM continuity, EOF, cancellation, stale token)\n";
}
