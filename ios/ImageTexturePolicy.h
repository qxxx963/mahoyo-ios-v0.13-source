#pragma once
#include <algorithm>
#include <cstdint>
#include <cmath>

namespace woh_ios {

inline constexpr uint32_t imageTextureMaxDimension = 8192;
inline constexpr uint64_t imageTextureMaxPixels = 32ULL * 1024 * 1024;

inline uint64_t imageTextureCeilDiv(uint64_t value, uint32_t divisor) {
    return (value + divisor - 1) / divisor;
}

// MZP/CBG decoding supports box sampling. Pick the smallest integer sample
// that keeps the decoded image inside the limits used by the Metal uploader.
inline uint32_t imageTextureSample(uint32_t width, uint32_t height) {
    if (!width || !height) return 0;
    uint32_t low = 1, high = std::max(width, height);
    while (low < high) {
        const uint32_t sample = low + (high - low) / 2;
        const uint64_t w = imageTextureCeilDiv(width, sample);
        const uint64_t h = imageTextureCeilDiv(height, sample);
        if (w <= imageTextureMaxDimension &&
            h <= imageTextureMaxDimension &&
            w * h <= imageTextureMaxPixels) {
            high = sample;
        } else {
            low = sample + 1;
        }
    }
    return low;
}

// Exact RGBA cost after the same safe sampling used by the visible loader.
inline uint64_t imageTextureDecodedBytes(uint32_t width, uint32_t height) {
    const auto sample=imageTextureSample(width,height);
    return sample ? imageTextureCeilDiv(width,sample)*imageTextureCeilDiv(height,sample)*4 : 0;
}

// Map original source-pixel coordinates into a sampled texture. Integer box
// sampling rounds the start down and end up so cropped sprites keep edge pixels.
inline double imageTextureSourceStart(double coordinate, uint32_t sample, double scale) {
    return sample > 1 ? std::floor(coordinate / sample) : coordinate * scale;
}
inline double imageTextureSourceEnd(double coordinate, uint32_t sample, double scale) {
    return sample > 1 ? std::ceil(coordinate / sample) : coordinate * scale;
}

inline bool imageTextureFits(uint32_t width, uint32_t height) {
    return width && height &&
           width <= imageTextureMaxDimension &&
           height <= imageTextureMaxDimension &&
           uint64_t(width) * height <= imageTextureMaxPixels;
}

} // namespace woh_ios
