#pragma once
#include "PCMenuMotion.h"
#include <array>
namespace woh_ios {
// PC Steam save/load: f9aac..f9afb delay permutation, f9f00..f9ff1
// 12ms per rank, 350ms track, 1450px vertical travel, position/alpha curve 3.
inline constexpr std::array<int,20> pcSaveEntryOrder={15,16,17,18,19,10,11,12,13,14,5,6,7,8,9,0,1,2,3,4};
inline constexpr double pcSaveCardEntryMs=350.,pcSaveEntryMs=578.,pcSavePageTrackMs=150.,pcSavePageHalfMs=375.,pcSavePageMs=750.,pcSavePageTravel=400.;
// fa2dc..fa361 / fa87b..fa900: two directional delay tables, times 25ms.
inline constexpr std::array<double,20> pcSavePageLeft={6,4.5,3,1.5,0,7,5.5,4,2.5,1,8,6.5,5,3.5,2,9,7.5,6,4.5,3};
inline constexpr std::array<double,20> pcSavePageRight={0,1.5,3,4.5,6,1,2.5,4,5.5,7,2,3.5,5,6.5,8,3,4.5,6,7.5,9};
struct SaveCardMotion {double alpha,dx,dy;};
inline SaveCardMotion pcSaveEnterCard(double ms,int cell){
 if(cell<0||cell>=20)return {0,0,0};
 double t=motionEaseOut(motionProgress(ms-12.*pcSaveEntryOrder[cell],pcSaveCardEntryMs));
 return {t,0,-1450.*(1.-t)};
}
// The EXE uses two phases separated by page replacement. Delay table direction
// is mapped to touch forward/back; no claim of exact original mouse routing.
// Outgoing position curve 0, incoming 3, alpha curve 0. Wait for all cards.
inline SaveCardMotion pcSavePageCard(double ms,int cell,int direction,bool entering){
 if(cell<0||cell>=20)return {0,0,0};
 const double sign=direction<0?-1.:1.;
 auto const& table=direction<0?pcSavePageLeft:pcSavePageRight;
 double t=motionProgress(ms-std::floor(table[cell]*25.),pcSavePageTrackMs);
 return entering?SaveCardMotion{t,sign*pcSavePageTravel*(1.-motionEaseOut(t)),0}:SaveCardMotion{1.-t,-sign*pcSavePageTravel*t,0};
}
}
