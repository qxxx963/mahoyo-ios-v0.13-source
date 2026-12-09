#pragma once
#include "HwRange.h"
#include <memory>
namespace woh_ios {
// Owns one seekable, bounded compressed stream. Not thread-safe; caller serializes.
class VorbisStream {
 struct Impl; std::unique_ptr<Impl> p_;
public:
 explicit VorbisStream(const AssetRange&);
 ~VorbisStream();
 int channels() const; long rate() const; int64_t total() const;
 void configureLoop(bool repeat,int64_t start=-1,int64_t end=-1,long expectedRate=0);
 // Non-interleaved PCM. May span a loop boundary within one buffer.
 size_t fill(float* const* dst,size_t capacity);
};
}
