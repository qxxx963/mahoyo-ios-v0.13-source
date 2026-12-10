#pragma once
#include <array>
#include <cstddef>
#include <cstdint>
#include "GlyphDrawBatch.h"
namespace woh_ios::glyph_pool {
constexpr size_t slots=4, minCapacity=16*1024;
inline size_t capacityFor(size_t bytes){
 if(!bytes||bytes>glyph_draw::budget)return 0;
 size_t cap=minCapacity;while(cap<bytes)cap*=2;return cap;
}
struct Lease {size_t index=slots;uint64_t serial=0;explicit operator bool()const{return index<slots;}};
// Main thread only. A lease is exclusive until its own command completes.
struct Pool {
 struct Slot {size_t capacity=0;uint64_t serial=0;bool busy=false,discard=false;};
 std::array<Slot,slots> entries{};
 uint64_t serial=0;
 Lease acquire(size_t bytes){
  const auto cap=capacityFor(bytes);if(!cap)return {};
  size_t best=slots;
  for(size_t i=0;i<slots;++i)if(!entries[i].busy&&entries[i].capacity>=cap&&(best==slots||entries[i].capacity<entries[best].capacity))best=i;
  if(best==slots)for(size_t i=0;i<slots;++i)if(!entries[i].busy&&(best==slots||entries[i].capacity<entries[best].capacity))best=i;
  if(best==slots)return {};
  auto &s=entries[best];s.busy=true;s.discard=false;s.serial=++serial;return {best,s.serial};
 }
 bool valid(Lease l)const{return l&&entries[l.index].busy&&entries[l.index].serial==l.serial;}
 void allocated(Lease l,size_t capacity){if(valid(l))entries[l.index].capacity=capacity;}
 bool release(Lease l,bool success){
  if(!valid(l))return false;
  auto &s=entries[l.index];s.busy=false;if(!success||s.discard)s.capacity=0;s.discard=false;return true;
 }
 void purge(){for(auto &s:entries){if(s.busy)s.discard=true;else s.capacity=0;}}
 size_t bytes()const{size_t n=0;for(const auto &s:entries)n+=s.capacity;return n;}
 size_t busyCount()const{size_t n=0;for(const auto &s:entries)n+=s.busy;return n;}
};
}
