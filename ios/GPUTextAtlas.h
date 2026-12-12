#pragma once
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstddef>
#include <cstring>
#include <vector>
namespace woh_ios::gpu_text {
struct Rect { double x=0,y=0,w=0,h=0; };
inline Rect intersect(Rect a,Rect b){double x=std::max(a.x,b.x),y=std::max(a.y,b.y);return {x,y,std::max(0.,std::min(a.x+a.w,b.x+b.w)-x),std::max(0.,std::min(a.y+a.h,b.y+b.h)-y)};}
inline bool overlaps(Rect a,Rect b){auto q=intersect(a,b);return q.w>0&&q.h>0;}
inline Rect sourceCrop(Rect dst,Rect src,Rect clipped){if(dst.w<=0||dst.h<=0)return {};return {src.x+(clipped.x-dst.x)*src.w/dst.w,src.y+(clipped.y-dst.y)*src.h/dst.h,clipped.w*src.w/dst.w,clipped.h*src.h/dst.h};}
inline double revealAlpha(int visible,int start,int next8){return visible>start?1.:visible==start?std::clamp(next8,0,255)/255.:0.;}
// Whole ruby tiles cannot represent a partially revealed multi-scalar word.
inline bool clusterNeedsNative(int visible,int start,int characters,int next8){
 const int64_t delta=int64_t(visible)-start;
 return characters>1&&delta>=0&&delta<characters&&(delta>0||next8>0);
}
// Overlapping translucent spans require an offscreen composite, never
// per-glyph opacity. Bound full-canvas temporary allocations per frame.
inline constexpr size_t maxGroupedSpans=4;
inline bool spanSafe(const std::vector<Rect>& ink,Rect next,double alpha){if(alpha>=1)return true;for(auto r:ink)if(overlaps(r,next))return false;return true;}
// Bounded RGBA tiles keep the existing one-pixel transparent sampling guard.
enum class InkStatus { empty, valid, clipped };
struct InkBounds { InkStatus status; int x=0,y=0,w=0,h=0; };
inline InkBounds scanTileInk(const uint8_t* rgba,int w,int h){
 if(!rgba||w<=0||h<=0||w>2048||h>2048)return {InkStatus::clipped};
 int l=w,t=h,r=-1,b=-1;
 for(int y=0;y<h;++y)for(int x=0;x<w;++x)if(rgba[(size_t(y)*w+x)*4+3]){l=std::min(l,x);t=std::min(t,y);r=std::max(r,x);b=std::max(b,y);}
 if(r<0)return {InkStatus::empty};
 if(l<1||t<1||r>=w-1||b>=h-1)return {InkStatus::clipped};
 return {InkStatus::valid,l,t,r-l+1,b-t+1};
}
inline bool copyTileRGBA(uint8_t* dst,int dw,int dh,int x,int y,const uint8_t* src,int w,int h){
 if(!dst||!src||dw<=0||dh<=0||dw>2048||dh>2048||w<=0||h<=0||w>dw||h>dh||x<0||y<0||x>dw-w||y>dh-h)return false;
 for(int row=0;row<h;++row)std::memcpy(dst+(size_t(y+row)*dw+x)*4,src+size_t(row)*w*4,size_t(w)*4);
 return true;
}
struct Packer {int x=0,y=0,row=0; static constexpr int side=2048; bool add(int w,int h,int& ox,int& oy){if(w<=0||h<=0||w>side||h>side)return false;if(x+w>side){y+=row;x=0;row=0;}if(y+h>side)return false;ox=x;oy=y;x+=w;row=std::max(row,h);return true;}int height()const{return y+row;}};
// Append-only slots; failed allocations never mutate the active shelf.
inline bool appendSlot(Packer& pack,int w,int h,int& x,int& y){
 auto next=pack;int nx=0,ny=0;if(!next.add(w,h,nx,ny))return false;
 pack=next;x=nx;y=ny;return true;
}
inline constexpr bool persistentWriteAllowed(bool enabled,bool busy,bool fault){return enabled&&!busy&&!fault;}
}
