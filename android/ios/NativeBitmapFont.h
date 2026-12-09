#pragma once
// Optional original atlas glyphs. CoreText still owns layout, ruby and fallback.
#include "NativeFontIndex.h"
#include "NativeFontAtlas.h"
#include <array>
#include <functional>
#include <set>
#include <string>
#include <string_view>
#include <cstdio>
namespace woh_ios::bitmap_font {
enum class Locale:uint8_t { ja,en,zc,zt };
enum class Face:uint8_t { normal,half,italic };
inline std::optional<Locale> locale(std::string_view s){if(s=="ja")return Locale::ja;if(s=="en")return Locale::en;if(s=="zh-Hans")return Locale::zc;if(s=="zh-Hant")return Locale::zt;return std::nullopt;}
inline bool enabled(bool optIn,bool translatedOrUnknown,bool custom,Locale lang){return optIn&&!custom&&!(lang==Locale::zc&&translatedOrUnknown);}
inline std::optional<uint32_t> candidate(std::u16string_view s,bool ruby){if(ruby||s.size()!=1||s[0]<=0x20||(s[0]>=0x7f&&s[0]<=0x9f)||(s[0]>=0xd800&&s[0]<=0xdfff)||s[0]==0x3000)return std::nullopt;return uint32_t(s[0]);}
struct Masks {uint32_t w=0,h=0;std::vector<uint8_t> fill,edge;};
inline std::optional<Masks> extract(const std::vector<uint8_t>& alpha,font_index::Rect r){
 if(alpha.size()!=1024u*1024u||!r.w||!r.h||r.x>=1024||r.y>=512||r.w>1024-r.x||r.h>512-r.y)return std::nullopt;
 Masks m;m.w=r.w;m.h=r.h;m.fill.reserve(r.w*r.h);m.edge.reserve(r.w*r.h);size_t f=0,e=0,transparent=0;
 for(uint32_t y=r.y;y<r.y+r.h;++y)for(uint32_t x=r.x;x<r.x+r.w;++x){auto a=alpha[y*1024+x],b=alpha[(y+512)*1024+x];m.fill.push_back(255-a);m.edge.push_back(255-b);f+=a;e+=b;transparent+=a==0;}
 if(!f||!transparent||e<f)return std::nullopt;return m;
}
struct Profile{std::string index;std::string pattern;uint32_t pages;bool explicitRects;};
inline Profile profile(Locale l,Face f){
 constexpr const char* tags[]={"ja","en","zc","zt"};constexpr unsigned counts[][3]={{28,2,3},{1,2,1},{35,2,3},{35,2,3}};
 unsigned i=unsigned(l),j=unsigned(f);if(i>=4||j>=3)throw std::runtime_error("Invalid font face");char name[32];std::snprintf(name,sizeof name,"Font%02u%04u.ccit",i,j==0?1:j==1?0:100);
 return {name,std::string("FONT_")+tags[i]+(j==0?"_%03u.mzp":j==1?"_H%02u.mzp":"_italic_%02u.mzp"),counts[i][j],j!=0};
}
inline uint32_t glyphKey(Locale l,bool italic,uint32_t cp){return ((uint32_t(l)*2+uint32_t(italic))<<16)|cp;}
// The 73px reference cell height defines the relative aspect only. Baseline
// and absolute scale remain the preexisting approximation, not PC metrics.
inline double drawWidth(uint32_t w,uint32_t h,double font){return h?font*double(w)/h:0;}
class Store {
 using Loader=std::function<std::vector<uint8_t>(const std::string&)>;
 Loader load;struct Table{bool tried=false;std::optional<font_index::Index> index;};std::array<Table,12> tables;
 struct Page{std::vector<uint8_t> alpha;uint64_t used;};std::map<std::pair<unsigned,uint32_t>,Page> pages;std::set<std::pair<unsigned,uint32_t>> bad;uint64_t clock=0;
 std::optional<Masks> faceGlyph(Locale l,Face f,uint32_t cp){
  try{auto cfg=profile(l,f);unsigned key=unsigned(l)*3+unsigned(f);auto& t=tables.at(key);
   if(!t.tried){t.tried=true;auto b=load(cfg.index);if(b.empty()||b.size()>1024*1024)return std::nullopt;auto idx=font_index::parse(mahoyo::assets::decodeLenzu({b.data(),b.size()}));if(cfg.explicitRects!=!idx.rects.empty()||idx.glyphs.size()>cfg.pages*(cfg.explicitRects?512:98))return std::nullopt;
    for(auto [c,id]:idx.glyphs){auto r=font_index::cell(idx,c).value();if(r.page>=cfg.pages||r.h!=73||r.w>73||r.y+r.h>512)return std::nullopt;}t.index=std::move(idx);}
   if(!t.index)return std::nullopt;auto r=font_index::cell(*t.index,cp);if(!r)return std::nullopt;auto k=std::make_pair(key,r->page);if(bad.count(k))return std::nullopt;
   auto p=pages.find(k);if(p==pages.end()){
    try{char name[64];std::snprintf(name,sizeof name,cfg.pattern.c_str(),r->page);auto b=load(name);if(b.empty()||b.size()>16*1024*1024)throw std::runtime_error("Invalid font page length");auto im=font_index::decodeFontAtlas(std::move(b));if(im.width!=1024||im.height!=1024||im.rgba.size()!=4*1024*1024)throw std::runtime_error("Invalid font atlas size");Page page{{},++clock};page.alpha.resize(1024*1024);for(size_t i=0;i<page.alpha.size();++i)page.alpha[i]=im.rgba[i*4+3];if(pages.size()>=8){auto old=std::min_element(pages.begin(),pages.end(),[](const auto&a,const auto&b){return a.second.used<b.second.used;});pages.erase(old);}p=pages.emplace(k,std::move(page)).first;}catch(const std::exception&){bad.insert(k);return std::nullopt;}
   }p->second.used=++clock;return extract(p->second.alpha,*r);
  }catch(const std::exception&){return std::nullopt;}
 }
public:
 explicit Store(Loader f):load(std::move(f)){}
 void clearPages(){pages.clear();bad.clear();clock=0;for(auto& t:tables)t=Table{};}
 size_t cachedPages()const{return pages.size();}
 std::optional<Masks> glyph(Locale l,bool italic,uint32_t cp){if(italic)return faceGlyph(l,Face::italic,cp);auto half=faceGlyph(l,Face::half,cp);return half?std::move(half):faceGlyph(l,Face::normal,cp);}
 // Direct face access for asset validation, not renderer fallback.
 std::optional<Masks> verifyFace(Locale l,Face f,uint32_t cp){return faceGlyph(l,f,cp);}
};
}
