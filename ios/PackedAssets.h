#pragma once
#include "asset_codecs.h"
#include "HwRange.h"
#include <filesystem>
#include <map>
#include <string>
namespace woh_ios {
struct TextureBudgetExceeded : mahoyo::assets::Error {
 uint64_t bytes;
 explicit TextureBudgetExceeded(uint64_t value):mahoyo::assets::Error("Sampled image exceeds warm decode budget"),bytes(value){}
};
class PackedAssets {
 using Member=AssetRange;
 std::map<std::string,Member> members;
public:
 explicit PackedAssets(const std::filesystem::path& root);
 const std::map<std::string,AssetRange>& entries()const{return members;}
 std::vector<uint8_t> prefix(const std::string& name,size_t length,uint64_t offset=0)const;
 AssetRange range(const std::string& name)const;
 bool contains(const std::string& name)const;
 std::vector<uint8_t> read(const std::string& name,size_t cap=128*1024*1024)const;
 mahoyo::assets::Image image(const std::string& primary,const std::string& alias="")const;
 // Decode with bounded box sampling suitable for a single Metal texture.
 mahoyo::assets::Image imageForTexture(const std::string& primary,const std::string& alias="",
                                        uint32_t *sampleOut=nullptr,
                                        uint32_t *sourceWidthOut=nullptr,
                                        uint32_t *sourceHeightOut=nullptr,
                                        size_t maxDecodedBytes=0)const;
 void extract(const std::string& name,const std::filesystem::path& target,size_t skip=0)const;
};
}
