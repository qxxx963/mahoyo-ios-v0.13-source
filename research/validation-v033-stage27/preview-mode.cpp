#include "ReadingMode.h"
#include <iostream>
using namespace woh_ios::reading_mode;
int main(){for(int mode=0;mode<2;++mode)for(int n:{0,20,120,150,180}){Clock c;c.setMode(!mode,mode);for(int i=0;i<n;++i)c.step(1);int i=0;for(auto s:{c.ring(),c.icon(false),c.icon(true)})std::cout<<mode<<' '<<n<<' '<<i++<<' '<<s.src.x<<' '<<s.src.y<<' '<<s.src.w<<' '<<s.src.h<<' '<<s.dst.x<<' '<<s.dst.y<<' '<<s.dst.w<<' '<<s.dst.h<<' '<<s.alpha<<' '<<s.rotation<<'\n';}}
