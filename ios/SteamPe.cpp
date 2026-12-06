#include "SteamPe.h"
#include <algorithm>
#include <fstream>
#include <cstring>
#include <iomanip>
#include <sstream>
#ifdef __APPLE__
#include <CommonCrypto/CommonDigest.h>
#include <CommonCrypto/CommonCryptor.h>
#else
#include <openssl/evp.h>
#include <memory>
#endif
namespace woh_ios::steam {
static void check(bool ok){if(!ok)throw std::runtime_error("Invalid original Steam executable metadata");}
uint64_t little(const Bytes& b,size_t at,size_t n){check(n>=1&&n<=8&&at<=b.size()&&n<=b.size()-at);uint64_t v=0;for(size_t i=0;i<n;++i)v|=uint64_t(b[at+i])<<(8*i);return v;}
std::string sha256(const Bytes& b){unsigned char hash[32];
#ifdef __APPLE__
 check(b.size()<=UINT32_MAX);CC_SHA256(b.data(),static_cast<CC_LONG>(b.size()),hash);
#else
 unsigned int n=0;check(EVP_Digest(b.data(),b.size(),hash,&n,EVP_sha256(),nullptr)==1&&n==32);
#endif
 std::ostringstream s;s<<std::hex<<std::setfill('0');for(auto x:hash)s<<std::setw(2)<<unsigned(x);return s.str();}
static Bytes load(const std::filesystem::path& path){auto n=std::filesystem::file_size(path);check(n>=128&&n<=64*1024*1024);Bytes b(n);std::ifstream f(path,std::ios::binary);check(bool(f.read(reinterpret_cast<char*>(b.data()),b.size())));return b;}
Pe::Pe(const std::filesystem::path& file):Pe(load(file)){}
Pe::Pe(Bytes bytes,const std::string& ignoredLegacyDigest):data(std::move(bytes)){
 (void)ignoredLegacyDigest; // Kept only for source compatibility with older tests; never used as a gate.
 check(data.size()>=128&&data.size()<=64*1024*1024);
 // Do not pin an executable to a whole-file digest. Detect an already-decoded
 // metadata code section structurally; all PE/RVA/table bounds are still checked.
 check(little(data,0,2)==0x5a4d);size_t p=little(data,0x3c,4);check(little(data,p,4)==0x4550&&little(data,p+4,2)==0x8664);count=little(data,p+6,2);size_t n=little(data,p+20,2);optional=p+24;check(count>=1&&count<=96&&n>=136&&little(data,optional,2)==0x20b);sections=optional+n;check(sections<=data.size()&&count*40<=data.size()-sections);resources=little(data,optional+128,4);
 try { auto code=rva(0x1000,16); predecoded=(code[0]==0x48 && (code[1]==0x83||code[1]==0x8d||code[1]==0x89||code[1]==0x81)); } catch(...) { predecoded=false; }
}
size_t Pe::offset(uint64_t address,size_t n)const{for(size_t i=0;i<count;++i){size_t at=sections+i*40;uint64_t base=little(data,at+12,4),size=little(data,at+16,4),start=little(data,at+20,4);if(address<base||address-base>=size||n>size-(address-base))continue;start+=address-base;check(start<=data.size()&&n<=data.size()-start);return size_t(start);}throw std::runtime_error("PE address outside file-backed sections");}
Bytes Pe::rva(uint64_t address,size_t n)const{size_t at=offset(address,n);return Bytes(data.begin()+at,data.begin()+at+n);}
uint64_t Pe::integer(uint64_t address,size_t n)const{return little(data,offset(address,n),n);}
static void utf8(std::string& s,uint32_t v){check(v<=0x10ffff&&!(v>=0xd800&&v<=0xdfff));if(v<0x80)s+=char(v);else if(v<0x800){s+=char(0xc0|(v>>6));s+=char(0x80|(v&63));}else if(v<0x10000){s+=char(0xe0|(v>>12));s+=char(0x80|((v>>6)&63));s+=char(0x80|(v&63));}else{s+=char(0xf0|(v>>18));s+=char(0x80|((v>>12)&63));s+=char(0x80|((v>>6)&63));s+=char(0x80|(v&63));}}
std::string Pe::string(uint64_t pointer,bool wide)const{check(pointer>=BASE&&pointer<=BASE+0x600000);std::string s;auto at=pointer-BASE;unsigned step=wide?2:1;for(int i=0;i<512;i++){auto c=integer(at+i*step,step);if(!c)return s;if(wide&&c>=0xd800&&c<=0xdbff){check(++i<512);auto d=integer(at+i*step,2);check(d>=0xdc00&&d<=0xdfff);c=0x10000+((c-0xd800)<<10)+d-0xdc00;}if(!wide)check(c<128);utf8(s,uint32_t(c));}throw std::runtime_error("Unterminated metadata string");}
uint32_t Pe::resource32(uint64_t rel)const{return uint32_t(integer(uint64_t(resources)+rel,4));}
uint32_t Pe::child(uint32_t dir,const std::string& key,bool first)const{auto h=rva(uint64_t(resources)+dir,16);auto n=little(h,12,2)+little(h,14,2);check(n>=1&&n<=4096);for(uint64_t i=0;i<n;i++){uint64_t at=uint64_t(dir)+16+i*8;auto id=resource32(at),target=resource32(at+4);if(first)return target;std::string name;if(id&0x80000000){uint64_t where=uint64_t(resources)+(id&0x7fffffff);auto chars=integer(where,2);check(chars<=256);for(size_t j=0;j<chars;j++)utf8(name,uint32_t(integer(where+2+j*2,2)));}else name=std::to_string(id);if(name==key)return target;}throw std::runtime_error("Missing PE resource");}
Bytes Pe::resource(const std::string& type,int id)const{auto dir=[](uint32_t v){check(v&0x80000000);return v&0x7fffffff;};auto leaf=child(dir(child(dir(child(0,type,false)),std::to_string(id),false)),"",true);check(!(leaf&0x80000000));auto n=resource32(uint64_t(leaf)+4);check(n>=1&&n<=4*1024*1024);return rva(resource32(leaf),n);}
Bytes Pe::palette(int mode)const{check(mode==3||(mode>=8&&mode<=82));auto channels=rva(0x3b4040+mode*768,768);Bytes out(768);for(int i=0;i<256;i++)for(int c=0;c<3;c++)out[i*3+c]=channels[c*256+i];return out;}
static Bytes decrypt(const Bytes& key,const Bytes& input,const Bytes* iv){check(key.size()==32&&input.size()%16==0&&(!iv||iv->size()==16));Bytes out(input.size()+16);
#ifdef __APPLE__
 size_t moved=0;check(CCCrypt(kCCDecrypt,kCCAlgorithmAES,iv?0:kCCOptionECBMode,key.data(),key.size(),iv?iv->data():nullptr,input.data(),input.size(),out.data(),out.size(),&moved)==kCCSuccess&&moved==input.size());
#else
 std::unique_ptr<EVP_CIPHER_CTX,decltype(&EVP_CIPHER_CTX_free)> ctx(EVP_CIPHER_CTX_new(),EVP_CIPHER_CTX_free);int n=0,m=0;check(ctx&&EVP_DecryptInit_ex(ctx.get(),iv?EVP_aes_256_cbc():EVP_aes_256_ecb(),nullptr,key.data(),iv?iv->data():nullptr)==1&&EVP_CIPHER_CTX_set_padding(ctx.get(),0)==1&&EVP_DecryptUpdate(ctx.get(),out.data(),&n,input.data(),int(input.size()))==1&&EVP_DecryptFinal_ex(ctx.get(),out.data()+n,&m)==1&&size_t(n+m)==input.size());
#endif
 out.resize(input.size());return out;}
void Pe::decodeMetadataCode(){if(predecoded){auto code=rva(0x1000,64);check(code[0]==0x48 && (code[1]==0x83||code[1]==0x8d||code[1]==0x89||code[1]==0x81));return;}auto entry=little(data,optional+16,4);size_t at=offset(entry,1);check(at>=240);at-=240;Bytes h(240);uint32_t prev=little(data,at,4);for(size_t i=4;i<240;i+=4){uint32_t wire=little(data,at+i,4),v=wire^prev;prev=wire;for(int j=0;j<4;j++)h[i+j]=uint8_t(v>>(8*j));}
 check(little(h,4,4)==0xc0dec0df&&little(h,8,8)==BASE&&little(h,60,4)==0&&little(h,72,8)==0x1000&&little(h,80,8)==2040832);Bytes key(h.begin()+88,h.begin()+120),iv=decrypt(key,Bytes(h.begin()+120,h.begin()+136),nullptr);size_t n=little(h,80,8),start=offset(0x1000,n);Bytes encrypted(h.begin()+136,h.begin()+152);encrypted.insert(encrypted.end(),data.begin()+start,data.begin()+start+n);auto plain=decrypt(key,encrypted,&iv);plain.resize(n);check(plain.size()==2040832&&plain[0]==0x48&&(plain[1]==0x83||plain[1]==0x8d||plain[1]==0x89||plain[1]==0x81));std::copy(plain.begin(),plain.end(),data.begin()+start);std::fill(plain.begin(),plain.end(),0);std::fill(key.begin(),key.end(),0);}
}
