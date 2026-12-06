#pragma once
#include "PackedAssets.h"
#include <array>
namespace woh_ios::steam {
using Dimensions=std::array<int,2>;
Dimensions descriptor(const PackedAssets&,const std::string&);
std::vector<uint8_t> unpack(const std::vector<uint8_t>&);
std::string metadataPath(const std::string&);
std::array<uint32_t,6> audioHeader(const PackedAssets&,const std::string&);
}
