#include "FrontendUpdatePolicy.h"
#include <cassert>
#include <iostream>
int main(){
 for(unsigned mask=0;mask<65536;++mask){
  woh_ios::InactiveCleanup p; bool previousActive=true;
  for(unsigned i=0;i<16;++i){bool active=(mask>>i)&1; assert(p.shouldClean(active)==(!active&&previousActive)); previousActive=active;}
  p.reset();assert(p.shouldClean(false));assert(!p.shouldClean(false));
 }
 woh_ios::FrontendTiming t;assert(t.average()==0);assert(!t.add(-1));assert(!t.add(NAN));assert(!t.add(INFINITY));assert(t.count==0);
 assert(t.add(1));assert(t.add(1000./60.));assert(t.add(50));assert(!t.add(0));assert(!t.add(50));
 assert(t.count==5&&t.over16==3&&t.over50==2&&t.peak==50);assert(std::abs(t.average()-(101.+1000./60.)/5.)<1e-9);
 t={};assert(t.count==0&&t.peak==0&&t.average()==0);
 std::cout<<"65536 panel state sequences passed\n";
}
