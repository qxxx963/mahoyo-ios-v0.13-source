#include "VorbisStream.h"
#include <vorbis/vorbisfile.h>
#include <algorithm>
#include <cstring>
#include <climits>
#include <stdexcept>
namespace woh_ios {
static size_t cbRead(void* p,size_t s,size_t n,void* d){return static_cast<HwRange*>(d)->read(p,s,n);}
static int cbSeek(void* d,ogg_int64_t off,int w){return static_cast<HwRange*>(d)->seek(off,w)?0:-1;}
static long cbTell(void* d){auto p=static_cast<HwRange*>(d)->tell();return p>LONG_MAX?-1:static_cast<long>(p);}
struct VorbisStream::Impl {
 HwRange range; OggVorbis_File vf{}; bool opened=false; int channels=0; long rate=0; int64_t total=0; LoopWindow window{};
 explicit Impl(const AssetRange& r):range(r){}
 ~Impl(){if(opened)ov_clear(&vf);}
};
VorbisStream::VorbisStream(const AssetRange& r):p_(std::make_unique<Impl>(r)){
 ov_callbacks cb{cbRead,cbSeek,nullptr,cbTell};auto& p=*p_;
 if(ov_open_callbacks(&p.range,&p.vf,nullptr,0,cb)<0)throw std::runtime_error("Cannot open Vorbis stream");p.opened=true;
 if(!ov_seekable(&p.vf)||ov_streams(&p.vf)!=1)throw std::runtime_error("Unsupported chained/nonseekable Vorbis");
 auto* info=ov_info(&p.vf,0);if(!info||info->channels<1||info->channels>2||info->rate<8000||info->rate>192000)throw std::runtime_error("Unsupported Vorbis format");
 p.channels=info->channels;p.rate=info->rate;p.total=ov_pcm_total(&p.vf,0);p.window=LoopWindow::make(p.total,false);
 if(ov_pcm_seek(&p.vf,0)!=0)throw std::runtime_error("Cannot seek Vorbis start");
}
VorbisStream::~VorbisStream()=default;
int VorbisStream::channels()const{return p_->channels;}
long VorbisStream::rate()const{return p_->rate;}
int64_t VorbisStream::total()const{return p_->total;}
void VorbisStream::configureLoop(bool repeat,int64_t start,int64_t end,long expectedRate){if(expectedRate&&expectedRate!=rate())throw std::runtime_error("Loop sample rate mismatch");p_->window=LoopWindow::make(total(),repeat,start,end);}
size_t VorbisStream::fill(float* const* dst,size_t capacity){
 if(capacity>65536||!dst)throw std::runtime_error("Invalid PCM buffer");for(int c=0;c<channels();++c)if(!dst[c])throw std::runtime_error("Missing PCM channel");
 auto& p=*p_;size_t done=0;
 while(done<capacity){auto pos=ov_pcm_tell(&p.vf);auto n=p.window.available(pos,capacity-done);
  if(!n){if(!p.window.loop)break;if(ov_pcm_seek(&p.vf,p.window.start)!=0)throw std::runtime_error("Vorbis loop seek failed");continue;}
  float** pcm=nullptr;int section=0;long got=ov_read_float(&p.vf,&pcm,static_cast<int>(n),&section);
  if(got<=0||got>n||section!=0||!pcm)throw std::runtime_error("Truncated or damaged Vorbis stream");
  for(int c=0;c<p.channels;++c)std::memcpy(dst[c]+done,pcm[c],static_cast<size_t>(got)*sizeof(float));done+=got;
 }
 return done;
}
}
