#include "GlyphVertexPool.h"
#include <algorithm>
#include <iostream>
#include <stdexcept>
#include <random>
namespace gp=woh_ios::glyph_pool;
static void check(bool ok){if(!ok)throw std::runtime_error("vertex pool regression");}
int main(){size_t cases=0;
 for(size_t n=0;n<=woh_ios::glyph_draw::budget+4096;++n){auto c=gp::capacityFor(n);if(!n||n>woh_ios::glyph_draw::budget)check(!c);else check(c>=n&&c>=gp::minCapacity&&c<=woh_ios::glyph_draw::budget&&!(c&(c-1)));++cases;}
 gp::Pool p;std::array<gp::Lease,gp::slots> l;
 for(size_t i=0;i<gp::slots;++i){l[i]=p.acquire(10000*(i+1));check(bool(l[i]));p.allocated(l[i],gp::capacityFor(10000*(i+1)));check(p.valid(l[i]));}
 check(!p.acquire(1)&&p.busyCount()==4);
 // Out-of-order completion, including old/new passes in the same command.
 check(p.release(l[2],true));auto reused=p.acquire(20000);check(reused.index==l[2].index&&reused.serial!=l[2].serial);check(!p.release(l[2],true)&&p.valid(reused));
 p.purge();check(p.busyCount()==4);check(!p.acquire(1));check(p.release(l[1],true)&&!p.entries[l[1].index].capacity);auto fresh=p.acquire(8192);check(fresh.index==l[1].index);p.allocated(fresh,gp::capacityFor(8192));check(p.release(fresh,true)&&p.entries[fresh.index].capacity==gp::minCapacity);check(p.release(reused,false));check(p.release(l[0],true)&&p.release(l[3],true));check(p.bytes()==gp::minCapacity);p.purge();check(!p.bytes());++cases;
 std::mt19937 rng(424);std::array<gp::Lease,gp::slots> live{};
 for(size_t step=0;step<100000;++step){
  const auto op=rng()%5;
  if(op<2){size_t n=1+rng()%woh_ios::glyph_draw::budget;auto lease=p.acquire(n);if(lease){check(!live[lease.index]);live[lease.index]=lease;if(p.entries[lease.index].capacity<n)p.allocated(lease,gp::capacityFor(n));check(p.entries[lease.index].capacity>=n);}else check(p.busyCount()==gp::slots);}
  else if(op<4){size_t i=rng()%gp::slots;if(live[i]){auto prev=live[i];bool ok=op==2;check(p.release(prev,ok));live[i]={};check(!p.release(prev,true));if(!ok)check(!p.entries[i].capacity);}}
  else p.purge();
  size_t count=0;for(size_t i=0;i<gp::slots;++i){check(p.entries[i].busy==bool(live[i]));if(live[i]){check(p.valid(live[i]));++count;}else check(!p.entries[i].discard);}
  check(p.busyCount()==count&&p.bytes()<=gp::slots*woh_ios::glyph_draw::budget);++cases;
 }
 std::cout<<cases<<" vertex pool policy cases passed (size classes, exclusive leases, stale completions, purge, bounded capacity)\n";
}
