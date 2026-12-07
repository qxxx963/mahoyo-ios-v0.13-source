#include "NativeFontAtlas.h"
#include "NativeFontIndex.h"
#include <fstream>
#include <iostream>
#include <filesystem>
#include <iterator>
using namespace woh_ios::font_index;
std::vector<uint8_t> read(std::filesystem::path p){std::ifstream f(p,std::ios::binary);return {(std::istreambuf_iterator<char>(f)),{}};}
int main(int argc,char**argv){if(argc!=3){std::cerr<<"usage: font_sample <unpacked-data00100> <private-output-directory>\n";return 2;}std::filesystem::path root=argv[1],out=argv[2];std::filesystem::create_directories(out);auto d=read(root/"Font020001.ccit");auto idx=parse(mahoyo::assets::decodeLenzu({d.data(),d.size()}));int j=0;for(uint32_t cp:{0x9b54,0x6cd5,0x4f7f,0x4e4b,0x591c}){auto r=cell(idx,cp).value();char n[64];snprintf(n,sizeof n,"FONT_zc_%03d.mzp",r.page);auto data=read(root/n);auto old=mahoyo::assets::decodeImage({data.data(),data.size()}),fixed=decodeFontAtlas(data);for(int mode=0;mode<3;++mode){auto q=mode==2?outline(r):r;auto &img=mode==0?old:fixed;std::ofstream f(out/("glyph-"+std::to_string(j)+"-"+std::to_string(mode)+".rgba"),std::ios::binary);if(!f)throw std::runtime_error("Cannot create private glyph sample");for(uint32_t y=q.y;y<q.y+q.h;++y)f.write((char*)img.rgba.data()+(y*1024+q.x)*4,q.w*4);}++j;}}
