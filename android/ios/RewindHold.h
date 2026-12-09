#pragma once
#include <cmath>
namespace woh_ios {
// Main-thread scheduler for the port's transactional reading rewind. These
// timings are UX choices, NOT the PC engine's signed control-value units.
class RewindHold {
    bool armed_=false, started_=false, pending_=false;
    double due_=0;
public:
    static constexpr double holdSeconds=.35, repeatSeconds=.30;
    bool active() const {return armed_;}
    bool started() const {return started_;}
    bool pending() const {return pending_;}
    bool arm(double now,bool eligible) {
        if(!eligible||armed_||pending_||!std::isfinite(now))return false;
        armed_=true;started_=false;due_=now+holdSeconds;return true;
    }
    // A release inside before the first request is a normal single tap.
    bool release(bool inside) {bool tap=inside&&armed_&&!started_;cancel();return tap;}
    // Never clear pending here: a released touch cannot overlap its worker.
    void cancel() {armed_=false;started_=false;due_=0;}
    bool take(double now,bool eligible) {
        if(!armed_||pending_)return false;
        if(!eligible||!std::isfinite(now)){cancel();return false;}
        if(now<due_)return false;
        started_=true;pending_=true;return true;
    }
    void complete(double now,bool success) {
        if(!pending_)return;
        pending_=false;
        if(!success||!armed_||!std::isfinite(now)){cancel();return;}
        due_=now+repeatSeconds;
    }
};
}
