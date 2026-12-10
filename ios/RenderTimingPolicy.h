#pragma once
#include "PerformanceHUDPolicy.h"
#include <algorithm>
#include <cmath>
#include <cstdint>
namespace woh_ios::render_timing {
// Times are monotonic seconds; store only finite, nonnegative samples.
struct Timing {
    uint64_t count=0,over16=0,over50=0;
    double total=0,peak=0;
    void add(double seconds) {
        if(!std::isfinite(seconds)||seconds<0)return;
        ++count;total+=seconds;peak=std::max(peak,seconds);
        over16+=seconds>1./60.;over50+=seconds>.05;
    }
    double avgMs() const {return count?1000.*total/count:0.;}
    double peakMs() const {return 1000.*peak;}
};
inline int preferredHz(int maximumHz){return maximumHz>0?std::min(maximumHz,60):60;}
inline double tickInterval(double delayMs){return std::isfinite(delayMs)&&delayMs>0?std::max(.016,delayMs/1000.):0.;}
// Permit at most 0.5 ms timestamp jitter on the 16 ms animation timer.
// Longer script/noise timers are not advanced early. Never catch up in a loop.
inline bool tickDue(double now,double deadline,double delayMs){
    if(!std::isfinite(now)||now<=0||!std::isfinite(deadline)||tickInterval(delayMs)==0)return false;
    return deadline<=0||now>=deadline||(delayMs<=16.&&deadline-now<=.0005);
}
inline double nextDeadline(double now,double delayMs){return now+tickInterval(delayMs);}
struct PipelineTiming {
    DynamicCadence display,tick,request,draw,submit,revealComplete,transitionComplete;
    Timing drawable,scene,finalPass,cpuEncode,commit,gpu,queue,callbackHop,submitToComplete;
    uint64_t requests=0,draws=0,submits=0,completed=0,errors=0,noDrawable=0,clockSkips=0;
};
}
