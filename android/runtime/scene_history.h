#pragma once
#include <cstddef>
#include <cstdint>
#include <deque>
#include <vector>
#include <utility>
#include <stdexcept>

namespace mahoyo::scene_history {
// Independent volatile port checkpoint storage; not the PC binary record format.
class Store {
    std::deque<std::vector<uint8_t>> records_;
    size_t bytes_=0;
public:
    static constexpr size_t MaxRecords=300, MaxBytes=32*1024*1024;
    size_t size() const noexcept {return records_.size();}
    size_t bytes() const noexcept {return bytes_;}
    void swap(Store& other) noexcept {records_.swap(other.records_);std::swap(bytes_,other.bytes_);}
    void clear() noexcept {records_.clear();bytes_=0;}
    bool push(std::vector<uint8_t> record){
        if(record.empty()||record.size()>MaxBytes)return false;
        // Insert first: allocation failure must not discard existing records.
        const auto n=record.size();records_.push_front(std::move(record));bytes_+=n;
        while(records_.size()>MaxRecords||bytes_>MaxBytes){bytes_-=records_.back().size();records_.pop_back();}
        return true;
    }
    const std::vector<uint8_t>& at(size_t index) const {return records_.at(index);}
    void consumeThrough(size_t index){
        if(index>=size())throw std::out_of_range("Invalid scene history index");
        for(size_t i=0;i<=index;++i){bytes_-=records_.front().size();records_.pop_front();}
    }
};
}
