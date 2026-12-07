#pragma once
#include "PCFrontendLayout.h"
#include "PCMenuLayout.h"
#include <array>
#include <vector>
#include <string_view>
namespace woh_ios {
// Shared draw-list geometry for settings and save/load pages. The atlas crop
// is independently bounded from the sampled rectangle (e.g. a partial rail).
struct FrontendSprite {
 int image=-1; CanvasRect dst{},src{},cell{}; double alpha=1;
 std::array<float,3> tint{1,1,1}; // solid only
};
inline bool finiteRect(CanvasRect r){return std::isfinite(r.x)&&std::isfinite(r.y)&&std::isfinite(r.w)&&std::isfinite(r.h)&&r.w>0&&r.h>0;}
inline bool validFrontendSprite(const FrontendSprite &s,int w,int h){
 if(!finiteRect(s.dst)||!std::isfinite(s.alpha)||s.alpha<0||s.alpha>1)return false;
 if(s.image==-1)return std::all_of(s.tint.begin(),s.tint.end(),[](float x){return std::isfinite(x)&&x>=0&&x<=1;});
 return s.image>=0&&finiteRect(s.src)&&finiteRect(s.cell)&&pcMenuCropFits(s.cell,w,h)&&s.cell.w>=1&&s.cell.h>=1&&s.src.x>=s.cell.x&&s.src.y>=s.cell.y&&s.src.x+s.src.w<=s.cell.x+s.cell.w+1e-7&&s.src.y+s.src.h<=s.cell.y+s.cell.h+1e-7;
}
inline CanvasRect fitFrontendArt(CanvasRect dst,double w,double h){if(!finiteRect(dst)||!std::isfinite(w)||!std::isfinite(h)||w<=0||h<=0)return {};double k=std::min(dst.w/w,dst.h/h);return {dst.x+(dst.w-w*k)/2,dst.y+(dst.h-h*k)/2,w*k,h*k};}
// Runtime mode names, not frontend style names (musicRoom and modal are model keys).
inline bool frontendSceneAllowed(std::string_view scene){return scene=="play"||scene=="title"||scene=="history"||scene=="gallery"||scene=="music"||scene=="archive"||scene=="teatime";}
inline bool frontendStyleAllowed(std::string_view style,std::string_view scene){
 if(style=="history")return scene=="history";
 if(style=="gallery"||style=="fullCG")return scene=="gallery";
 if(style=="music")return scene=="music";
 if(style=="archive")return scene=="archive";
 if(style=="extra")return scene=="title";
 if(style=="choice"||style=="wik")return scene=="play";
 if(style=="teatime")return scene=="teatime";
 if(style=="save")return scene=="play"||scene=="title"||scene=="teatime";
 return (style=="settings"||style=="load")&&(scene=="play"||scene=="title");
}
// Reuse only a completed, unchanged frame; transitions and movies always redraw.
inline bool canReuseMenuScene(bool complete,bool sameSnapshot,bool sameCursor,bool menu,bool transition,bool movie){return complete&&sameSnapshot&&sameCursor&&menu&&!transition&&!movie;}
inline bool frontendSceneMatches(std::string_view submitted,std::string_view current){return frontendSceneAllowed(current)&&submitted==current;}
// A choice/tea draw list must match the current runtime revision, not just the scene name.
inline bool frontendContextMatches(std::string_view submitted,std::string_view current){return !submitted.empty()&&submitted==current;}
inline double frontendOpacity(double value){return std::isfinite(value)?std::clamp(value,0.,1.):0.;}
inline CanvasRect galleryThumbRect(CanvasRect card){return {card.x+(card.w-336)/2,card.y+(card.h-189)/2,336,189};}
inline std::array<CanvasRect,4> frontendOutline(CanvasRect r,double t){t=std::clamp(t,0.,std::min(r.w,r.h)/2);return {{{r.x,r.y,r.w,t},{r.x,r.y+r.h-t,r.w,t},{r.x,r.y+t,t,r.h-2*t},{r.x+r.w-t,r.y+t,t,r.h-2*t}}};}
struct FrontendSlider {CanvasRect track,knob,fill,fillSample;double t;};
inline FrontendSlider frontendSlider(CanvasRect b,double value,double low,double high){double t=sliderProgress(value,low,high),lo=b.x+(b.w<500?20:8),y=b.y+64,w=std::clamp(b.w-(b.w<500?40:188),0.,896.);double k=b.w<500?40:64;CanvasRect track{lo,y-17,w,34},fill=track;fill.w*=t;auto sample=configRailCrop(true);sample.w*=t;return {track,{lo+w*t-k/2,y-k/2,k,k},fill,sample,t};}
// Switch conf.rs: 896px native bar, knob travel 278*3 with 31px end margin.
inline FrontendSlider configTextSlider(CanvasRect b,double value,double low,double high){auto f=frontendSlider(b,value,low,high);f.knob.x=f.track.x+31+834*f.t-32;return f;}
inline double configTextSliderValue(CanvasRect b,double x,double low,double high){if(!std::isfinite(x)||!std::isfinite(low)||!std::isfinite(high)||high<=low)return low;return low+std::clamp((x-b.x-39)/834.,0.,1.)*(high-low);}
inline double frontendSliderValue(CanvasRect b,double x,double low,double high){if(!std::isfinite(x)||!std::isfinite(low)||!std::isfinite(high)||high<=low||b.w<=40)return low;return low+std::clamp((x-b.x-(b.w<500?20:8))/std::min(b.w-(b.w<500?40:188),896.),0.,1.)*(high-low);}
}
