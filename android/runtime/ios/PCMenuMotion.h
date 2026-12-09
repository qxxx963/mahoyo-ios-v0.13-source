#pragma once
#include "PCMenuLayout.h"
#include <cmath>
namespace woh_ios {
// PC menu entry call sites: d0c5e..d0ea0 (300ms), d0eb1..d1094
// (100ms initial delay, 125ms duration, +15ms per button).
// Track-to-sprite mapping, relative travel and opacity are port inferences.
// The runtime's native easing 3 is quadratic out. The iOS exit and page
// transitions are deliberate approximations, not recovered PC exit code.
inline constexpr double pcMenuEntryMs=300., pcButtonDelayMs=100., pcButtonStepMs=15., pcButtonDurationMs=125.;
inline constexpr double pcButtonTravel=200., pcTitleTravel=100., portPageMs=180.;
inline double motionProgress(double ms,double duration){return std::isfinite(ms)&&duration>0?std::clamp(ms/duration,0.,1.):0.;}
inline double motionEaseOut(double t){t=std::clamp(t,0.,1.);return t*(2.-t);}
struct MenuMotion {double alpha,offsetX;};
inline MenuMotion pcMenuPanel(double ms){return {motionProgress(ms,pcMenuEntryMs),0};}
inline MenuMotion pcMenuTitle(double ms){double t=motionProgress(ms,pcMenuEntryMs);return {t,-pcTitleTravel*(1-motionEaseOut(t))};}
inline MenuMotion pcMenuButtonMotion(double ms,int index){
 if(index<0||index>5)return {0,0};
 // Back has its own 300ms track in the PC initialization.
 double t=index==5?motionProgress(ms,pcMenuEntryMs):motionProgress(ms-pcButtonDelayMs-index*pcButtonStepMs,pcButtonDurationMs);
 return {t,-pcButtonTravel*(1-motionEaseOut(t))};
}
inline MenuMotion portPageMotion(double ms,int direction){double t=motionProgress(ms,portPageMs);return {t,32.*(direction<0?-1:1)*(1-motionEaseOut(t))};}
inline bool menuInputReady(double ms){return std::isfinite(ms)&&ms>=pcMenuEntryMs;}
}
