#include "ReadingPanel.h"
#include <cassert>
#include <iostream>
using namespace woh_ios::reading_panel;
int main(){int n=0;for(unsigned i=0;i<8;++i){for(int s=0;s<5;++s){auto r=crop(i,State(s));assert(r.x>=0&&r.y>=0&&r.x+r.w<=1872&&r.y+r.h<=340);++n;}auto r=button(i,1);assert(hit(r.x+r.w/2,r.y+r.h/2,1)==int(i));assert(hit(r.x+r.w/2,r.y+r.h/2,.99)==-1);assert(overlayFocus(i,State::FlaggedFocus)==(i!=2));}assert(hit(-1,30,1)==-1);assert(hit(1920,30,1)==-1);assert(hit(100,200,1)==-1);assert(crop(8,State::Normal).w==0);assert(slideY(0)<-103&&slideY(1)==0);for(int i=1;i<=100;++i)assert(slideY(i/100.)>=slideY((i-1)/100.));assert(pcSlideMs==333&&pcSlideOffsetY==-100&&barHeight==104);assert(animationSeconds(false)==.333&&animationSeconds(true)==0);for(int i=0;i<8;++i)assert(acceptsAction(i&1,i&2,i&4)==(i==5));std::cout<<"PASS: PC 333ms reading motion and eight action gates;  "<<n<<" state crops, eight hit targets, slide and input boundaries\n";}
