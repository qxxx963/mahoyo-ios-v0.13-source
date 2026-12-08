#pragma once
#include "GameCanvas.h"
#include <array>
namespace woh_ios {
// Switch knife cg.rs wcg_fit reference: native-pixel fit capped at 1,
// zoom capped at 2. iOS focal pinch and screen-space pan are port policies.
struct CGView {
 double w=0,h=0,zoom=1,x=0,y=0;
 bool valid() const {return w>0&&h>0&&std::isfinite(w)&&std::isfinite(h);}
 double fit() const {return valid()?std::min({1.,1920./w,1080./h}):1.;}
 void clamp(){if(!valid())return;zoom=std::clamp(zoom,fit(),2.);auto axis=[](double p,double size,double screen){return size<=screen?(screen-size)/2:std::clamp(p,screen-size,0.);};x=axis(x,w*zoom,1920);y=axis(y,h*zoom,1080);}
 void reset(double width,double height){w=width;h=height;zoom=fit();x=(1920-w*zoom)/2;y=(1080-h*zoom)/2;clamp();}
 void replace(double width,double height){if(!valid()||zoom<=fit()+1e-6){reset(width,height);return;}double u=(960-x)/(w*zoom),v=(540-y)/(h*zoom);w=width;h=height;zoom=std::clamp(zoom,fit(),2.);x=960-u*w*zoom;y=540-v*h*zoom;clamp();}
 void pinch(double factor,double fx,double fy){if(!valid()||!std::isfinite(factor)||factor<=0||!std::isfinite(fx)||!std::isfinite(fy))return;double z=std::clamp(zoom*factor,fit(),2.);x=fx-(fx-x)*z/zoom;y=fy-(fy-y)*z/zoom;zoom=z;clamp();}
 void drag(double dx,double dy){if(!valid()||!std::isfinite(dx)||!std::isfinite(dy))return;x+=dx;y+=dy;clamp();}
 bool zoomed() const {return valid()&&zoom>fit()+1e-6;}
 CanvasRect rect() const {return {x,y,w*zoom,h*zoom};}
 // Crop only the visible area; never submit geometry beyond the game canvas.
 bool visible(CanvasRect &dst,CanvasRect &src) const {if(!valid())return false;auto r=rect();double l=std::max(0.,r.x),t=std::max(0.,r.y),rr=std::min(1920.,r.x+r.w),bb=std::min(1080.,r.y+r.h);if(rr<=l||bb<=t)return false;dst={l,t,rr-l,bb-t};src={std::clamp((l-r.x)/zoom,0.,w),std::clamp((t-r.y)/zoom,0.,h),(rr-l)/zoom,(bb-t)/zoom};src.w=std::min(src.w,w-src.x);src.h=std::min(src.h,h-src.y);return src.w>0&&src.h>0;}
};
inline std::array<CanvasRect,4> cgLetterbox(CanvasRect r){return {{{0,0,1920,r.y},{0,r.y+r.h,1920,1080-r.y-r.h},{0,r.y,r.x,r.h},{r.x+r.w,r.y,1920-r.x-r.w,r.h}}};}
inline constexpr double cgEnterSeconds=1./(.7*.03*60.),cgCrossSeconds=1./(.7*.05*60.);
inline constexpr double cgExitSeconds=cgEnterSeconds; // reverse fade is a port policy, not PC evidence
inline double cgFade(double elapsed,double duration){return std::isfinite(elapsed)&&duration>0?std::clamp(elapsed/duration,0.,1.):0.;}
inline double cgExitAlpha(double elapsed){return 1.-cgFade(elapsed,cgExitSeconds);}
enum class CGDragAction{None,Next,Previous,Back};
inline CGDragAction cgDragAction(double x,double y){if(!std::isfinite(x)||!std::isfinite(y))return CGDragAction::None;if(std::abs(y)>std::abs(x)&&y>100)return CGDragAction::Back;if(std::abs(x)>100&&std::abs(x)>std::abs(y))return x<0?CGDragAction::Next:CGDragAction::Previous;return CGDragAction::None;}
}
