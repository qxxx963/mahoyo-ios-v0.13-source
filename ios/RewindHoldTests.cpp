#include "RewindHold.h"
#include <iostream>
#include <cstdlib>
#include <limits>
using woh_ios::RewindHold;
static unsigned checks=0;
static void check(bool yes){++checks;if(!yes){std::cerr<<"FAIL check "<<checks<<'\n';std::exit(1);}}
int main(){
 RewindHold r;
 check(!r.arm(0,false));check(!r.arm(std::numeric_limits<double>::quiet_NaN(),true));
 check(r.arm(0,true));check(!r.arm(0,true));check(!r.take(.349,true));check(r.release(true));check(!r.active());check(!r.take(100,true));
 check(r.arm(1,true));check(!r.release(false));check(!r.take(2,true));
 check(r.arm(2,true));check(r.take(2.36,true));check(r.pending()&&r.started());check(!r.take(999,true));check(!r.release(true));check(!r.arm(3,true));r.complete(3,true);check(!r.active()&&!r.pending());check(!r.take(4,true));
 check(r.arm(4,true));check(r.take(4.36,true));r.complete(10,true);check(r.active());check(!r.take(10.299,true));check(r.take(10.301,true));r.complete(11,true);check(!r.take(11.301,false));check(!r.active());
 check(r.arm(12,true));check(r.take(12.36,true));r.complete(13,false);check(!r.active()&&!r.pending());check(!r.take(14,true));
 // Simulate background, drag exit, overlay dismissal, repeated completions,
 // and thousands of rapid tick events while a worker is outstanding.
 for(int i=0;i<1000;++i){double t=20.+i*4;check(r.arm(t,true));check(r.take(t+.36,true));for(int j=0;j<10;++j)check(!r.take(t+.4+j*.1,true));r.cancel();check(!r.arm(t+2,true));r.complete(t+2,true);r.complete(t+2,true);check(!r.active()&&!r.pending());check(!r.take(t+3,true));}
 std::cout<<"PASS: "<<checks<<" hold scheduling, serial worker, release, failure, eligibility and cancellation checks\n";
}
