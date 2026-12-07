#pragma once
#include <cstdint>
#include <cstddef>
#include <vector>
#include <map>
#include <stdexcept>
#include <optional>
namespace woh_ios::font_index {
struct Rect {uint32_t page,x,y,w,h;};
struct Index {std::map<uint32_t,uint32_t> glyphs;std::vector<Rect> rects;};
inline uint32_t le(const std::vector<uint8_t>& b,size_t p){if(p>b.size()||b.size()-p<4)throw std::runtime_error("Truncated CCIT");return uint32_t(b[p])|(uint32_t(b[p+1])<<8)|(uint32_t(b[p+2])<<16)|(uint32_t(b[p+3])<<24);}
// PC CCIT stores the UTF-8 bytes in a little-endian integer, most significant UTF-8 byte first.
inline uint32_t scalar(uint32_t raw){uint8_t b[4];int n=0;for(;raw;raw>>=8)b[n++]=uint8_t(raw);if(!n)throw std::runtime_error("Empty CCIT character");uint8_t first=b[n-1];uint32_t cp=0,min=0;if(n==1&&first<128)return first;
 if(n==2&&(first&0xe0)==0xc0){cp=first&31;min=0x80;}else if(n==3&&(first&0xf0)==0xe0){cp=first&15;min=0x800;}else if(n==4&&(first&0xf8)==0xf0){cp=first&7;min=0x10000;}else throw std::runtime_error("Invalid CCIT UTF-8 lead");
 for(int i=n-2;i>=0;--i){if((b[i]&0xc0)!=0x80)throw std::runtime_error("Invalid CCIT UTF-8 continuation");cp=(cp<<6)|(b[i]&63);}if(cp<min||cp>0x10ffff||(cp>=0xd800&&cp<=0xdfff))throw std::runtime_error("Invalid CCIT scalar");return cp;}
// Normal-width tables have a zero rect count. Other tables carry 20-byte
// page/x/y/w/h entries indexed by glyph ID, not by Unicode sort order.
inline Index parse(const std::vector<uint8_t>& b){uint32_t n=le(b,0);if(!n||n>65536||le(b,4)!=8||b.size()<12+size_t(n)*8)throw std::runtime_error("Invalid CCIT index header");Index out;std::vector<bool> seen(n);for(uint32_t i=0;i<n;++i){size_t p=8+size_t(i)*8;auto cp=scalar(le(b,p));uint32_t id=le(b,p+4);if(id>=n||seen[id]||!out.glyphs.emplace(cp,id).second)throw std::runtime_error("Invalid CCIT glyph index");seen[id]=true;}
 size_t p=8+size_t(n)*8;uint32_t m=le(b,p);if(!m){if(b.size()!=p+4)throw std::runtime_error("Invalid CCIT empty rect table");return out;}if(m!=n||le(b,p+4)!=20||b.size()!=p+8+size_t(m)*20)throw std::runtime_error("Invalid CCIT rect header");p+=8;out.rects.reserve(m);for(uint32_t i=0;i<m;++i,p+=20){Rect r{le(b,p),le(b,p+4),le(b,p+8),le(b,p+12),le(b,p+16)};if(r.page>=256||!r.w||!r.h||r.x>=1024||r.y>=1024||r.w>1024-r.x||r.h>1024-r.y)throw std::runtime_error("CCIT rect outside atlas");out.rects.push_back(r);}return out;}
// Reference data00100 normal atlas: 14 columns * 7 rows, 73 pixel cells.
// The lower half contains the separately drawn outline mask. Runtime font size,
// baseline and language/style selection are independent and not inferred here.
inline std::optional<Rect> cell(const Index& idx,uint32_t cp){auto i=idx.glyphs.find(cp);if(i==idx.glyphs.end())return std::nullopt;uint32_t id=i->second;if(!idx.rects.empty())return idx.rects.at(id);uint32_t slot=id%98;return Rect{id/98,(slot%14)*73,(slot/14)*73,73,73};}
inline Rect outline(Rect r){if(r.y>=512||r.h>512-r.y)throw std::runtime_error("Font fill rect outside upper half");r.y+=512;return r;}

}
