#include "InputRegionFrontend.h"
#include "ToolsDrawer.h"
#include "MenuInteraction.h"
#include "../runtime/input_region.h"
#include <cassert>
#include <iostream>
int main(){
 using namespace woh_ios;
 int n=0;for(int c=0;c<2;c++)for(int u=0;u<2;u++)for(int p=0;p<2;p++)for(int e=0;e<2;e++)for(int r=0;r<2;r++)for(int m=0;m<2;m++)for(int q=0;q<2;q++){
 auto expected=(!c||!u||p||e)?InputAck::None:r?(m?InputAck::Released:InputAck::None):q?InputAck::Ready:InputAck::None;
 assert(inputAck(c,u,p,e,r,m,q,1920,1080)==expected);assert(inputAck(c,u,p,e,r,m,q,0,1080)==InputAck::None);assert(inputAck(c,u,p,e,r,m,q,32769,1080)==InputAck::None);++n;}
 for(int a=0;a<2;a++)for(int e=0;e<2;e++)for(int p=0;p<2;p++)assert(inputCaptures(a,e,p)==bool(a||e||p));
 mahoyo::input_region::Controller region;assert(region.begin120());assert(region.readyPending());auto gen=region.generation(),req=region.request();assert(!region.ready(gen,req+1));assert(region.ready(gen,req));region.request122(true,128);region.commit();auto trigger=region.trigger(),epoch=region.epoch();assert(region.pointer(gen,trigger,epoch,true,true,0));for(int t=17;t<3000;t+=17)region.sample(t,true);assert(!region.jumpQueued());region.sample(3000,true);region.sample(3017,true);assert(region.jumpQueued()&&region.jumpTarget()==128);region.jumped();assert(!region.matches(gen,trigger,epoch));
 for(double fraction:{-1.,0.,.25,.5,1.,2.})for(double height:{0.,56.,200.,400.}){double hh=std::min(56.,height);double y=dockedHandleY(12,height,hh,fraction);assert(y>=12&&y+hh<=12+height);}
 for(auto name:{"title_menu_ja.cbg","title_menu_zc.cbg","title_menu_zt.cbg","title_menu_en.cbg","title_menu_ko.cbg"})assert(mahoyo::title_frontend::isMenuAtlas(name));assert(!mahoyo::title_frontend::isMenuAtlas("extra_menu_ja.cbg"));
 std::cout<<n<<" input acknowledgement combinations, input region hold/identity, dock bounds, localized hover atlas passed\n";
}
