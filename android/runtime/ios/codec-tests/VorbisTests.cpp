#include "VorbisStream.h"
#include <array>
#include <chrono>
#include <cmath>
#include <fstream>
#include <iostream>
#include <iterator>
#include <stdexcept>
#include <vector>
using namespace woh_ios;
static void check(bool b,const char* s){if(!b)throw std::runtime_error(s);}
int main(int argc,char** argv){if(argc!=2)return 1;auto path=std::filesystem::temp_directory_path()/("woh-vorbis-"+std::to_string(std::chrono::steady_clock::now().time_since_epoch().count()));try{
 std::ifstream in(argv[1],std::ios::binary);std::vector<char> ogg((std::istreambuf_iterator<char>(in)),{});check(ogg.size()>4&&ogg.size()<UINT32_MAX,"fixture");std::array<char,64> h{};h[0]=64;h[4]='h';h[5]='w';for(unsigned i=0;i<4;++i)h[8+i]=char((ogg.size()>>(8*i))&255);{std::ofstream out(path,std::ios::binary);out<<"prefix";out.write(h.data(),64);out.write(ogg.data(),ogg.size());out<<"suffix";}
 AssetRange range{path,6,64+ogg.size()};VorbisStream one(range);check(one.rate()==48000&&one.channels()==2&&one.total()==19200,"stream metadata");std::vector<float> left(one.total()),right(one.total());float* dst[]={left.data(),right.data()};check(one.fill(dst,left.size())==left.size()&&one.fill(dst,1)==0,"one-shot length and EOF");
 VorbisStream repeated(range);repeated.configureLoop(true,1200,7500,48000);std::vector<float> l(25000),r(25000);float* d[]={l.data(),r.data()};check(repeated.fill(d,l.size())==l.size(),"multi-loop buffer");
 for(size_t i=0;i<l.size();++i){size_t pos=i<7500?i:1200+(i-7500)%6300;check(std::abs(l[i]-left[pos])<1e-5f&&std::abs(r[i]-right[pos])<1e-5f,"PCM loop mismatch");}
 VorbisStream full(range);full.configureLoop(true);check(full.fill(d,l.size())==l.size(),"full loop");for(size_t i=0;i<l.size();++i)check(std::abs(l[i]-left[i%left.size()])<1e-5f,"full loop PCM mismatch");
 bool rejected=false;try{full.configureLoop(true,0,2000,44100);}catch(const std::runtime_error&){rejected=true;}check(rejected,"bad sample rate");std::filesystem::remove(path);std::cout<<"Vorbis PCM and exact loop fixture passed\n";return 0;
 }catch(const std::exception& e){std::filesystem::remove(path);std::cerr<<e.what()<<'\n';return 1;}}
