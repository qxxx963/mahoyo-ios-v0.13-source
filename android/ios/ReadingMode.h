#pragma once
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
// Switch knife modepnl.rs: WSpin and wmode_draw. 640x448 logical space
// mapped to the PC 1920x1080 canvas. PC art is verified separately.
namespace woh_ios::reading_mode {
struct Rect {double x,y,w,h;};
struct Sprite {Rect src,dst;double alpha,rotation;};
constexpr int atlasW=432,atlasH=80,ringSize=176;
constexpr double centerX=597.75*3.,centerY=27.772*1080./448.;
constexpr Rect autoCell{176,0,78,78},skipCell{264,0,78,78};
inline Rect centered(double cx,double cy,double w,double h){return {cx-w/2,cy-h/2,w,h};}
struct Clock {
 double a=0,rot=0,n=0,last=0;bool automatic=false,skipping=false,sampled=false;
 void reset(){*this=Clock{};}
 void suspend(){sampled=false;}
 void setMode(bool aut,bool skip){if(aut&&!automatic)n=0;automatic=aut;skipping=skip;}
 double fade()const{return std::clamp(1.-std::max(0.,n-120.)/60.,0.,1.);}
 Sprite ring()const{double k=(1.-(1.-a)*(1.-a))*.4225*1.5;return {{0,0,ringSize,ringSize},centered(centerX,centerY,ringSize*k,ringSize*k),fade()*a,rot*360./65536.};}
 Sprite icon(bool skip)const{double w=78*.21667*3.,h=78*.26963*1080./448.;return {skip?skipCell:autoCell,centered(skip?625.05*3.:centerX,centerY,w,h),skip?(skipping?.6:0.):(automatic?fade():0.),0.};}
 bool visible()const{return ring().alpha>0||icon(false).alpha>0||icon(true).alpha>0;}
 // This runtime exposes a skip flag rather than a native speed word. Use a
 // presentation-only speed of 2 for skip; never change script timing here.
 void step(double f){if(!std::isfinite(f)||f<=0)return;f=std::min(f,2.);bool on=automatic||skipping;double speed=skipping?2.:1.;if(on){rot=std::fmod(rot+60.*f*speed,65536.);n=std::min(n+speed*f,skipping?120.:180.);}a=std::clamp(a+(on?1.:-1.)*.05*f,0.,1.);}
 std::array<unsigned,5> signature()const{auto r=ring();return {unsigned(std::lround(r.alpha*255)),r.alpha>0?unsigned(std::lround(a*255)):0u,r.alpha>0?unsigned(std::lround(rot)):0u,unsigned(std::lround(icon(false).alpha*255)),unsigned(std::lround(icon(true).alpha*255))};}
 bool update(double time){auto before=signature();if(!std::isfinite(time)){suspend();return false;}if(sampled&&time<last)return false;if(sampled)step((time-last)*60.);last=time;sampled=true;return before!=signature();}
};
// UI-only animations may reuse a completed static story surface, but never
// bypass a transition, movie, or live scene effect.
inline bool canReuse(bool complete,bool sameSnapshot,bool sameCursor,bool modeVisible,bool stableStory){return complete&&sameSnapshot&&sameCursor&&modeVisible&&stableStory;}
}
