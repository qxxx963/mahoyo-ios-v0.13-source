#pragma once
#include <algorithm>
#include <cmath>
#include <string_view>
namespace woh_ios {
inline int textSpeedSetting(int v){return v==0?0:std::clamp(v,10,100);}
inline int autoDelaySetting(int v){return std::clamp(v,500,10000);}
inline int volumeSetting(int v){return std::clamp(v,0,100);}
inline float settingGain(float base,int master,int channel){return (std::isfinite(base)?std::clamp(base,0.f,1.f):0.f)*(volumeSetting(master)/100.f)*(volumeSetting(channel)/100.f);}
inline float fadeGain(float base,double elapsed,double duration){return duration>0&&std::isfinite(elapsed)&&std::isfinite(duration)?base*float(1-std::clamp(elapsed/duration,0.,1.)):0.f;}
inline std::string_view channelSetting(std::string_view channel){if(channel=="bgm")return "bgm";if(channel=="voice")return "voice";return "se";}
}
