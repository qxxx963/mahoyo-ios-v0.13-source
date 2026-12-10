#include "FramePipeline.h"
#include <cassert>
#include <iostream>
using namespace woh_ios::frame_pipeline;
int main(){
 for(unsigned f=0;f<128;++f) assert(eligible(f&1,f&2,f&4,f&8,f&16,f&32,f&64)==(f==127));
 unsigned checked=0;
 for(unsigned mask=0;mask<256;++mask){Batch b;for(unsigned i=0;i<8;++i){bool allowed=(mask>>i)&1;if(b.canSubmit(allowed)){auto slot=b.submit();assert(slot>=1&&slot<=2);assert(b.pending<=2);}if((i%3)==2&&b.busy()){if(b.complete((b.completedMask&1)?2:1))b.reset();}assert(b.pending<=b.submitted&&b.submitted<=2);++checked;}while(b.busy()){if(b.complete((b.completedMask&1)?2:1))b.reset();}assert(b.canSubmit(false));}
 Batch b;assert(b.submit()==1);assert(!b.canSubmit(false));assert(b.canSubmit(true));assert(b.submit()==2);assert(!b.canSubmit(true));assert(!b.complete(1));assert(!b.canSubmit(true));assert(b.complete(2));b.reset();assert(b.canSubmit(false));
 for(unsigned first:{1u,2u}){Batch pair;pair.submit();pair.submit();assert(pair.latest(2)&&!pair.latest(1));assert(!pair.complete(first));assert(!pair.complete(first));assert(pair.pending==1);assert(pair.complete(3-first));assert(!pair.busy());pair.reset();assert(pair.canSubmit(false));}
 std::cout<<"PASS: 128 eligibility combinations, "<<checked<<" scheduling steps and two-frame drain checks\n";
}
