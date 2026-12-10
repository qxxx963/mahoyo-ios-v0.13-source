#pragma once
#include <atomic>
#include <cstddef>
#include <utility>
#include <array>
#include <memory>
#include <vector>
#include <stdexcept>
namespace woh_ios {
using AudioCancel = std::shared_ptr<std::atomic_bool>;
inline bool audioCancelled(const AudioCancel& token) { return !token || token->load(); }
inline bool canCommitAudio(const AudioCancel& current,const AudioCancel& completed) { return current==completed&&!audioCancelled(completed); }
inline void cancelAudio(const AudioCancel& token) { if(token) token->store(true); }
// Only BGM and the single live story voice channel are eligible. History replay
// and effects use the original synchronous path.
inline bool asyncStoryAudio(bool bgm,bool voice,bool disableBgm,bool disableVoice){
 return (bgm&&!disableBgm)||(voice&&!disableVoice);
}
constexpr size_t initialAudioFrames=8192, initialAudioBuffers=4;
struct InitialPCM {
 struct Buffer { std::array<std::vector<float>,2> channels; size_t frames=0; };
 std::vector<Buffer> buffers;
 bool eof=false;
};
// Main-thread scheduling policy. A single in-flight batch reserves the decoder.
inline size_t refillBufferCount(size_t pending,bool stopped,bool paused,bool eof,bool busy) {
 return stopped||paused||eof||busy||pending>=initialAudioBuffers?0:initialAudioBuffers-pending;
}
// Caller must have exclusive access to the decoder for the entire batch.
template<class Stream> InitialPCM preparePCM(Stream& stream,const AudioCancel& token,size_t count) {
 InitialPCM out; const int channels=stream.channels();
 if(channels<1||channels>2)throw std::runtime_error("Unsupported PCM channel count");
 for(size_t i=0;i<count&&i<initialAudioBuffers&&!audioCancelled(token);++i){
  InitialPCM::Buffer b; float* dst[2]={nullptr,nullptr};
  for(int c=0;c<channels;++c){b.channels[c].resize(initialAudioFrames);dst[c]=b.channels[c].data();}
  b.frames=stream.fill(dst,initialAudioFrames);
  if(b.frames>initialAudioFrames)throw std::runtime_error("Invalid PCM frame count");
  out.eof=b.frames<initialAudioFrames;
  if(b.frames)out.buffers.push_back(std::move(b));
  if(out.eof)break;
 }
 if(audioCancelled(token))return {};
 return out;
}
template<class Stream> InitialPCM prepareInitialPCM(Stream& stream,const AudioCancel& token) {
 return preparePCM(stream,token,initialAudioBuffers);
}
}
