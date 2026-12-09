#pragma once
namespace woh_ios {
// The game clock and audio are owned by the outermost active modal, not by
// the most recent open/close event. These flags are independent of UI art.
inline constexpr bool gamePaused(bool background,bool menu,bool settings,bool rewind){return background||menu||settings||rewind;}
}
