#include "PerformanceHUDPolicy.h"
#include <cstdlib>
#include <iostream>
using namespace woh_ios;
int main(){
 unsigned n=0;
 auto check=[&](bool ok){++n;if(!ok){std::cerr<<"failed check "<<n<<'\n';std::exit(1);}};
 for(int i=0;i<32;++i){bool e=i&1,s=i&2,v=i&4,b=i&8,p=i&16;bool expected=e&&s&&v&&!b&&!p;check(performanceHUDVisible(e,s,v,b,p)==expected);for(int m=0;m<4;++m)check(performanceHUDInteractive(expected,m&1,m&2)==(expected&&m==0));}
 check(performanceRate(60,2)==30);check(performanceRate(3,0)==0);check(performanceRate(-1,1)==0);check(performanceRate(2,1)==2);check(gpuTimeShare(.2,1)==20);check(gpuTimeShare(2,1)==100);check(gpuTimeShare(0,1)==0);
 ImageLookupTotals totals;check(totals.count()==0&&totals.cachePercent()==0&&totals.warmRescuePercent()==0);
 totals.normal=10;totals.warm=3;totals.cold=1;totals.produced=5;check(totals.count()==14&&totals.warmRescuePercent()==75);check(std::abs(totals.cachePercent()-100.*13/14)<1e-9);
 DynamicCadence d;d.record(0,1);d.record(1,0);d.record(1,NAN);check(d.completed==0);
 d.record(1,1);d.record(1,1.02);d.record(1,1.08);d.record(1,1.04);check(d.completed==3&&d.intervals==2&&d.over33==1&&d.over50==1);check(std::abs(d.fps()-25)<1e-8&&std::abs(d.peakSeconds-.06)<1e-8);
 d.record(3,100);d.record(2,99);check(d.completed==4&&d.intervals==2);d.record(3,100.02);check(d.intervals==3&&std::abs(d.fps()-30)<1e-8); // idle gap excluded
 std::cout<<n<<" checks passed\n";
}
