#pragma once
#include <algorithm>
#include <cmath>
#include <cstdint>
namespace woh_ios {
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
