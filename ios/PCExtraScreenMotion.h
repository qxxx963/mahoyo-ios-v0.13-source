#pragma once
#include <algorithm>
#include <cmath>
namespace woh_ios {
// Measured from the supplied 1280x720 PC recording (variable frame rate).
// Gallery tracks below are calibrated from the second PC recording.
enum class ExtraScreen { Title, Archive, Music, Gallery, Gameplay };
inline constexpr double extraScreenFadeMs(ExtraScreen screen,bool entering){
 return screen==ExtraScreen::Title?1000.:(screen==ExtraScreen::Archive||screen==ExtraScreen::Gameplay)?800.:screen==ExtraScreen::Gallery?1000.:entering?1000.:700.;
}
inline double extraScreenBlack(ExtraScreen screen,bool entering,double elapsed){
 double t=std::isfinite(elapsed)?std::clamp(elapsed/extraScreenFadeMs(screen,entering),0.,1.):0.;
 double visible=entering?t:1.-t;
 if(screen==ExtraScreen::Music)visible*=visible;
 return 1.-visible;
}
inline constexpr double pcGalleryPageMs=800.,pcGallerySceneMs=1000.,pcSettingsFadeMs=500.;
inline double recordedProgress(double ms,double duration){return std::isfinite(ms)?std::clamp(ms/duration,0.,1.):0.;}
// PC recording 49.0–50.05s: shelf darkens first, chapter panel follows.
// Closing mirrors the opening; closing duration and shade amount are port estimates.
inline constexpr double archiveShelfDimMs=750.,archiveChapterFadeMs=300.,archiveChapterMotionMs=1050.;
struct ArchiveChapterMotion {double shade,panel;};
inline ArchiveChapterMotion archiveChapterMotion(double ms,bool opening){
 double t=recordedProgress(ms,archiveChapterMotionMs)*archiveChapterMotionMs;
 if(!opening)t=archiveChapterMotionMs-t;
 return { .22*recordedProgress(t,archiveShelfDimMs), recordedProgress(t-archiveShelfDimMs,archiveChapterFadeMs) };
}
// Row-major 5x4 order; fitted, not recovered EXE constants.
inline double galleryCardVisibility(double ms,int cell,bool entering,bool page){
 if(cell<0||cell>=20)return 0.;
 const double delay=page?15.*cell:10.*cell;
 double t=recordedProgress(ms-delay,page?100.:180.);
 return entering?t:1.-t;
}
inline double gallerySceneCardVisibility(double ms,int cell,bool entering){
 if(cell<0||cell>=20)return 0.;
 double t=recordedProgress(ms-(entering?10.:35.)*cell,entering?150.:200.);
 return entering?t:1.-t;
}
inline double settingsVisibility(double progress,bool exiting){double t=std::isfinite(progress)?std::clamp(progress,0.,1.):0.;return exiting?1.-(1.-t)*(1.-t):t*(2.-t);}
// Loading duration is not an animation constant. Hold black while art arrives;
// a watchdog avoids trapping users indefinitely on a failed decode.
inline constexpr double extraBlackMinimumMs=100.,extraBlackWatchdogMs=5000.;
inline bool extraBlackCanReveal(double elapsed,bool ready){return std::isfinite(elapsed)&&elapsed>=extraBlackMinimumMs&&(ready||elapsed>=extraBlackWatchdogMs);}
}
