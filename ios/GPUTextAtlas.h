#pragma once
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <vector>
namespace woh_ios::gpu_text {
struct Rect { double x=0,y=0,w=0,h=0; };
inline Rect intersect(Rect a,Rect b){double x=std::max(a.x,b.x),y=std::max(a.y,b.y);return {x,y,std::max(0.,std::min(a.x+a.w,b.x+b.w)-x),std::max(0.,std::min(a.y+a.h,b.y+b.h)-y)};}
inline bool overlaps(Rect a,Rect b){auto q=intersect(a,b);return q.w>0&&q.h>0;}
inline Rect sourceCrop(Rect dst,Rect src,Rect clipped){if(dst.w<=0||dst.h<=0)return {};return {src.x+(clipped.x-dst.x)*src.w/dst.w,src.y+(clipped.y-dst.y)*src.h/dst.h,clipped.w*src.w/dst.w,clipped.h*src.h/dst.h};}
inline double revealAlpha(int visible,int start,int next8){return visible>start?1.:visible==start?std::clamp(next8,0,255)/255.:0.;}
// A translucent group must be composited together if its ink overlaps. Fall
// back to CoreGraphics rather than changing the original blend semantics.
inline bool spanSafe(const std::vector<Rect>& ink,Rect next,double alpha){if(alpha>=1)return true;for(auto r:ink)if(overlaps(r,next))return false;return true;}
struct Packer {int x=0,y=0,row=0; static constexpr int side=2048; bool add(int w,int h,int& ox,int& oy){if(w<=0||h<=0||w>side||h>side)return false;if(x+w>side){y+=row;x=0;row=0;}if(y+h>side)return false;ox=x;oy=y;x+=w;row=std::max(row,h);return true;}int height()const{return y+row;}};
}
