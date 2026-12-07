#pragma once
#include <algorithm>
#include <cmath>
#include <string_view>
#include "../runtime/history.h"
namespace woh_ios {
inline int textSpeedSetting(int v){return v==0?0:std::clamp(v,10,100);}
inline int autoDelaySetting(int v){return std::clamp(v,500,10000);}
inline int volumeSetting(int v){return std::clamp(v,0,100);}
// Native direction: increasing the visible slider means faster, not a longer wait.
inline int configSpeedDisplay(int cps){return cps==0?110:textSpeedSetting(cps);}
inline int configSpeedFromDisplay(int v){return v>=105?0:textSpeedSetting(std::clamp(v,10,100));}
inline int configAutoDisplay(int delay){return 10500-autoDelaySetting(delay);}
inline int configAutoFromDisplay(int v){return autoDelaySetting(10500-std::clamp(v,500,10000));}
// Fold the retired master setting into each channel once, preserving its effective gain.
inline int migrateMasterVolume(int master,int channel){return (volumeSetting(master)*volumeSetting(channel)+50)/100;}
inline float settingGain(float base,int master,int channel){return (std::isfinite(base)?std::clamp(base,0.f,1.f):0.f)*(volumeSetting(master)/100.f)*(volumeSetting(channel)/100.f);}
inline int actorSettingIndex(int actor){return actor>=1&&actor<=14?actor-1:14;}
inline int actorPathIndex(std::string_view path){auto slash=path.find_last_of("/\\");return actorSettingIndex(mahoyo::history::actorId(std::string(path.substr(slash==std::string_view::npos?0:slash+1))));}
inline float actorSettingGain(float base,int volume,bool enabled){return enabled?settingGain(base,100,volume):0.f;}
// A 60 Hz ducking envelope from knife's Witch configuration behavior.
// The frontend still uses its existing percentage gain mapping, not PC's volume curve.
struct BgmDuck {
 int level=256; double remainder=0;
 bool tick(double seconds,bool voice,bool enabled){
  if(!std::isfinite(seconds)||seconds<=0)return false;
  remainder+=std::min(seconds,.25)*60.;int frames=int(remainder+1e-9);remainder=std::max(0.,remainder-frames);int old=level;
  for(int i=0;i<frames;++i)level=voice&&enabled?std::max(128,level-4):std::min(256,level+2);
  return old!=level;
 }
 float gain()const{return level/256.f;}
};
inline float configuredGain(float base,int master,int channel,bool muted,float envelope=1.f){return muted||!std::isfinite(envelope)?0.f:settingGain(base,master,channel)*std::clamp(envelope,0.f,1.f);}
inline double dialogueBackdrop(double scriptAlpha,int transparency){return (std::isfinite(scriptAlpha)?std::clamp(scriptAlpha,0.,1.):0.)*(1.-volumeSetting(transparency)/100.);}
inline int languageCycle(int current,int delta){return ((std::clamp(current,0,3)+delta%4)%4+4)%4;}
inline float fadeGain(float base,double elapsed,double duration){return duration>0&&std::isfinite(elapsed)&&std::isfinite(duration)?base*float(1-std::clamp(elapsed/duration,0.,1.)):0.f;}
inline std::string_view channelSetting(std::string_view channel){if(channel=="bgm")return "bgm";if(channel=="voice")return "voice";return "se";}
}
