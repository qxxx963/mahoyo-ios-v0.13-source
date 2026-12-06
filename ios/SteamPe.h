#pragma once
#include <cstdint>
#include <filesystem>
#include <string>
#include <vector>
#include <stdexcept>
namespace woh_ios::steam {
using Bytes=std::vector<uint8_t>;
inline constexpr uint64_t BASE=0x140000000ULL;
inline constexpr char sourceSha[]="7a718cfca3fccafd9d7984e41206473a6152098d6e0f7374c52abf1581b6ad9a";
inline constexpr char compatiblePlainSha[]="05f4ea4b12229543b7d56321c9e2c55040ce74926289f16cff678ae44ef0b45b";
inline constexpr char metadataCodeSha[]="8e87c3a413a146539a6cd5f1f3b3d699a3e2d3ddc06239f28a12a44351a83bb2";
inline constexpr char nativeSha[]="1a9bdcf53a9e6ff181c9312d1c9186cf97bee2db873e39f29ad6b81c1b8b540b";
std::string sha256(const Bytes&);
uint64_t little(const Bytes&,size_t at,size_t n);
class Pe {
 Bytes data;size_t sections=0,count=0,optional=0;uint32_t resources=0;bool predecoded=false;
 size_t offset(uint64_t address,size_t n) const;
 uint32_t resource32(uint64_t relative)const;
 uint32_t child(uint32_t dir,const std::string& key,bool first)const;
public:
 Pe(Bytes bytes,const std::string& expected=sourceSha);
 explicit Pe(const std::filesystem::path& file);
 Bytes rva(uint64_t address,size_t n)const;
 uint64_t integer(uint64_t address,size_t n)const;
 std::string string(uint64_t pointer,bool wide)const;
 Bytes resource(const std::string& type,int id)const;
 Bytes palette(int mode)const;
 void decodeMetadataCode();
};
}
