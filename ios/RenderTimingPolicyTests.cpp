#include "RenderTimingPolicy.h"
#include <iostream>
#include <cstdlib>
using namespace woh_ios::render_timing;
int main(){unsigned n=0;auto check=[&](bool ok){++n;if(!ok){std::cerr<<"failed "<<n<<'\n';std::exit(1);}};
 for(int hz=-1;hz<=240;++hz)check(preferredHz(hz)==(hz<=0?60:std::min(hz,60)));
 Timing t;t.add(-1);t.add(NAN);t.add(INFINITY);check(!t.count);t.add(.001);t.add(.02);t.add(.1);check(t.count==3&&t.over16==2&&t.over50==1);check(std::abs(t.avgMs()-121./3)<1e-9&&std::abs(t.peakMs()-100)<1e-9);
 for(int hz:{30,60,120}){double deadline=0;int fired=0;for(int i=0;i<hz*10;++i){double now=1.+double(i)/hz;if(tickDue(now,deadline,16)){++fired;deadline=nextDeadline(now,16);} }check(fired==std::min(hz,60)*10);}
 check(tickDue(1.0157,1.016,16));check(!tickDue(1.015,1.016,16));check(!tickDue(1.0997,1.1,100));check(!tickDue(1,0,0));check(!tickDue(NAN,0,16));check(!tickDue(1,0,NAN));check(tickDue(10,1,16));check(nextDeadline(10,16)>10);
 for(int ms=1;ms<=1000;++ms){check(tickInterval(ms)>=.016);check(tickInterval(ms)>=ms/1000.);check(!tickDue(2,3,ms));}
 PipelineTiming p;p.display.record(1,1);p.display.record(1,1.02);p.display.record(2,100);p.display.record(2,100.02);check(p.display.intervals==2&&std::abs(p.display.fps()-50)<1e-8);check(!p.tick.completed&&!p.gpu.count);
 std::cout<<n<<" checks passed\n";
}
