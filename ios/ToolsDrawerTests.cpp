#include "ToolsDrawer.h"
#include <cassert>
#include <iostream>
int main(){using namespace woh_ios;
 for(int t=0;t<2;++t)for(int p=0;p<2;++p)for(int b=0;b<2;++b)for(int d=0;d<2;++d)assert(toolsMayOpen(t,p,b,d)==((t||p)&&!b&&!d));
 int n=0;for(double w:{240.,320.,375.,568.,667.,780.,844.,1024.,1366.})for(double h:{160.,240.,320.,375.,414.,768.,1024.}){auto g=toolsGeometry(47,12,w,h);assert(g.x>=47&&g.y>=12&&g.x+g.width<=47+w&&g.y+g.height<=12+h);assert(g.handleX>=47&&g.handleY>=12&&g.handleX+g.handleW<=47+w&&g.handleY+g.handleH<=12+h);assert(g.width<=300&&g.height<=440&&g.handleW==44&&g.handleH==80);++n;}
 int pills=0;for(double inset:{0.,21.,44.,59.})for(double h:{0.,20.,56.,80.,100.}){double w=std::max(44.,inset+28.);auto p=toolsHandlePill(w,h,inset);assert(p.x>=0&&p.y>=0&&p.x+p.width<=w-inset&&p.y+p.height<=h);assert(p.width==6&&p.height==std::min(64.,h));assert(w-inset-p.x-p.width==2);++pills;}
 std::cout<<"16 modal availability combinations, "<<n<<" safe-area drawer/handle layouts passed; "<<pills<<" pill layouts passed\n";
}
