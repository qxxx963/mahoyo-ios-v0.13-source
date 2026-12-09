#pragma once
#include <cstdint>
#include <fstream>
#include <filesystem>
#include <cstddef>
namespace woh_ios {
struct AssetRange { std::filesystem::path file; uint64_t offset, length; };
// A seekable view of the Ogg payload, never of adjacent HFA members.
class HwRange {
 std::ifstream file_; uint64_t base_=0, size_=0, pos_=0;
public:
 explicit HwRange(const AssetRange&);
 size_t read(void*,size_t,size_t);
 bool seek(int64_t,int);
 uint64_t tell() const {return pos_;}
 uint64_t size() const {return size_;}
};
struct LoopWindow {
 int64_t start,end; bool loop;
 static LoopWindow make(int64_t total,bool repeat,int64_t start=-1,int64_t end=-1);
 int64_t available(int64_t position,int64_t capacity) const;
};
}
