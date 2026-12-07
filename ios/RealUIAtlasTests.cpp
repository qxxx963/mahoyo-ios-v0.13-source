// Optional host test against a user's local original data00000.hfa. No game art shipped.
#include "PackedAssets.h"
#include "PCFrontendLayout.h"
#include "PCMenuLayout.h"
#include "WikFrontend.h"
#include <iostream>
#include <stdexcept>
#include <vector>
#include <string>
using namespace woh_ios;
static size_t images=0,crops=0;
static void check(PackedAssets& assets,const std::string& name,int w,int h,const std::vector<CanvasRect>& rectangles={}){
 auto img=assets.image(name); if(img.width!=w||img.height!=h||img.rgba.size()!=size_t(w)*h*4)throw std::runtime_error("Unexpected decoded dimensions: "+name);
 ++images;
 for(auto r:rectangles){if(!pcMenuCropFits(r,w,h))throw std::runtime_error("Invalid crop: "+name);size_t opaque=0;for(int y=int(r.y);y<int(r.y+r.h);++y)for(int x=int(r.x);x<int(r.x+r.w);++x)if(img.rgba[(size_t(y)*w+x)*4+3]>0)++opaque;if(!opaque)throw std::runtime_error("Empty crop: "+name);++crops;}
 std::cout<<name<<" "<<w<<"x"<<h<<" crops="<<rectangles.size()<<" OK\n";
}
int main(int argc,char**argv){if(argc!=2){std::cerr<<"Usage: real-ui-tests DIRECTORY_CONTAINING_HFA\n";return 2;}try{
 PackedAssets a(argv[1]);
 check(a,"btn_base3.cbg",604,252,{choiceButtonCrop(false),choiceButtonCrop(true)});check(a,"menu_window.cbg",700,1080);check(a,"conf_frame.cbg",1820,936);check(a,"conf_sbar.cbg",896,68,{configRailCrop(false),configRailCrop(true)});check(a,"conf_sbtn.cbg",64,132,{configKnobCrop(false),configKnobCrop(true)});check(a,"save_win.cbg",1560,516,{saveFrameCrop(false),saveFrameCrop(true)});check(a,"back_win.cbg",1796,840,{historyFrameCrop(false),historyFrameCrop(true)});check(a,"voice_icon.cbg",200,128,{historyVoiceCrop(false),historyVoiceCrop(true)});check(a,"bg_save.cbg",1920,1080);check(a,"bg_load.cbg",1920,1080);check(a,"bg_backlog.cbg",1920,1080);
 std::vector<CanvasRect> arrows;for(bool next:{false,true})for(bool active:{false,true})arrows.push_back(saveArrowCrop(next,active));check(a,"save_page_win.cbg",168,168,arrows);
 std::vector<CanvasRect> cgArrows;for(bool n:{false,true})for(bool h:{false,true})cgArrows.push_back(galleryArrowCrop(n,h));check(a,"cg_page_win.cbg",160,152,cgArrows);check(a,"cg_cursol.cbg",336,189);
 for(const char* lang:{"zc","zt","ja","en"}){std::string l=lang;std::vector<CanvasRect> menu,tab,numbers,extra,music;
  for(auto b:pcMenuButtons)for(auto state:{PCMenuState::Normal,PCMenuState::Disabled,PCMenuState::Focused,PCMenuState::Pressed})menu.push_back(pcMenuCrop(b,state));
  for(int i=0;i<5;++i)for(int state=0;state<3;++state)tab.push_back(configTabCrop(i,state==1,state==2));
  for(int i=0;i<savePageCount;++i)for(int state=0;state<3;++state)numbers.push_back(saveNumberCrop(i,state==1,state==2));
  for(int i=0;i<4;++i)for(bool state:{false,true})extra.push_back(extraMenuCrop(i,state));
  for(int i=0;i<5;++i)for(bool state:{false,true})music.push_back(musicControlCrop(i,state));
  check(a,"btn_base2_"+l+".cbg",940,364,{configToggleCrop(false,false),configToggleCrop(false,true),configToggleCrop(true,false),configToggleCrop(true,true)});check(a,"menu_btn_"+l+".cbg",1748,948,menu);check(a,"midasi_system_"+l+".cbg",560,104);check(a,"conf_title_"+l+".cbg",600,88);check(a,"btn_base0_"+l+".cbg",1648,384,tab);check(a,"btn_default_"+l+".cbg",608,420,{configResetCrop(false),configResetCrop(true)});check(a,"title_"+l+".cbg",1920,152,{saveTitleCrop(false),saveTitleCrop(true)});check(a,"save_page_btn_"+l+".cbg",1293,264,numbers);check(a,"back_title_"+l+".cbg",1920,76);check(a,"extra_menu_"+l+".cbg",1224,1104,extra);check(a,"mu_btn_"+l+".cbg",688,184,music);std::vector<CanvasRect> cgPages;for(int p=0;p<galleryPageCount;++p)for(bool current:{false,true})cgPages.push_back(galleryPageCrop(p,current));check(a,"cg_page_btn_"+l+".cbg",1656,234,cgPages);check(a,"cg_title_"+l+".cbg",600,88);check(a,"cg_nodata_"+l+".cbg",360,216);
 }
 for(auto key:teatimeKeys)for(bool white:{false,true})for(const char* lang:{"zc","zt","ja","en"}){auto name=teatimeAsset(key,white);name.replace(name.size()-6,2,lang);std::vector<CanvasRect> states;for(int i=0;i<4;++i)states.push_back(teatimeButtonCrop(i));check(a,name,440,457,states);}
 constexpr int wikW[]={358,225,363,500,440,397,264,316,423,281,333,298,320,391};constexpr int wikH[]={1061,1006,1194,1160,1256,1170,1031,909,1346,1100,1123,1213,1068,1038};
 for(int i=0;i<14;++i)for(bool mono:{false,true})check(a,wikImageName(i,mono),wikW[i],wikH[i],{{0,0,double(wikW[i]),double(wikH[i])}});
 std::cout<<"PASS: "<<images<<" actual decoded images; "<<crops<<" nonempty bounded crops\n";
 }catch(const std::exception&e){std::cerr<<e.what()<<'\n';return 1;}}
