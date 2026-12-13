#pragma once
#include <cstdint>
namespace woh_ios::material_cache {
constexpr uint64_t MiB=1024ull*1024;
constexpr uint64_t budget=96*MiB, reserve=512*MiB, eagerLimit=32*MiB;
constexpr unsigned maxEntries=8, maxObservations=128, maxCooldowns=128;
constexpr uint64_t retryFrames=90;
inline uint64_t outputCost(uint64_t width,uint64_t height,bool gray,uint64_t allocated=0){
 const uint64_t logical=width*height*(gray?2:4);
 return (logical>allocated?logical:allocated)+1024;
}
inline bool fits(uint64_t used,unsigned entries,uint64_t cost){return cost<=budget&&used<=budget-cost&&entries<maxEntries;}
inline bool canBuild(bool repeated,bool gray,bool eager,bool room,uint64_t cost){return cost<=budget&&(repeated||(gray&&eager&&room&&cost<=eagerLimit));}
inline bool hasHeadroom(uint64_t available,uint64_t cost){return available>=reserve&&cost<=available-reserve;}
}
