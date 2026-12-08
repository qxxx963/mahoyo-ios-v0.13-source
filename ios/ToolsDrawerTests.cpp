#include "ToolsDrawer.h"
#include <cassert>
#include <iostream>
int main(){using namespace woh_ios;
 for(int t=0;t<2;++t)for(int p=0;p<2;++p)for(int b=0;b<2;++b)for(int d=0;d<2;++d)assert(toolsMayOpen(t,p,b,d)==((t||p)&&!b&&!d));
 int n=0;for(double w:{240.,320.,375.,568.,667.,780.,844.,1024.,1366.})for(double h:{160.,240.,320.,375.,414.,768.,1024.}){auto g=toolsGeometry(47,12,w,h);assert(g.x>=47&&g.y>=12&&g.x+g.width<=47+w&&g.y+g.height<=12+h);assert(g.handleX>=47&&g.handleY>=12&&g.handleX+g.handleW<=47+w&&g.handleY+g.handleH<=12+h);assert(g.width<=300&&g.height<=440&&g.handleW==44&&g.handleH==56);++n;}
 std::cout<<"16 modal availability combinations, "<<n<<" safe-area drawer/handle layouts passed\n";
}
