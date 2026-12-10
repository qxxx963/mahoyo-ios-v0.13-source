#include "GPUTextAtlas.h"
#include <cstdlib>
#include <iostream>
using namespace woh_ios::gpu_text;
static void check(bool x){if(!x)std::abort();}
int main(){
 size_t n=0;
 for(int w=3;w<=24;++w)for(int h=3;h<=24;++h){
  std::vector<uint8_t> tile(size_t(w)*h*4,0);
  check(scanTileInk(tile.data(),w,h).status==InkStatus::empty);
  for(int x=0;x<w;++x)for(int y=0;y<h;++y){
   auto at=(size_t(y)*w+x)*4;tile[at+3]=173;
   auto b=scanTileInk(tile.data(),w,h);
   if(!x||!y||x==w-1||y==h-1)check(b.status==InkStatus::clipped);
   else check(b.status==InkStatus::valid&&b.x==x&&b.y==y&&b.w==1&&b.h==1);
   tile[at+3]=0;++n;
  }
  for(size_t i=0;i<tile.size();++i)tile[i]=(i*17)%251;
  const int dw=w+6,dh=h+6;std::vector<uint8_t> atlas(size_t(dw)*dh*4,99);
  for(int x:{0,3,6})for(int y:{0,3,6}){
   std::fill(atlas.begin(),atlas.end(),99);check(copyTileRGBA(atlas.data(),dw,dh,x,y,tile.data(),w,h));
   for(int j=0;j<dh;++j)for(int i=0;i<dw;++i)for(int c=0;c<4;++c){auto expect=(i>=x&&i<x+w&&j>=y&&j<y+h)?tile[(size_t(j-y)*w+i-x)*4+c]:99;check(atlas[(size_t(j)*dw+i)*4+c]==expect);}++n;
  }
  check(!copyTileRGBA(atlas.data(),dw,dh,7,0,tile.data(),w,h));check(!copyTileRGBA(atlas.data(),dw,dh,-1,0,tile.data(),w,h));
 }
 std::cout<<n<<" glyph raster bounds and RGBA tile-copy cases passed\n";
}
