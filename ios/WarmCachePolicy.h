#pragma once
#include <algorithm>
#include <cstddef>
#include <cstdint>
#include <limits>
#include <vector>

namespace woh_ios::warm_policy {
// Entries are supplied oldest first. Smaller rank is more urgent. Unknown
// candidates cannot displace another entry; late results use spare space only.
inline constexpr size_t unrequested=std::numeric_limits<size_t>::max();
inline constexpr size_t maxEntries=256;
inline constexpr uint64_t reserveBytes=256ULL*1024*1024;
inline constexpr uint64_t largeImageBytes=32ULL*1024*1024;
// Only promote within the nearest three speculative hints; explicit hints
// never enter this function. Unknown estimates keep script order.
inline size_t largePromotion(const std::vector<uint64_t>& estimates){
 if(estimates.empty()||!estimates.front())return 0;
 size_t best=0;for(size_t i=1;i<std::min<size_t>(3,estimates.size());++i){
  const auto bytes=estimates[i];if(bytes>=largeImageBytes&&bytes/2>=estimates.front()&&bytes>estimates[best])best=i;
 }return best;
}
struct Entry {uint64_t bytes; size_t rank;};
inline uint64_t resident(const std::vector<Entry>& entries) {
 uint64_t total=0;for(const auto& e:entries){if(e.bytes>UINT64_MAX-total)return UINT64_MAX;total+=e.bytes;}return total;
}
inline uint64_t admissible(const std::vector<Entry>& entries,uint64_t budget,size_t rank) {
 const auto total=resident(entries);if(total>budget)return 0;
 uint64_t available=budget-total;bool victim=false;
 for(const auto& e:entries)if(e.rank>rank){available+=e.bytes;victim=true;}
 if(entries.size()>=maxEntries&&!victim)return 0;
 return available;
}
struct Admission {bool fits=false;std::vector<size_t> victims;};
inline Admission plan(const std::vector<Entry>& entries,uint64_t budget,size_t rank,uint64_t bytes) {
 if(!bytes||bytes>admissible(entries,budget,rank))return {};
 uint64_t free=budget-resident(entries);size_t count=entries.size();
 if(free>=bytes&&count<maxEntries)return {true,{}};
 std::vector<size_t> candidates;for(size_t i=0;i<entries.size();++i)if(entries[i].rank>rank)candidates.push_back(i);
 std::stable_sort(candidates.begin(),candidates.end(),[&](size_t a,size_t b){return entries[a].rank>entries[b].rank;});
 Admission result;
 for(auto i:candidates){result.victims.push_back(i);free+=entries[i].bytes;--count;if(free>=bytes&&count<maxEntries){result.fits=true;return result;}}
 return {}; // no mutation on failure
}
// Advisory peak-memory guard: allow room for both decoded RGBA and the new
// texture. Compressed data and codec scratch space are not covered by this estimate.
inline uint64_t decodeLimit(uint64_t headroom,uint64_t single,uint64_t available){
 return std::min({single,available,headroom>reserveBytes?(headroom-reserveBytes)/2:0});
}
}
