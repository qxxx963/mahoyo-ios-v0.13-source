#include "GlyphDrawBatch.h"
#include "MetalGeometry.h"
#include <algorithm>
#include <cstdlib>
#include <cstring>
#include <iostream>
#include <vector>
namespace gd=woh_ios::glyph_draw;
static void check(bool ok){if(!ok){std::cerr<<"glyph draw batch failed\n";std::exit(1);}}
int main(){
 size_t cases=0;
 for(size_t glyphs=0;glyphs<=12000;++glyphs){
  size_t n=glyphs*6,used=0,offset=gd::reserve(n,used);
  check((offset!=gd::noOffset)==(n>gd::inlineVertices&&n<=gd::budget/gd::vertexBytes));
  size_t chunk=offset==gd::noOffset?gd::inlineVertices:gd::bufferVertices;
  check(gd::draws(n,chunk)<=gd::draws(n,gd::inlineVertices));
  size_t total=0;for(size_t pos=0;pos<n;pos+=chunk){size_t count=std::min(chunk,n-pos);check(count%6==0&&count>0);if(offset!=gd::noOffset)check((offset+pos*16)%gd::alignment==0&&offset+(pos+count)*16<=used);total+=count;}
  check(total==n);++cases;
 }
 for(size_t start=0;start<=gd::budget;start+=257){size_t used=start;auto o=gd::reserve(258,used);if(o!=gd::noOffset){check(o>=start&&o%256==0&&used==o+258*16&&used<=gd::budget);}else check(used==start);++cases;}
 size_t used=0;check(gd::reserve(253,used)==gd::noOffset&&used==0);check(gd::reserve(gd::noOffset,used)==gd::noOffset&&used==0);
 // Simulate multiple ordered spans, some skipped (cached group), with
 // byte-for-byte geometry equivalence to the original inline path.
 std::vector<std::vector<woh_ios::Vertex>> spans;std::vector<size_t> offsets;
 for(size_t n:{6,252,258,6000,3840,3846,60000,258,120}){std::vector<woh_ios::Vertex> v(n);for(size_t j=0;j<n;++j)v[j]={float(j),float(spans.size()),float(j%17),float(j%31)};offsets.push_back(spans.size()==3?gd::noOffset:gd::reserve(n,used));spans.push_back(std::move(v));}
 std::vector<unsigned char> buffer(used);for(size_t i=0;i<spans.size();++i)if(offsets[i]!=gd::noOffset)std::memcpy(buffer.data()+offsets[i],spans[i].data(),spans[i].size()*16);
 for(size_t i=0;i<spans.size();++i){if(offsets[i]==gd::noOffset)continue;for(size_t pos=0;pos<spans[i].size();pos+=gd::bufferVertices){size_t n=std::min(gd::bufferVertices,spans[i].size()-pos);check(!std::memcmp(buffer.data()+offsets[i]+pos*16,spans[i].data()+pos,n*16));}++cases;}
 std::cout<<cases<<" glyph draw batch cases passed\n";
}
