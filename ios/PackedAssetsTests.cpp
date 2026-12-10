#include "PackedAssets.h"
#include <fstream>
#include <iostream>
#include <cstring>
#include <chrono>
static void checkWarmBudget(const std::filesystem::path& root){
 auto put=[](std::vector<char>& b,size_t offset,uint32_t v){for(int i=0;i<4;++i)b[offset+i]=char(v>>(i*8));};
 auto write=[&](const char* archive,const char* name,const std::vector<char>& payload){
  std::vector<char> h(144,0);std::memcpy(h.data(),"HUNEXGGEFA10",12);h[12]=1;
  std::memcpy(h.data()+16,name,std::strlen(name));put(h,116,uint32_t(payload.size()));
  std::ofstream out(root/archive,std::ios::binary);out.write(h.data(),h.size());out.write(payload.data(),payload.size());
 };
 auto cbg=[&](uint32_t w,uint32_t h){std::vector<char> b(32);std::memcpy(b.data(),"CompressedBG_MT",16);put(b,16,w);put(b,20,h);put(b,24,1);put(b,28,8);return b;};
 // Deliberately truncated large CBG: budget rejection must precede payload or alias decoding.
 write("large.hfa","large.cbg",cbg(8193,4096));
 auto small=cbg(2,1);small.resize(52+261);put(small,48,52);put(small,52,2);small[56]=1;small[58]=1;small[312]=2;
 write("small.hfa","small.cbg",small);
 woh_ios::PackedAssets assets(root);uint32_t sample=0,w=0,h=0;
 const uint64_t cost=4097ULL*2048*4;
 bool rejected=false;
 try{assets.imageForTexture("large.cbg","missing.cbg",&sample,&w,&h,cost-1);}catch(const woh_ios::TextureBudgetExceeded& e){rejected=e.bytes==cost&&sample==2&&w==8193&&h==4096;}
 if(!rejected)throw std::runtime_error("preflight must reject sampled RGBA before alias/decode");
 bool reachedAlias=false;
 try{assets.imageForTexture("large.cbg","missing.cbg",nullptr,nullptr,nullptr,cost);}catch(const woh_ios::TextureBudgetExceeded&){throw std::runtime_error("exact budget rejected");}catch(const mahoyo::assets::Error& e){reachedAlias=std::string(e.what()).find("Missing HFA asset")!=std::string::npos;}
 if(!reachedAlias)throw std::runtime_error("exact budget should reach alias read");
 auto normal=assets.imageForTexture("small.cbg");auto bounded=assets.imageForTexture("small.cbg","",nullptr,nullptr,nullptr,8);
 if(normal.width!=2||normal.height!=1||normal.rgba.size()!=8||normal.rgba!=bounded.rgba)throw std::runtime_error("warm limit changes valid decode");
 rejected=false;try{assets.imageForTexture("small.cbg","",nullptr,nullptr,nullptr,7);}catch(const woh_ios::TextureBudgetExceeded& e){rejected=e.bytes==8;}
 if(!rejected)throw std::runtime_error("small one-byte overflow accepted");
 std::cout<<"PackedAssets warm budget preflight passed\n";
}
int main(){namespace fs=std::filesystem;auto root=fs::temp_directory_path()/("woh-ios-"+std::to_string(std::chrono::steady_clock::now().time_since_epoch().count()));fs::create_directory(root);try{auto make=[&](const char* file,const char* payload){std::vector<char> b(144,0);memcpy(b.data(),"HUNEXGGEFA10",12);b[12]=1;memcpy(b.data()+16,"Test.BIN",8);b[116]=3;std::ofstream o(root/file,std::ios::binary);o.write(b.data(),b.size());o.write(payload,3);};make("a.hfa","abc");make("b.hfa","xyz");woh_ios::PackedAssets p(root);auto v=p.read("test.bin");if(std::string(v.begin(),v.end())!="xyz")throw std::runtime_error("override");p.extract("test.bin",root/"out",1);std::ifstream in(root/"out");std::string s;in>>s;if(s!="yz")throw std::runtime_error("extract");try{p.read("test.bin",2);throw std::logic_error("budget not enforced");}catch(const mahoyo::assets::Error&){}try{p.read("missing");throw std::logic_error("missing not rejected");}catch(const mahoyo::assets::Error&){}checkWarmBudget(root);fs::remove_all(root);std::cout<<"PackedAssets tests passed\n";return 0;}catch(const std::exception& e){fs::remove_all(root);std::cerr<<e.what()<<'\n';return 1;}}
