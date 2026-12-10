#pragma once
#include <cstddef>
#include <algorithm>
#include <cstdint>
#include <limits>
#include <string>
#include <cstdio>
#include <vector>
namespace woh_ios {
inline constexpr size_t warmMaxImages=16;
// Candidate-list changes are advisory. Only a real cache invalidation
// (root/device context, budget change, memory warning) changes generation.
inline constexpr bool warmCanPublish(uint64_t submittedGeneration,uint64_t currentGeneration,bool stillRequested){
 return submittedGeneration==currentGeneration&&stillRequested;
}

// A small completed texture may survive the brief gap between candidate lists.
// Never admit an obsolete result across root/budget/memory-warning epochs;
// prefer current work and avoid retaining large speculative textures.
inline constexpr bool warmCanKeepLate(uint64_t submitted,uint64_t current,bool playing,
                                      bool noCandidates,uint64_t bytes,uint64_t headroom) {
 return submitted==current&&playing&&noCandidates&&bytes>0&&bytes<=32ULL*1024*1024
        &&headroom>=512ULL*1024*1024;
}
inline constexpr bool warmCanStart(uint64_t headroom){return headroom>=256ULL*1024*1024;}

inline constexpr size_t warmCacheMinMiB=64;
inline constexpr size_t warmCacheMaxMiB=512;
inline constexpr size_t warmCacheDefaultMiB=256;
inline constexpr size_t warmCacheStepMiB=8;
inline constexpr size_t clampWarmCacheBudgetMiB(size_t value){
 if(value<warmCacheMinMiB)value=warmCacheMinMiB;
 if(value>warmCacheMaxMiB)value=warmCacheMaxMiB;
 const size_t offset=value-warmCacheMinMiB;
 return warmCacheMinMiB+((offset+warmCacheStepMiB/2)/warmCacheStepMiB)*warmCacheStepMiB;
}
inline constexpr size_t warmCacheBudgetBytesForMiB(size_t value){
 return clampWarmCacheBudgetMiB(value)*1024u*1024u;
}
// A 5612x2288 RGBA image is about 49 MiB. The previous 48 MiB gate
// silently discarded it, forcing a synchronous decode when it became visible.
inline constexpr size_t warmImageMinMiB=64, warmImageMaxMiB=256, warmImageDefaultMiB=64;
inline constexpr size_t clampWarmImageMiB(size_t value){
 value=std::clamp(value,warmImageMinMiB,warmImageMaxMiB);
 return warmImageMinMiB+((value-warmImageMinMiB+4)/8)*8;
}
inline constexpr size_t effectiveWarmImageBytes(size_t imageMiB,size_t budgetMiB){
 return std::min(clampWarmImageMiB(imageMiB),clampWarmCacheBudgetMiB(budgetMiB))*1024u*1024u;
}
inline constexpr size_t warmMaxImageBytes=warmImageDefaultMiB*1024u*1024u;
inline bool warmImageFits(uint32_t width,uint32_t height,uint64_t bytes,size_t limit=warmMaxImageBytes){
 if(!width||!height)return false;
 const uint64_t pixels=uint64_t(width)*uint64_t(height);
 if(pixels>std::numeric_limits<uint64_t>::max()/4)return false;
 const uint64_t expected=pixels*4;
 return expected==bytes&&expected<=limit;
}
inline bool validWarmName(const std::string&s){return !s.empty()&&s.size()<=4096&&s!="."&&s!=".."&&s.find_first_of("/\\:")==std::string::npos&&s.find('\0')==std::string::npos;}
// Native image-hint naming follows Android PreparedImages.variant. Range hints are
// only expanded for very small bounded ranges: a single native range can contain thousands of images.
inline std::string warmVariant(const std::string&base,int x,int y){if(!validWarmName(base)||x<0||y<0||x>9999||y>9999)return {};if(x==0&&y==0)return base;auto dot=base.rfind('.');if(dot==std::string::npos)dot=base.size();char buf[32];std::snprintf(buf,sizeof(buf),"_%02d_%02d",x,y);return base.substr(0,dot)+buf+base.substr(dot);}
inline std::vector<std::string> warmSmallRange(const std::string&base,int xmin,int ymin,int xmax,int ymax){
 if(!validWarmName(base)||xmin<0||ymin<0||xmax>9999||ymax>9999||xmin>xmax||ymin>ymax||(xmax-xmin+1)*(ymax-ymin+1)>int(warmMaxImages))return {};
 std::vector<std::string> names;for(int x=xmin;x<=xmax;++x)for(int y=ymin;y<=ymax;++y)names.push_back(warmVariant(base,x,y));return names;
}
}
