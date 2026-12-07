#include "arithmetic_jit.h"
#ifndef __has_feature
#define __has_feature(x) 0
#endif
#if defined(WOH_EXPERIMENTAL_JIT) && (defined(__aarch64__) || defined(__arm64__)) && (defined(__APPLE__) || defined(__linux__))
#include <sys/mman.h>
#include <unistd.h>
#include <cstring>
#if defined(__APPLE__)
#include <libkern/OSCacheControl.h>
#if __has_feature(ptrauth_calls)
#include <ptrauth.h>
#endif
#endif
#define WOH_NATIVE_JIT 1
#endif
namespace mahoyo::vm::jit {
namespace {
#if defined(WOH_NATIVE_JIT)
struct Page {
 void* address=nullptr; size_t size=0;
 ~Page(){if(address)munmap(address,size);}
};
thread_local Page page;
thread_local const char* message="disabled (explicit opt-in required)";
#else
thread_local const char* message="not built or not ARM64";
#endif
}
const char* status(){return message;}
bool enable(){
#if defined(WOH_NATIVE_JIT)
 if(page.address)return true;
 const long bytes=sysconf(_SC_PAGESIZE);
 if(bytes<static_cast<long>(kernels.size()*8)){message="invalid page size";return false;}
 void* p=mmap(nullptr,static_cast<size_t>(bytes),PROT_READ|PROT_WRITE,MAP_PRIVATE|MAP_ANON,-1,0);
 if(p==MAP_FAILED){message="allocation denied; interpreter";return false;}
 auto* words=static_cast<uint32_t*>(p);
 for(size_t i=0;i<kernels.size();++i){words[2*i]=kernels[i].instruction;words[2*i+1]=retInstruction;}
 // Never request RWX. This does not grant iOS execution permission; use only
 // in an explicitly authorized development process. A denied mprotect falls back.
 if(mprotect(p,static_cast<size_t>(bytes),PROT_READ|PROT_EXEC)!=0){munmap(p,static_cast<size_t>(bytes));message="RX denied; interpreter";return false;}
#if defined(__APPLE__)
 sys_icache_invalidate(p,kernels.size()*8);
#else
 __builtin___clear_cache(static_cast<char*>(p),static_cast<char*>(p)+kernels.size()*8);
#endif
 page.address=p;page.size=static_cast<size_t>(bytes);message="experimental arithmetic JIT mapped (execution not verified)";return true;
#else
 return false;
#endif
}
bool evaluate(uint32_t op,uint32_t a,uint32_t b,uint32_t& result){
#if defined(WOH_NATIVE_JIT)
 if(!page.address)return false;
 for(size_t i=0;i<kernels.size();++i)if(kernels[i].opcode==op){
  using Function=uint32_t(*)(uint32_t,uint32_t);
  void* entry=static_cast<char*>(page.address)+i*8;
#if defined(__APPLE__) && __has_feature(ptrauth_calls)
  auto fn=reinterpret_cast<Function>(ptrauth_sign_unauthenticated(entry,ptrauth_key_function_pointer,0));
#else
  auto fn=reinterpret_cast<Function>(entry);
#endif
  result=fn(a,b);return true;
 }
#else
 (void)op;(void)a;(void)b;(void)result;
#endif
 return false;
}
}
