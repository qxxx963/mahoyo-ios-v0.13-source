#pragma once
#include "vm/execution_bitmap.h"
#include "save_store.h"
#include <set>
#include <filesystem>
#include <algorithm>
namespace mahoyo::read_progress {
// Port-specific shared progress sidecar; not a native PC save. Separate raw
// dialogue confirmations from execution marks (skip/replay is not proof of reading).
struct State {
    vm::ExecutionBitmap executed;
    std::set<std::string> confirmed;
    static constexpr size_t MaxPoints=32768, MaxPointBytes=1024, MaxFile=32*1024*1024, MaxConfirmedBytes=24*1024*1024;
    size_t confirmedBytes=0;
    bool confirm(const std::string& point){if(point.empty()||point.size()>MaxPointBytes||confirmed.size()>=MaxPoints||point.size()>MaxConfirmedBytes-confirmedBytes||!confirmed.insert(point).second)return false;confirmedBytes+=point.size();return true;}
    bool known(const std::string& point,const std::string& module,uint32_t offset)const{
        if(point.empty()||!confirmed.count(point)||offset>UINT32_MAX-3)return false;
        for(uint32_t n=0;n<4;++n)if(!executed.contains(module,offset+n))return false;return true;
    }
    bool merge(const State& other){for(const auto& e:other.executed.entries())if(!executed.import(e.first,e.second.bits,e.second.data))return false;for(const auto& point:other.confirmed)if(!confirmed.count(point)&&!confirm(point))return false;return true;}
};
inline std::vector<uint8_t> encode(const State& state){
    std::vector<uint8_t> out{'W','O','H','R','E','A','D','1'};
    auto word=[&](uint32_t n){for(unsigned i=0;i<4;++i)out.push_back(uint8_t(n>>(8*i)));};
    auto blob=[&](const auto& b){if(b.size()>State::MaxFile||out.size()>State::MaxFile-4||b.size()>State::MaxFile-4-out.size())throw save::Error("Read progress exceeds limit");word(uint32_t(b.size()));out.insert(out.end(),b.begin(),b.end());};
    word(uint32_t(state.executed.entries().size()));
    for(const auto& entry:state.executed.entries()){blob(entry.first);word(entry.second.bits);blob(entry.second.data);}
    word(uint32_t(state.confirmed.size()));for(const auto& point:state.confirmed)blob(point);
    return out;
}
inline State decode(const std::vector<uint8_t>& bytes){
    constexpr char sig[]="WOHREAD1";
    if(bytes.size()<16||bytes.size()>State::MaxFile||!std::equal(sig,sig+8,bytes.begin()))throw save::Error("Invalid read progress signature");
    size_t at=8;State state;
    auto word=[&](){if(bytes.size()-at<4)throw save::Error("Truncated read progress");uint32_t n=0;for(unsigned i=0;i<4;++i)n|=uint32_t(bytes[at++])<<(8*i);return n;};
    auto blob=[&](size_t max){auto n=word();if(n>max||n>bytes.size()-at)throw save::Error("Invalid read progress length");std::vector<uint8_t> result(bytes.begin()+at,bytes.begin()+at+n);at+=n;return result;};
    auto count=word();if(count>vm::ExecutionBitmap::MaxEntries)throw save::Error("Too many execution maps");
    for(uint32_t i=0;i<count;++i){auto name=blob(255);std::string key(name.begin(),name.end());auto bits=word();auto data=blob(vm::ExecutionBitmap::MaxBytes);if(state.executed.entries().count(vm::ExecutionBitmap::key(key))||!state.executed.import(key,bits,data))throw save::Error("Invalid execution map");}
    count=word();if(count>State::MaxPoints)throw save::Error("Too many read points");
    for(uint32_t i=0;i<count;++i){auto point=blob(State::MaxPointBytes);if(!state.confirm(std::string(point.begin(),point.end())))throw save::Error("Invalid read point");}
    if(at!=bytes.size())throw save::Error("Trailing read progress data");return state;
}
inline State read(const std::filesystem::path& path){
    auto doc=save::read(path);if(!doc.hostExtra.empty()||!doc.text.empty()||!doc.history.empty()||!doc.audio.empty()||!doc.layers.empty()||doc.hidden||doc.textLine)throw save::Error("Invalid read progress container");return decode(doc.vm);
}
inline void write(const std::filesystem::path& path,const State& state){save::Document doc;doc.vm=encode(state);save::writeAtomic(path,doc);}
}
