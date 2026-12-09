#include "PerformanceHUDPolicy.h"
#include <cstdlib>
#include <iostream>
using namespace woh_ios;
int main(){
 unsigned n=0;
 auto check=[&](bool ok){++n;if(!ok){std::cerr<<"failed check "<<n<<'\n';std::exit(1);}};
 for(int i=0;i<32;++i){bool e=i&1,s=i&2,v=i&4,b=i&8,p=i&16;bool expected=e&&s&&v&&!b&&!p;check(performanceHUDVisible(e,s,v,b,p)==expected);for(int m=0;m<4;++m)check(performanceHUDInteractive(expected,m&1,m&2)==(expected&&m==0));}
 check(performanceRate(60,2)==30);check(performanceRate(3,0)==0);check(performanceRate(-1,1)==0);check(performanceRate(2,1)==2);check(gpuTimeShare(.2,1)==20);check(gpuTimeShare(2,1)==100);check(gpuTimeShare(0,1)==0);
 std::cout<<n<<" checks passed\n";
}
