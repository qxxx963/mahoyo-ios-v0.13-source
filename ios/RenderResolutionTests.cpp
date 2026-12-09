#include "RenderResolution.h"
#include <cassert>
#include <cmath>
#include <iostream>
using namespace woh_ios;
int main(){
 constexpr unsigned widths[]={1920,1440,1280,960};
 constexpr unsigned heights[]={1080,810,720,540};
 constexpr double ratios[]={1.0,.5625,4.0/9.0,.25};
 for(int i=0;i<4;++i){auto r=renderResolution(i);assert(r.width==widths[i]&&r.height==heights[i]);assert(validRenderResolution(i));assert(std::abs(renderPixelRatio(i)-ratios[i])<1e-12);assert(renderTargetBytes(i,4)==size_t(widths[i])*heights[i]*16);}
 assert(renderResolution(-1).width==1920&&renderResolution(99).height==1080);
 assert(renderTargetBytes(0)-renderTargetBytes(1)==size_t(1920*1080-1440*810)*16);
 assert(renderPixelRatio(3)==.25);
 std::cout<<"PASS: four fixed 16:9 render presets, exact pixel ratios and offscreen-memory accounting; no dynamic policy\n";
}
