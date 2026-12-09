#pragma once
#include <cmath>
namespace woh_ios {
// Port policy mirrors the existing Android frontend: commit only after the
// matching frame has rendered and transient UI is closed. A movie release
// takes precedence over an ordinary readiness acknowledgement.
enum class InputAck { None, Ready, Released };
inline constexpr bool inputCaptures(bool active,bool enabled,bool pending){return active||enabled||pending;}
inline constexpr InputAck inputAck(bool current,bool closed,bool paused,bool error,bool release,bool playerReleased,bool pending,int width,int height){
 if(!current||!closed||paused||error||width<=0||height<=0||width>32768||height>32768)return InputAck::None;
 if(release)return playerReleased?InputAck::Released:InputAck::None;
 return pending?InputAck::Ready:InputAck::None;
}
}
