#include "MetalGeometry.h"
#include "RenderMath.h"
#include "MaskPreview.h"
#include <cstdlib>
#include <iostream>
using namespace woh_ios;
void check(bool ok){if(!ok){std::cerr<<"Metal formula regression\n";std::exit(1);}}
void close(float a,float b){check(std::abs(a-b)<.0001f);}
int main(){
 auto q=quad(0,0,1920,1080,0,.5,.5,0,0,1,1);close(q[0].x,-1);close(q[0].y,1);close(q[3].x,1);close(q[3].y,-1);
 q=quad(100,200,-80,60,0,.5,.5,1,0,0,1);close(q[2].x,20.f/960-1);close(q[2].u,0);
 q=quad(0,0,200,100,90,0,0,0,0,1,1,1,100,100);close(q[1].x,-200.f/960-1);close(q[2].y,1-100.f/540);
 bool threw=false;try{quad(0,0,1,1,0,0,0,0,0,1,1,1,0,1);}catch(...){threw=true;}check(threw);
 for(int p=0;p<=384;p+=8)for(int m=0;m<=255;m++)check(std::abs(int(std::lround(ruleAlpha(m/255.f,p,256)*255))-int(maskOpacity(m,p,256)))<=1);
 close(ruleAlpha(.25,0,0),1);close(ruleAlpha(.25,1,0),0);close(ruleAlpha(.5,128,256),.5);
 close(blendChannel(1,.3,.8,.5,.2,0),.7);close(blendChannel(2,.4,.6,.5,.5,0),.6);close(blendChannel(7,.4,.5,.5,.5,1),.35);close(blendChannel(21,.4,.5,.5,.5,0),.2);close(blendChannel(23,.4,.5,1,1,0),.7);close(blendChannel(22,.75,.25,1,1,0),.625);
 for(int mode=0;mode<=25;mode++)for(int i=0;i<=20;i++)for(int j=0;j<=20;j++){float v=blendChannel(mode,i/20.f,j/20.f,.6,.7,1);check(std::isfinite(v)&&v>=-.0001f&&v<=1.0001f);}
 check(opaqueBlend(1)&&opaqueBlend(17)&&!opaqueBlend(3)&&!opaqueBlend(21));check(nativeGray(255,255,255)==255);check(nativeByte(50,10,0)==60);check(nativeByte(40,0,50)==0);check(nativeByte(200,0,60)==255);std::cout<<"Metal geometry, 26 blend paths, native color and mask reference tests passed\n";
}
