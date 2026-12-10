#include "WarmCachePolicy.h"
#include <cassert>
#include <iostream>
#include <random>
#include <set>
using namespace woh_ios::warm_policy;
int main(){
 uint64_t checks=0;
 const uint64_t MiB=1024*1024;
 assert(largePromotion({})==0);assert(largePromotion({0,64*MiB})==0);
 assert(largePromotion({16*MiB,32*MiB,64*MiB,128*MiB})==2);
 assert(largePromotion({16*MiB,31*MiB,0,128*MiB})==0);
 assert(largePromotion({64*MiB,96*MiB,128*MiB})==2);
 assert(largePromotion({64*MiB,96*MiB})==0);
 checks+=6;
 std::vector<Entry> sample{{20,unrequested},{25,1},{15,unrequested},{30,5}};
 auto p=plan(sample,100,2,50);assert(p.fits&&(p.victims==std::vector<size_t>{0,2,3}));++checks;
 p=plan(sample,100,unrequested,11);assert(!p.fits&&p.victims.empty());++checks;
 p=plan(sample,100,5,45);assert(p.fits&&(p.victims==std::vector<size_t>{0,2}));++checks;
 p=plan(sample,100,5,46);assert(!p.fits&&p.victims.empty());++checks;
 p=plan(sample,100,0,10);assert(p.fits&&p.victims.empty());++checks;
 std::vector<Entry> many(maxEntries,{1,unrequested});
 p=plan(many,1024,unrequested,1);assert(!p.fits);++checks;
 p=plan(many,1024,0,1);assert(p.fits&&p.victims==std::vector<size_t>{0});++checks;
 assert(!plan({{UINT64_MAX,0},{1,1}},100,0,1).fits);++checks;
 for(uint64_t h:std::vector<uint64_t>{0ULL,reserveBytes-1,reserveBytes,reserveBytes+1,reserveBytes+2,reserveBytes+64*MiB,reserveBytes+512*MiB,UINT64_MAX}){
  for(uint64_t single:std::vector<uint64_t>{0ULL,64*MiB,256*MiB})for(uint64_t avail:std::vector<uint64_t>{0ULL,1ULL,32*MiB,512*MiB}){
   auto n=decodeLimit(h,single,avail);assert(n<=single&&n<=avail);assert(n==(h>reserveBytes?std::min({single,avail,(h-reserveBytes)/2}):0));++checks;
  }
 }
 // Independent randomized oracle: admission succeeds exactly when all lower
 // priority victims provide enough capacity and at least one available slot.
 std::mt19937 rng(426);
 for(unsigned i=0;i<100000;++i){
  std::vector<Entry> entries;uint64_t budget=1+rng()%256,used=0;
  for(unsigned j=0,n=rng()%20;j<n;++j){uint64_t cost=1+rng()%30;if(cost>budget-used)break;unsigned r=rng()%8;entries.push_back({cost,r==7?unrequested:r});used+=cost;}
  size_t rank=rng()%8;if(rank==7)rank=unrequested;uint64_t cost=1+rng()%300;
  uint64_t evictable=0;for(auto e:entries)if(e.rank>rank)evictable+=e.bytes;
  const bool expected=cost<=budget-used+evictable;
  auto result=plan(entries,budget,rank,cost);assert(result.fits==expected);
  if(!result.fits){assert(result.victims.empty());}else{
   std::set<size_t> seen;uint64_t removed=0;size_t prev=unrequested;size_t prevIndex=0;bool first=true;
   for(auto idx:result.victims){assert(idx<entries.size()&&seen.insert(idx).second);assert(entries[idx].rank>rank);assert(entries[idx].rank<=prev);if(!first&&entries[idx].rank==prev)assert(idx>prevIndex);prev=entries[idx].rank;prevIndex=idx;first=false;removed+=entries[idx].bytes;}
   assert(used-removed+cost<=budget);if(!result.victims.empty())assert(used-removed+entries[result.victims.back()].bytes+cost>budget);
  }
  ++checks;
 }
 std::cout<<"warm cache admission, priority, and memory policy: "<<checks<<" checks passed\n";
}
