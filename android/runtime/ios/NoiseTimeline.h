#pragma once
// Native NoiseClock.java: single flip when due, not catch-up on missed draws.
#include <cstdint>
#include <stdexcept>
namespace woh_ios {
struct NoiseTimeline {
 int selector=0,period=0,orientation=0;uint64_t last=0,serial=0;uint32_t phase=0;int64_t nextDue=0;
 bool sample(int s,int p,uint64_t now){
  if(s<1||s>2||(p!=50&&p!=100&&p!=150))throw std::runtime_error("Invalid noise selector/period");
  if(serial&&(s!=selector||p!=period||now<last))throw std::runtime_error("Noise token reused or clock reversed");
  selector=s;period=p;if(last==0)phase=0;else phase+=uint32_t(now-last);last=now;
  // Native phase is signed int, compared unsigned after extension to long.
  int64_t signedPhase=phase<=INT32_MAX?int64_t(phase):int64_t(phase)-4294967296LL;
  if(!serial||uint64_t(nextDue)<=uint64_t(signedPhase)){
   orientation=int(serial&3);++serial;nextDue=signedPhase-signedPhase%p+p;return true;
  }return false;
 }
};
}
