#include "HwRange.h"
#include <algorithm>
#include <array>
#include <cstdio>
#include <cstring>
#include <limits>
#include <stdexcept>
namespace woh_ios {
static uint32_t le(const unsigned char* p){return uint32_t(p[0])|(uint32_t(p[1])<<8)|(uint32_t(p[2])<<16)|(uint32_t(p[3])<<24);}
HwRange::HwRange(const AssetRange& r):file_(r.file,std::ios::binary){
 auto total=std::filesystem::file_size(r.file);
 if(!file_||r.length<68||r.offset>total||r.length>total-r.offset||r.offset+r.length>uint64_t(std::numeric_limits<std::streamoff>::max()))throw std::runtime_error("Invalid HW archive range");
 std::array<unsigned char,68> h{};file_.seekg(r.offset);file_.read(reinterpret_cast<char*>(h.data()),h.size());
 if(!file_||le(h.data())!=64||memcmp(h.data()+4,"hw",2)||le(h.data()+8)!=r.length-64||memcmp(h.data()+64,"OggS",4))throw std::runtime_error("Invalid HW/Ogg header");
 base_=r.offset+64;size_=r.length-64;file_.seekg(base_);
}
size_t HwRange::read(void* dst,size_t size,size_t count){
 if(!size||!count)return 0;
 size_t n=static_cast<size_t>(std::min<uint64_t>({count,(size_-pos_)/size,uint64_t(std::numeric_limits<std::streamsize>::max())/size}));
 if(!n)return 0;
 file_.read(static_cast<char*>(dst),static_cast<std::streamsize>(n*size));
 auto got=static_cast<uint64_t>(file_.gcount());pos_+=got;return static_cast<size_t>(got/size);
}
bool HwRange::seek(int64_t delta,int whence){
 uint64_t origin=whence==SEEK_SET?0:whence==SEEK_CUR?pos_:size_;
 if(whence!=SEEK_SET&&whence!=SEEK_CUR&&whence!=SEEK_END)return false;
 uint64_t next;
 if(delta<0){uint64_t magnitude=uint64_t(-(delta+1))+1;if(magnitude>origin)return false;next=origin-magnitude;}
 else {if(uint64_t(delta)>size_-origin)return false;next=origin+uint64_t(delta);}
 file_.clear();file_.seekg(static_cast<std::streamoff>(base_+next));if(!file_)return false;pos_=next;return true;
}
LoopWindow LoopWindow::make(int64_t total,bool repeat,int64_t start,int64_t end){
 if(total<=0)throw std::runtime_error("Invalid audio sample count");
 if(start==-1&&end==-1)return {0,total,repeat};
 if(!repeat||start<0||end<=start||end>total)throw std::runtime_error("Invalid PCM loop window");
 return {start,end,true};
}
int64_t LoopWindow::available(int64_t position,int64_t capacity) const {if(position<0||position>end||capacity<0)throw std::runtime_error("Invalid PCM cursor");return std::min(capacity,end-position);}
}
