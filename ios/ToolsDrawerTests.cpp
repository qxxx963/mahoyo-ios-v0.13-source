#include "ToolsDrawer.h"
#include <cassert>
#include <iostream>
int main(){using namespace woh_ios;
 for(int t=0;t<2;++t)for(int p=0;p<2;++p)for(int b=0;b<2;++b)for(int d=0;d<2;++d)assert(toolsMayOpen(t,p,b,d)==((t||p)&&!b&&!d));
 for(int a=0;a<2;++a)for(int i=0;i<2;++i)for(int g=0;g<2;++g)assert(toolsLongPressAllowed(a,i,g)==(a&&!i&&g));
 assert(toolsLongPressSeconds==.55&&toolsLongPressMovement==10.);
 int n=0;for(double w:{240.,320.,375.,568.,667.,780.,844.,1024.,1366.})for(double h:{160.,240.,320.,375.,414.,768.,1024.}){auto g=toolsGeometry(47,12,w,h);assert(g.x>=47&&g.y>=12&&g.x+g.width<=47+w&&g.y+g.height<=12+h);assert(g.handleX>=47&&g.handleY>=12&&g.handleX+g.handleW<=47+w&&g.handleY+g.handleH<=12+h);assert(g.width<=300&&g.height<=440&&g.handleW==44&&g.handleH==80);++n;}
 int pills=0;for(double inset:{0.,21.,44.,59.})for(double h:{0.,20.,56.,80.,100.}){double w=std::max(44.,inset+28.);auto p=toolsHandlePill(w,h,inset);assert(p.x>=0&&p.y>=0&&p.x+p.width<=w-inset&&p.y+p.height<=h);assert(p.width==6&&p.height==std::min(64.,h));assert(w-inset-p.x-p.width==2);++pills;}
 int drag=0;for(double f:{-1.,0.,.5,1.,2.})for(double d:{-1000.,-20.,0.,20.,1000.})for(double travel:{0.,100.,500.}){double next=drawerDrag(f,d,travel);assert(next>=0&&next<=1);double x=drawerOrigin(10,300+travel,300,next);assert(x>=10&&x<=10+travel);++drag;}
 std::cout<<"8 long-press policy cases; "<<drag<<" drag cases; "<<"16 modal availability combinations, "<<n<<" safe-area drawer/handle layouts passed; "<<pills<<" pill layouts passed\n";
}
