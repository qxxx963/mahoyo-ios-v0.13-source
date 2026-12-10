#pragma once
#include <cstddef>
#include <limits>
namespace woh_ios::glyph_draw {
constexpr size_t vertexBytes=16, inlineVertices=252, bufferVertices=3840;
constexpr size_t alignment=256, budget=1024*1024;
constexpr size_t noOffset=std::numeric_limits<size_t>::max();
inline size_t draws(size_t count,size_t chunk){return count/chunk+(count%chunk!=0);}
// Allocate only long, complete glyph batches. Offsets align to 256 bytes;
// every buffered chunk starts at a multiple of 256 as well.
inline size_t reserve(size_t count,size_t &used){
 if(count<=inlineVertices||count%6||used>budget||count>budget/vertexBytes)return noOffset;
 const size_t start=(used+alignment-1)/alignment*alignment;
 const size_t bytes=count*vertexBytes;
 if(start>budget||bytes>budget-start)return noOffset;
 used=start+bytes;return start;
}
static_assert(inlineVertices*vertexBytes<=4096 && inlineVertices%6==0);
static_assert(bufferVertices%6==0 && bufferVertices*vertexBytes%alignment==0 && bufferVertices*vertexBytes<=65536);
}
