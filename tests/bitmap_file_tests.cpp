#include "../runtime/vm/execution_bitmap.h"
#include "../runtime/bounded_file.h"
#include <chrono>
#include <iostream>
#include <random>
#include <stdexcept>
using mahoyo::vm::ExecutionBitmap;
static void check(bool b){if(!b)throw std::runtime_error("bitmap/file assertion");}
int main(){try{
 size_t checks=0;
 for(unsigned bits=1;bits<=65;++bits)for(unsigned start=0;start<bits;++start)for(unsigned len=1;len<=bits-start;++len){
   ExecutionBitmap b;check(b.mark("M",bits,start,len));check(b.markedBytes()==len);check(b.mark("m",bits,start,len));check(b.markedBytes()==len);
   for(unsigned i=0;i<bits;++i){check(b.contains("M",i)==(i>=start&&i<start+len));++checks;}
   check(b.mark("m",bits,0,bits));check(b.markedBytes()==bits);check(!b.mark("m",bits,start,bits+1));check(b.markedBytes()==bits);
 }
 std::mt19937 gen(384);ExecutionBitmap b;std::vector<bool> model(8193);size_t count=0;
 for(int t=0;t<20000;++t){unsigned start=gen()%model.size(),len=1+gen()%(model.size()-start);check(b.mark("mixed",model.size(),start,len));for(unsigned i=start;i<start+len;++i)if(!model[i]){model[i]=true;++count;}check(b.markedBytes()==count);++checks;}
 ExecutionBitmap imported;check(imported.import("mixed",8193,b.entries().at("mixed").data));check(imported.markedBytes()==count);check(imported.import("mixed",8193,b.entries().at("mixed").data));check(imported.markedBytes()==count);
 namespace fs=std::filesystem;auto p=fs::temp_directory_path()/("woh384-"+std::to_string(std::chrono::steady_clock::now().time_since_epoch().count()));fs::create_directory(p);
 struct Cleanup{fs::path p;~Cleanup(){std::error_code e;fs::remove_all(p,e);}} cleanup{p};
 auto f=p/"sample";std::vector<uint8_t> input(65537);for(auto& v:input)v=uint8_t(gen());{std::ofstream out(f,std::ios::binary);out.write(reinterpret_cast<const char*>(input.data()),input.size());}
 check(mahoyo::io::readBounded(f,input.size())==input);auto reject=[&](const fs::path& path,size_t cap){try{mahoyo::io::readBounded(path,cap);return false;}catch(const mahoyo::vm::Error&){return true;}};
 check(reject(f,input.size()-1));check(reject(p,100));check(reject(p/"absent",100));{std::ofstream out(f,std::ios::trunc);}check(mahoyo::io::readBounded(f,0).empty());
 std::cout<<checks<<" bitmap reference comparisons; bounded file cases PASS\n";
 }catch(const std::exception& e){std::cerr<<e.what()<<'\n';return 1;}}
