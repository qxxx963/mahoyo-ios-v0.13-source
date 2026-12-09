#include "MouseMode.h"
#include "PCSystemMenu.h"
#include "PCChoiceLayout.h"
#include <cassert>
#include <iostream>
using namespace woh_ios;
int main(){int samples=0;for(auto size:{CanvasRect{0,0,844,390},CanvasRect{0,0,1024,768},CanvasRect{0,0,1920,1080},CanvasRect{0,0,390,844}}){auto r=gameCanvas(size.w,size.h);VirtualMouse m;assert(r.contains(m.screenX(r),m.screenY(r)));assert(std::abs(designX(r,m.screenX(r))-960)<1e-9);m.move(r,10,10);assert(m.x>960&&m.y>540);m.move(r,NAN,10);assert(std::isfinite(m.x)&&std::isfinite(m.y));m.move(r,-1e6,-1e6);assert(m.x==0&&m.y==0);m.move(r,1e6,1e6);assert(m.x==1919&&m.y==1079);assert(r.contains(m.screenX(r),m.screenY(r)));for(int i=0;i<1000;++i){m.move(r,(i%7-3)*100,(i%11-5)*100);assert(r.contains(m.screenX(r),m.screenY(r)));++samples;}}for(int i=0;i<16;++i)assert(mouseAvailable(i&1,i&2,i&4,i&8)==(i==3));VirtualMouse m;m.move({},5,9);assert(m.x==960&&m.y==540);PCSystemMenuInput p;std::array<bool,pcMenuButtons.size()> en{};en[0]=true;p.setEnabled(en);auto b=pcMenuRect(pcMenuButtons[0]);p.focus=p.hit(b.x+b.w/2,b.y+b.h/2);assert(p.state(0)==PCMenuState::Focused);p.begin(b.x+b.w/2,b.y+b.h/2,true);assert(p.end(b.x+b.w/2,b.y+b.h/2,true)==0);assert(p.state(1)==PCMenuState::Disabled);assert(mouseArrowOutline.front().x==0&&mouseArrowOutline.front().y==0);for(auto pt:mouseArrowOutline)assert(pt.x>=0&&pt.y>=0&&pt.x<mouseArrowExtent&&pt.y<mouseArrowExtent);
for(auto r:{CanvasRect{NAN,0,1,1},CanvasRect{0,INFINITY,1,1},CanvasRect{0,0,NAN,1},CanvasRect{0,0,1,INFINITY},CanvasRect{0,0,-1,1},CanvasRect{0,0,1,0}}){assert(!validMouseCanvas(r));VirtualMouse q;q.move(r,100,100);assert(q.x==960&&q.y==540);}
for(int bits=0;bits<16;++bits){auto expected=bits&1?MouseTarget::Scene:bits&2?MouseTarget::Menu:bits&4?MouseTarget::Choice:bits&8?MouseTarget::Tools:MouseTarget::None;assert(mouseTarget(bits&1,bits&2,bits&4,bits&8)==expected);}
for(int i=0;i<14;++i){PCChoicePress press;press.begin(i);press.cancel();assert(press.end(i)==-1);}
std::cout<<"7 cursor vertices, 6 invalid canvases, 16 adapter routes, 14 cancelled choices passed\n";std::cout<<samples<<" pointer samples, 16 mode gates, invalid input and native menu hit tests passed\n";}
