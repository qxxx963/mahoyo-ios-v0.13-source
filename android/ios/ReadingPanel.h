#pragma once
#include <array>
#include <algorithm>
#include <cmath>
namespace woh_ios::reading_panel {
struct Rect {double x,y,w,h;};
// Switch knife objtab::MODEPNL and touch::panel_y; PC atlas dimensions tested separately.
constexpr std::array<int,8> columns{28,255,482,709,936,1163,1394,1625};
enum class State {Normal,Focus,Flagged,FlaggedFocus,Pressed};
constexpr Rect crop(unsigned i,State state){if(i>=8)return {};int y=96;switch(state){case State::Normal:break;case State::Focus:y=176;break;case State::Flagged:y=i==2?256:16;break;case State::FlaggedFocus:y=i==2?176:16;break;case State::Pressed:y=256;break;}return {double(columns[i]),double(y),221,69};}
constexpr bool overlayFocus(unsigned i,State s){return i<8&&i!=2&&s==State::FlaggedFocus;}
// PC mode panel paired position tracks: 333 ms, -100 logical Y to 0.
// iOS hides the complete 104px atlas (4px safety margin), with UIKit easing.
inline constexpr double pcSlideMs=333., pcSlideOffsetY=-100., barHeight=104.;
inline double animationSeconds(bool reduceMotion){return reduceMotion?0.:pcSlideMs/1000.;}
inline bool acceptsAction(bool ready,bool closing,bool allowed){return ready&&!closing&&allowed;}
inline double slideY(double t){if(!std::isfinite(t))t=0;t=std::clamp(t,0.,1.);return -43.14*(1-t)*(1-t)*1080./448.;}
inline Rect button(unsigned i,double t){if(i>=8)return {};return {(25.333+73.667*i)*3.,slideY(t)+6.637*1080./448.,221,69};}
inline int hit(double x,double y,double t){if(t!=1||!std::isfinite(x)||!std::isfinite(y)||x<0||x>=1920||y<0||y>=1080)return -1;double ux=std::trunc(x/3.),uy=std::trunc(y*448./1080.);for(unsigned i=0;i<8;++i){double left=std::trunc(25.333+73.667*i)+5;if(ux>=left&&ux<=left+65&&uy>=2&&uy<=41)return int(i);}return -1;}
}
