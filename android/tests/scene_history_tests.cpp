#include "scene_history.h"
#include "save_store.h"
#include <algorithm>
#include <iostream>
#include <stdexcept>
using mahoyo::scene_history::Store;
static void check(bool ok,const char* message){if(!ok)throw std::runtime_error(message);}
int main(){try{
    Store s;check(s.size()==0&&s.bytes()==0,"empty");
    for(size_t i=0;i<1000;++i){check(s.push(std::vector<uint8_t>(16,uint8_t(i))),"insert");check(s.size()==std::min(i+1,Store::MaxRecords),"record cap");check(s.bytes()==s.size()*16,"byte accounting");check(s.at(0)[0]==uint8_t(i),"newest first");}
    check(s.at(299)[0]==uint8_t(700),"oldest retained");s.consumeThrough(1);check(s.size()==298&&s.at(0)[0]==uint8_t(997),"consume newest prefix");
    try{s.consumeThrough(s.size());throw std::logic_error("accepted invalid index");}catch(const std::out_of_range&){}check(s.size()==298,"invalid consumption atomic");
    check(!s.push({}),"empty rejection");check(!s.push(std::vector<uint8_t>(Store::MaxBytes+1)),"oversize rejection");check(s.size()==298,"reject preserves prior records");
    s.clear();for(int i=0;i<4;++i)check(s.push(std::vector<uint8_t>(12*1024*1024,uint8_t(i))),"large insert");check(s.size()==2&&s.bytes()==24*1024*1024&&s.at(1)[0]==2,"byte budget eviction");
    mahoyo::save::Document d;d.vm={1,2,3};d.text="example";d.history={"first","second"};d.hostExtra={4,5};auto bytes=mahoyo::save::encodeMemory(d);auto decoded=mahoyo::save::decodeMemory(bytes);check(decoded.vm==d.vm&&decoded.text==d.text&&decoded.history==d.history&&decoded.hostExtra==d.hostExtra,"memory codec roundtrip");
    bytes.back()^=1;try{mahoyo::save::decodeMemory(bytes);throw std::logic_error("corruption accepted");}catch(const mahoyo::save::Error&){}
    s.clear();check(s.size()==0&&s.bytes()==0,"clear");std::cout<<"Scene history store: 1000 insertions, count/byte budgets, ordering, consumption and CRC passed\n";return 0;
}catch(const std::exception& e){std::cerr<<e.what()<<'\n';return 1;}}
