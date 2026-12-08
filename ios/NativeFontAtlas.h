#pragma once
#include "asset_codecs.h"
#include <algorithm>
#include <cstring>
#include <vector>
namespace woh_ios::font_index {
// The reference PC FONT_ja/en/zc/zt pages use MZP kind 1/depth 1, with TIM2-style
// 8-entry palette group swizzling. Ordinary artwork keeps its old decoder.
// Normalize a private copy of the font palette, never the user's archive.
inline mahoyo::assets::Image decodeFontAtlas(std::vector<uint8_t> data){
 using mahoyo::assets::Bytes;using mahoyo::assets::Error;
 auto read16=[&](size_t p)->uint32_t{if(p>data.size()||data.size()-p<2)throw Error("Truncated font MZP");return uint32_t(data[p])|(uint32_t(data[p+1])<<8);};
 if(data.size()<24||std::memcmp(data.data(),"mrgd00",6)||read16(6)!=2)throw Error("Unsupported font MZP container");
 size_t base=24+size_t(read16(8))*2048+read16(10);if(read16(10)>=2048||base>data.size()||data.size()-base<1040)throw Error("Truncated font MZP palette");
 for(size_t i=0;i<4;++i)if(read16(base+i*2)!=1024)throw Error("Unexpected font atlas dimensions");
 if(read16(base+8)!=1||read16(base+10)!=1||read16(base+12)!=1||data[base+14]!=1||data[base+15]!=0)throw Error("Unsupported font atlas mode");
 for(size_t i=0;i<256;i+=32)for(size_t j=0;j<32;++j)std::swap(data[base+16+(i+8)*4+j],data[base+16+(i+16)*4+j]);
 return mahoyo::assets::decodeImage(Bytes{data.data(),data.size()});
}
}
