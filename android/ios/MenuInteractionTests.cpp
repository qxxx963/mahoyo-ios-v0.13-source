#include "MenuInteraction.h"
#include "PCSystemMenu.h"
#include "PCFrontendLayout.h"
#include <cassert>
#include <iostream>
#include <limits>
int main(){
 using namespace woh_ios;unsigned samples=0;
 for(unsigned mask=0;mask<64;++mask){std::array<bool,6> enabled{};for(int i=0;i<6;++i)enabled[i]=mask&(1u<<i);
 for(int i=0;i<6;++i){auto r=mahoyo::title_frontend::button(i);int expected=enabled[i]?i:-1;
 assert(titleHoverRow(r.x,r.y,enabled)==expected);assert(titleHoverRow(r.x+r.w-0.01,r.y+r.h-0.01,enabled)==expected);assert(titleHoverRow(r.x+r.w,r.y,enabled)==-1);assert(titleHoverRow(r.x,r.y+r.h,enabled)==-1);samples+=4;}
 assert(titleHoverRow(-1,0,enabled)==-1);assert(titleHoverRow(NAN,0,enabled)==-1);assert(titleHoverRow(INFINITY,0,enabled)==-1);}
 PCSystemMenuInput input;input.setEnabled({true,true,true,true,true,true});auto r=pcMenuRect(pcMenuButtons[0]);input.begin(r.x+1,r.y+1,true);input.cancel();assert(input.end(r.x+1,r.y+1,true)==-1);input.begin(r.x+1,r.y+1,true);input.setEnabled({false,true,true,true,true,true});assert(input.end(r.x+1,r.y+1,true)==-1);
 assert(teatimeStateRow(false,false,true,true)==1);assert(teatimeStateRow(false,true,true,true)==0);assert(teatimeStateRow(false,true,false,true)==3);
 std::cout<<"PASS: "<<samples<<" title hover boundary samples, disabled/cancelled PC action, tea focus/pressed priority\n";
}
