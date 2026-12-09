#pragma once
#include "PCMenuMotion.h"
#include <array>
#include <cmath>
namespace woh_ios {
// Portable UI state. Entry timing/anchors are recovered; exit and dimming are
// still port approximations. Touch events are supplied in PC design coordinates.
enum class MenuPhase { Closed, Entering, Open, Exiting };
struct MenuTransition {
 MenuPhase phase=MenuPhase::Open;
 double ms=pcMenuEntryMs, start=pcMenuEntryMs;
 void enter(bool reduce){phase=reduce?MenuPhase::Open:MenuPhase::Entering;ms=reduce?pcMenuEntryMs:0.;start=ms;}
 void exit(bool reduce){start=ms;phase=reduce||ms<=0?MenuPhase::Closed:MenuPhase::Exiting;if(phase==MenuPhase::Closed)ms=0;}
 void advance(double elapsed){if(!std::isfinite(elapsed))return;elapsed=std::max(0.,elapsed);
  if(phase==MenuPhase::Entering){ms=std::max(ms,std::min(elapsed,pcMenuEntryMs));if(menuInputReady(ms))phase=MenuPhase::Open;}
  else if(phase==MenuPhase::Exiting){ms=std::min(ms,portExitTime(start,elapsed));if(ms<=0)phase=MenuPhase::Closed;}}
 // Separate directional PC title/Extra timings. Keep the existing normalized
 // 0..300 state for input/ownership; do not time-warp the PC row tracks.
 bool extraReturning() const {return phase==MenuPhase::Exiting&&start>=pcMenuEntryMs;}
 double extraElapsed() const {return extraReturning()?(1.-ms/pcMenuEntryMs)*pcExtraReturnMs:ms/pcMenuEntryMs*pcExtraEnterMs;}
 void advanceExtra(double elapsed){if(!std::isfinite(elapsed))return;elapsed=std::max(0.,elapsed);
  if(phase==MenuPhase::Entering)advance(elapsed*pcMenuEntryMs/pcExtraEnterMs);
  else if(extraReturning()){ms=std::min(ms,pcMenuEntryMs*(1.-motionProgress(elapsed,pcExtraReturnMs)));if(ms<=0)phase=MenuPhase::Closed;}
  else if(phase==MenuPhase::Exiting)advance(elapsed*pcMenuEntryMs/pcExtraEnterMs);
 }
 bool acceptsInput() const {return phase==MenuPhase::Open;}
 bool moving() const {return phase==MenuPhase::Entering||phase==MenuPhase::Exiting;}
};
struct PCSystemMenuInput {
 std::array<bool,pcMenuButtons.size()> enabled{};
 int tracking=-1,focus=-1;
 void cancel(){tracking=focus=-1;}
 void setEnabled(const std::array<bool,pcMenuButtons.size()>& e){enabled=e;if(tracking>=0&&!enabled[tracking])cancel();if(focus>=0&&!enabled[focus])focus=-1;}
 int hit(double x,double y) const {for(int i=0;i<(int)pcMenuButtons.size();++i)if(enabled[i]&&pcMenuRect(pcMenuButtons[i]).contains(x,y))return i;return -1;}
 void begin(double x,double y,bool ready){cancel();if(ready)tracking=focus=hit(x,y);}
 void move(double x,double y,bool ready){if(!ready){cancel();return;}if(tracking>=0)focus=hit(x,y);}
 int end(double x,double y,bool ready){int result=ready&&tracking>=0&&hit(x,y)==tracking?tracking:-1;cancel();return result;}
 PCMenuState state(int i) const {return i<0||i>=(int)enabled.size()||!enabled[i]?PCMenuState::Disabled:tracking==i&&focus==i?PCMenuState::Pressed:focus==i?PCMenuState::Focused:PCMenuState::Normal;}
};
enum class PCMenuArt { Dim, Window, Title, Buttons };
struct PCMenuSprite {PCMenuArt art;CanvasRect dst,src;double alpha;};
struct PCMenuFrame {std::array<PCMenuSprite,3+pcMenuButtons.size()> sprites{};};
inline bool validPCMenuArt(int ww,int wh,int tw,int th,int aw,int ah){return ww==700&&wh==1080&&tw>0&&tw<=560&&th==104&&aw==1748&&ah==948;}
inline PCMenuFrame pcSystemFrame(const MenuTransition& motion,const PCSystemMenuInput& input,int titleW,int titleH){
 PCMenuFrame out;auto p=pcMenuPanel(motion.ms),h=pcMenuTitle(motion.ms);
 out.sprites[0]={PCMenuArt::Dim,{0,0,1920,1080},{0,0,1,1},.42*p.alpha};
 out.sprites[1]={PCMenuArt::Window,{pcMenuWindowX,0,700,1080},{0,0,700,1080},p.alpha};
 out.sprites[2]={PCMenuArt::Title,{pcMenuTitleX+h.offsetX,pcMenuTitleY,double(titleW),double(titleH)},{0,0,double(titleW),double(titleH)},h.alpha};
 for(int i=0;i<(int)pcMenuButtons.size();++i){auto b=pcMenuButtons[i];auto m=pcMenuButtonMotion(motion.ms,i);auto r=pcMenuRect(b);r.x+=m.offsetX;out.sprites[3+i]={PCMenuArt::Buttons,r,pcMenuCrop(b,input.state(i)),m.alpha};}
 return out;
}
// Clamp bilinear taps within the selected atlas cell, without shrinking geometry.
inline std::array<float,4> pcMenuUV(CanvasRect r,int w,int h,bool clampCenters){double d=clampCenters?.5:0.;return {float((r.x+d)/w),float((r.y+d)/h),float((r.x+r.w-d)/w),float((r.y+r.h-d)/h)};}
}
