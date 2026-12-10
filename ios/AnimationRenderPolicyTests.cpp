#include "AnimationRenderPolicy.h"
#include <cassert>
#include <iostream>
using namespace woh_ios::animation_render;
int main(){unsigned n=0;
 for(int b=-2;b<=5;++b)for(int a=-2;a<=5;++a)for(bool dynamic:{false,true}){auto s=target(b,a,dynamic),base=baseSize(b);assert(s.width<=base.width&&s.height<=base.height&&s.width*9==s.height*16);if(!dynamic||preset(a)==0)assert(s==base);++n;}
 assert((target(0,1,true)==Size{1600,900}));assert((target(0,2,true)==Size{1280,720}));assert((target(0,3,true)==Size{960,540}));assert((target(1,1,true)==Size{1440,810}));
 for(unsigned mask=0;mask<128;++mask){assert(overlapTransition(mask&1,mask&2,mask&4,mask&8,mask&16,mask&32,mask&64)==(mask==127));++n;}
 for(unsigned mask=0;mask<4;++mask){assert(canResize(mask&1,mask&2)==(mask==0));++n;}
 for(int mode=-1;mode<=3;++mode)for(bool enabled:{false,true})for(bool tr:{false,true}){assert(staticTransition(enabled,tr,mode)==(!tr||(enabled&&(mode==0||mode==1))));++n;}
 assert(!keepAlternate(true,512ull*1024*1024-1));assert(keepAlternate(true,512ull*1024*1024));assert(!keepAlternate(false,1024ull*1024*1024));
 std::cout<<"PASS: "<<n<<" animation render policy cases and boundary checks\n";
}
