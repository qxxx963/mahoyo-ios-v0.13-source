#pragma once
#include <cstdint>
namespace woh_ios::frame_pipeline {
// A batch contains one ordinary submission, optionally followed by one
// eligible overlap. Never reuse a slot until both completion handlers drain.
struct Batch {
 unsigned submitted=0, pending=0, completedMask=0;
 bool canSubmit(bool eligible) const {return submitted==0||(submitted==1&&pending==1&&eligible);}
 unsigned submit(){++submitted;++pending;return submitted;}
 bool latest(unsigned slot) const{return slot!=0&&slot==submitted;}
 bool complete(unsigned slot){if(!pending||!slot||slot>submitted||(completedMask&(1u<<(slot-1))))return false;completedMask|=1u<<(slot-1);--pending;return pending==0;}
 void reset(){submitted=pending=completedMask=0;}
 bool busy() const{return pending!=0;}
};
// Uncached overlap is an additional, conservative eligibility path.
inline constexpr bool uncachedAllowed(bool enabled,bool reviewed,bool previousReviewed,bool samePhase,bool sameRuntime,bool memorySafe){return enabled&&reviewed&&previousReviewed&&samePhase&&sameRuntime&&memorySafe;}
inline bool eligible(bool enabled,bool quietReveal,bool cachedBackground,bool sameRevision,bool noResize,bool noFrontend,bool noInput){return enabled&&quietReveal&&cachedBackground&&sameRevision&&noResize&&noFrontend&&noInput;}
}
