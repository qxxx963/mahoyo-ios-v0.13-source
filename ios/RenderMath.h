#pragma once
// Scalar formulas ported from upstream SceneRenderer.java (MIT).
// Shared by the Metal fragment shader and portable host tests.
#ifdef __METAL_VERSION__
#define WOH_INLINE inline
#define WOH_MIN metal::min
#define WOH_MAX metal::max
#define WOH_ABS metal::fabs
#define WOH_POW metal::pow
#else
#include <algorithm>
#include <cmath>
#define WOH_INLINE inline
#define WOH_MIN std::min
#define WOH_MAX std::max
#define WOH_ABS std::abs
#define WOH_POW std::pow
#endif
namespace woh_ios {
WOH_INLINE float unit(float x){return WOH_MIN(1.f,WOH_MAX(0.f,x));}
WOH_INLINE float lerp(float d,float s,float a){return d+(s-d)*a;}
WOH_INLINE float ruleAlpha(float m,int p,int s){
 if(s<=0)return p==0?1.f:0.f;
 float hi=WOH_MIN(2.f,p/128.f),lo=WOH_MAX(-1.f,p/128.f-s/256.f);
 if(hi<=lo)return m>=hi?1.f:0.f;
 float x=unit((m-lo)/(hi-lo));return x*x*(3.f-2.f*x);
}
WOH_INLINE bool opaqueBlend(int mode){return (mode>=1&&mode<=10&&mode!=3)||mode==15||mode==17;}
WOH_INLINE float dodge17(float d,float s,float a){return WOH_MIN(d/WOH_MAX(1.f-s*a,0.00000001f),d>=3.f/255.f?1.f:0.f);}
// For modes returning opaque RGB, opacity and source alpha are applied here.
// Other modes return the unweighted blend RGB for premultiplied source-over.
WOH_INLINE float blendChannel(int mode,float d,float s,float o,float sa,int flag){
 float a=o*sa;
 switch(mode){
 case 1:return WOH_MIN(d+s*o,1.f);
 case 2:return WOH_MIN(d*(1.f-a)+s*o,1.f);
 case 4:return lerp(d,WOH_MIN(d,s),o);
 case 5:return dodge17(d,s,o*((flag==1||flag==-1)?sa:1.f));
 case 6:return lerp(d,WOH_MAX(d,s),o);
 case 7:return lerp(d,d*s,o*(flag==1?sa:1.f));
 case 8:return lerp(d,s,o);
 case 9:return 1.f-(1.f-d)*(1.f-s*(o*(flag==1?sa:1.f)));
 case 10:return WOH_MAX(d+(s-1.f)*o,0.f);
 case 11:return WOH_MIN(d+s,1.f);
 case 12:return WOH_MAX(1.f-(1.f-d)*1.003921627998352f/(s+.003921568859368563f),0.f);
 case 13:return WOH_MIN(d,s);
 case 14:return WOH_ABS(d-s);
 case 15:return WOH_ABS(d-s*a);
 case 16:return s>=1.f?1.f:WOH_MIN(d/WOH_MAX(1.f-s,0.00000001f),1.f);
 case 17:return dodge17(d,s,a);
 case 18:return d+s-2.f*d*s;
 case 19:return s>=.5f?1.f-2.f*(1.f-d)*(1.f-s):2.f*d*s;
 case 20:return WOH_MAX(d,s);
 case 21:return d*s;
 case 22:return d>=.5f?1.f-2.f*(1.f-d)*(1.f-s):2.f*d*s;
 case 23:return 1.f-(1.f-d)*(1.f-s);
 case 24:return WOH_POW(d,s>=.5f?1.0127500295639038f/(2.f*s+.00009999999747378752f):2.f*(1.f-s));
 case 25:return WOH_MAX(d+s-1.f,0.f);
 default:return s;
 }
}
// Only the reviewed non-opaque modes are routed to framebuffer fetch.
WOH_INLINE bool tileBlendSupported(int mode){return mode==19||mode==21||mode==22;}
WOH_INLINE float tileBlendChannel(int mode,float dstPremul,float dstAlpha,float s,float o,float sa,int flag){
 float d=dstAlpha>.00001f?unit(dstPremul/dstAlpha):0.f;
 float a=sa*o;
 return blendChannel(mode,d,s,o,sa,flag)*a+dstPremul*(1.f-a);
}
WOH_INLINE int nativeGray(int r,int g,int b){return (322*r+1096*g+112*b+765)/1530;}
WOH_INLINE int nativeByte(int v,int brightness,int contrast){
 v=WOH_MIN(255,WOH_MAX(0,v+brightness));
 if(contrast>0){if(v<contrast)return 0;if(v<255-contrast)return (v-contrast)*255/(255-2*contrast);return 255;}
 if(contrast<0)return ((v*(255+2*contrast))/255-contrast)&255;
 return v;
}
}
#undef WOH_INLINE
#undef WOH_MIN
#undef WOH_MAX
#undef WOH_ABS
#undef WOH_POW
