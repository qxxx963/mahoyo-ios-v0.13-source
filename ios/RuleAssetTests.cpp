#include "AdvancedRenderMath.h"
#include "MaskPreview.h"
#include "asset_codecs.h"
#include <array>
#include <cmath>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <iterator>
#include <stdexcept>
#include <cstdio>
using namespace woh_ios;
static void check(bool ok,const char* text){if(!ok)throw std::runtime_error(text);}
int main(int argc,char**argv){
 check(reviewedRuleDimensions(1920,1080)&&reviewedRuleTexture(1920,1080,false),"native rule shape");for(auto w:{0,1,1919,1921})check(!reviewedRuleTexture(w,1080,false),"bad width");for(auto h:{0,1,1079,1081})check(!reviewedRuleTexture(1920,h,false),"bad height");check(!reviewedRuleTexture(1920,1080,true),"premultiplied rule rejected");
 size_t cases=0;for(int s:{0,1,27,37,49,50,99,100,128,255,256})for(int r=0;r<256;++r){float prior=1;for(int p=0;p<=256;++p){float a=ruleAlpha(r/255.f,p,s);check(std::isfinite(a)&&a>=0&&a<=1&&a<=prior+.000001f,"rule bounded/monotonic");check(std::abs(a+layerRuleAlpha(r/255.f,p,s)-1)<.000001f,"complement");check(std::abs(int(std::lround(a*255))-int(maskOpacity(r,p,s)))<=1,"CPU preview vs Metal formula");prior=a;++cases;}check(ruleAlpha(r/255.f,0,s)==1&&ruleAlpha(r/255.f,256,s)==0,"exact endpoints");}
 std::cout<<cases<<" alpha/complement/preview cases, shape guards and endpoints passed\n";
 if(argc>1){size_t pixels=0;for(unsigned i=1;i<=14;++i){char name[32];std::snprintf(name,sizeof name,"rule_%02u.cbg",i);std::ifstream file(std::filesystem::path(argv[1])/name,std::ios::binary);check(bool(file),"missing original rule");std::vector<uint8_t> bytes((std::istreambuf_iterator<char>(file)),{});auto im=mahoyo::assets::decodeImage({bytes.data(),bytes.size()});check(reviewedRuleTexture(im.width,im.height,false),"original rule shape");check(im.rgba.size()==size_t(im.width)*im.height*4,"rule decode length");std::array<size_t,256> histogram{};size_t nonGray=0,nonOpaque=0;for(size_t p=0;p<im.rgba.size();p+=4){auto r=im.rgba[p];++histogram[r];nonGray+=r!=im.rgba[p+1]||r!=im.rgba[p+2];nonOpaque+=im.rgba[p+3]!=255;}unsigned levels=0;for(auto n:histogram)levels+=n!=0;check(levels>1&&nonGray==0&&nonOpaque==0,"nontrivial opaque grayscale original rule");pixels+=size_t(im.width)*im.height;std::cout<<name<<" "<<im.width<<"x"<<im.height<<" red levels="<<levels<<" non-gray="<<nonGray<<" non-opaque="<<nonOpaque<<"\n";}
 std::cout<<"14 original rule files decoded; "<<pixels<<" pixels inspected\n";}
}
