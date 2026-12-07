#ifdef NDEBUG
#undef NDEBUG
#endif
#include "../runtime/read_text_fade.h"
#include <cassert>
#include <iostream>
using mahoyo::text::ReadFade;
int main(){
    unsigned last=255;
    for(unsigned ms=0;ms<=500;++ms){unsigned a=ReadFade::alpha8(ms);assert(a<=last&&a>=100);last=a;}
    assert(ReadFade::alpha8(0)==255&&ReadFade::alpha8(250)==177&&ReadFade::alpha8(500)==100);
    ReadFade f;f.append(0,5);assert(f.active()&&f.json()=="[{\"from\":0,\"to\":5,\"alpha8\":255}]");
    f.step(100);f.append(5,12);assert(f.json()=="[{\"from\":0,\"to\":5,\"alpha8\":224},{\"from\":5,\"to\":12,\"alpha8\":255}]");
    f.append(12,12);f.step(400);assert(f.json()=="[{\"from\":5,\"to\":12,\"alpha8\":131}]");
    f.step(UINT64_MAX);assert(!f.active()&&f.json()=="[]");
    f.append(1,3);f.append(3,8,true);assert(!f.active());
    f.append(0,8);f.append(8,2);assert(!f.active());
    for(unsigned a=0;a<=500;++a)for(unsigned b=0;b<=500;b+=10){ReadFade t;t.append(0,3);t.step(a);t.step(b);assert(t.active()==(a+b<500));if(t.active())assert(t.json().find("\"alpha8\":"+std::to_string(ReadFade::alpha8(a+b)))!=std::string::npos);}
    std::cout<<"501 monotonic alpha samples; 25551 time partition cases; independent overlapping fades, inline runs, skip and reset passed\n";
}
