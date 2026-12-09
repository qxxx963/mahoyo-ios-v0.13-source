#include "SteamAccessors.h"
#include <capstone/capstone.h>
#include <map>
#include <algorithm>
#include <cstring>
namespace woh_ios::steam {
static void require(bool ok){if(!ok)throw std::runtime_error("Unsupported Steam metadata accessor");}
static uint64_t mask(unsigned n){require(n==1||n==2||n==4||n==8);return n==8?UINT64_MAX:(uint64_t(1)<<(n*8))-1;}
static uint64_t sx(uint64_t v,unsigned n){uint64_t m=mask(n);v&=m;return v&(uint64_t(1)<<(n*8-1))?v|~m:v;}
static Bytes encode(uint64_t v,size_t n){require(n<=8);Bytes b(n);for(size_t i=0;i<n;++i)b[i]=uint8_t(v>>(8*i));return b;}
static std::pair<int,int> regSpec(x86_reg r){
#define R(a,b,c,d,i) case X86_REG_##a:return {i,8};case X86_REG_##b:return {i,4};case X86_REG_##c:return {i,2};case X86_REG_##d:return {i,1};
 switch(r){R(RAX,EAX,AX,AL,0) R(RCX,ECX,CX,CL,1) R(RDX,EDX,DX,DL,2) R(RBX,EBX,BX,BL,3) R(RSP,ESP,SP,SPL,4) R(RBP,EBP,BP,BPL,5) R(RSI,ESI,SI,SIL,6) R(RDI,EDI,DI,DIL,7) R(R8,R8D,R8W,R8B,8) R(R9,R9D,R9W,R9B,9) R(R10,R10D,R10W,R10B,10) R(R11,R11D,R11W,R11B,11) R(R12,R12D,R12W,R12B,12) R(R13,R13D,R13W,R13B,13) R(R14,R14D,R14W,R14B,14) R(R15,R15D,R15W,R15B,15) default:throw std::runtime_error("Unsupported metadata register");}
#undef R
}
struct Ins{unsigned id;uint64_t next;cs_x86 x;};
struct Accessors::Impl {
 const Pe& pe;csh handle=0;std::map<uint64_t,Ins> cache;std::array<uint64_t,16> r{},defined{};bool zero=false,sign=false,carry=false,overflow=false,valid=false;uint64_t lastIp=0;
 explicit Impl(const Pe& p):pe(p){require(cs_open(CS_ARCH_X86,CS_MODE_64,&handle)==CS_ERR_OK);if(cs_option(handle,CS_OPT_DETAIL,CS_OPT_ON)!=CS_ERR_OK){cs_close(&handle);require(false);}}
 ~Impl(){cs_close(&handle);}
 const Ins& instruction(uint64_t ip){lastIp=ip;auto it=cache.find(ip);if(it!=cache.end())return it->second;require(ip>=BASE&&ip-BASE<=INT32_MAX);auto bytes=pe.rva(ip-BASE,15);cs_insn* out=nullptr;size_t n=cs_disasm(handle,bytes.data(),bytes.size(),ip,1,&out);if(n!=1||!out||!out->detail){if(out)cs_free(out,n);require(false);}Ins i{out->id,ip+out->size,out->detail->x86};cs_free(out,n);require(i.x.addr_size==8);require(!i.x.prefix[1]);require(i.x.prefix[0]==0||i.id==X86_INS_MOVDQA||i.id==X86_INS_MOVDQU);return cache.emplace(ip,i).first->second;}
 uint64_t reg(x86_reg id){if(id==X86_REG_INVALID||id==X86_REG_RIZ)return 0;auto [i,n]=regSpec(id);auto m=mask(n);require((defined[i]&m)==m);return r[i]&m;}
 void reg(x86_reg id,uint64_t v){auto [i,n]=regSpec(id);auto m=mask(n);r[i]=n>=4?v&m:(r[i]&~m)|(v&m);defined[i]=n>=4?UINT64_MAX:defined[i]|m;}
 const cs_x86_op& op(const Ins& i,int n){require(n>=0&&n<i.x.op_count);return i.x.operands[n];}
 uint64_t address(const Ins& i,const cs_x86_op& o){require(o.type==X86_OP_MEM&&o.mem.segment==X86_REG_INVALID);if(o.mem.base==X86_REG_RIP)return i.next+uint64_t(o.mem.disp);return reg(o.mem.base)+reg(o.mem.index)*uint64_t(o.mem.scale)+uint64_t(o.mem.disp);}
 uint64_t read(const Ins& i,int j){auto& o=op(i,j);if(o.type==X86_OP_REG)return reg(o.reg);if(o.type==X86_OP_IMM)return uint64_t(o.imm);if(o.type==X86_OP_MEM){auto a=address(i,o);require(a>=BASE&&a-BASE<=INT32_MAX);return pe.integer(a-BASE,o.size);}require(false);return 0;}
 void put(const Ins& i,uint64_t v){auto& o=op(i,0);require(o.type==X86_OP_REG);reg(o.reg,v);}
 void flags(uint64_t a,uint64_t b,uint64_t result,unsigned n,bool sub){auto m=mask(n),top=uint64_t(1)<<(n*8-1);a&=m;b&=m;result&=m;zero=!result;sign=bool(result&top);carry=sub?a<b:result<a;overflow=bool((sub?(a^b):~(a^b))&(a^result)&top);valid=true;}
 int loop(int effect){require(effect>=1&&effect<=8372);r.fill(0);defined.fill(0);r[1]=effect;defined[1]=0xffff;valid=false;uint64_t ip=BASE+0xa44d0;for(int step=0;step<10000;++step){require(ip>=BASE+0xa44d0&&ip<BASE+0xa4c58);auto& i=instruction(ip);ip=i.next;require(ip<=BASE+0xa4c58);auto id=i.id;if(id==X86_INS_RET){require(i.x.op_count==0);return int32_t(reg(X86_REG_EAX));}
 if(id==X86_INS_MOV||id==X86_INS_MOVABS||id==X86_INS_MOVZX||id==X86_INS_MOVSX||id==X86_INS_MOVSXD){auto v=read(i,1);if(id==X86_INS_MOVSX||id==X86_INS_MOVSXD)v=sx(v,op(i,1).size);put(i,v);}
 else if(id==X86_INS_LEA)put(i,address(i,op(i,1)));
 else if(id==X86_INS_XOR&&op(i,0).type==X86_OP_REG&&op(i,1).type==X86_OP_REG&&op(i,0).reg==op(i,1).reg){put(i,0);flags(0,0,0,op(i,0).size,false);}
 else if(id==X86_INS_CMP||id==X86_INS_SUB||id==X86_INS_ADD||id==X86_INS_DEC){auto a=read(i,0),b=id==X86_INS_DEC?uint64_t(1):read(i,1);bool sub=id!=X86_INS_ADD,old=carry,was=valid;auto result=sub?a-b:a+b;flags(a,b,result,op(i,0).size,sub);if(id==X86_INS_DEC){require(was);carry=old;}if(id!=X86_INS_CMP)put(i,result);}
 else if(id==X86_INS_JMP)ip=read(i,0);
 else{require(valid);bool take=false;switch(id){case X86_INS_JE:take=zero;break;case X86_INS_JNE:take=!zero;break;case X86_INS_JA:take=!carry&&!zero;break;case X86_INS_JG:take=!zero&&sign==overflow;break;default:require(false);}if(take)ip=read(i,0);}}
 require(false);return 0;}
 static constexpr uint64_t STACK=0x1000000,CATALOG=BASE+0x3c3a60;
 static bool inside(uint64_t address,uint64_t base,size_t count,size_t n){return n<=count&&address>=base&&address-base<=count-n;}
 Bytes localRead(uint64_t a,size_t n,const Archive& out,const Bytes& stack){if(inside(a,STACK,stack.size(),n))return Bytes(stack.begin()+(a-STACK),stack.begin()+(a-STACK)+n);if(inside(a,CATALOG,out.rows.size(),n))return Bytes(out.rows.begin()+(a-CATALOG),out.rows.begin()+(a-CATALOG)+n);require(a>=BASE&&a-BASE<=INT32_MAX);return pe.rva(a-BASE,n);}
 void localWrite(uint64_t a,const Bytes& b,Archive& out,Bytes& stack){if(inside(a,STACK,stack.size(),b.size()))std::copy(b.begin(),b.end(),stack.begin()+(a-STACK));else if(inside(a,CATALOG,out.rows.size(),b.size()))std::copy(b.begin(),b.end(),out.rows.begin()+(a-CATALOG));else require(false);}
 Archive archive(){Archive out;out.rows=pe.rva(0x3c3a60,out.rows.size());Bytes stack(4096);std::array<Bytes,2> vectors{Bytes(16),Bytes(16)};r.fill(0);defined.fill(UINT64_MAX);reg(X86_REG_RSP,STACK+2048);int exits=0,cookies=0;uint64_t ip=BASE+0x1e50;
 for(int step=0;step<2000;++step){require(ip>=BASE+0x1e50&&ip<=BASE+0x40bd);auto& i=instruction(ip);ip=i.next;auto id=i.id;if(id==X86_INS_RET){require(i.x.op_count==0&&out.flags.size()==73&&exits==1&&cookies==1&&out.value(73,0,4)==0xffffffff);return out;}if(id==X86_INS_NOP)continue;
 if(id==X86_INS_CALL){require(op(i,0).type==X86_OP_IMM);auto target=read(i,0)-BASE;if(target==0x143b0){auto dest=reg(X86_REG_RCX)-CATALOG-56,first=reg(X86_REG_RDX),last=reg(X86_REG_R8);require(dest==out.flags.size()*80&&last>=first&&last-first>=4&&last-first<=64&&(last-first)%4==0);std::vector<int> f;for(auto a=first;a<last;a+=4)f.push_back(int32_t(little(localRead(a,4,out,stack),0,4)));out.flags.push_back(f);reg(X86_REG_RAX,reg(X86_REG_RCX));}else if(target==0x17da04)++exits;else if(target==0x17d5c0)++cookies;else require(false);continue;}
 if(id==X86_INS_PUSH){require(op(i,0).type==X86_OP_REG);auto sp=reg(X86_REG_RSP)-8;localWrite(sp,encode(read(i,0),8),out,stack);reg(X86_REG_RSP,sp);}
 else if(id==X86_INS_POP){auto sp=reg(X86_REG_RSP);put(i,little(localRead(sp,8,out,stack),0,8));reg(X86_REG_RSP,sp+8);}
 else if(id==X86_INS_MOV||id==X86_INS_MOVABS){auto& a=op(i,0);auto& b=op(i,1);auto v=b.type==X86_OP_MEM?little(localRead(address(i,b),b.size,out,stack),0,b.size):read(i,1);if(a.type==X86_OP_MEM)localWrite(address(i,a),encode(v,a.size),out,stack);else put(i,v);}
 else if(id==X86_INS_LEA)put(i,address(i,op(i,1)));
 else if(id==X86_INS_XOR)put(i,read(i,0)^read(i,1));
 else if(id==X86_INS_ADD||id==X86_INS_SUB)put(i,id==X86_INS_ADD?read(i,0)+read(i,1):read(i,0)-read(i,1));
 else if(id==X86_INS_XORPS){require(op(i,0).type==X86_OP_REG&&op(i,1).type==X86_OP_REG&&op(i,0).reg==X86_REG_XMM0&&op(i,1).reg==X86_REG_XMM0);vectors[0].assign(16,0);}
 else if(id==X86_INS_MOVDQA||id==X86_INS_MOVDQU){auto& a=op(i,0);auto& b=op(i,1);if(a.type==X86_OP_MEM){require(b.type==X86_OP_REG);int n=int(b.reg)-X86_REG_XMM0;require(n>=0&&n<2);localWrite(address(i,a),vectors[n],out,stack);}else{require(a.type==X86_OP_REG&&b.type==X86_OP_MEM);int n=int(a.reg)-X86_REG_XMM0;require(n>=0&&n<2);vectors[n]=localRead(address(i,b),16,out,stack);}}
 else require(false);}
 require(false);return out;}
};
Accessors::Accessors(const Pe& p):impl(new Impl(p)){}Accessors::~Accessors()=default;int Accessors::loop(int n){try{return impl->loop(n);}catch(const std::exception& e){throw std::runtime_error("Effect "+std::to_string(n)+" accessor IP "+std::to_string(impl->lastIp)+": "+e.what());}}Archive Accessors::archive(){try{return impl->archive();}catch(const std::exception& e){throw std::runtime_error("Archive accessor IP "+std::to_string(impl->lastIp)+": "+e.what());}}
}
