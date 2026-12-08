#pragma once
#include "vm/machine.h"
#include <filesystem>
#include <fstream>
#include <limits>
namespace mahoyo::io {
// Read prepared immutable resources in bulk, enforcing the allocation budget
// before allocating. Reject short reads and growth during a read.
inline std::vector<uint8_t> readBounded(const std::filesystem::path& path,size_t cap){
    const auto name=path.filename().string();
    std::error_code ec;
    if(!std::filesystem::is_regular_file(path,ec)||ec)throw vm::Error("Cannot read "+name);
    std::ifstream f(path,std::ios::binary|std::ios::ate);
    if(!f)throw vm::Error("Cannot read "+name);
    const auto end=f.tellg();
    if(end<0||uintmax_t(end)>cap||uintmax_t(end)>uintmax_t(std::numeric_limits<std::streamsize>::max()))throw vm::Error("Resource size limit: "+name);
    std::vector<uint8_t> bytes(static_cast<size_t>(end));
    if(!f.seekg(0)||(!bytes.empty()&&!f.read(reinterpret_cast<char*>(bytes.data()),static_cast<std::streamsize>(bytes.size()))))throw vm::Error("Incomplete resource: "+name);
    if(f.peek()!=std::char_traits<char>::eof()||f.bad())throw vm::Error("Resource changed during read: "+name);
    return bytes;
}
}
