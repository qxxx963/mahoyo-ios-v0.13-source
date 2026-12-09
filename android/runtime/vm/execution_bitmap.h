#pragma once
#include <cstddef>
#include <cstdint>
#include <map>
#include <string>
#include <vector>
namespace mahoyo::vm {
// Diagnostic only: completed instruction byte ranges relative to Module::code.
// This is deliberately not the native PC save container or the read-skip policy.
class ExecutionBitmap {
public:
    struct Entry {uint32_t bits=0; std::vector<uint8_t> data;};
    static constexpr size_t MaxBytes=4*1024*1024, MaxEntries=512;
    static std::string key(std::string name){for(auto& c:name)if(c>='A'&&c<='Z')c=char(c-'A'+'a');return name;}
    bool mark(const std::string& module,uint32_t bits,uint32_t start,uint32_t length){
        if(!length||start>=bits||length>bits-start||module.empty()||module.size()>255)return false;
        auto name=key(module);auto it=entries_.find(name);
        if(it==entries_.end()){
            const size_t bytes=(size_t(bits)+7)/8;
            if(entries_.size()>=MaxEntries||bytes>MaxBytes-allocated_)return false;
            it=entries_.emplace(std::move(name),Entry{bits,std::vector<uint8_t>(bytes)}).first;allocated_+=bytes;
        }
        if(it->second.bits!=bits)return false;
        // Apply one mask per storage byte rather than one write per executed byte.
        // Most VM instructions span 4–16 bits; repeated executions become no-ops.
        const uint32_t end=start+length;
        for(uint32_t i=start/8,last=(end-1)/8;i<=last;++i){
            const unsigned low=i==start/8?start%8:0;
            const unsigned high=i==last?(end-1)%8+1:8;
            const auto mask=uint8_t(((1u<<high)-1u)&~((1u<<low)-1u));
            auto& b=it->second.data[i];const auto added=uint8_t(mask&~b);
            if(added){b|=mask;marked_+=popcount(added);}
        }
        return true;
    }
    bool contains(const std::string& module,uint32_t offset)const{
        auto it=entries_.find(key(module));return it!=entries_.end()&&offset<it->second.bits&&(it->second.data[offset/8]&(1u<<(offset%8)));
    }
    bool import(const std::string& name,uint32_t bits,const std::vector<uint8_t>& data){
        if(name.empty()||name.size()>255||!bits||data.size()!=(size_t(bits)+7)/8||data.size()>MaxBytes)return false;
        if(bits%8&&(data.back()&uint8_t(0xffu<<(bits%8))))return false;
        auto it=entries_.find(key(name));
        if(it==entries_.end()){
            if(entries_.size()>=MaxEntries||data.size()>MaxBytes-allocated_)return false;
            it=entries_.emplace(key(name),Entry{bits,std::vector<uint8_t>(data.size())}).first;allocated_+=data.size();
        }
        if(it->second.bits!=bits)return false;
        for(size_t i=0;i<data.size();++i){auto added=uint8_t(data[i]&~it->second.data[i]);it->second.data[i]|=data[i];marked_+=popcount(added);}
        return true;
    }
    const std::map<std::string,Entry>& entries()const{return entries_;}
    size_t markedBytes()const{return marked_;}
    size_t allocatedBytes()const{return allocated_;}
    void clear(){entries_.clear();marked_=allocated_=0;}
private:
    static unsigned popcount(uint8_t b) noexcept { unsigned v=b;v=v-((v>>1)&0x55u);v=(v&0x33u)+((v>>2)&0x33u);return (v+(v>>4))&0x0fu; }
    std::map<std::string,Entry> entries_;size_t marked_=0,allocated_=0;
};
}
