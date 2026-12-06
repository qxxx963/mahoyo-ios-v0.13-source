#pragma once
#include <algorithm>
#include <cmath>
#include <cstdint>
namespace woh_ios {
// Android SceneRenderer MASK_FRAGMENT smoothstep, evaluated at a rule texel.
// The iOS preview interpolates the generated opacity texture rather than the rule.
inline uint8_t maskOpacity(uint8_t red,int progress,int strength){
 if(strength<=0)return progress==0?255:0;
 const float hi=std::min(2.f,progress/128.f),lo=std::max(-1.f,progress/128.f-strength/256.f);
 if(hi<=lo)return red/255.f>=hi?255:0;
 const float x=std::clamp((red/255.f-lo)/(hi-lo),0.f,1.f);
 return static_cast<uint8_t>(std::lround(255.f*x*x*(3.f-2.f*x)));
}
}
