#pragma once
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
}
