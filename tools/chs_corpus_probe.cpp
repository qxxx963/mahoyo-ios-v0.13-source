#include "../ios/PackedAssets.h"
#include "../runtime/steam11_script_prefixes.h"
#include "../runtime/vm/machine.h"
#include <iostream>
#include <map>
#include <algorithm>
using namespace mahoyo::vm;
static uint32_t word(const std::vector<uint8_t>& b,size_t p){if(p>b.size()||b.size()-p<4)throw Error("word range");return uint32_t(b[p])|uint32_t(b[p+1])<<8|uint32_t(b[p+2])<<16|uint32_t(b[p+3])<<24;}
struct Probe:Host{
 std::map<std::string,std::vector<uint8_t>> modules;uint32_t first=0;bool invoked=false;
 std::vector<uint8_t> loadModule(const std::string& n) override {auto it=modules.find(ExecutionBitmap::key(n));if(it==modules.end())throw Error("Missing module: "+n);return it->second;}
 Flow invoke(uint32_t op,Machine&) override {first=op;invoked=true;return Flow::Yield;} // never execute real host commands or resume
};
int main(int argc,char** argv){try{
 if(argc!=2)throw Error("usage: mahoyo_chs_corpus_probe <HFA directory>");
 woh_ios::PackedAssets packed(argv[1]);Probe p;std::map<uint32_t,uint64_t> ops;uint64_t total=0,bytes=0;size_t errors=0,loaded=0,host=0,halt=0,budget=0;
 for(const auto& entry:mahoyo::language::scriptPrefixes()){
  auto raw=packed.read(entry.first,16*1024*1024);auto d=mahoyo::assets::decodeLenzu({raw.data(),raw.size()});
  size_t at=27+word(d,27),end=entry.second;if(at>=end||end>d.size()||(end-at)%4)throw Error("Invalid code range: "+entry.first);
  while(at<end){auto op=word(d,at);size_t n=op<=3||op==8||op==9||op==10||op==0x19?2:op==0x7b?4:op==0x7f?3:1;if(op>0xffff||n*4>end-at)throw Error("Invalid instruction: "+entry.first);++ops[op];++total;at+=n*4;}
  bytes+=d.size();p.modules.emplace(entry.first,std::move(d));
 }
 for(auto& entry:p.modules){try{Machine m(p);m.enableExecutionBitmap(false);p.invoked=false;p.first=0;m.start(entry.first);++loaded;auto flow=m.run(20000);if(p.invoked){++host;}else if(flow==Flow::Halt){++halt;}else{++budget;}
  std::cout<<"ENTRY "<<entry.first<<' '<<(p.invoked?"host":flow==Flow::Halt?"halt":"budget")<<" instructions="<<m.instructionsExecuted()<<" opcode="<<std::hex<<p.first<<std::dec<<'\n';
 }catch(const std::exception& e){++errors;std::cout<<"ENTRY "<<entry.first<<" ERROR "<<e.what()<<'\n';}}
 for(auto e:ops)std::cout<<"OP "<<std::hex<<e.first<<std::dec<<' '<<e.second<<'\n';
 std::cout<<"SUMMARY modules="<<p.modules.size()<<" loaded="<<loaded<<" host="<<host<<" halt="<<halt<<" budget="<<budget<<" errors="<<errors<<" decoded_bytes="<<bytes<<" instructions="<<total<<" opcodes="<<ops.size()<<'\n';return errors?2:0;
 }catch(const std::exception& e){std::cerr<<e.what()<<'\n';return 1;}}
