// SPDX-License-Identifier: MPL-2.0
// Adapted from AuroraWright/knife, knife/src/ui/witch/{conf,cg,sound,backlog,menu,save,title}.rs.
// Source archive commit af4559300e35cb2502f87cc9e918edec7d2d151b.
// https://github.com/AuroraWright/knife ; licenses/knife-MPL-2.0.txt
// Switch-derived anchors converted from 640x448 to 1920x1080. PC-specific atlas/layout differences retained.
#pragma once
#include "GameCanvas.h"
#include <array>
#include <string_view>
namespace woh_ios {
inline constexpr double knifeX(double x){return x*3.;}
inline constexpr double knifeY(double y){return y*1080./448.;}
inline constexpr CanvasRect knifeConfigFrame(){return {51,128,1820,936};}
inline CanvasRect knifeConfigTab(int i){constexpr double x[]={49.,157.67,266.33,375.,483.67};return i>=0&&i<5?CanvasRect{knifeX(x[i]),knifeY(31.525925),326,90}:CanvasRect{};}
inline CanvasRect knifeConfigAudioRow(int i){return i>=0&&i<5?CanvasRect{knifeX(250.66667),knifeY(84.62222+36.5037*i)-42,1084,80}:CanvasRect{};}
inline CanvasRect knifeVoicePortrait(int i){return i>=0&&i<15?CanvasRect{8.+160*(i%5),8.+160*(i/5),152,152}:CanvasRect{};}
inline CanvasRect knifeVoiceCard(int i){return i>=0&&i<15?CanvasRect{knifeX(38.666668+190.66667*(i%3)),knifeY(76.32592+53.09629*(i/3)),530,120}:CanvasRect{};}
inline CanvasRect knifeGalleryCard(int i){return i>=0&&i<20?CanvasRect{knifeX(std::floor((i%5)*122.67+18.667)),knifeY((i/5)*87.111+47.289),344,197}:CanvasRect{};}
// Switch sound mode uses 3x7; Steam 1.1's actual atlas contains up to 24 positions.
// Keep its cell ids and adapt the 3-column arrangement to eight rows, without changing the runtime row ids.
inline constexpr int pcMusicPageCount=3,pcMusicPageSize=24;
inline int pcMusicCell(int cropX,int cropY){if((cropX!=0&&cropX!=528)||cropY<0||cropY%72||cropY>936)return -1;int c=cropX/528*14+cropY/72;return c<pcMusicPageSize?c:-1;}
inline CanvasRect knifeMusicCard(int i){return i>=0&&i<pcMusicPageSize?CanvasRect{128.+(i%3)*580.,132.+(i/3)*92.,528.,72.}:CanvasRect{};}
// Switch backlog uses 20 frames of fade at 60 Hz; menu exit is 12 frames.
inline constexpr double knifeBacklogMs=20.*1000./60.,knifeMenuFadeMs=12.*1000./60.,knifeScreenFadeMs=1000./(60.*.024);
inline double knifeScreenDuration(std::string_view style,bool exiting){if(style=="history")return knifeBacklogMs;if(style=="save"||style=="load"||style=="settings"||style=="gallery"||style=="music")return knifeScreenFadeMs;if(style=="pcSystem"&&exiting)return knifeMenuFadeMs;return 300.;}
inline double knifeHistorySlide(double alpha){double t=1.-std::clamp(alpha,0.,1.);return -900.*t*t;}
inline double knifeHistoryKnob(int entries){return entries>0?std::clamp(1244.8/entries,8.,322.):322.;}
// Source-derived visual step for a card's entering animation. Use existing page clock and PC count.
inline double knifeSlotAlpha(double a){return std::floor(std::clamp(a,0.,1.)*255.)/255.;}
inline double knifeCardAlpha(double progress,int i,int count){if(i<0||i>=count||count<=0)return 0.;double a=std::clamp(progress,0.,1.);double phase=std::clamp((2.-double(i)/std::max(1,count-1))*a,0.,1.);double r=1.-phase;return 1.-r*r;}
}
