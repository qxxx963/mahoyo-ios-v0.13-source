#include "PCSystemMenu.h"
#include "MetalGeometry.h"
#include "MenuPause.h"
#include <cassert>
#include <iostream>
using namespace woh_ios;
int main(){
 MenuTransition m;PCSystemMenuInput in;
 in.setEnabled({true,true,true,false,true,true});
 m.enter(false);assert(m.phase==MenuPhase::Entering&&!m.acceptsInput());
 auto initial=pcSystemFrame(m,in,560,104);for(auto s:initial.sprites)assert(s.alpha==0);
 in.begin(1300,100,m.acceptsInput());assert(in.tracking==-1);
 m.advance(150);auto half=pcSystemFrame(m,in,560,104);assert(half.sprites[0].alpha==.21&&half.sprites[2].dst.x==1335);
 assert(half.sprites[3].alpha>.159&&half.sprites[3].alpha<.161);assert(half.sprites[3].dst.x==pcMenuRect(pcMenuButtons[0]).x);assert(half.sprites[7].alpha==0);
 m.advance(100);assert(m.ms==150);m.advance(NAN);assert(m.ms==150);m.advance(300);assert(m.acceptsInput());
 for(int i=0;i<6;i++){
  auto r=pcMenuRect(pcMenuButtons[i]);auto fit=gameCanvas(1792,828);
  double x=designX(fit,fit.x+(r.x+10)*fit.w/1920),y=designY(fit,fit.y+(r.y+10)*fit.h/1080);
  assert(in.hit(x,y)==(i==3?-1:i));
  in.begin(x,y,true);assert(in.state(i)==(i==3?PCMenuState::Disabled:PCMenuState::Pressed));
  auto f=pcSystemFrame(m,in,560,104);assert(f.sprites[3+i].src.x==(i==3?1290:0));
  in.move(1300,100,true);if(i!=0&&i!=3)assert(in.state(0)==PCMenuState::Focused);
  assert(in.end(-1,100,true)==-1);assert(in.tracking==-1&&in.focus==-1);
  in.begin(x,y,true);assert(in.end(x,y,true)==(i==3?-1:i));assert(in.end(x,y,true)==-1);
 }
 in.begin(1300,100,true);in.setEnabled({false,true,true,false,true,true});assert(in.tracking==-1&&in.end(1300,100,true)==-1);
 auto f=pcSystemFrame(m,in,560,104);assert(f.sprites[0].art==PCMenuArt::Dim&&f.sprites[1].art==PCMenuArt::Window&&f.sprites[2].art==PCMenuArt::Title);
 for(int i=3;i<9;i++){auto s=f.sprites[i];assert(s.alpha==1&&pcMenuCropFits(s.src,1748,948));auto uv=pcMenuUV(s.src,1748,948,false),b=pcMenuUV(s.src,1748,948,true);assert(b[0]>uv[0]&&b[1]>uv[1]&&b[2]<uv[2]&&b[3]<uv[3]);auto q=quad(s.dst.x,s.dst.y,s.dst.w,s.dst.h,0,.5,.5,uv[0],uv[1],uv[2],uv[3]);assert(q[0].u==uv[0]&&q[3].v==uv[3]);}
 assert(validPCMenuArt(700,1080,560,104,1748,948));assert(!validPCMenuArt(699,1080,560,104,1748,948));assert(!validPCMenuArt(700,1080,560,102,1748,948));assert(!validPCMenuArt(700,1080,560,104,1748,947));
 m.exit(false);assert(!m.acceptsInput());m.advance(150);assert(m.ms==150);m.advance(300);assert(m.phase==MenuPhase::Closed&&m.ms==0);
 m.enter(false);m.advance(70);m.exit(false);m.advance(69);assert(m.ms>0&&m.ms<1);m.advance(70);assert(m.phase==MenuPhase::Closed);
 // Every interrupted entrance starts its exit at the identical visual state.
 for(int start=1;start<=300;start++){m.enter(false);m.advance(start);auto before=pcSystemFrame(m,in,560,104);m.exit(false);m.advance(0);auto after=pcSystemFrame(m,in,560,104);for(size_t i=0;i<before.sprites.size();++i){assert(before.sprites[i].alpha==after.sprites[i].alpha);assert(before.sprites[i].dst.x==after.sprites[i].dst.x);}double prev=m.ms;for(int t=1;t<=start;t++){m.advance(t);assert(m.ms<=prev&&m.ms>=0);prev=m.ms;}assert(m.phase==MenuPhase::Closed);}
 m.enter(true);assert(m.acceptsInput());m.exit(true);assert(m.phase==MenuPhase::Closed);
 // Modal ownership: entering/leaving a child must not resume the parent.
 for(int flags=0;flags<16;++flags)assert(gamePaused(flags&1,flags&2,flags&4,flags&8)==(flags!=0));
 assert(gamePaused(false,true,false,false));
 assert(gamePaused(false,true,true,false));
 assert(gamePaused(false,true,false,false));
 assert(!gamePaused(false,false,false,false));
 assert(gamePaused(true,false,false,false));
 assert(gamePaused(false,false,false,true));
 std::cout<<"16 modal pause combinations and parent/child pause ownership passed\n";
 std::cout<<"PC system menu state machine, interruption, disabled input, 9 ordered GPU sprites, atlas UV isolation, 16:9 input and reduced motion passed\n";
}
