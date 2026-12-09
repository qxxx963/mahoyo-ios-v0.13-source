#include "SteamAccessors.h"
#include <algorithm>
#include <iostream>
using namespace woh_ios::steam;
static void need(bool ok){if(!ok)throw std::runtime_error("Accessor test failed");}
static void put(Bytes& b,size_t at,uint64_t v,size_t n){for(size_t i=0;i<n;i++)b.at(at+i)=uint8_t(v>>(8*i));}
static Pe image(Bytes code){Bytes b(0xa6000);put(b,0,0x5a4d,2);put(b,0x3c,0x80,4);put(b,0x80,0x4550,4);put(b,0x84,0x8664,2);put(b,0x86,1,2);put(b,0x94,240,2);put(b,0x98,0x20b,2);int sec=0x98+240;put(b,sec+12,0x1000,4);put(b,sec+16,b.size()-0x200,4);put(b,sec+20,0x200,4);std::copy(code.begin(),code.end(),b.begin()+0xa44d0-0x1000+0x200);return Pe(b,sha256(b));}
template<class F>static void rejects(F f){bool caught=false;try{f();}catch(const std::exception&){caught=true;}need(caught);}
int main(){try{auto p=image({0x0f,0xb7,0xc1,0x83,0xc0,0x01,0xc3});Accessors m(p);need(m.loop(1)==2&&m.loop(8372)==8373);rejects([&]{m.loop(0);});rejects([&]{m.loop(8373);});for(Bytes code: {Bytes{0x89,0xd0,0xc3},Bytes{0x89,0x01,0xc3},Bytes{0xeb,0x80},Bytes{0x0f,0x05}}){auto bad=image(code);Accessors a(bad);rejects([&]{a.loop(1);});}std::cout<<"PASS bounded x86 metadata interpreter synthetic fixtures\n";return 0;}catch(const std::exception& e){std::cerr<<e.what()<<'\n';return 1;}}
