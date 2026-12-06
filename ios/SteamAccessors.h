#pragma once
#include "SteamPe.h"
#include <array>
#include <memory>
namespace woh_ios::steam {
struct Archive {Bytes rows=Bytes(74*80);std::vector<std::vector<int>> flags;uint64_t value(int row,int off,int size)const{return little(rows,size_t(row)*80+off,size);}};
class Accessors {struct Impl;std::unique_ptr<Impl> impl;public:explicit Accessors(const Pe&);~Accessors();int loop(int effect);Archive archive();};
}
