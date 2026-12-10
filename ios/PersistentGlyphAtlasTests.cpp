#include "GPUTextAtlas.h"
#include <cstdlib>
#include <iostream>
#include <random>
using namespace woh_ios::gpu_text;
static void check(bool ok){if(!ok)std::abort();}
int main(){
 size_t n=0;
 for(int enabled=0;enabled<2;++enabled)for(int busy=0;busy<2;++busy)for(int fault=0;fault<2;++fault){check(persistentWriteAllowed(enabled,busy,fault)==(enabled&&!busy&&!fault));++n;}
 std::mt19937 gen(411);
 for(int trial=0;trial<120;++trial){
  Packer pack;std::vector<Rect> slots;
  for(int i=0;i<1200;++i){
   int w=1+gen()%160,h=1+gen()%200,x=-1,y=-1;Packer prior=pack;
   if(appendSlot(pack,w,h,x,y)){
    check(x>=0&&y>=0&&x+w<=Packer::side&&y+h<=Packer::side);
    Rect r{double(x),double(y),double(w),double(h)};for(auto old:slots)check(!overlaps(r,old));slots.push_back(r);
   }else{check(x==-1&&y==-1&&pack.x==prior.x&&pack.y==prior.y&&pack.row==prior.row);}
   ++n;
  }
  for(int bad:{0,-1,2049}){Packer prior=pack;int x=-1,y=-1;check(!appendSlot(pack,bad,10,x,y));check(pack.x==prior.x&&pack.y==prior.y&&pack.row==prior.row);++n;}
 }
 Packer p;int x,y;check(appendSlot(p,2048,2048,x,y)&&x==0&&y==0);check(!appendSlot(p,1,1,x,y));p=Packer{};check(appendSlot(p,1,1,x,y)&&x==0&&y==0);
 std::cout<<n+3<<" persistent glyph allocation and write-gate cases passed\n";
}
