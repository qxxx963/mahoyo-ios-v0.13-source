#pragma once
#include <algorithm>
#include <cmath>
#include <cstdint>
namespace woh_ios {
// Lifetime per opened root; a warm hit is counted on promotion, not on every
// later render of that same texture. Misses include negative-cache lookups.
struct ImageLookupTotals {
    uint64_t normal=0,warm=0,cold=0,produced=0;
    uint64_t count() const {return normal+warm+cold;}
    double warmRescuePercent() const {return warm+cold?100.*warm/(warm+cold):0.;}
    double cachePercent() const {return count()?100.*(normal+warm)/count():0.;}
};
// Consecutive successful dynamic frame completions within the same segment.
// First frame has no interval; idle/epoch changes must break the segment.
struct DynamicCadence {
    uint64_t completed=0,intervals=0,over33=0,over50=0;
    uint64_t lastSegment=0;
    double lastTime=0,totalSeconds=0,peakSeconds=0;
    void record(uint64_t segment,double now) {
        if(!segment||!std::isfinite(now)||now<=0)return;
        if(lastSegment&&segment<lastSegment)return; // late older segment callback
        if(segment==lastSegment&&now<=lastTime)return; // stale/out-of-order completion
        ++completed;
        if(segment==lastSegment){double dt=now-lastTime;++intervals;totalSeconds+=dt;peakSeconds=std::max(peakSeconds,dt);over33+=dt>1./30.;over50+=dt>.05;}
        lastSegment=segment;lastTime=now;
    }
    double fps() const {return totalSeconds>0?intervals/totalSeconds:0.;}
};
inline bool performanceHUDVisible(bool enabled, bool hasState, bool stageVisible, bool suspended, bool presentedController) {
    return enabled && hasState && stageVisible && !suspended && !presentedController;
}
inline bool performanceHUDInteractive(bool visible, bool modal, bool capturesInput) {
    return visible && !modal && !capturesInput;
}
inline double performanceRate(double count, double seconds) {
    return seconds > 0 && std::isfinite(seconds) && std::isfinite(count) ? std::max(0.,count)/seconds : 0.;
}
inline double gpuTimeShare(double gpuSeconds, double seconds) {
    return std::min(100., 100.*performanceRate(gpuSeconds,seconds));
}
}
