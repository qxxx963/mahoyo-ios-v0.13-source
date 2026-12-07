#pragma once
#include <algorithm>
#include <cmath>
namespace woh_ios {
struct CanvasRect { double x,y,w,h; bool contains(double px,double py) const {return w>0&&h>0&&px>=x&&px<x+w&&py>=y&&py<y+h;} };
inline CanvasRect gameCanvas(double w,double h){if(!std::isfinite(w)||!std::isfinite(h)||w<=0||h<=0)return {0,0,0,0}; double k=std::min(w/1920.,h/1080.);return {(w-1920*k)/2,(h-1080*k)/2,1920*k,1080*k};}
inline double designX(CanvasRect r,double x){return r.w>0?(x-r.x)*1920/r.w:0;}
inline double designY(CanvasRect r,double y){return r.h>0?(y-r.y)*1080/r.h:0;}
}
