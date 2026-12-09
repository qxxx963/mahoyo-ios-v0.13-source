#include "NativeFontIndex.h"
#include "NativeFontAtlas.h"
#include "asset_codecs.h"
#include <filesystem>
#include <fstream>
#include <iostream>
#include <iterator>
#include <cassert>
#include <array>
#include <cstdio>
using namespace woh_ios::font_index;
static std::vector<uint8_t> read(const std::filesystem::path&p){std::ifstream f(p,std::ios::binary);if(!f)throw std::runtime_error("Missing font test file");return {(std::istreambuf_iterator<char>(f)),{}};}
static void put(std::vector<uint8_t>&b,uint32_t n){for(int j=0;j<4;++j)b.push_back(uint8_t(n>>(j*8)));}
static void reject(std::vector<uint8_t> b){try{parse(b);}catch(const std::runtime_error&){return;}throw std::runtime_error("Invalid CCIT accepted");}
// Reference data00100: validate actual simplified-Chinese atlas pages, not substitute fonts.
static void verifyChineseAtlases(const std::filesystem::path&root){
 const std::array<const char*,4> maps{"Font020000.ccit","Font020001.ccit","Font020100.ccit","Font020200.ccit"};
 const std::array<const char*,4> names{"FONT_zc_H%02d.mzp","FONT_zc_%03d.mzp","FONT_zc_italic_%02d.mzp","FONT_zc_font3_%02d.mzp"};
 const std::array<int,4> counts{2,35,3,13};size_t pages=0,rects=0,cells=0,samples=0;
 for(size_t k=0;k<maps.size();++k){auto raw=read(root/maps[k]);auto idx=parse(mahoyo::assets::decodeLenzu({raw.data(),raw.size()}));
  for(auto [cp,id]:idx.glyphs){auto r=cell(idx,cp).value(),edge=outline(r);assert(r.page<uint32_t(counts[k])&&r.x+r.w<=1024&&edge.y+edge.h<=1024);++cells;if(!idx.rects.empty())++rects;}
  for(int j=0;j<counts[k];++j){char name[64];std::snprintf(name,sizeof name,names[k],j);auto data=read(root/name);auto im=decodeFontAtlas(data);assert(im.width==1024&&im.height==1024&&im.rgba.size()==4*1024*1024);++pages;
   if(k==1)for(uint32_t cp:{0x9b54,0x6cd5,0x4f7f,0x4e4b,0x591c}){auto r=cell(idx,cp).value();if(r.page!=uint32_t(j))continue;auto count=[&](Rect q){size_t count=0;for(uint32_t y=q.y;y<q.y+q.h;++y)for(uint32_t x=q.x;x<q.x+q.w;++x)count+=im.rgba[(size_t(y)*1024+x)*4+3]>0;return count;};std::cerr<<"glyph "<<cp<<" fill="<<count(r)<<" edge="<<count(outline(r))<<"\n";assert(count(r)>0&&count(r)<size_t(r.w)*r.h&&count(outline(r))>=count(r)&&count(outline(r))<size_t(r.w)*r.h);++samples;}
  }
  if(k==1){assert(idx.rects.empty()&&idx.glyphs.size()<=size_t(counts[k])*98);assert(idx.glyphs.count(0x9b54)&&idx.glyphs.count(0x6cd5)&&idx.glyphs.count(0x4e2d));}
 }
 assert(samples==5);std::cout<<pages<<" Chinese font atlas pages decoded with font-specific palette; "<<rects<<" explicit rects, "<<cells<<" fill/outline bounds, "<<samples<<" nonempty title glyphs passed\n";
}
int main(int argc,char**argv){std::vector<uint8_t> b;for(uint32_t i:{2,8,0xe4b8ad,1,65,0,2,20,0,0,0,73,73,1,951,438,73,73})put(b,i);auto v=parse(b);assert(v.glyphs.at(0x4e2d)==1&&v.glyphs.at(65)==0&&v.rects[1].page==1);for(size_t i=0;i<b.size();++i)reject({b.begin(),b.begin()+i});auto bad=b;bad[12]=2;reject(bad);bad=b;bad[8]=0xff;reject(bad);bad=b;bad[bad.size()-8]=74;reject(bad);assert(scalar(0xf09f9880)==0x1f600);std::cout<<"Synthetic CCIT index, UTF-8, bounds, and truncation tests passed\n";
 if(argc>1){size_t files=0,glyphs=0,rects=0;for(auto&e:std::filesystem::directory_iterator(argv[1])){if(e.path().extension()!=".ccit")continue;auto d=read(e.path());auto raw=mahoyo::assets::decodeLenzu({d.data(),d.size()});auto idx=parse(raw);++files;glyphs+=idx.glyphs.size();rects+=idx.rects.size();std::cout<<e.path().filename().string()<<" "<<idx.glyphs.size()<<" "<<idx.rects.size()<<"\n";}assert(files==16);std::cout<<files<<" CCIT files, "<<glyphs<<" mappings, "<<rects<<" rectangles passed\n";verifyChineseAtlases(argv[1]);}}
