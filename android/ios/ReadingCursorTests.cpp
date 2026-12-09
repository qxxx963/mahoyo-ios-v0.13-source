#include "ReadingCursor.h"
#include <cassert>
#include <iostream>
using namespace woh_ios::reading_cursor;
int main(){for(bool page:{false,true})for(unsigned n=0;n<4000;++n){auto c=cell(page,n);assert(c.x>=0&&c.y>=0&&c.x+c.w<=c.atlasW&&c.y+c.h<=c.atlasH);assert(c.h==(page||n%40<20?45:44));}Clock c;c.update(0);assert(!c.alpha8()&&!c.frame());for(int i=1;i<=10;++i)c.update(i/60.);assert(c.alpha8()==255&&c.frame()==3);auto sig=c.signature();c.suspend();c.update(1000);assert(c.signature()==sig);c.update(1000+1./60);assert(c.alpha8()==255);c.reset();c.update(0);c.update(10);assert(c.frame()==0&&c.alpha8()==255);c.reset();c.update(10);c.update(9);assert(c.alpha8()==0);std::cout<<"PASS: 8000 cell bounds, fade, pause, reset, capped frame advance and clock rollback\n";}
