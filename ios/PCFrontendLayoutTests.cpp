#include "PCFrontendLayout.h"
#include "PCMenuLayout.h"
#include <cassert>
#include <iostream>
using namespace woh_ios;
static void fit(CanvasRect c,int w,int h){assert(pcMenuCropFits(c,w,h));}
int main(){
 for(int p=0;p<savePageCount;++p)for(int i=0;i<savePageSize;++i){assert(saveSlotAt(p,i)==p*savePageSize+i+1);auto r=saveCardRect(i);assert(r.x>=0&&r.y>=0&&r.x+r.w<=1920&&r.y+r.h<=900);for(int j=0;j<i;++j){auto q=saveCardRect(j);assert(r.y>=q.y+q.h);}}
 assert(saveSlotAt(3,2)==12&&!saveSlotAt(-1,0)&&!saveSlotAt(4,0)&&!saveSlotAt(0,3));
 for(bool state:{false,true}){fit(configRailCrop(state),896,68);fit(configKnobCrop(state),64,132);fit(saveFrameCrop(state),1560,516);fit(saveTitleCrop(state),1920,152);fit(historyVoiceCrop(state),200,128);fit(historyFrameCrop(state),1796,840);fit(configResetCrop(state),608,420);for(bool active:{false,true}){fit(saveArrowCrop(state,active),168,168);for(int p=0;p<savePageCount;++p)fit(saveNumberCrop(p,state,active),1293,264);for(int i=0;i<5;++i)fit(configTabCrop(i,state,active),1648,384);}for(int i=0;i<4;++i)fit(extraMenuCrop(i,state),1224,1104);for(int i=0;i<5;++i)fit(musicControlCrop(i,state),688,184);}
 for(int p=0;p<galleryPageCount;++p){for(int i=0;i<galleryPageSize;++i){assert(galleryIdAt(p,i)==p*20+i);auto r=galleryCardRect(i);assert(r.x>=0&&r.y>=0&&r.x+r.w<=1920&&r.y+r.h<=968);}for(bool v:{false,true})fit(galleryPageCrop(p,v),1656,234);}assert(galleryIdAt(20,19)==419&&galleryIdAt(21,0)==-1);for(bool v:{false,true})for(bool w:{false,true})fit(galleryArrowCrop(v,w),160,152);
 assert(!pcMenuCropFits(configTabCrop(5,false,false),1648,384));assert(!pcMenuCropFits(musicControlCrop(-1,false),688,184));assert(!pcMenuCropFits(saveNumberCrop(4,false,false),1293,264));assert(atlasSize(64,132,64,132)&&!atlasSize(64,131,64,132));
 assert(sliderProgress(30,0,100)==.3&&sliderProgress(-1,0,100)==0&&sliderProgress(110,0,100)==1&&sliderProgress(NAN,0,100)==0);
 for(int i=0;i<musicPageSize;++i){auto r=musicTrackRect(i);fit(r,1920,1080);assert(r.y+r.h<=895);for(int p=0;p<musicPageCount;++p)assert(musicRowAt(p,i)==p*musicPageSize+i);}assert(musicRowAt(3,13)==55&&musicRowAt(4,0)==-1&&musicRowAt(0,14)==-1);
 for(int i=0;i<archivePageSize;++i){auto r=archiveEntryRect(i);fit(r,1920,1080);assert(r.y+r.h<=975);}
 for(int i=0;i<textChoicePageSize;++i){auto r=textChoiceRect(i);fit(r,1920,1080);assert(r.y+r.h<940);}fit(historyContentRect(),1920,1080);
 for(bool a:{false,true}){fit(choiceButtonCrop(a),604,252);for(bool b:{false,true})fit(configToggleCrop(a,b),940,364);}
 std::cout<<"v0.21 paged music/Archive/choice and history canvas bounds passed\n";
 std::cout<<"12 preserved slots / 4 pages; verified atlas crop bounds, config tabs, music buttons and slider mapping passed\n";
}
