#pragma once
// Experimental normal simplified-Chinese Han path. CoreText retains layout,
// all other scripts, ruby, italic, and fallback. No glyph remapping.
#include "NativeFontIndex.h"
#include "NativeFontAtlas.h"
#include <functional>
#include <set>
#include <string>
#include <string_view>
#include <cstdio>
namespace woh_ios::bitmap_font {
inline bool enabled(bool optIn,bool translatedOrUnknown,bool custom,bool simplified){return optIn&&!translatedOrUnknown&&!custom&&simplified;}
inline std::optional<uint32_t> candidate(std::u16string_view s,bool italic,bool ruby){if(italic||ruby||s.size()!=1||s[0]<0x4e00||s[0]>0x9fff)return std::nullopt;return uint32_t(s[0]);}
struct Masks {uint32_t w=0,h=0;std::vector<uint8_t> fill,edge;};
// Output Core Graphics inverse masks: 0 opaque, 255 transparent.
inline std::optional<Masks> extract(const std::vector<uint8_t>& alpha,font_index::Rect r){
 if(alpha.size()!=1024u*1024u||!r.w||!r.h||r.x>=1024||r.y>=512||r.w>1024-r.x||r.h>512-r.y)return std::nullopt;
 Masks m;m.w=r.w;m.h=r.h;m.fill.reserve(r.w*r.h);m.edge.reserve(r.w*r.h);size_t f=0,e=0,transparent=0;
 for(uint32_t y=r.y;y<r.y+r.h;++y)for(uint32_t x=r.x;x<r.x+r.w;++x){auto a=alpha[y*1024+x],b=alpha[(y+512)*1024+x];m.fill.push_back(255-a);m.edge.push_back(255-b);f+=a;e+=b;transparent+=a==0;}
 if(!f||!transparent||e<f)return std::nullopt;return m;
}
class Store {
 using Loader=std::function<std::vector<uint8_t>(const std::string&)>;
 Loader load;bool tried=false;std::optional<font_index::Index> index;
 struct Page{std::vector<uint8_t> alpha;uint64_t used;};std::map<uint32_t,Page> pages;std::set<uint32_t> bad;uint64_t clock=0;
public:
 explicit Store(Loader f):load(std::move(f)){}
 void clearPages(){pages.clear();bad.clear();clock=0;}
 size_t cachedPages()const{return pages.size();}
 std::optional<Masks> glyph(uint32_t cp){
  try{if(!tried){tried=true;auto b=load("Font020001.ccit");if(b.empty()||b.size()>1024*1024)return std::nullopt;auto idx=font_index::parse(mahoyo::assets::decodeLenzu({b.data(),b.size()}));if(!idx.rects.empty()||idx.glyphs.size()>35*98)return std::nullopt;index=std::move(idx);}if(!index)return std::nullopt;
   auto r=font_index::cell(*index,cp);if(!r||r->page>=35||bad.count(r->page))return std::nullopt;
   auto p=pages.find(r->page);if(p==pages.end()){
    try{char name[40];std::snprintf(name,sizeof name,"FONT_zc_%03u.mzp",r->page);auto b=load(name);if(b.empty()||b.size()>16*1024*1024)throw std::runtime_error("Invalid font page length");auto im=font_index::decodeFontAtlas(std::move(b));if(im.width!=1024||im.height!=1024||im.rgba.size()!=4*1024*1024)throw std::runtime_error("Invalid font atlas size");Page page{{},++clock};page.alpha.resize(1024*1024);for(size_t i=0;i<page.alpha.size();++i)page.alpha[i]=im.rgba[i*4+3];if(pages.size()>=8){auto old=std::min_element(pages.begin(),pages.end(),[](const auto&a,const auto&b){return a.second.used<b.second.used;});pages.erase(old);}p=pages.emplace(r->page,std::move(page)).first;}catch(const std::exception&){bad.insert(r->page);return std::nullopt;}
   }p->second.used=++clock;return extract(p->second.alpha,*r);
  }catch(const std::exception&){return std::nullopt;}
 }
};
}
