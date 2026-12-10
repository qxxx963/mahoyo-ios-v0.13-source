#include "FrontendUpdatePolicy.h"
#include <cassert>
#include <iostream>
int main(){
 for(unsigned mask=0;mask<65536;++mask){
  woh_ios::InactiveCleanup p; bool previousActive=true;
  for(unsigned i=0;i<16;++i){bool active=(mask>>i)&1; assert(p.shouldClean(active)==(!active&&previousActive)); previousActive=active;}
  p.reset();assert(p.shouldClean(false));assert(!p.shouldClean(false));
 }
 std::cout<<"65536 panel state sequences passed\n";
}
