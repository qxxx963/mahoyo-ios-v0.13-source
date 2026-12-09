#pragma once
#include <algorithm>
#include <cmath>
#include <cstdint>
namespace woh_ios {
// Mirrors upstream Android DialoguePixels.removeBackdrop for straight RGBA.
inline void removeDialogueBackdrop(uint8_t *p){int peak=std::max({p[0],p[1],p[2]}),den=std::max(1,peak);p[3]=uint8_t(std::nearbyint(p[3]*peak/255.));for(int i=0;i<3;++i)p[i]=uint8_t(std::nearbyint(p[i]*255./den));}
}
