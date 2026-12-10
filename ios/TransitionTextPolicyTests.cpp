#include "TransitionTextPolicy.h"
#include <cassert>
#include <iostream>
#include <limits>
using namespace woh_ios::transition_text;
int main(){
 unsigned n=0;
 for(unsigned bits=0;bits<64;++bits)for(double mode:{-1.,0.,1.,2.,.5,std::numeric_limits<double>::quiet_NaN()}){
  bool enabled=bits&1,fault=bits&2,old=bits&4,tr=bits&8,nested=bits&16,match=bits&32;
  bool expected=(!old&&!tr)||(enabled&&!fault&&tr&&match&&((old&&mode==0&&!nested)||(!old&&(mode==0||mode==1))));
  assert(allowed(enabled,fault,old,tr,mode,nested,match)==expected);++n;
 }
 for(unsigned frame=0;frame<40;++frame)for(unsigned alpha=0;alpha<256;++alpha){
  assert(cursorFrame(true,frame)==0&&cursorAlpha8(true,alpha)==255);
  assert(cursorFrame(false,frame)==frame&&cursorAlpha8(false,alpha)==alpha);n+=2;
 }
 std::cout<<n<<" transition eligibility and frozen cursor cases passed\n";
}
