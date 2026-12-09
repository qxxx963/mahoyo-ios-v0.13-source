#include "HwRange.h"
#include <array>
#include <chrono>
#include <cstdio>
#include <cstring>
#include <iostream>
#include <stdexcept>
using namespace woh_ios;
static void check(bool b,const char* s){if(!b)throw std::runtime_error(s);}
template<class F>void rejects(F f){bool rejected=false;try{f();}catch(const std::runtime_error&){rejected=true;}check(rejected,"expected rejection");}
int main(){auto path=std::filesystem::temp_directory_path()/("woh-range-"+std::to_string(std::chrono::steady_clock::now().time_since_epoch().count()));try{
 std::array<char,64> h{};h[0]=64;h[4]='h';h[5]='w';h[8]=8;{std::ofstream f(path,std::ios::binary);f<<"prefix";f.write(h.data(),64);f<<"OggSabcd"<<"suffix";}
 HwRange r({path,6,72});check(r.size()==8&&r.tell()==0,"payload size");char b[32]{};check(r.read(b,1,32)==8&&!memcmp(b,"OggSabcd",8),"read crosses boundary");check(r.read(b,1,1)==0,"EOF");check(r.seek(-4,SEEK_END)&&r.tell()==4,"seek end");check(r.read(b,3,2)==1&&!memcmp(b,"abc",3)&&r.tell()==7,"fread units");check(!r.seek(2,SEEK_CUR)&&r.tell()==7,"seek outside");check(!r.seek(INT64_MIN,SEEK_CUR)&&!r.seek(INT64_MAX,SEEK_SET),"overflow seek");check(r.seek(0,SEEK_SET)&&r.read(b,1,4)==4&&!memcmp(b,"OggS",4),"rewind");
 rejects([&]{HwRange x({path,6,71});});rejects([&]{HwRange x({path,6,100});});rejects([&]{HwRange x({path,0,72});});
 auto w=LoopWindow::make(1000,true,120,640);check(w.available(0,8192)==640&&w.available(639,8192)==1&&w.available(640,8192)==0&&w.available(w.start,8192)==520,"loop endpoints");
 auto full=LoopWindow::make(1000,true);check(full.start==0&&full.end==1000&&full.loop,"full repeat");auto one=LoopWindow::make(1000,false);check(!one.loop&&one.available(1000,1)==0,"one shot EOF");
 rejects([]{LoopWindow::make(100,true,80,101);});rejects([]{LoopWindow::make(100,true,80,80);});rejects([]{LoopWindow::make(100,false,1,2);});rejects([]{LoopWindow::make(0,false);});rejects([&]{w.available(641,1);});
 std::filesystem::remove(path);std::cout<<"HW range and PCM loop boundary tests passed\n";return 0;
 }catch(const std::exception& e){std::filesystem::remove(path);std::cerr<<e.what()<<'\n';return 1;}}
