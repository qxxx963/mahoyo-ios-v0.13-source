// Mimic the global Rect name supplied by Apple MacTypes.h.
struct Rect { short top, left, bottom, right; };
#include "GPUTextAtlas.h"
#include "NativeText.h"
#include <cstdlib>
#include <iostream>
namespace gt = woh_ios::gpu_text;
static void check(bool ok){if(!ok){std::cerr<<"GPU text atlas test failed\n";std::exit(1);}}
int main(){
 size_t n=0;
 for(int start=0;start<80;++start)for(int visible=0;visible<82;++visible)for(int a:{0,1,64,128,254,255}){
  auto r=woh_ios::text::revealSlice(visible,start,1,3,a);check(std::abs(gt::revealAlpha(visible,start,a)-(r.solid?1.:r.partialAlpha))<1e-6);++n;
 }
 for(int w:{1,64,100,150,512,2048})for(int h:{1,64,100,200,512,2048}){
  gt::Packer p;std::vector<gt::Rect> cells;int x,y;while(cells.size()<500&&p.add(w,h,x,y)){gt::Rect r{double(x),double(y),double(w),double(h)};check(x>=0&&y>=0&&x+w<=gt::Packer::side&&y+h<=gt::Packer::side);for(auto c:cells)check(!gt::overlaps(c,r));cells.push_back(r);}check(p.height()<=gt::Packer::side||!p.add(w,h,x,y));++n;
 }
 check(!gt::spanSafe({{0,0,10,10}},{9,0,10,10},.5));check(gt::spanSafe({{0,0,10,10}},{9,0,10,10},1));check(gt::spanSafe({{0,0,10,10}},{10,0,10,10},.5));
 for(int x=-20;x<=20;++x)for(int y=-20;y<=20;++y){gt::Rect dst{double(x),double(y),20,20},src{100,200,20,20};auto clip=gt::intersect(dst,{0,0,30,30});if(clip.w&&clip.h){auto uv=gt::sourceCrop(dst,src,clip);check(uv.x>=100&&uv.y>=200&&uv.x+uv.w<=120&&uv.y+uv.h<=220);check(uv.w==clip.w&&uv.h==clip.h);}++n;}
 std::cout<<n<<" atlas packing, reveal alpha and clipping cases passed; opacity group overlap checks passed\n";
}
