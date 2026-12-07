#pragma once
#include "PCMenuLayout.h"
#include <cmath>
namespace woh_ios {
// PC menu entry call sites: d0c58..d0de4 (300ms), d0e31..d1014
// (100ms initial delay, 125ms duration, +15ms per button).
// The 1360/1460 title track pair is verified; using 1360 as resting
// anchor (right-to-left entry) remains an inference, not a PC capture.
// The runtime's native easing 3 is quadratic out. The iOS exit and page
// transitions are deliberate approximations, not recovered PC exit code.
inline constexpr double pcMenuEntryMs=300., pcButtonDelayMs=100., pcButtonStepMs=15., pcButtonDurationMs=125.;
inline constexpr double pcTitleTravel=100., portPageMs=180.;
inline double motionProgress(double ms,double duration){return std::isfinite(ms)&&duration>0?std::clamp(ms/duration,0.,1.):0.;}
inline double motionEaseOut(double t){t=std::clamp(t,0.,1.);return t*(2.-t);}
struct MenuMotion {double alpha,offsetX;};
inline MenuMotion pcMenuPanel(double ms){return {motionProgress(ms,pcMenuEntryMs),0};}
inline MenuMotion pcMenuTitle(double ms){double t=motionProgress(ms,pcMenuEntryMs);return {t,pcTitleTravel*(1-motionEaseOut(t))};}
inline MenuMotion pcMenuButtonMotion(double ms,int index){
 if(index<0||index>5)return {0,0};
 // PC d0f9d..d0faf: both X endpoints use xmm7 (1496), both Y
 // endpoints use the same per-row value. Back d1165..d1179 is also
 // stationary. Fade curve 2 is explicitly passed at d0e70; Back uses 0.
 double t=index==5?motionProgress(ms,pcMenuEntryMs):motionProgress(ms-pcButtonDelayMs-index*pcButtonStepMs,pcButtonDurationMs);
 return {index==5?t:t*t,0};
}
inline double portSmooth(double t){t=std::clamp(t,0.,1.);return t*t*(3.-2.*t);}
// Exit uses the entry tracks in reverse, with a smooth time envelope. This is
// a continuity-preserving port policy, not a recovered PC exit track.
inline double portExitTime(double start,double elapsed){return start*(1.-portSmooth(motionProgress(elapsed,start)));}
inline MenuMotion portPageMotion(double ms,int direction){double t=motionProgress(ms,portPageMs);return {portSmooth(t),32.*(direction<0?-1:1)*(1-motionEaseOut(t))};}
inline bool menuInputReady(double ms){return std::isfinite(ms)&&ms>=pcMenuEntryMs;}
}
