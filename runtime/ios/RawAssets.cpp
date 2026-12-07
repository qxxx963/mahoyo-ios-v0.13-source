#include "RawAssets.h"
#include <cstring>
#include <stdexcept>
namespace woh_ios::steam {
static void check(bool ok){if(!ok)throw std::runtime_error("Invalid original HFA resource descriptor");}
static uint32_t le(const std::vector<uint8_t>& b,size_t at,size_t n){check(n<=4&&at<=b.size()&&n<=b.size()-at);uint32_t v=0;for(size_t i=0;i<n;i++)v|=uint32_t(b[at+i])<<(i*8);return v;}
Dimensions descriptor(const PackedAssets& packed,const std::string& name){auto h=packed.prefix(name,16);int64_t w=0,height=0;if(!memcmp(h.data(),"CompressedBG_MT\0",16)){h=packed.prefix(name,32);w=le(h,16,4);height=le(h,20,4);auto stripe=le(h,24,4),depth=le(h,28,4);check(stripe&&(depth==8||depth==24||depth==32));}else if(!memcmp(h.data(),"mrgd00",6)){auto count=le(h,6,2),sector=le(h,8,2),offset=le(h,10,2);check(count&&offset<2048);h=packed.prefix(name,16,8ULL+count*8ULL+sector*2048ULL+offset);auto tw=le(h,4,2),th=le(h,6,2),nx=le(h,8,2),ny=le(h,10,2),border=uint32_t(h[15]);check(nx&&ny&&tw&&th&&border*2<std::min(tw,th)&&1ULL+uint64_t(nx)*ny==count);w=int64_t(le(h,0,2))-2LL*border*(nx-1);height=int64_t(le(h,2,2))-2LL*border*(ny-1);}else check(false);check(w>0&&height>0&&w<=65535&&height<=65535&&w*height<=64LL*1024*1024);return {int(w),int(height)};}
std::vector<uint8_t> unpack(const std::vector<uint8_t>& data){if(data.size()>=16&&!memcmp(data.data(),"LenZuCompressor\0",16)){check(data.size()>=36&&le(data,32,4)<=64*1024*1024);return mahoyo::assets::decodeLenzu({data.data(),data.size()});}return data;}
std::string metadataPath(const std::string& n){check(!n.empty()&&n!="."&&n!=".."&&n.find_first_of("/\\:")==std::string::npos);for(unsigned char c:n)check(c>=32);auto ext=std::filesystem::path(n).extension().string();if(ext==".chs")return "scripts/"+n;if(ext==".ctd")return "text/"+n;if(ext==".ccit")return "fonts/"+n+".bin";return {};}
std::array<uint32_t,6> audioHeader(const PackedAssets& p,const std::string& n){auto h=p.prefix(n,68);check(le(h,0,4)==64&&!memcmp(h.data()+4,"hw",2)&&!memcmp(h.data()+64,"OggS",4)&&le(h,8,4)==p.range(n).length-64);std::array<uint32_t,6> result{};for(size_t i=0;i<result.size();i++)result[i]=le(h,12+i*4,4);return result;}
}
