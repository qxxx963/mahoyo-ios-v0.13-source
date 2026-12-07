#pragma once
#include <algorithm>
#include <cmath>
namespace woh_ios::reading_cursor {
struct Cell {int x,y,w,h,atlasW,atlasH;};
inline Cell cell(bool page,unsigned frame){frame%=40;int row=frame/20,w=page?60:45;return {int(frame%20)*w,row*(page?50:56),w,(!page&&row)?44:45,page?1200:900,page?120:124};}
struct Clock {
 double fade=0,ticks=0,last=0;bool sampled=false;
 void reset(){fade=ticks=last=0;sampled=false;}
 void suspend(){sampled=false;}
 unsigned frame()const{return unsigned(ticks)/3%40;}
 unsigned alpha8()const{return unsigned(std::lround(std::clamp(fade,0.,1.)*255));}
 unsigned signature()const{return frame()*256+alpha8();}
 bool update(double seconds){auto previous=signature();if(!std::isfinite(seconds)){suspend();return false;}if(sampled&&seconds>=last){double dt=(seconds-last)*1000;fade=std::min(1.,fade+dt*.006);ticks=std::fmod(ticks+std::min(2.,dt*.06),120.);}last=seconds;sampled=true;return previous!=signature();}
};
}
