#pragma once
// Shared CPU/MSL formulas from upstream GlobalScreenWave and LayerAlphaRuleRenderer.
#ifdef __METAL_VERSION__
#define WOH_WAVE_COS metal::cos
#define WOH_WAVE_FLOOR metal::floor
#else
#include <cmath>
#define WOH_WAVE_COS std::cos
#define WOH_WAVE_FLOOR std::floor
#endif
#include "RenderMath.h"
namespace woh_ios {
inline float screenOffset(int preset,float y,int elapsed,float strength){
 if(preset==1){float phase=(2.f*y+float(elapsed)*3.f)*.004363323f;return WOH_WAVE_COS(100.f*phase+1.f)*(strength*15.f);}
 float phase=(4.199999809265137f*y+float(elapsed)*.30000001192092896f)*.004363323f;
 return WOH_WAVE_COS(200.f*phase+1.f)*(strength*56.25f);
}
// Exact linear interpolation across the original 2-pixel mesh rows.
inline float screenInterpolatedOffset(int preset,float y,int elapsed,float strength){float row=WOH_WAVE_FLOOR(y*.5f)*2.f;return lerp(screenOffset(preset,row,elapsed,strength),screenOffset(preset,row+2.f,elapsed,strength),(y-row)*.5f);}
// All reviewed rules have the native 1920x1080 canvas. The existing
// full-scene shader also accepts premultiplied loose PNGs (undoes alpha).
inline bool reviewedRuleDimensions(unsigned w,unsigned h){return w==1920&&h==1080;}
inline bool reviewedRuleTexture(unsigned w,unsigned h,bool premultiplied){return reviewedRuleDimensions(w,h)&&!premultiplied;}
inline float layerRuleAlpha(float red,int p,int s){return 1.f-ruleAlpha(red,p,s);}
}
#undef WOH_WAVE_COS
#undef WOH_WAVE_FLOOR
