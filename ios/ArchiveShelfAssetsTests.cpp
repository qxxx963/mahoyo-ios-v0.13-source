#include "ArchiveShelf.h"
#include "PackedAssets.h"
#include "PCMenuLayout.h"
#include <iostream>
#include <stdexcept>
using namespace woh_ios;
int main(int argc,char**argv){if(argc!=2)return 2;try{PackedAssets a(argv[1]);int images=0,crops=0;auto verify=[&](std::string n,int w,int h){auto im=a.image(n);if(im.width!=w||im.height!=h||im.rgba.size()!=size_t(w)*h*4)throw std::runtime_error(n+" dimensions");++images;return im;};for(int g=0;g<20;++g){auto b=archiveBooks[g];auto im=verify(archiveBookAsset(g),b.w*4,b.h);for(int s=0;s<4;++s){auto r=archiveBookCrop(g,s);if(!pcMenuCropFits(r,im.width,im.height))throw std::runtime_error("crop");size_t count=0;for(int y=0;y<b.h;++y)for(int x=int(r.x);x<int(r.x+r.w);++x)if(im.rgba[(size_t(y)*im.width+x)*4+3])++count;if(!count)throw std::runtime_error("empty crop");++crops;}}verify("archive_background.cbg",1920,1080);verify("archive_frame.cbg",1920,1080);for(std::string lang:{"zc","zt","ja","en"}){verify("archive_title_"+lang+".cbg",400,108);verify("archive_window_"+lang+".cbg",1296,480);verify("archive_back_"+lang+".cbg",1168,104);verify("archive_read_"+lang+".cbg",688,88);verify("archive_return_"+lang+".cbg",688,88);}std::cout<<images<<" real HFA images and "<<crops<<" nonempty book-state crops verified\n";}catch(std::exception&e){std::cerr<<e.what()<<'\n';return 1;}}
