#pragma once
#include "GameCanvas.h"
#include <array>
#include <string_view>
namespace woh_ios {
// Recovered from Steam 1.1 PC menu initialization (RVA 0xcf80f..0xd1179 (supplied unpacked EXE)).
// Source rows from 0x57e4d0, message IDs from 0x20e140. Coordinates use
// PC sprite draw anchors (1496,144+110*i) and the (215,55) sprite origin.
// The bookmark row is a port extension using original art; it is wired to an independent portable checkpoint, not the recovered PC save format.
// Archive/Exit are intentionally not exposed: the iOS runtime
// does not implement the former and applications should not terminate themselves.
struct PCMenuButton {std::string_view key; int message,sourceY,height,centerY;};
inline constexpr std::array<PCMenuButton,6> pcMenuButtons{{
 {"save",0,0,110,144}, {"load",1,110,110,254}, {"settings",2,220,110,364},
 {"bookmark",-1,330,110,474}, {"title",5,550,110,584}, {"close",6,660,148,884}
}};
inline constexpr int pcMenuWidth=430,pcMenuPressedX=0,pcMenuFocusX=430,pcMenuNormalX=860,pcMenuDisabledX=1290;
enum class PCMenuState {Pressed,Focused,Normal,Disabled};
inline int pcMenuStateX(PCMenuState s){switch(s){case PCMenuState::Pressed:return pcMenuPressedX;case PCMenuState::Focused:return pcMenuFocusX;case PCMenuState::Disabled:return pcMenuDisabledX;default:return pcMenuNormalX;}}
inline constexpr int pcMenuWindowX=1220,pcMenuTitleX=1360,pcMenuTitleY=32;
inline CanvasRect pcMenuRect(PCMenuButton b){return {1496-215.,b.centerY-55.,double(pcMenuWidth),double(b.height)};}
inline CanvasRect pcMenuCrop(PCMenuButton b,PCMenuState state){return {double(pcMenuStateX(state)),double(b.sourceY),double(pcMenuWidth),double(b.height)};}
inline CanvasRect pcMenuCrop(PCMenuButton b,bool enabled){return pcMenuCrop(b,enabled?PCMenuState::Normal:PCMenuState::Disabled);}
inline bool pcMenuAtlasFits(int w,int h){return w>=1720&&h>=808&&w<=4096&&h<=4096;}
inline const PCMenuButton* pcMenuButton(std::string_view key){for(auto& b:pcMenuButtons)if(b.key==key)return &b;return nullptr;}
inline bool pcMenuCropFits(CanvasRect r,int w,int h){return r.x>=0&&r.y>=0&&r.w>0&&r.h>0&&r.x+r.w<=w&&r.y+r.h<=h;}
}
