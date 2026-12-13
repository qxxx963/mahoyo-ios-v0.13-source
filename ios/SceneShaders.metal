#include <metal_stdlib>
using namespace metal;
#include "AdvancedRenderMath.h"
#include "WindowRenderMath.h"
struct VertexOut {float4 position [[position]];float2 uv;};
// Layout matches MetalParams in SceneView.mm (384 bytes).
struct Params {float4 tint;float4 bounds;float opacity;int blend,flag,colorMode,brightness,contrast,rgb,premultiplied,kind,progress,strength,pad;float4 center,windowColor,patchDst[8],patchSrc[8];int patchCount,atlasSide,finalFamily,reserved;};
vertex VertexOut woh_vertex(uint vid [[vertex_id]],constant float4 *vertices [[buffer(0)]]){
 float4 v=vertices[vid];return {float4(v.xy,0,1),v.zw};
}
int3 nativeColor(int3 c,constant Params &p,texture2d<float> palette){
 int gray=woh_ios::nativeGray(c.r,c.g,c.b);int3 v=c;
 if(p.colorMode==1)v=int3((p.rgb>>16)&255,(p.rgb>>8)&255,p.rgb&255);
 else if(p.colorMode==2)v=int3(gray);
 else if(p.colorMode==3)v=int3(round(palette.read(uint2(gray,0)).rgb*255.f));
 else if(p.colorMode==4)v=255-c;
 else if(p.colorMode==5)v=int3(0,0,gray);
 else if(p.colorMode==6)v=int3(0,gray,0);
 else if(p.colorMode==7)v=int3(gray,0,0);
 else if(p.colorMode>=8&&p.colorMode<=82)v=int3(round(float3(palette.read(uint2(c.r,0)).r,palette.read(uint2(c.g,0)).g,palette.read(uint2(c.b,0)).b)*255.f));
 return int3(woh_ios::nativeByte(v.r,p.brightness,p.contrast),woh_ios::nativeByte(v.g,p.brightness,p.contrast),woh_ios::nativeByte(v.b,p.brightness,p.contrast));
}
float4 sourceTexel(int2 xy,int2 lo,int2 hi,constant Params &p,texture2d<float> image,texture2d<float> palette){
 float4 c=image.read(uint2(clamp(xy,lo,hi)));
 if(p.premultiplied)c.rgb=c.a>.000001f?clamp(c.rgb/c.a,0.f,1.f):float3(0.f);
 if(p.colorMode||p.brightness||p.contrast)c.rgb=float3(nativeColor(int3(round(c.rgb*255.f)),p,palette))/255.f;
 return c;
}
// Same straight-RGBA sampling as the original copied-destination path.
float4 sceneSource(float2 uv,float2 size,int2 lo,int2 hi,constant Params &p,texture2d<float> image,texture2d<float> palette){
 float2 xy=uv*size-.5f;int2 base=int2(floor(xy));float2 f=fract(xy);
 float4 top=mix(sourceTexel(base,lo,hi,p,image,palette),sourceTexel(base+int2(1,0),lo,hi,p,image,palette),f.x);
 float4 bottom=mix(sourceTexel(base+int2(0,1),lo,hi,p,image,palette),sourceTexel(base+int2(1,1),lo,hi,p,image,palette),f.x);
 return mix(top,bottom,f.y);
}
bool containsPixel(float2 pixel,float4 rect){return all(pixel>=rect.xy)&&all(pixel<rect.zw);}
float2 logicalPixel(float2 pixel,uint width,uint height){return pixel*float2(1920.f/max(1u,width),1080.f/max(1u,height));}
float patchAlpha(float2 pixel,constant Params &p,texture2d<float> atlas,float initial){
 constexpr sampler repeatLinear(coord::normalized,address::repeat,filter::linear);
 float a=initial;for(int i=0;i<p.patchCount&&i<8;++i){float4 r=p.patchDst[i],s=p.patchSrc[i];if(containsPixel(pixel,float4(min(r.xy,r.zw),max(r.xy,r.zw)))){float2 uv=(s.xy+(pixel-r.xy)/(r.zw-r.xy)*(s.zw-s.xy))/float(p.atlasSide);a=atlas.sample(repeatLinear,uv).a;}}return a;
}
float windowMask(float2 pixel,constant Params &p,texture2d<float> atlas){float a=containsPixel(pixel,p.center)?1.f:0.f;return p.windowColor.a==0.f?patchAlpha(pixel,p,atlas,a):a;}
// Scene attachment is opaque; RGB factors implement these equations and
// alpha factors preserve the existing opaque destination alpha.
float4 fixedSceneSource(float3 s,float sa,constant Params &p){
 float a=sa*p.opacity;
 if(p.blend==7)return float4(1.f-(1.f-s)*(p.opacity*(p.flag==1?sa:1.f)),a);
 if(p.blend==9)return float4(s*(p.opacity*(p.flag==1?sa:1.f)),a);
 if(p.blend==10)return float4((1.f-s)*p.opacity,a);
 return float4(s*p.opacity,a);
}
fragment float4 woh_fragment(VertexOut in [[stage_in]],constant Params &p [[buffer(0)]],texture2d<float> image [[texture(0)]],texture2d<float> dest [[texture(1)]],texture2d<float> palette [[texture(2)]],texture2d<float> atlas [[texture(3)]]){
 constexpr sampler linearSampler(coord::normalized,address::clamp_to_edge,filter::linear);
 constexpr sampler nearestSampler(coord::normalized,address::clamp_to_edge,filter::nearest);
 // CoreText bitmap is already premultiplied. Do not unpremultiply or quantize glyph edges.
 if(p.kind==14)return image.sample(linearSampler,in.uv)*p.opacity;
 // Original menu atlases are uploaded premultiplied. Clamp to texel centers of
 // the selected cell so filtering never picks up the adjacent button state.
 if(p.kind==15)return image.sample(linearSampler,clamp(in.uv,p.bounds.xy,p.bounds.zw))*p.opacity;
 if(p.kind==10||p.kind==13){
   float4 d=image.read(uint2(in.position.xy));float2 logical=logicalPixel(in.position.xy,dest.get_width(),dest.get_height());
   if(p.kind==10)return float4(d.rgb,min(d.a,windowMask(logical,p,atlas)));
   float t=patchAlpha(logical,p,atlas,0.f)*p.windowColor.a,a=t+d.a*(1.f-t);
   return float4(a>0.f?(t*p.windowColor.rgb+(1.f-t)*d.a*d.rgb)/a:float3(0.f),a);
 }
 if(p.kind==12){
   float4 mask=dest.read(uint2(in.position.xy));float2 logical=logicalPixel(in.position.xy,dest.get_width(),dest.get_height());float2 uv=logical/float2(1920.f,1080.f),fuv=fract(uv*2.f);int q=p.progress,flip=q^3;
   float2 u0=float2((q&2)?1.f-uv.x:uv.x,(q&1)?1.f-uv.y:uv.y),u2=float2((flip&2)?1.f-fuv.x:fuv.x,(flip&1)?1.f-fuv.y:fuv.y);
   float3 n0=image.sample(nearestSampler,u0).rgb,n2=image.sample(nearestSampler,u2).rgb;int x=int(logical.x);
   return float4(woh_ios::noise85Channel(mask.r,n0.r,n2.r,x),woh_ios::noise85Channel(mask.g,n0.g,n2.g,x),woh_ios::noise85Channel(mask.b,n0.b,n2.b,x),min(mask.a,woh_ios::noise85Stripe(x)));
 }
 if(p.kind==3){ // Global screen raster: preserve base pixels outside the warped mesh.
   float2 pixel=logicalPixel(in.position.xy,dest.get_width(),dest.get_height());
   float sx=pixel.x-woh_ios::screenInterpolatedOffset(p.blend,pixel.y,p.progress,p.opacity);
   if(sx<0.f||sx>=1920.f)return float4(0.f);
   return image.sample(linearSampler,float2(sx/1920.f,pixel.y/1080.f));
 }
 if(p.kind==16)return image.read(uint2(in.position.xy)); // exact same-size opaque cached base
 if(p.kind==1)return float4(image.sample(linearSampler,in.uv).rgb*p.opacity,p.opacity);
 if(p.kind==2){ // original red-channel rule
   float4 rule=palette.sample(nearestSampler,in.uv);float red=p.premultiplied&&rule.a>0.f?clamp(rule.r/rule.a,0.f,1.f):rule.r;
   float a=woh_ios::ruleAlpha(red,p.progress,p.strength);
   return float4(image.sample(linearSampler,in.uv).rgb*a,a);
 }
 float2 size=float2(image.get_width(),image.get_height());
 int2 lo=int2(floor(p.bounds.xy*size)),hi=int2(floor(p.bounds.zw*size));
 lo=clamp(lo,int2(0),int2(size)-1);hi=clamp(hi,lo,int2(size)-1);
 // Equivalent clamped bilinear interpolation for plain straight-RGBA layers.
 // Hardware interpolation may round differently at sub-texel boundaries.
 if(p.reserved==1&&p.kind==0&&!p.premultiplied&&!p.colorMode&&!p.brightness&&!p.contrast&&!p.pad&&(p.blend==0||p.blend==3)){
  float4 c=image.sample(linearSampler,clamp(in.uv,(float2(lo)+.5f)/size,(float2(hi)+.5f)/size));
  float a=c.a*p.tint.a*p.opacity;return float4(clamp(c.rgb*p.tint.rgb,0.f,1.f)*a,a);
 }
 if(p.kind==17&&p.reserved==1){float4 c=image.sample(linearSampler,clamp(in.uv,(float2(lo)+.5f)/size,(float2(hi)+.5f)/size));return fixedSceneSource(clamp(c.rgb*p.tint.rgb,0.f,1.f),c.a*p.tint.a,p);}
 float4 c=sceneSource(in.uv,size,lo,hi,p,image,palette);float3 s=clamp(c.rgb*p.tint.rgb,0.f,1.f);float sa=c.a*p.tint.a;
 if(p.kind==17)return fixedSceneSource(s,sa,p);
 if(p.kind==8)return float4(s,sa*p.opacity);
 if(p.kind==11)return float4(1.f,1.f,1.f,c.a);
 if(p.kind==9){float4 d=dest.read(uint2(in.position.xy));float2 logical=logicalPixel(in.position.xy,dest.get_width(),dest.get_height());float mask=windowMask(logical,p,atlas);return float4(woh_ios::windowChild(d.r,s.r,d.a,mask,sa,p.opacity,p.blend,p.flag),woh_ios::windowChild(d.g,s.g,d.a,mask,sa,p.opacity,p.blend,p.flag),woh_ios::windowChild(d.b,s.b,d.a,mask,sa,p.opacity,p.blend,p.flag),d.a);}
 if(p.pad==1){float2 logical=logicalPixel(in.position.xy,dest.get_width(),dest.get_height());float red=palette.sample(nearestSampler,logical/float2(1920.f,1080.f)).r;sa*=woh_ios::layerRuleAlpha(red,p.progress,p.strength);}
 // Offscreen native109 wave and noise prepasses write straight RGBA with blending disabled.
 if(p.kind==4)return sa>0.f?float4(s,sa):float4(0.f);
 if(p.kind>=5&&p.kind<=7){
   float2 uv=logicalPixel(in.position.xy,dest.get_width(),dest.get_height())/float2(1920.f,1080.f);
   int q=p.progress;
   float2 aUV=float2((q&2)?1.f-uv.x:uv.x,(q&1)?1.f-uv.y:uv.y);
   float3 n=(p.kind==5?palette.sample(linearSampler,aUV):palette.sample(nearestSampler,aUV)).rgb;
   if(p.kind!=5){float2 fuv=fract(uv*2.f);int flip=q^3;float2 bUV=float2((flip&2)?1.f-fuv.x:fuv.x,(flip&1)?1.f-fuv.y:fuv.y);
     float3 m=palette.sample(nearestSampler,bUV).rgb*(192.f/255.f);n=min(n,p.kind==7?min(m*2.f,float3(1.f)):m);}
   return float4(n,c.a);
 }
 float a=sa*p.opacity;
 if(p.blend==0||p.blend==3)return float4(s*a,a);
 float4 d0=dest.read(uint2(in.position.xy));float3 d=d0.a>.00001f?clamp(d0.rgb/d0.a,0.f,1.f):float3(0.f);
 if(p.blend==28)return float4(woh_ios::final28(d.r,s.r,sa,p.opacity,p.finalFamily),woh_ios::final28(d.g,s.g,sa,p.opacity,p.finalFamily),woh_ios::final28(d.b,s.b,sa,p.opacity,p.finalFamily),1.f);
 float3 b=float3(woh_ios::blendChannel(p.blend,d.r,s.r,p.opacity,sa,p.flag),woh_ios::blendChannel(p.blend,d.g,s.g,p.opacity,sa,p.flag),woh_ios::blendChannel(p.blend,d.b,s.b,p.opacity,sa,p.flag));
 if(woh_ios::opaqueBlend(p.blend))return float4(b,1.f);
 return float4(b*a,a);
}

#ifndef WOH_DISABLE_TILE_BLEND
// Metal framebuffer fetch: attachment 0 is the current pixel in primitive order.
// This pipeline disables fixed blending: compute the full original source-over
// result here. No changes to source filtering, tint, alpha or blend equations.
fragment float4 woh_tile_blend(VertexOut in [[stage_in]],constant Params &p [[buffer(0)]],
 texture2d<float> image [[texture(0)]],texture2d<float> palette [[texture(2)]],
 float4 destination [[color(0)]]){
 float2 size=float2(image.get_width(),image.get_height());
 int2 lo=int2(floor(p.bounds.xy*size)),hi=int2(floor(p.bounds.zw*size));
 lo=clamp(lo,int2(0),int2(size)-1);hi=clamp(hi,lo,int2(size)-1);
 float4 c=sceneSource(in.uv,size,lo,hi,p,image,palette);
 float3 s=clamp(c.rgb*p.tint.rgb,0.f,1.f);float sa=c.a*p.tint.a;
 return float4(woh_ios::tileBlendChannel(p.blend,destination.r,destination.a,s.r,p.opacity,sa,p.flag),
               woh_ios::tileBlendChannel(p.blend,destination.g,destination.a,s.g,p.opacity,sa,p.flag),
               woh_ios::tileBlendChannel(p.blend,destination.b,destination.a,s.b,p.opacity,sa,p.flag),
               sa*p.opacity+destination.a*(1.f-sa*p.opacity));
}
#ifndef WOH_DISABLE_SPECIALIZED_TILE_SHADER
// Build 451: compile constant-mode entry points. Only the straight RGBA
// path uses hardware interpolation; the transformed path retains the exact
// four-texel conversion/filtering order of Build 450.
inline float4 tileManualSource(float2 uv,constant Params &p,texture2d<float> image,texture2d<float> palette){
 float2 size=float2(image.get_width(),image.get_height());
 int2 lo=clamp(int2(floor(p.bounds.xy*size)),int2(0),int2(size)-1);
 int2 hi=clamp(int2(floor(p.bounds.zw*size)),lo,int2(size)-1);
 return sceneSource(uv,size,lo,hi,p,image,palette);
}
inline float4 tileLinearSource(float2 uv,constant Params &p,texture2d<float> image,texture2d<float> palette){
 constexpr sampler linearSampler(coord::normalized,address::clamp_to_edge,filter::linear);
 float2 size=float2(image.get_width(),image.get_height());
 int2 lo=clamp(int2(floor(p.bounds.xy*size)),int2(0),int2(size)-1);
 int2 hi=clamp(int2(floor(p.bounds.zw*size)),lo,int2(size)-1);
 return image.sample(linearSampler,clamp(uv,(float2(lo)+.5f)/size,(float2(hi)+.5f)/size));
}
template<int Mode>
inline float4 tileSpecializedResult(float4 c,float4 destination,constant Params &p){
 float3 s=clamp(c.rgb*p.tint.rgb,0.f,1.f);float sa=c.a*p.tint.a;
 float a=sa*p.opacity;
 // Zero coverage leaves every destination channel unchanged. Opaque scene
 // attachments need no unpremultiplication; retain the general alpha case.
 if(a==0.f)return destination;
 float3 d=destination.a==1.f?destination.rgb:(destination.a>.00001f?clamp(destination.rgb/destination.a,0.f,1.f):float3(0.f));
 float3 b=float3(woh_ios::blendChannel(Mode,d.r,s.r,p.opacity,sa,p.flag),
                 woh_ios::blendChannel(Mode,d.g,s.g,p.opacity,sa,p.flag),
                 woh_ios::blendChannel(Mode,d.b,s.b,p.opacity,sa,p.flag));
 return float4(b*a+destination.rgb*(1.f-a),a+destination.a*(1.f-a));
}
#define WOH_TILE_ENTRY(NAME, MODE, SOURCE) \
fragment float4 NAME(VertexOut in [[stage_in]],constant Params &p [[buffer(0)]], \
 texture2d<float> image [[texture(0)]],texture2d<float> palette [[texture(2)]], \
 float4 destination [[color(0)]]){return tileSpecializedResult<MODE>(SOURCE(in.uv,p,image,palette),destination,p);}
WOH_TILE_ENTRY(woh_tile_19_manual,19,tileManualSource)
WOH_TILE_ENTRY(woh_tile_21_manual,21,tileManualSource)
WOH_TILE_ENTRY(woh_tile_22_manual,22,tileManualSource)
WOH_TILE_ENTRY(woh_tile_19_linear,19,tileLinearSource)
WOH_TILE_ENTRY(woh_tile_21_linear,21,tileLinearSource)
WOH_TILE_ENTRY(woh_tile_22_linear,22,tileLinearSource)
#ifndef WOH_DISABLE_MATERIAL_SHADER
// Color mode 1 replaces RGB for every texel (including transparent texels).
// Only alpha varies: filtering alpha in hardware preserves the old ordering.
inline float4 tileConstantSource(float2 uv,constant Params &p,texture2d<float> image,texture2d<float> palette){
 float a=tileLinearSource(uv,p,image,palette).a;
 return float4(float3(nativeColor(int3(0),p,palette))/255.f,a);
}
WOH_TILE_ENTRY(woh_tile_19_constant,19,tileConstantSource)
WOH_TILE_ENTRY(woh_tile_21_constant,21,tileConstantSource)
WOH_TILE_ENTRY(woh_tile_22_constant,22,tileConstantSource)
// Color mode 2: quantize gray per original texel, then interpolate gray
// and alpha independently. Never move nativeGray/nativeByte after filtering.
inline float2 grayTexel(float4 c,constant Params &p){
 if(p.premultiplied)c.rgb=c.a>.000001f?clamp(c.rgb/c.a,0.f,1.f):float3(0.f);
 int3 b=int3(round(c.rgb*255.f));
 int gray=woh_ios::nativeByte(woh_ios::nativeGray(b.r,b.g,b.b),p.brightness,p.contrast);
 return float2(float(gray)/255.f,c.a);
}
inline float4 tileGrayManualSource(float2 uv,constant Params &p,texture2d<float> image,texture2d<float> palette){
 float2 size=float2(image.get_width(),image.get_height());
 int2 lo=clamp(int2(floor(p.bounds.xy*size)),int2(0),int2(size)-1);
 int2 hi=clamp(int2(floor(p.bounds.zw*size)),lo,int2(size)-1);
 float2 xy=uv*size-.5f;int2 base=int2(floor(xy));float2 f=fract(xy);
 float2 a=grayTexel(image.read(uint2(clamp(base,lo,hi))),p);
 float2 b=grayTexel(image.read(uint2(clamp(base+int2(1,0),lo,hi))),p);
 float2 c=grayTexel(image.read(uint2(clamp(base+int2(0,1),lo,hi))),p);
 float2 d=grayTexel(image.read(uint2(clamp(base+int2(1,1),lo,hi))),p);
 float2 g=mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
 return float4(float3(g.r),g.g);
}
inline float4 tileGrayLinearSource(float2 uv,constant Params &p,texture2d<float> image,texture2d<float> palette){
 float2 g=tileLinearSource(uv,p,image,palette).rg;
 return float4(float3(g.r),g.g);
}
WOH_TILE_ENTRY(woh_tile_19_gray_manual,19,tileGrayManualSource)
WOH_TILE_ENTRY(woh_tile_22_gray_manual,22,tileGrayManualSource)
WOH_TILE_ENTRY(woh_tile_19_gray_linear,19,tileGrayLinearSource)
WOH_TILE_ENTRY(woh_tile_22_gray_linear,22,tileGrayLinearSource)
// RG8 stores straight gray and independent original alpha; transparent RGB
// still participates in filtering exactly as in the legacy straight RGBA path.
kernel void woh_prepare_tile_gray(constant Params &p [[buffer(0)]],texture2d<float,access::read> image [[texture(0)]],
 texture2d<float,access::write> output [[texture(3)]],uint2 gid [[thread_position_in_grid]]){
 if(gid.x>=output.get_width()||gid.y>=output.get_height())return;
 float2 g=grayTexel(image.read(gid),p);output.write(float4(g,0.f,1.f),gid);
}
// On an opaque attachment, multiply source-over equals D*(1-a+a*S).
// Encode the factor as source RGB; the PSO uses Zero / SourceColor.
fragment float4 woh_multiply21_linear(VertexOut in [[stage_in]],constant Params &p [[buffer(0)]],
 texture2d<float> image [[texture(0)]],texture2d<float> palette [[texture(2)]]){
 float4 c=p.colorMode==1?tileConstantSource(in.uv,p,image,palette):tileLinearSource(in.uv,p,image,palette);
 float3 s=clamp(c.rgb*p.tint.rgb,0.f,1.f);float a=c.a*p.tint.a*p.opacity;
 return float4(1.f-a+a*s,a);
}
fragment float4 woh_multiply21_manual(VertexOut in [[stage_in]],constant Params &p [[buffer(0)]],
 texture2d<float> image [[texture(0)]],texture2d<float> palette [[texture(2)]]){
 float4 c=tileManualSource(in.uv,p,image,palette);
 float3 s=clamp(c.rgb*p.tint.rgb,0.f,1.f);float a=c.a*p.tint.a*p.opacity;
 return float4(1.f-a+a*s,a);
}
// Exact native byte conversion at original texel centers, before filtering.
// Called only for a non-constant byte color/brightness/contrast transform.
kernel void woh_prepare_tile_material(constant Params &p [[buffer(0)]],texture2d<float,access::read> image [[texture(0)]],
 texture2d<float> palette [[texture(2)]],texture2d<float,access::write> output [[texture(3)]],uint2 gid [[thread_position_in_grid]]){
 if(gid.x>=output.get_width()||gid.y>=output.get_height())return;
 float4 c=image.read(gid);
 if(p.premultiplied)c.rgb=c.a>.000001f?clamp(c.rgb/c.a,0.f,1.f):float3(0.f);
 c.rgb=float3(nativeColor(int3(round(c.rgb*255.f)),p,palette))/255.f;
 output.write(c,gid);
}
#endif
#undef WOH_TILE_ENTRY
#endif
#endif

#ifndef WOH_DISABLE_PARTICLE_SHADER
// Ordered instances of adjacent particles sharing a texture. No sorting or
// approximated hardware filtering: preserve the legacy straight-alpha math.
struct ParticleInstance {float4 quad[4];float4 bounds;float4 values;};
struct ParticleOut {float4 position [[position]];float2 uv;float4 bounds [[flat]];float2 values [[flat]];};
vertex ParticleOut woh_particle_vertex(uint vid [[vertex_id]],uint iid [[instance_id]],constant ParticleInstance *items [[buffer(0)]]){
 constant ParticleInstance &p=items[iid];float4 v=p.quad[vid];return {float4(v.xy,0,1),v.zw,p.bounds,p.values.xy};
}
float4 particleTexel(texture2d<float> image,int2 xy,int2 lo,int2 hi,bool premultiplied){
 float4 c=image.read(uint2(clamp(xy,lo,hi)));if(premultiplied)c.rgb=c.a>.000001f?clamp(c.rgb/c.a,0.f,1.f):float3(0.f);return c;
}
fragment float4 woh_particle_fragment(ParticleOut in [[stage_in]],texture2d<float> image [[texture(0)]]){
 float2 size=float2(image.get_width(),image.get_height());int2 lo=clamp(int2(floor(in.bounds.xy*size)),int2(0),int2(size)-1),hi=clamp(int2(floor(in.bounds.zw*size)),lo,int2(size)-1);
 float2 xy=in.uv*size-.5f;int2 base=int2(floor(xy));float2 f=fract(xy);bool pm=in.values.y!=0.f;
 float4 top=mix(particleTexel(image,base,lo,hi,pm),particleTexel(image,base+int2(1,0),lo,hi,pm),f.x);
 float4 bottom=mix(particleTexel(image,base+int2(0,1),lo,hi,pm),particleTexel(image,base+int2(1,1),lo,hi,pm),f.x);
 float4 c=mix(top,bottom,f.y);float a=c.a*in.values.x;return float4(clamp(c.rgb,0.f,1.f)*a,a);
}

#endif // WOH_DISABLE_PARTICLE_SHADER
