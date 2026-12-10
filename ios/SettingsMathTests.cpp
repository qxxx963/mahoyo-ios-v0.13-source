#include "SettingsMath.h"
#include "WarmImages.h"
#include <cassert>
#include <iostream>
int main(){using namespace woh_ios;for(int m=0;m<=100;++m)for(int c=0;c<=100;++c){int v=migrateMasterVolume(m,c);assert(v>=0&&v<=100);assert(std::abs(settingGain(1,m,c)-settingGain(1,100,v))<=.005001);assert(migrateMasterVolume(100,v)==v);}assert(migrateMasterVolume(80,65)==52);using namespace woh_ios;assert(textSpeedSetting(0)==0&&textSpeedSetting(1)==10&&textSpeedSetting(110)==100);assert(autoDelaySetting(-1)==500&&autoDelaySetting(20000)==10000);assert(volumeSetting(-5)==0&&volumeSetting(120)==100);assert(settingGain(.8f,50,25)==.1f);assert(settingGain(1,0,100)==0);assert(settingGain(NAN,100,100)==0);assert(fadeGain(.8f,1,2)==.4f);assert(fadeGain(.8f,3,2)==0);assert(fadeGain(.8f,-1,2)==.8f);assert(fadeGain(.8f,1,0)==0);assert(channelSetting("bgm")=="bgm"&&channelSetting("voice")=="voice"&&channelSetting("se3")=="se");assert(actorPathIndex("audio/a110000.hw.ogg")==0&&actorPathIndex("audio/B9000.hw.ogg")==13&&actorPathIndex("audio/zzz.hw.ogg")==14);assert(actorSettingGain(.8f,50,true)==.4f&&actorSettingGain(1,100,false)==0);auto range=warmSmallRange("img001.mzp",0,0,1,1);assert(range.size()==4&&range[0]=="img001.mzp"&&range[3]=="img001_01_01.mzp");assert(warmSmallRange("a.mzp",0,0,1,3).size()==8);assert(warmSmallRange("a.mzp",0,0,2,3).size()==12);assert(warmSmallRange("a.mzp",0,0,3,3).size()==16);assert(warmSmallRange("a.mzp",0,0,4,3).empty());assert(warmSmallRange("a.mzp",0,0,9999,9999).empty());assert(warmSmallRange("../a.mzp",0,0,0,0).empty());assert(warmSmallRange("a.mzp",1,0,0,0).empty());
// Changing other candidates does not invalidate an in-flight requested image.
for(uint64_t submitted=0;submitted<32;++submitted)for(uint64_t current=0;current<32;++current)for(bool requested:{false,true}){
 assert(warmCanPublish(submitted,current,requested)==(submitted==current&&requested));
}
// Late admission is intentionally narrower than normal requested publication.
for(uint64_t submitted=0;submitted<8;++submitted)for(uint64_t current=0;current<8;++current)
for(bool playing:{false,true})for(bool empty:{false,true})
for(uint64_t bytes:{0ULL,1ULL,32ULL*1024*1024,32ULL*1024*1024+1})
for(uint64_t headroom:{0ULL,512ULL*1024*1024-1,512ULL*1024*1024}){
 assert(warmCanKeepLate(submitted,current,playing,empty,bytes,headroom)==
        (submitted==current&&playing&&empty&&bytes>0&&bytes<=32ULL*1024*1024&&headroom>=512ULL*1024*1024));
}
assert(!warmCanStart(256ULL*1024*1024-1)&&warmCanStart(256ULL*1024*1024));
static_assert(warmCacheMinMiB == 64);
static_assert(warmCacheMaxMiB == 512);
static_assert(warmCacheDefaultMiB == 256);
static_assert(clampWarmCacheBudgetMiB(64) == 64);
static_assert(clampWarmCacheBudgetMiB(256) == 256);
static_assert(clampWarmCacheBudgetMiB(512) == 512);
static_assert(clampWarmCacheBudgetMiB(1) == 64);
static_assert(clampWarmCacheBudgetMiB(900) == 512);
static_assert(clampWarmCacheBudgetMiB(67) == 64);
static_assert(clampWarmCacheBudgetMiB(68) == 72);
static_assert(warmCacheBudgetBytesForMiB(256) == 256u*1024u*1024u);
static_assert(warmMaxImageBytes == 64u*1024u*1024u);
assert(warmImageFits(5612,2288,51361024ULL)); // 48.98 MiB image previously rejected by the 48 MiB gate.
assert(warmImageFits(3316,2551,33836464ULL));
assert(!warmImageFits(5612,2288,51361028ULL));
assert(!warmImageFits(8192,8192,8192ULL*8192*4));
assert(!warmImageFits(0,100,400));
static_assert(clampWarmImageMiB(1)==64 && clampWarmImageMiB(300)==256);
static_assert(clampWarmImageMiB(68)==72);
static_assert(effectiveWarmImageBytes(256,64)==64u*1024u*1024u);
static_assert(effectiveWarmImageBytes(256,512)==256u*1024u*1024u);
assert(warmImageFits(8192,4096,8192ULL*4096*4,effectiveWarmImageBytes(256,512)));
assert(!warmImageFits(8192,4096,8192ULL*4096*4,effectiveWarmImageBytes(256,64)));
BgmDuck duck;for(int i=0;i<32;++i)duck.tick(1./60.,true,true);assert(duck.level==128&&duck.gain()==.5f);for(int i=0;i<64;++i)duck.tick(1./60.,false,true);assert(duck.level==256);duck.tick(.25,true,true);assert(duck.level==196);duck.tick(.25,true,false);assert(duck.level==226);duck.tick(NAN,true,true);assert(duck.level==226);assert(configuredGain(1,100,100,true)==0&&configuredGain(1,100,100,false,.5f)==.5f);assert(configuredGain(1,100,100,false,NAN)==0&&configuredGain(1,100,100,false,INFINITY)==0);assert(dialogueBackdrop(.8,50)==.4&&dialogueBackdrop(0,0)==0&&dialogueBackdrop(1,100)==0);assert(configSpeedDisplay(0)==110&&configSpeedFromDisplay(110)==0&&configSpeedFromDisplay(10)==10&&configSpeedFromDisplay(100)==100);for(int speed=10;speed<=100;++speed)assert(configSpeedFromDisplay(configSpeedDisplay(speed))==speed);for(int delay=500;delay<=10000;delay+=100)assert(configAutoFromDisplay(configAutoDisplay(delay))==delay);assert(configAutoDisplay(500)==10000&&configAutoDisplay(10000)==500);assert(languageCycle(0,-1)==3&&languageCycle(3,1)==0);std::cout<<"settings math and bounded prefetch passed\n";}
