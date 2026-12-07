#include "vm/arithmetic_jit.h"
#include <cstdlib>
#include <iostream>
#include <cstring>
using namespace mahoyo::vm::jit;
static void check(bool b){if(!b){std::cerr<<"JIT regression\n";std::exit(1);}}
static uint32_t reference(uint32_t op,uint32_t a,uint32_t b){switch(op){case 0x20:return a+b;case 0x21:return a-b;case 0x22:return a*b;case 0x25:return a&b;case 0x26:return a|b;case 0x27:return a^b;case 0x29:return a<<(b&31);case 0x2a:return a>>(b&31);default:std::abort();}}
int main(int argc,char**argv){uint32_t out=0;for(auto k:kernels)check(!evaluate(k.opcode,1,2,out));
 if(argc==2&&std::strcmp(argv[1],"--execute-authorized-arm64")==0){check(enable());for(auto k:kernels)for(uint32_t a:{0u,1u,0xffffffffu,0x80000000u,0x12345678u})for(uint32_t b:{0u,1u,31u,32u,63u,0xffffffffu}){check(evaluate(k.opcode,a,b,out));check(out==reference(k.opcode,a,b));}check(!evaluate(0x23,1,1,out));std::cout<<"native JIT arithmetic comparison passed\n";}
 else{check(kernels.size()==8&&retInstruction==0xd65f03c0);check(!evaluate(0x23,1,0,out));std::cout<<"JIT disabled by default; fallback contract passed (no native execution)\n";}
}
