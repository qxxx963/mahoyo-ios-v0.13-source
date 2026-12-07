#pragma once
#include "GameCanvas.h"
#include <array>
#include <string>
#include <algorithm>
namespace woh_ios {
// HFA cell dimensions measured from real art; group order follows the PC
// resource table (01, 03..21). Positions reconstructed from the supplied
// PC screenshot, NOT extracted from a verified executable position table.
struct ArchiveBook { int number,x,y,w,h; };
inline constexpr std::array<ArchiveBook,20> archiveBooks{{
 {1,82,117,378,416},{3,383,153,298,384},{4,628,186,178,352},
 {5,774,148,98,392},{6,848,181,202,352},{7,1024,148,122,392},
 {8,1106,148,136,392},{9,1164,128,380,432},{10,1455,143,368,400},
 {11,89,610,388,440},{12,383,603,170,440},{13,462,592,360,464},
 {14,789,649,76,400},{15,837,610,300,432},{16,1093,608,278,432},
 {17,1297,595,268,448},{18,1463,610,174,432},{19,1534,638,146,400},
 {20,1570,633,164,408},{21,1614,582,220,464}
}};
inline bool archiveGroupValid(int g){return g>=0&&g<int(archiveBooks.size());}
inline std::string archiveBookAsset(int g){if(!archiveGroupValid(g))return {};int n=archiveBooks[g].number;return "archive_bookbutton"+std::string(n<10?"0":"")+std::to_string(n)+".cbg";}
inline CanvasRect archiveBookRect(int g){if(!archiveGroupValid(g))return {};auto b=archiveBooks[g];return {double(b.x),double(b.y),double(b.w),double(b.h)};}
// The books on the right expose left-facing side panels. Draw those from
// right to left, then the left-facing shelf from left to right; visible spines
// are hit tested independently of the overlapping side/reflection artwork.
inline constexpr std::array<int,20> archiveDrawOrder{{8,7,0,1,2,3,4,5,6,19,18,17,16,15,9,10,11,12,13,14}};
inline constexpr std::array<int,20> archiveSpineX{{89,386,613,779,861,1039,1136,1231,1537,102,391,488,794,845,1121,1369,1563,1634,1683,1734}};
inline CanvasRect archiveBookHit(int g){if(!archiveGroupValid(g))return {};auto b=archiveBookRect(g);double x=archiveSpineX[g],end=(g==8||g==19)?1834.:double(archiveSpineX[g+1]);return {x,b.y+16,end-x,b.h-24};}
// Four horizontal states are verified visually: regular, lit, bright, grey.
inline int archiveBookState(bool unlocked,bool pressed,bool selected){return !unlocked?3:pressed?2:selected?1:0;}
inline CanvasRect archiveBookCrop(int g,int state){if(!archiveGroupValid(g)||state<0||state>3)return {};auto b=archiveBooks[g];return {double(state*b.w),0,double(b.w),double(b.h)};}
inline CanvasRect archiveBackCrop(bool pressed){return {pressed?584.:0.,0,292,104};}
inline CanvasRect archiveActionCrop(bool enabled,bool pressed){return {double((!enabled?3:pressed?2:0)*172),0,172,88};}
inline CanvasRect archiveBackRect(){return {0,960,292,104};}
inline CanvasRect archiveTitleRect(){return {0,48,400,108};}
inline CanvasRect archiveWindowRect(){return {312,300,1296,480};}
inline constexpr int archiveGroupPageSize=4;
inline CanvasRect archiveChapterRect(int row){if(row<0||row>=archiveGroupPageSize)return {};return {385,478.+row*56,744,54};}
inline CanvasRect archiveWindowPreview(){return {1211,428,350,197};}
}
