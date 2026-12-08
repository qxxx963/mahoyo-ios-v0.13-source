#include "PCSystemMenu.h"
#include "PCExtraScreenMotion.h"
#include "PCSaveMotion.h"
#include <cassert>
#include <iostream>
using namespace woh_ios;
int main(){
 assert(pcMenuEntryMs==300&&pcButtonDelayMs==100&&pcButtonStepMs==15&&pcButtonDurationMs==125);
 assert(pcMenuPanel(-10).alpha==0&&pcMenuPanel(150).alpha==.5&&pcMenuPanel(300).alpha==1);
 assert(pcMenuTitle(0).offsetX==100&&pcMenuTitle(150).offsetX==25&&pcMenuTitle(300).offsetX==0);
 for(int i=0;i<5;i++){
  double delay=100+15*i;
  auto a=pcMenuButtonMotion(delay,i),b=pcMenuButtonMotion(delay+62.5,i),c=pcMenuButtonMotion(delay+125,i);
  assert(a.alpha==0&&a.offsetX==0&&b.alpha==.25&&b.offsetX==0&&c.alpha==1&&c.offsetX==0);
  double alpha=0;
  for(int ms=0;ms<=300;ms++){auto m=pcMenuButtonMotion(ms,i);assert(m.alpha>=alpha&&m.alpha<=1&&m.offsetX==0);alpha=m.alpha;}
 }
 assert(pcMenuButtonMotion(300,5).alpha==1&&pcMenuButtonMotion(150,5).offsetX==0);
 assert(pcMenuButtonMotion(500,6).alpha==0);
 // PC title -> Extra and Extra -> title use distinct tracks.
 assert(pcExtraTransitionDuration(false)==875&&pcExtraTransitionDuration(true)==1025);
 for(bool back:{false,true}){
  const int outCount=back?4:6,inCount=back?6:4;
  for(int i=0;i<outCount;++i){const double delay=(outCount-1-i)*(back?75.:50.);assert(pcExtraRowMotion(delay,back,!back,i).alpha==1);assert(pcExtraRowMotion(delay+125,back,!back,i).alpha==.5);assert(pcExtraRowMotion(delay+250,back,!back,i).alpha==0);assert(pcExtraRowMotion(175,back,!back,i).offsetY==10);}
  for(int i=0;i<inCount;++i){const double delay=400+75*i;assert(pcExtraRowMotion(delay,back,back,i).alpha==0);assert(pcExtraRowMotion(delay+125,back,back,i).alpha==.5);assert(pcExtraRowMotion(delay+250,back,back,i).alpha==1);assert(pcExtraRowMotion(175,back,back,i).offsetY==0);}
  for(bool title:{false,true})for(int row=0;row<(title?6:4);++row){double last=title!=back?1:0;for(int ms=0;ms<=pcExtraTransitionDuration(back);++ms){auto m=pcExtraRowMotion(ms,back,title,row);assert(m.alpha>=0&&m.alpha<=1&&m.offsetY>=0&&m.offsetY<=20);assert(title!=back?m.alpha<=last:m.alpha>=last);last=m.alpha;}assert(last==(title!=back?0:1));}
 }
 MenuTransition m;m.enter(false);m.advanceExtra(874);assert(!m.acceptsInput());m.advanceExtra(875);assert(m.acceptsInput()&&m.extraElapsed()==875);m.exit(false);assert(m.extraReturning()&&m.extraElapsed()==0);m.advanceExtra(1024);assert(m.moving()&&!m.acceptsInput());m.advanceExtra(1025);assert(m.phase==MenuPhase::Closed);
 m.enter(true);assert(m.acceptsInput());m.exit(true);assert(m.phase==MenuPhase::Closed);
 m.enter(false);m.advanceExtra(250);double before=m.extraElapsed();m.exit(false);assert(!m.extraReturning()&&m.extraElapsed()==before);m.advanceExtra(875);assert(m.phase==MenuPhase::Closed);
 assert(!menuInputReady(299.9)&&menuInputReady(300)&&!menuInputReady(NAN));
 assert(portPageMotion(0,1).offsetX==32&&portPageMotion(90,-1).offsetX==-8&&portPageMotion(180,1).alpha==1);
 assert(portExitTime(300,0)==300&&portExitTime(300,150)==150&&portExitTime(300,300)==0);
 assert(motionProgress(NAN,300)==0&&motionProgress(100,0)==0);
 int col=0;for(auto state:{PCMenuState::Pressed,PCMenuState::Focused,PCMenuState::Normal,PCMenuState::Disabled}){for(auto b:pcMenuButtons){auto r=pcMenuCrop(b,state);assert(r.x==430*col&&pcMenuCropFits(r,1748,948));}col++;}
 assert(pcMenuRect(*pcMenuButton("title")).y==529&&pcMenuRect(*pcMenuButton("bookmark")).y==419);
 // The recorded scene curtain is separate from the title row tracks.
 assert(extraScreenFadeMs(ExtraScreen::Title,false)==1000&&extraScreenFadeMs(ExtraScreen::Title,true)==1000);
 assert(extraScreenFadeMs(ExtraScreen::Archive,false)==800&&extraScreenFadeMs(ExtraScreen::Archive,true)==800);
 assert(extraScreenFadeMs(ExtraScreen::Music,false)==700&&extraScreenFadeMs(ExtraScreen::Music,true)==1000);
 assert(extraScreenBlack(ExtraScreen::Title,false,500)==.5&&extraScreenBlack(ExtraScreen::Archive,true,400)==.5);
 assert(extraScreenBlack(ExtraScreen::Music,true,500)==.75&&extraScreenBlack(ExtraScreen::Music,false,350)==.75);
 for(auto screen:{ExtraScreen::Title,ExtraScreen::Archive,ExtraScreen::Music,ExtraScreen::Gallery})for(bool entering:{false,true}){
  const double dur=extraScreenFadeMs(screen,entering);double last=entering?1.:0.;
  assert(extraScreenBlack(screen,entering,-1)==last);
  for(int ms=0;ms<=dur;ms++){double a=extraScreenBlack(screen,entering,ms);assert(a>=0&&a<=1);assert(entering?a<=last:a>=last);last=a;}
  assert(last==(entering?0.:1.)&&extraScreenBlack(screen,entering,dur+100)==last);
 }
 assert(!extraBlackCanReveal(99,true)&&extraBlackCanReveal(100,true));
 assert(!extraBlackCanReveal(4999,false)&&extraBlackCanReveal(5000,false)&&!extraBlackCanReveal(NAN,true));
 for(int i=0;i<20;i++){
  assert(galleryCardVisibility(0,i,true,true)==0&&galleryCardVisibility(400,i,true,true)==1);
  assert(galleryCardVisibility(0,i,false,true)==1&&galleryCardVisibility(400,i,false,true)==0);
  assert(gallerySceneCardVisibility(0,i,true)==0&&gallerySceneCardVisibility(1000,i,true)==1);
  assert(gallerySceneCardVisibility(0,i,false)==1&&gallerySceneCardVisibility(1000,i,false)==0);
  for(int t=1;t<=400;++t){assert(galleryCardVisibility(t,i,true,true)>=galleryCardVisibility(t-1,i,true,true));assert(galleryCardVisibility(t,i,false,true)<=galleryCardVisibility(t-1,i,false,true));}
 }
 assert(gallerySceneCardVisibility(340,19,true)==1&&gallerySceneCardVisibility(865,19,false)==0);
 assert(settingsVisibility(.5,false)==.75&&settingsVisibility(.5,true)==.75);
 assert(galleryCardVisibility(100,0,true,true)>galleryCardVisibility(100,19,true,true));
 assert(extraScreenFadeMs(ExtraScreen::Gameplay,true)==800);
 for(bool opening:{false,true}){auto a=archiveChapterMotion(0,opening),b=archiveChapterMotion(1050,opening);assert(a.panel==(opening?0:1)&&b.panel==(opening?1:0));assert(a.shade==(opening?0:.22)&&b.shade==(opening?.22:0));for(int t=1;t<=1050;++t){auto x=archiveChapterMotion(t-1,opening),y=archiveChapterMotion(t,opening);assert(y.shade>=0&&y.shade<=.22&&y.panel>=0&&y.panel<=1);assert(opening?(x.shade<=y.shade&&x.panel<=y.panel):(x.shade>=y.shade&&x.panel>=y.panel));}}
 assert(archiveChapterMotion(750,true).panel==0&&archiveChapterMotion(900,true).panel==.5&&archiveChapterMotion(1050,true).panel==1);
 for(int i=0;i<20;++i){double delay=12.*pcSaveEntryOrder[i];auto a=pcSaveEnterCard(delay,i),b=pcSaveEnterCard(delay+175,i),c=pcSaveEnterCard(delay+350,i);assert(a.alpha==0&&a.dy==-1450&&b.alpha==.75&&b.dy==-362.5&&c.alpha==1&&c.dy==0);assert(pcSaveEnterCard(pcSaveEntryMs,i).alpha==1);for(int dir:{-1,1}){auto o=pcSavePageCard(0,i,dir,false),n=pcSavePageCard(0,i,dir,true),end=pcSavePageCard(pcSavePageHalfMs,i,dir,true);assert(o.alpha==1&&o.dx==0&&n.alpha==0&&n.dx==dir*400&&end.alpha==1&&end.dx==0);assert(pcSavePageCard(pcSavePageHalfMs,i,dir,false).alpha==0);for(int t=1;t<=pcSavePageHalfMs;++t){assert(pcSavePageCard(t,i,dir,false).alpha<=pcSavePageCard(t-1,i,dir,false).alpha);assert(pcSavePageCard(t,i,dir,true).alpha>=pcSavePageCard(t-1,i,dir,true).alpha);}}}
 assert(pcSaveEnterCard(0,-1).alpha==0&&pcSavePageCard(0,20,1,true).alpha==0);
 std::cout<<"PC save entry permutation, directional page tracks and endpoints passed\n";
 std::cout<<"Archive shelf and chapter layer timing passed\n";
 std::cout<<"Gallery stagger, old/new page boundaries and settings curve passed\n";
 std::cout<<"Recorded whole-screen fade curves, endpoint monotonicity, asset hold and watchdog passed\n";
 std::cout<<"PC menu timing, stagger, easing, PC title/Extra direction tracks, reverse endpoints, page motion, input gate and 24 atlas state crops passed\n";
}
