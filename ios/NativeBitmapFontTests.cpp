#include "NativeBitmapFont.h"
#include <cassert>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <iterator>
using namespace woh_ios::bitmap_font;
static std::vector<uint8_t> read(const std::filesystem::path&p){std::ifstream f(p,std::ios::binary);if(!f)throw std::runtime_error("Missing file");return {(std::istreambuf_iterator<char>(f)),{}};}
int main(int argc,char**argv){
 for(unsigned l=0;l<4;++l)for(int a=0;a<8;++a)assert(enabled(a&1,a&2,a&4,Locale(l))==((a&1)&&!(a&4)&&!(l==2&&(a&2))));
 assert(locale("ja")==Locale::ja&&locale("en")==Locale::en&&locale("zh-Hans")==Locale::zc&&locale("zh-Hant")==Locale::zt&&!locale("other"));
 assert(candidate(u"魔",false)==0x9b54);assert(!candidate(u"魔",true));assert(!candidate(u"魔法",false));assert(candidate(u"A",false)==65);assert(candidate(u"。",false)==0x3002);assert(!candidate(u"\U00020000",false));assert(!candidate(u" ",false)&&!candidate(u"\u3000",false)&&!candidate(u"\n",false));
 std::set<uint32_t> keys;for(unsigned l=0;l<4;++l)for(bool italic:{false,true})assert(keys.insert(glyphKey(Locale(l),italic,0x9b54)).second);assert(drawWidth(36,73,73)==36&&drawWidth(73,73,52)==52&&drawWidth(73,0,52)==0);
 std::vector<uint8_t> a(1024*1024);a[0]=255;a[512*1024]=255;a[512*1024+1]=128;auto m=extract(a,{0,0,0,2,2});assert(m&&m->fill[0]==0&&m->fill[1]==255&&m->edge[1]==127);assert(!extract(a,{0,1023,0,2,2}));assert(!extract(a,{0,0,511,2,2}));assert(!extract(a,{0,2,2,2,2}));a[512*1024]=0;a[512*1024+1]=0;assert(!extract(a,{0,0,0,2,2}));
 int reads=0;Store unavailable([&](const std::string&)->std::vector<uint8_t>{++reads;throw std::runtime_error("missing");});assert(!unavailable.glyph(Locale::zc,false,0x9b54)&&!unavailable.glyph(Locale::zc,false,0x6cd5)&&reads==2);unavailable.clearPages();assert(!unavailable.glyph(Locale::zc,false,0x9b54)&&reads==4);
 std::cout<<"32 rendering policy combinations; scalar selection, style/locale keys, aspect, inverse masks, malformed bounds, missing index and retry passed\n";
 if(argc>1){std::filesystem::path root=argv[1];size_t loads=0,total=0,accepted=0,allPages=0;Store font([&](const std::string&n){++loads;return read(root/n);});
 for(unsigned l=0;l<4;++l)for(unsigned f=0;f<3;++f){auto cfg=profile(Locale(l),Face(f));auto raw=read(root/cfg.index);auto idx=woh_ios::font_index::parse(mahoyo::assets::decodeLenzu({raw.data(),raw.size()}));std::map<uint32_t,std::vector<uint32_t>> pages;size_t verified=0,fallback=0;for(auto [cp,id]:idx.glyphs)pages[woh_ios::font_index::cell(idx,cp)->page].push_back(cp);
  for(auto&[page,cps]:pages)for(auto cp:cps){auto mask=font.verifyFace(Locale(l),Face(f),cp);if(mask){auto rect=woh_ios::font_index::cell(idx,cp).value();assert(mask->w==rect.w&&mask->h==73&&mask->fill.size()==rect.w*73&&mask->edge.size()==rect.w*73);++verified;}else ++fallback;assert(font.cachedPages()<=8);}
  assert(verified>0&&verified+fallback==idx.glyphs.size());assert(pages.size()==cfg.pages);total+=idx.glyphs.size();accepted+=verified;allPages+=pages.size();std::cout<<cfg.index<<" "<<verified<<" accepted, "<<fallback<<" fallback, "<<pages.size()<<" pages\n";
 }
 for(uint32_t cp:{0x9b54,0x6cd5,0x4f7f,0x4e4b,0x591c})assert(font.glyph(Locale::zc,false,cp));assert(font.glyph(Locale::en,false,65));assert(font.glyph(Locale::en,true,65));assert(!font.glyph(Locale::zc,false,0x10ffff));font.clearPages();assert(font.cachedPages()==0);assert(font.glyph(Locale::zc,false,0x9b54));
 size_t failedReads=0;Store broken([&](const std::string&n){if(n=="Font020001.ccit")return read(root/n);if(n=="Font020000.ccit")return read(root/n);++failedReads;return std::vector<uint8_t>{};});assert(!broken.glyph(Locale::zc,false,0x9b54)&&!broken.glyph(Locale::zc,false,0x9b54)&&failedReads==1);
 std::cout<<"TOTAL "<<accepted<<"/"<<total<<" masks; "<<allPages<<" atlas pages; "<<loads<<" resource reads; global eight-page bound, missing page and cache reset passed\n";
 }
}
