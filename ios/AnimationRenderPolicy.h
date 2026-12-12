#pragma once
#include "RenderResolution.h"
namespace woh_ios::animation_render {
struct Size { unsigned width,height; constexpr bool operator==(Size b) const{return width==b.width&&height==b.height;} };
inline constexpr Size baseSize(int preset){auto r=renderResolution(preset);return {r.width,r.height};}
inline constexpr int preset(int value){return value>=0&&value<=3?value:0;}
// 0 preserves the ordinary preset; animation never raises that preset.
inline constexpr Size target(int base,int animation,bool dynamic){
 auto b=baseSize(base);constexpr Size sizes[]={{1920,1080},{1600,900},{1280,720},{960,540}};
 auto a=sizes[preset(animation)];return dynamic&&a.width<b.width?a:b;
}
inline constexpr bool canResize(bool busy,bool capture){return !busy&&!capture;}
inline constexpr bool keepAlternate(bool enabled,unsigned long long headroom){return enabled&&headroom>=512ull*1024*1024;}
inline constexpr bool staticTransition(bool enabled,bool transition,int mode){return !transition||(enabled&&(mode==0||mode==1));}
inline constexpr bool overlapTransition(bool enabled,bool reviewedMode,bool running,bool captured,bool cached,bool safe,bool sameTransition){return enabled&&reviewedMode&&running&&captured&&cached&&safe&&sameTransition;}
// Extend the reduced-resolution segment to engine-reported visual effects even
// after the VM has returned to input wait. Movies remain on their AVPlayer path.
inline constexpr bool visualActivity(bool transition,bool waitAnimation,bool screenWave,bool particles,bool layerWave,bool layerNoise,bool includeExtended){
 return transition||waitAnimation||(includeExtended&&(screenWave||particles||layerWave||layerNoise));
}
inline constexpr bool holdAfterEffect(bool lockEnabled,bool sameRuntime,bool noMovie,unsigned elapsedMs){
 return lockEnabled&&sameRuntime&&noMovie&&elapsedMs<=450;
}
inline constexpr bool useReduced(bool play,bool movie,bool frontend,bool dynamic,bool grace){
 return play&&!movie&&!frontend&&(dynamic||grace);
}
}
