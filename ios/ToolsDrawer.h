#pragma once
#include <algorithm>
namespace woh_ios {
// UIKit points, independent from the immutable 1920x1080 game canvas.
struct ToolsGeometry {double x,y,width,height,handleX,handleY,handleW,handleH;};
inline ToolsGeometry toolsGeometry(double x,double y,double w,double h){
 w=std::max(0.,w);h=std::max(0.,h);
 double margin=std::min(8.,std::min(w,h)/4),pw=std::min(300.,std::max(0.,w-2*margin)),ph=std::min(440.,std::max(0.,h-2*margin));
 double hw=std::min(44.,w),hh=std::min(80.,h);
 return {x+w-margin-pw,y+(h-ph)/2,pw,ph,x+w-hw,y+(h-hh)/2,hw,hh};
}
// Visible pill inside the transparent button, inset from the right safe edge.
struct ToolsHandlePill {double x,y,width,height;};
inline ToolsHandlePill toolsHandlePill(double w,double h,double safeRight){
 w=std::max(0.,w);h=std::max(0.,h);
 double right=std::max(0.,w-std::max(0.,safeRight));
 double gap=std::min(2.,right),pw=std::min(6.,right-gap),ph=std::min(64.,h);
 return {right-gap-pw,(h-ph)/2,pw,ph};
}
// Dock to the physical right edge, but keep vertical movement inside safe bounds.
inline double dockedHandleY(double y,double h,double hh,double fraction){return y+std::max(0.,h-hh)*std::clamp(fraction,0.,1.);}
inline constexpr bool toolsMayOpen(bool title,bool play,bool busy,bool drawer){return (title||play)&&!busy&&!drawer;}
}
