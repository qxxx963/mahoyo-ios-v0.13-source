#include "AdvancedRenderMath.h"
#include <cmath>
#include <cstdlib>
#include <iostream>
using namespace woh_ios;
static void check(bool b){if(!b){std::cerr<<"advanced render regression\n";std::exit(1);}}
static void close(float a,float b){check(std::abs(a-b)<.0002f);}
int main(){
 for(int preset:{1,9})for(int elapsed:{0,1,123,10000,-1})for(int y=0;y<1080;y+=2){
  const float a=screenOffset(preset,y,elapsed,.75f),b=screenOffset(preset,y+2,elapsed,.75f);
  close(screenInterpolatedOffset(preset,y,elapsed,.75f),a);
  close(screenInterpolatedOffset(preset,y+1,elapsed,.75f),(a+b)*.5f);
  check(std::abs(a)<=(preset==1?15.f:56.25f)*.75f+.0001f);
  close(screenOffset(preset,y,elapsed,0),0);
 }
 close(screenOffset(1,0,0,1),std::cos(1.f)*15.f);close(screenOffset(9,0,0,1),std::cos(1.f)*56.25f);
 for(int p=0;p<=256;p+=4)for(int s:{20,37,128,256})for(int r=0;r<=255;r++){
  float red=r/255.f,hi=p/128.f,lo=hi-s/256.f,x=std::clamp((red-lo)/(hi-lo),0.f,1.f);
  close(layerRuleAlpha(red,p,s),1.f-x*x*(3-2*x));
 }
 std::cout<<"screen raster 1/9 and mask7 reference formulas passed\n";
}
