#pragma once
#include <array>
#include <string_view>
namespace woh_ios::capture_frame {
// Only presentation-relevant and execution identity fields. Version, notice,
// scheduler and audio events can change when a menu pauses the same game frame.
inline constexpr std::array<std::string_view,18> identityFields{{"runtimeEpoch","scene","module","modulePc","textLine","language","layers","text","particles","screenWave","windowMode","windowAlphaFixed16","windowVisible","choice","waiting","modal","actions","inputRegion"}};
inline bool allowed(bool complete,bool busy,bool currentStory,bool sameVisualIdentity,bool transitionOrMovie){return complete&&!busy&&currentStory&&sameVisualIdentity&&!transitionOrMovie;}
}
