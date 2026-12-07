#pragma once
// Android WindowMask / NoiseSpecial scalar formulas, shared by CPU and MSL.
#include "RenderMath.h"
#ifdef __METAL_VERSION__
#define WMIN metal::min
#define WMAX metal::max
#define WFLOOR metal::floor
#else
#include <algorithm>
#include <cmath>
#define WMIN std::min
#define WMAX std::max
#define WFLOOR std::floor
#endif
namespace woh_ios {
inline float windowByte(float a){return WFLOOR(unit(a)*255.f+.5f)/255.f;}
inline float groupOpacity(float a){return float((int(unit(a)*65536.f)*255)>>16)/255.f;}
inline float windowWeight(float base,float mask,float source,float o){return WMIN(WMIN(windowByte(base*o),windowByte(mask)),windowByte(source*o));}
inline float windowChild(float d,float s,float base,float mask,float sa,float o,int mode,int flag){
 float b=blendChannel(mode,d,s,o,sa,flag);
 if((mode==5||mode==17)&&flag==1)return b;
 return lerp(d,b,windowWeight(base,mask,sa,o));
}
inline float final28(float d,float s,float sa,float opacity,int family){
 float a=WFLOOR(unit(opacity)*255.f+.5f),r=(family==120?WFLOOR((a+1.f)*.5f):100.f)/255.f;
 float den=WMAX(.001f,1.f-s*r*1.9921875f),f=WMIN(d/den,d>=3.f/255.f?1.f:0.f);
 float cover=WMIN(sa*(128.f/255.f)*1.9921875f,1.f)*(a/255.f);return lerp(d,f,cover);
}
inline float noise85Stripe(int pixelX){float v=1.f;for(int i=1;i<=11;++i){int left=1389+2*i;if(pixelX>=left&&pixelX<left+48-4*i)v=WMIN(v,float(255-255*i/12)/255.f);}return v;}
// Noise85 operates on an RGBA8 intermediate. Outside the mask quad RGB starts at zero.
inline float noise85Channel(float maskRGB,float n0,float n2,int x){return WMIN(noise85Stripe(x),unit(windowByte(maskRGB*n0)*(192.f/255.f)+n2*(64.f/255.f)));}
}
#undef WMIN
#undef WMAX
#undef WFLOOR
