#pragma once
#include <array>
#include <string_view>
namespace mahoyo::title_frontend {
struct Rect { int x,y,w,h; };
// PC title resource table includes title_since.cbg. The 480x84 cell and
// 88px row stride are evidenced at RVA 0x118f00; source inset measured from atlas.
// Centered composition based on PC screenshot and secondary knife title.rs;
// absolute positions and focus choice are not independently recovered PC code.
inline constexpr std::array<int,6> rows{{2,0,1,3,4,5}};
inline constexpr Rect logo{484,152,952,303};
inline constexpr Rect since{862,1009,196,17};
inline constexpr Rect button(int i){return i>=0&&i<6?Rect{720,468+88*i,480,84}:Rect{};}
inline constexpr Rect crop(int i,bool focus){return i>=0&&i<6?Rect{focus?503:8,4+88*rows[i],480,84}:Rect{};}
inline constexpr Rect extra(int i){return i>=0&&i<4?Rect{654,468+106*i,612,106}:Rect{};}
inline constexpr bool isMenuAtlas(std::string_view name){return name=="title_menu_ja.cbg"||name=="title_menu_zc.cbg"||name=="title_menu_zt.cbg"||name=="title_menu_en.cbg"||name=="title_menu_ko.cbg";}
inline constexpr int defaultFocus(bool canContinue){return canContinue?0:1;}
}
