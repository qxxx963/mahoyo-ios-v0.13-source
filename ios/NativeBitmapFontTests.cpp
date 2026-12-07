#include "NativeBitmapFont.h"
#include <cassert>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <iterator>
using namespace woh_ios::bitmap_font;
static std::vector<uint8_t> read(const std::filesystem::path&p){std::ifstream f(p,std::ios::binary);if(!f)throw std::runtime_error("Missing file");return {(std::istreambuf_iterator<char>(f)),{}};}
int main(int argc,char**argv){
 for(int a=0;a<16;++a)assert(enabled(a&1,a&2,a&4,a&8)==(a==9));
 assert(candidate(u"魔",false,false)==0x9b54);assert(!candidate(u"魔",true,false));assert(!candidate(u"魔",false,true));assert(!candidate(u"魔法",false,false));assert(!candidate(u"A",false,false));assert(!candidate(u"。",false,false));assert(!candidate(u"\U00020000",false,false));
 std::vector<uint8_t> a(1024*1024);a[0]=255;a[512*1024]=255;a[512*1024+1]=128;auto m=extract(a,{0,0,0,2,2});assert(m&&m->fill[0]==0&&m->fill[1]==255&&m->edge[1]==127);assert(!extract(a,{0,1023,0,2,2}));assert(!extract(a,{0,0,511,2,2}));assert(!extract(a,{0,2,2,2,2}));a[512*1024]=0;a[512*1024+1]=0;assert(!extract(a,{0,0,0,2,2}));
 int reads=0;Store unavailable([&](const std::string&)->std::vector<uint8_t>{++reads;throw std::runtime_error("missing");});assert(!unavailable.glyph(0x9b54)&&!unavailable.glyph(0x6cd5)&&reads==1);
 std::cout<<"16 rendering policy combinations, token selection, inverse masks, malformed bounds and missing index passed\n";
 if(argc>1){std::filesystem::path root=argv[1];size_t loads=0;Store font([&](const std::string&n){++loads;return read(root/n);});auto raw=read(root/"Font020001.ccit");auto idx=woh_ios::font_index::parse(mahoyo::assets::decodeLenzu({raw.data(),raw.size()}));std::map<uint32_t,std::vector<uint32_t>> pages;size_t verified=0,fallback=0;for(auto [cp,id]:idx.glyphs){if(candidate(std::u16string(1,char16_t(cp)),false,false)&&cp<=0xffff)pages[woh_ios::font_index::cell(idx,cp)->page].push_back(cp);}
 for(auto&[page,cps]:pages)for(auto cp:cps){auto mask=font.glyph(cp);if(mask){assert(mask->w==73&&mask->h==73&&mask->fill.size()==73*73&&mask->edge.size()==73*73);++verified;}else ++fallback;assert(font.cachedPages()<=8);}
 assert(verified>3000);for(uint32_t cp:{0x9b54,0x6cd5,0x4f7f,0x4e4b,0x591c})assert(font.glyph(cp));assert(!font.glyph(0x10ffff));
 size_t failedReads=0;Store broken([&](const std::string&n){if(n!="Font020001.ccit"){++failedReads;return std::vector<uint8_t>{};}return raw;});assert(!broken.glyph(0x9b54)&&!broken.glyph(0x9b54)&&failedReads==1);font.clearPages();assert(font.cachedPages()==0);assert(font.glyph(0x9b54));
 std::cout<<"reference normal simplified Han glyph masks: "<<verified<<" accepted, "<<fallback<<" fallback, "<<pages.size()<<" atlas pages, "<<loads<<" reads; 8-page cache bound, missing page and cache clear passed\n";
 }
}
