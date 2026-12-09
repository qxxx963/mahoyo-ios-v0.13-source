#include "../../runtime/read_text_fade.h"
#include <iostream>
int main(){for(unsigned ms:{0u,125u,250u,375u,500u})std::cout<<ms<<'\t'<<mahoyo::text::ReadFade::alpha8(ms)<<'\n';}
