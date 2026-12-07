#include "PCMenuMotion.h"
#include <cassert>
#include <iostream>
using namespace woh_ios;
int main(){
 assert(pcMenuEntryMs==300&&pcButtonDelayMs==100&&pcButtonStepMs==15&&pcButtonDurationMs==125);
 assert(pcMenuPanel(-10).alpha==0&&pcMenuPanel(150).alpha==.5&&pcMenuPanel(300).alpha==1);
 assert(pcMenuTitle(0).offsetX==-100&&pcMenuTitle(150).offsetX==-25&&pcMenuTitle(300).offsetX==0);
 for(int i=0;i<5;i++){
  double delay=100+15*i;
  auto a=pcMenuButtonMotion(delay,i),b=pcMenuButtonMotion(delay+62.5,i),c=pcMenuButtonMotion(delay+125,i);
  assert(a.alpha==0&&a.offsetX==0&&b.alpha==.25&&b.offsetX==0&&c.alpha==1&&c.offsetX==0);
  double alpha=0;
  for(int ms=0;ms<=300;ms++){auto m=pcMenuButtonMotion(ms,i);assert(m.alpha>=alpha&&m.alpha<=1&&m.offsetX==0);alpha=m.alpha;}
 }
 assert(pcMenuButtonMotion(300,5).alpha==1&&pcMenuButtonMotion(150,5).offsetX==0);
 assert(pcMenuButtonMotion(500,6).alpha==0);
 assert(!menuInputReady(299.9)&&menuInputReady(300)&&!menuInputReady(NAN));
 assert(portPageMotion(0,1).offsetX==32&&portPageMotion(90,-1).offsetX==-8&&portPageMotion(180,1).alpha==1);
 assert(portExitTime(300,0)==300&&portExitTime(300,150)==150&&portExitTime(300,300)==0);
 assert(motionProgress(NAN,300)==0&&motionProgress(100,0)==0);
 int col=0;for(auto state:{PCMenuState::Pressed,PCMenuState::Focused,PCMenuState::Normal,PCMenuState::Disabled}){for(auto b:pcMenuButtons){auto r=pcMenuCrop(b,state);assert(r.x==430*col&&pcMenuCropFits(r,1748,948));}col++;}
 assert(pcMenuRect(*pcMenuButton("title")).y==529&&pcMenuRect(*pcMenuButton("bookmark")).y==419);
 std::cout<<"PC menu timing, stagger, easing, reverse endpoints, page motion, input gate and 24 atlas state crops passed\n";
}
