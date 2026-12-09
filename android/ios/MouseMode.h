#pragma once
#include "GameCanvas.h"
#include <array>
namespace woh_ios {
// PC initializes its window with IDC_ARROW (0x7f00). This is a local vector
// approximation, not Windows bitmap data. The tip is the click hotspot.
struct MousePoint {double x,y;};
inline constexpr std::array<MousePoint,7> mouseArrowOutline{{{0,0},{0,18},{5,13},{9,22},{13,20},{9,11},{17,11}}};
inline constexpr double mouseArrowExtent=24;
inline bool validMouseCanvas(CanvasRect r){return std::isfinite(r.x)&&std::isfinite(r.y)&&std::isfinite(r.w)&&std::isfinite(r.h)&&r.w>0&&r.h>0;}
// Only explicit adapters can receive virtual clicks. A covering view is never
// bypassed to reach an underlying scene.
enum class MouseTarget {None,Scene,Menu,Choice,Tools};
inline MouseTarget mouseTarget(bool scene,bool menu,bool choice,bool tools){return scene?MouseTarget::Scene:menu?MouseTarget::Menu:choice?MouseTarget::Choice:tools?MouseTarget::Tools:MouseTarget::None;}

// Store cursor in game coordinates so resizing and safe-area changes do not move its target.
struct VirtualMouse {
 double x=960,y=540;
 void move(CanvasRect r,double dx,double dy){
  if(!validMouseCanvas(r)||!std::isfinite(dx)||!std::isfinite(dy))return;
  x=std::clamp(x+dx*1920/r.w*1.25,0.,1919.);
  y=std::clamp(y+dy*1080/r.h*1.25,0.,1079.);
 }
 double screenX(CanvasRect r) const{return r.x+x*r.w/1920.;}
 double screenY(CanvasRect r) const{return r.y+y*r.h/1080.;}
};
inline bool mouseAvailable(bool enabled,bool game,bool blocked,bool directOnly){return enabled&&game&&!blocked&&!directOnly;}
}
