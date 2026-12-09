#pragma once
#include "GameCanvas.h"
#include "../runtime/title_frontend.h"
#include <array>
namespace woh_ios {
// Presentation-only hit test for the same six PC title rows used by runtime actions.
// A disabled row never receives hover art. No hit returns -1, not the default focus.
inline int titleHoverRow(double x,double y,const std::array<bool,6>& enabled) {
 for(int i=0;i<6;++i){auto r=mahoyo::title_frontend::button(i);if(enabled[i]&&CanvasRect{double(r.x),double(r.y),double(r.w),double(r.h)}.contains(x,y))return i;}return -1;
}
}
