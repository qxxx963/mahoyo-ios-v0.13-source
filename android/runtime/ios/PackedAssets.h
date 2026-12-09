#pragma once
#include "asset_codecs.h"
#include "HwRange.h"
#include <filesystem>
#include <map>
#include <string>
namespace woh_ios {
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
 void extract(const std::string& name,const std::filesystem::path& target,size_t skip=0)const;
};
}
