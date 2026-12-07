#pragma once
#include <algorithm>
#include <cstddef>
#include <cstdint>
#include <sstream>
#include <vector>

namespace mahoyo::text {
// Switch WoH reference: 30 frames at 60 Hz, 255 -> 100. This is an
// elapsed-time iOS adaptation, not verified PC animation timing.
class ReadFade {
public:
    static constexpr unsigned durationMs=500, targetAlpha8=100;
    struct Span {size_t from,to;unsigned elapsed;};
private:
    std::vector<Span> spans_;
public:
    static constexpr unsigned alpha8(unsigned elapsed) {
        return 255-(155*std::min(elapsed,durationMs)+durationMs/2)/durationMs;
    }
    void clear(){spans_.clear();}
    bool active() const {return !spans_.empty();}
    void append(size_t before,size_t after,bool instant=false){
        if(after<before){clear();return;}
        if(instant){clear();return;}
        if(after>before)spans_.push_back({before,after,0});
    }
    void step(uint64_t ms){
        for(auto& s:spans_)s.elapsed+=unsigned(std::min<uint64_t>(ms,durationMs-s.elapsed));
        spans_.erase(std::remove_if(spans_.begin(),spans_.end(),[](const Span& s){return s.elapsed==durationMs;}),spans_.end());
    }
    std::string json() const {
        std::ostringstream out;out<<'[';bool first=true;
        for(const auto& s:spans_){if(!first)out<<',';first=false;out<<"{\"from\":"<<s.from<<",\"to\":"<<s.to<<",\"alpha8\":"<<alpha8(s.elapsed)<<'}';}
        out<<']';return out.str();
    }
};
}
