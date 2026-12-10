#pragma once
#include <cmath>
namespace woh_ios::render_reuse {
// Particle family objects are present even when the effect is idle. Unknown
// or malformed families must not bypass the renderer's resource handling.
inline bool familyBlocks(bool valid,bool active,bool pending,bool resources,bool sprites){
 return !valid||active||pending||resources||sprites;
}
// A full, equal layer snapshot is the cache key. Static window groups are
// deterministic; time-dependent effects and unreviewed materials stay out.
inline bool layerBlocks(bool valid,bool window,bool child,bool wave,bool noise,bool rule,bool decimal,bool callback,bool extended){
 return !valid||wave||noise||rule||decimal||callback||(!extended&&(window||child));
}
// Integer translations preserve the original raster's pixel phase.
inline bool exactScroll(double offset){return std::isfinite(offset)&&offset>=0&&std::floor(offset)==offset;}
}
