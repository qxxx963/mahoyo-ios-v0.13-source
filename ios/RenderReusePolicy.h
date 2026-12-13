#pragma once
#include <cmath>
#include <algorithm>
#include <cstddef>
namespace woh_ios::render_reuse {
// Only a contiguous, strictly shorter root prefix may be reused/admitted.
template<class Equal> inline std::size_t commonPrefix(std::size_t a,std::size_t b,Equal equal){
 std::size_t n=0;while(n<std::min(a,b)&&equal(n))++n;return n;
}
inline bool partialPrefix(std::size_t n,std::size_t hit,std::size_t total){return n>hit&&n<total;}

inline constexpr bool exactStablePhase(bool idlePair,bool revealPair,bool animationPair){return idlePair||revealPair||animationPair;}
// Particle family objects are present even when the effect is idle. Unknown
// or malformed families must not bypass the renderer's resource handling.
inline bool familyBlocks(bool valid,bool active,bool pending,bool resources,bool sprites){
 return !valid||active||pending||resources||sprites;
}
// A full, equal layer snapshot is the cache key. Static window groups are
// deterministic; time-dependent effects and unreviewed materials stay out.
inline bool layerBlocks(bool valid,bool window,bool child,bool wave,bool noise,bool rule,bool decimal,bool callback,bool extended){
 return !valid||wave||noise||rule||decimal||callback||(!extended&&(window||child));
}
// Exact original draw order: drawParticles uses priority < root z.
inline bool suffixParticle(double priority,double lastRootZ){return std::isfinite(lastRootZ)&&(priority==22576||priority==22577)&&priority>=lastRootZ;}
// Integer translations preserve the original raster's pixel phase.
inline bool exactScroll(double offset){return std::isfinite(offset)&&offset>=0&&std::floor(offset)==offset;}
// Vertex coordinates are normalized device coordinates. Full-sized source
// texture remains unchanged; guard against linear filtering and raster edges.
struct PixelBounds {std::size_t x=0,y=0,w=0,h=0;bool valid=false;};
template<class Vertices> inline PixelBounds guardedBounds(const Vertices& vertices,std::size_t w,std::size_t h,std::size_t sourceW,std::size_t sourceH){
 if(vertices.empty()||!w||!h||!sourceW||!sourceH)return {};
 double minX=1,maxX=-1,minY=1,maxY=-1;
 for(const auto& v:vertices){if(!std::isfinite(v.x)||!std::isfinite(v.y))return {};minX=std::min(minX,double(v.x));maxX=std::max(maxX,double(v.x));minY=std::min(minY,double(v.y));maxY=std::max(maxY,double(v.y));}
 double gx=2.+std::ceil(double(w)/sourceW),gy=2.+std::ceil(double(h)/sourceH);
 auto clamp=[](double n,std::size_t limit){return std::size_t(std::clamp(n,0.,double(limit)));};
 auto x0=clamp(std::floor((minX+1)*w/2)-gx,w),x1=clamp(std::ceil((maxX+1)*w/2)+gx,w);
 auto y0=clamp(std::floor((1-maxY)*h/2)-gy,h),y1=clamp(std::ceil((1-minY)*h/2)+gy,h);
 if(x1<=x0||y1<=y0)return {};return {x0,y0,x1-x0,y1-y0,true};
}
// Crop only at the original design resolution. Integer edges and a guard
// preserve the source raster phase and transparent linear-filter border.
inline bool useCroppedGroup(PixelBounds b,std::size_t w,std::size_t h){
 return b.valid&&w&&h&&b.w&&b.h&&b.x<=w&&b.y<=h&&b.w<=w-b.x&&b.h<=h-b.y&&double(b.w)*b.h<=double(w)*h*.75;
}
template<class V> inline void translateGroupVertex(V& v,PixelBounds b,std::size_t w,std::size_t h){
 const double px=(double(v.x)+1.)*w*.5,py=(1.-double(v.y))*h*.5;
 v.x=float(2.*(px-double(b.x))/double(b.w)-1.);
 v.y=float(1.-2.*(py-double(b.y))/double(b.h));
}

}
