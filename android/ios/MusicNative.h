// PC Steam unpacked EXE: 56 records at RVA 0x57f620, 56 bytes each.
// Draw routine RVA 0x10df70; anchors extracted from float constants.
#pragma once
#include "GameCanvas.h"
#include <array>
namespace woh_ios {
struct MusicNativeRow {int bgm,atlas,x,y,titleX,titleY,titleW,composerY;};
inline constexpr std::array<MusicNativeRow,56> musicNativeRows{{
 {2,0,0,0,0,0,608,168},
 {3,0,0,72,0,70,608,168},
 {4,0,0,144,0,140,608,168},
 {5,0,0,216,0,210,608,168},
 {6,0,0,288,0,280,608,168},
 {7,0,0,360,0,350,608,168},
 {8,0,0,432,0,420,608,168},
 {9,0,0,504,0,490,608,168},
 {10,0,0,576,0,560,608,168},
 {11,0,0,648,0,630,608,168},
 {12,0,0,720,0,700,608,168},
 {13,0,0,792,0,770,608,168},
 {14,0,0,864,0,840,608,168},
 {15,0,0,936,0,910,608,168},
 {16,0,528,0,0,980,608,168},
 {17,0,528,72,608,0,608,168},
 {18,0,528,144,608,70,954,168},
 {19,0,528,216,608,140,954,168},
 {20,0,528,288,608,210,954,168},
 {45,1,528,432,608,350,608,168},
 {21,0,528,432,608,350,608,56},
 {22,0,528,504,608,420,608,56},
 {23,0,528,576,608,490,608,56},
 {24,0,528,648,608,560,608,56},
 {25,1,0,0,0,0,608,56},
 {26,1,0,72,0,70,608,0},
 {27,1,0,144,0,140,608,0},
 {28,1,0,216,0,210,608,0},
 {29,1,0,288,0,280,608,0},
 {30,1,0,360,0,350,608,0},
 {31,1,0,432,0,420,608,0},
 {32,1,0,504,0,490,608,0},
 {33,1,0,576,0,560,608,112},
 {34,1,0,648,0,630,608,112},
 {35,1,0,720,0,700,608,112},
 {36,1,0,792,0,770,608,112},
 {37,1,0,864,0,840,608,112},
 {38,1,0,936,0,910,608,0},
 {39,1,528,0,0,980,608,0},
 {40,1,528,72,608,0,608,112},
 {41,1,528,144,608,70,608,56},
 {42,1,528,216,608,140,608,56},
 {43,1,528,288,608,210,608,0},
 {44,1,528,360,608,280,608,168},
 {46,1,528,504,608,420,608,168},
 {47,1,528,576,608,490,608,168},
 {48,1,528,648,608,560,608,168},
 {49,2,0,0,0,0,608,168},
 {51,2,0,72,0,70,608,168},
 {50,2,0,144,0,140,608,168},
 {59,2,0,216,0,210,608,168},
 {60,2,0,288,0,280,608,168},
 {61,2,0,360,0,350,608,168},
 {62,2,0,432,0,420,608,168},
 {63,2,0,504,0,490,608,168},
 {65,2,0,576,0,560,608,168},
}};
inline constexpr bool musicNativeValid(int row){return row>=0&&row<int(musicNativeRows.size());}
inline CanvasRect musicNativeTitleCrop(int row){if(!musicNativeValid(row))return {};auto r=musicNativeRows[row];return {double(r.titleX),double(r.titleY),double(r.titleW),70};}
inline CanvasRect musicNativeComposerCrop(int row){if(!musicNativeValid(row))return {};return {0,double(musicNativeRows[row].composerY),500,56};}
inline CanvasRect musicNativeTitleRect(int row){auto r=musicNativeTitleCrop(row);return {952,972,r.w,r.h};}
inline CanvasRect musicNativeComposerRect(){return {832,932,500,56};}
inline CanvasRect musicNativeTrackCrop(int row){if(!musicNativeValid(row))return {};auto r=musicNativeRows[row];return {double(r.x),double(r.y),528,72};}
inline int musicNativeTrackWidth(int p){return p==2?536:(p==0||p==1?1072:0);}
inline int musicNativeTrackHeight(int p){return p==2?656:(p==0||p==1?1024:0);}
inline int musicNativeTitleWidth(int page){return page==0?1584:page==1?1224:page==2?616:0;}
inline int musicNativeTitleHeight(int page){return page==0||page==1?1072:page==2?638:0;}
inline int musicNativeTrackState(bool playing,bool pressed){return (playing?2:0)+(pressed?1:0);}
inline CanvasRect musicGuideRect(){return {0,0,1920,40};}
// Touch adaptation, kept above the page-arrow region.
inline CanvasRect musicBackRect(){return {1818,0,102,38};}
}
