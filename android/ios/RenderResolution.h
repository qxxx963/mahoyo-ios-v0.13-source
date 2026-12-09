#pragma once
#include <array>
#include <cstddef>
#include <cstdint>
namespace woh_ios {
struct RenderResolution {uint16_t width,height;const char *label;};
inline constexpr std::array<RenderResolution,4> renderResolutions{{
 {1920,1080,"原画质"},{1440,810,"均衡"},{1280,720,"性能"},{960,540,"省电"}
}};
inline constexpr int renderResolutionIndex(int index){return index>=0&&index<int(renderResolutions.size())?index:0;}
inline constexpr RenderResolution renderResolution(int index){return renderResolutions[renderResolutionIndex(index)];}
inline constexpr double renderPixelRatio(int index){auto r=renderResolution(index);return double(r.width)*r.height/(1920.0*1080.0);}
inline constexpr size_t renderTargetBytes(int index,unsigned surfaces=4){auto r=renderResolution(index);return size_t(r.width)*r.height*4*surfaces;}
inline constexpr bool validRenderResolution(int index){auto r=renderResolution(index);return r.width*9==r.height*16;}
}
