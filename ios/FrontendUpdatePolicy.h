#pragma once
#include <cmath>
#include <cstdint>
namespace woh_ios {
// Clean a hidden panel once per inactive interval, including the first update.
// An active update always clears the latch, so the next close still cleans up.
class InactiveCleanup {
 bool cleaned_ = false;
public:
 bool shouldClean(bool active) {
  if (active) { cleaned_ = false; return false; }
  if (cleaned_) return false;
  cleaned_ = true; return true;
 }
 void reset() { cleaned_ = false; }
};
// Inclusive main-thread wall-clock samples, not GPU execution time.
struct FrontendTiming {
 std::uint64_t count=0, over16=0, over50=0;
 double total=0, peak=0;
 bool add(double ms) {
  if (!std::isfinite(ms)||ms<0) return false;
  ++count; total+=ms; if(ms>=1000./60.) ++over16; if(ms>=50.) ++over50;
  if(ms>peak){peak=ms;return true;} return false;
 }
 double average() const { return count?total/double(count):0.; }
};
}
