#include "RenderReusePolicy.h"
#include <cassert>
#include <iostream>
#include <limits>
using namespace woh_ios::render_reuse;
int main(){
 unsigned n=0;
 for(unsigned b=0;b<32;++b){bool valid=b&1,active=b&2,pending=b&4,resources=b&8,sprites=b&16;assert(familyBlocks(valid,active,pending,resources,sprites)==(b!=1));++n;}
 for(unsigned b=0;b<512;++b){bool valid=b&1,window=b&2,child=b&4,wave=b&8,noise=b&16,rule=b&32,decimal=b&64,callback=b&128,extended=b&256;assert(layerBlocks(valid,window,child,wave,noise,rule,decimal,callback,extended)==(!valid||((b&248)!=0)||(!extended&&(b&6))));++n;}
 for(int i=-100;i<=100;++i)for(int j=0;j<4;++j){double offset=i+j*.25;assert(exactScroll(offset)==(i>=0&&j==0));++n;}
 assert(!exactScroll(std::numeric_limits<double>::infinity()));assert(!exactScroll(std::numeric_limits<double>::quiet_NaN()));
 std::cout<<n+2<<" particle, static layer and integer scroll policy cases passed\n";
}
