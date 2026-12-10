#include "PackedAssets.h"
#include "ImageTexturePolicy.h"
#include <algorithm>
#include <fstream>
#include <array>
#include <cctype>
namespace fs=std::filesystem;
using mahoyo::assets::Error;
namespace woh_ios {
static std::string lower(std::string s){for(char& c:s)c=char(std::tolower(static_cast<unsigned char>(c)));return s;}
static void exact(std::ifstream& f,uint8_t* data,size_t size){if(size&&!f.read(reinterpret_cast<char*>(data),size))throw Error("Truncated HFA data");}
PackedAssets::PackedAssets(const fs::path& root){
 std::vector<fs::path> archives;for(auto& e:fs::directory_iterator(root)){if(e.is_regular_file()&&lower(e.path().extension().string())==".hfa")archives.push_back(e.path());}std::sort(archives.begin(),archives.end());
 if(archives.empty())throw Error("No HFA archives");
 for(auto& p:archives){std::ifstream f(p,std::ios::binary);std::array<uint8_t,16> h{};exact(f,h.data(),h.size());uint64_t n=uint64_t(h[12])|(uint64_t(h[13])<<8)|(uint64_t(h[14])<<16)|(uint64_t(h[15])<<24);if(n*128>64*1024*1024||16+n*128>fs::file_size(p))throw Error("HFA index budget");std::vector<uint8_t> data(16+n*128);std::copy(h.begin(),h.end(),data.begin());exact(f,data.data()+16,data.size()-16);for(auto& e:mahoyo::assets::hfaIndex({data.data(),data.size()},fs::file_size(p))){if(std::any_of(e.name.begin(),e.name.end(),[](unsigned char c){return c<32;}))throw Error("Invalid HFA filename");members[lower(e.name)]={p,e.offset,e.length};}}
}
AssetRange PackedAssets::range(const std::string& name)const{auto it=members.find(lower(name));if(it==members.end())throw Error("Missing HFA asset: "+name);return it->second;}
std::vector<uint8_t> PackedAssets::prefix(const std::string& name,size_t length,uint64_t offset)const{auto m=range(name);if(offset>m.length||length>m.length-offset||length>64*1024*1024)throw Error("Invalid HFA member subrange: "+name);std::ifstream f(m.file,std::ios::binary);if(!f.seekg(m.offset+offset))throw Error("Cannot seek HFA member");std::vector<uint8_t> b(length);exact(f,b.data(),b.size());return b;}
bool PackedAssets::contains(const std::string& name)const{return members.count(lower(name))!=0;}
std::vector<uint8_t> PackedAssets::read(const std::string& name,size_t cap)const{auto it=members.find(lower(name));if(it==members.end())throw Error("Missing HFA asset: "+name);const auto& m=it->second;if(m.length>cap)throw Error("HFA member budget: "+name);std::ifstream f(m.file,std::ios::binary);f.seekg(m.offset);std::vector<uint8_t> b(m.length);exact(f,b.data(),b.size());return b;}
mahoyo::assets::Image PackedAssets::image(const std::string& primary,const std::string& alias)const{auto a=read(primary);if(alias.empty())return mahoyo::assets::decodeImage({a.data(),a.size()});auto b=read(alias);return mahoyo::assets::decodeComposed({a.data(),a.size()},{b.data(),b.size()});}
mahoyo::assets::Image PackedAssets::imageForTexture(const std::string& primary,const std::string& alias,
                                                        uint32_t *sampleOut,uint32_t *sourceWidthOut,
                                                        uint32_t *sourceHeightOut,size_t maxDecodedBytes)const{
 auto a=read(primary);auto info=mahoyo::assets::imageInfo({a.data(),a.size()});
 auto sample=imageTextureSample(info.width,info.height);
 if(!sample)throw Error("Invalid image dimensions: "+primary);
 if(sampleOut)*sampleOut=sample;
 if(sourceWidthOut)*sourceWidthOut=info.width;
 if(sourceHeightOut)*sourceHeightOut=info.height;
 const auto decodedBytes=imageTextureDecodedBytes(info.width,info.height);
 // Reject before allocating RGBA or reading the optional patch. Zero means
 // the unchanged visible loader uses only the normal Metal safety bounds.
 if(maxDecodedBytes&&decodedBytes>maxDecodedBytes)throw TextureBudgetExceeded(decodedBytes);
 if(alias.empty())return mahoyo::assets::decodeComposed({a.data(),a.size()},{nullptr,0},{},sample);
 auto b=read(alias);return mahoyo::assets::decodeComposed({a.data(),a.size()},{b.data(),b.size()},{},sample);
}
void PackedAssets::extract(const std::string& name,const fs::path& target,size_t skip)const{auto it=members.find(lower(name));if(it==members.end())throw Error("Missing HFA asset: "+name);auto& m=it->second;if(skip>m.length)throw Error("Invalid HFA subrange");std::ifstream f(m.file,std::ios::binary);f.seekg(m.offset+skip);std::ofstream out(target,std::ios::binary|std::ios::trunc);if(!out)throw Error("Cannot open output");std::vector<uint8_t> b(1024*1024);uint64_t left=m.length-skip;while(left){size_t n=std::min<uint64_t>(left,b.size());exact(f,b.data(),n);out.write(reinterpret_cast<char*>(b.data()),n);if(!out)throw Error("Cannot write asset");left-=n;}}
}
