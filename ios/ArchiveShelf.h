// SPDX-License-Identifier: MPL-2.0
// Layout math adapted from AuroraWright/knife archive.rs, commit af4559300e35cb2502f87cc9e918edec7d2d151b.
#pragma once
#include "GameCanvas.h"
#include "ArchiveKnifeGeometry.h"
#include <string>
namespace woh_ios {
inline bool archiveGroupValid(int g){return g>=0&&g<int(archiveBooks.size());}
inline std::string archiveBookAsset(int g){if(!archiveGroupValid(g))return {};int n=archiveBooks[g].number;return "archive_bookbutton"+std::string(n<10?"0":"")+std::to_string(n)+".cbg";}
inline std::string archiveGapAsset(int n){return "archive_bookshadow"+std::string(n<10?"0":"")+std::to_string(n)+".cbg";}
inline CanvasRect archiveBookRect(int g){if(!archiveGroupValid(g))return {};auto b=archiveBooks[g];return {double(b.x),double(b.y),double(b.cropW),double(b.cropH)};}
inline CanvasRect archiveBookHit(int g,bool neighbor=true){if(!archiveGroupValid(g))return {};auto b=archiveBooks[g];return {double(b.x),double(b.y),3.*(neighbor?b.narrowW:b.hitW),1080.*b.hitH/448};}
inline int archiveBookState(bool unlocked,bool pressed,bool selected){return !unlocked?3:pressed?2:selected?1:0;}
inline CanvasRect archiveBookCrop(int g,int state){if(!archiveGroupValid(g)||state<0||state>3)return {};auto b=archiveBooks[g];return {double(b.cropX+state*b.stride),double(b.cropY),double(b.cropW),double(b.cropH)};}
inline CanvasRect archiveBackCrop(bool pressed){return {pressed?584.:0.,0,292,104};}
inline CanvasRect archiveActionCrop(bool enabled,bool pressed){return {double((!enabled?3:pressed?2:0)*168+16),16,153,56};}
// Keep PC-specific Back/title locations; knife's Switch button guide differs.
inline CanvasRect archiveBackRect(){return {0,960,292,104};}
inline CanvasRect archiveTitleRect(){return {0,48,400,108};}
inline double archivePanelOffset(int g){return g>=9?-414.:0.;}
inline CanvasRect archiveWindowRect(int g){return {550,510+archivePanelOffset(g),1296,480};}
inline constexpr int archiveGroupPageSize=4;
inline CanvasRect archiveChapterRect(int row,int g){if(row<0||row>=4)return {};return {618,685.+row*60+archivePanelOffset(g),764,59};}
inline CanvasRect archiveChapterText(CanvasRect r){return {r.x+61,r.y+7,r.w-70,44};}
inline CanvasRect archiveUnreadRect(CanvasRect r){return {r.x+11,r.y+5,45,48};}
inline CanvasRect archiveSelectionCrop(bool pressed){return {16,pressed?16.:88.,764,59};}
inline CanvasRect archiveSliderCrop(bool enabled){return {enabled?1.:97.,1,26,1};}
inline int archiveVisibleExtent(int extent,int index,bool unlocked){return unlocked?std::max(extent,index+1):extent;}
inline int archivePages(int count){return std::max(1,count-3);}
inline int archiveClampPage(int count,int page){return std::clamp(page,0,archivePages(count)-1);}
inline CanvasRect archiveSliderRect(int page,int count,int g){int max=archivePages(count)-1;double h=230.*std::min(1.,4./std::max(1,count));double t=max?double(archiveClampPage(count,page))/max:0;return {1401,689+archivePanelOffset(g)+(230-h)*t,26,h};}
inline CanvasRect archiveScrollTrack(int g){return {1401,689+archivePanelOffset(g),27,230};}
inline int archiveScrollAt(int count,int g,double y){auto r=archiveScrollTrack(g);double t=std::clamp((y-r.y)/r.h,0.,1.);return archiveClampPage(count,int(std::ceil(t*archivePages(count)))-1);}
inline CanvasRect archiveWindowPreview(int g){return {1449,639+archivePanelOffset(g),360,202};}
inline CanvasRect archiveHeaderRect(int g){return {588,527+archivePanelOffset(g),244,60};}
inline CanvasRect archiveReadRect(int g,bool back){return {back?1646.:1451.,872+archivePanelOffset(g),153,56};}
}
