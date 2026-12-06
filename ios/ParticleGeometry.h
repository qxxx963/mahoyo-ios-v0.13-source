#pragma once
#include "MetalGeometry.h"
#include <array>
#include <cstdint>
#include <cmath>
#include <stdexcept>
namespace woh_ios {
// Runtime particle quads are already resolved in 1920x1080 canvas pixels.
// Order is TL, BL, TR, BR, matching the Android GL strip and Metal quad ABI.
inline Quad particleQuad(const std::array<float,8>& points,
                         const std::array<int,4>& source,
                         float textureWidth,float textureHeight) {
    if (!(textureWidth>0 && textureHeight>0) || source[0]<0 || source[1]<0 || source[2]<=0 || source[3]<=0 ||
        std::int64_t(source[0])+source[2]>textureWidth || std::int64_t(source[1])+source[3]>textureHeight)
        throw std::runtime_error("Particle source rectangle outside texture");
    const float u0=float(source[0])/textureWidth, v0=float(source[1])/textureHeight;
    const float u1=float(source[0]+source[2])/textureWidth, v1=float(source[1]+source[3])/textureHeight;
    Quad result{};
    for (int i=0;i<4;++i) {
        const float x=points[size_t(i)*2], y=points[size_t(i)*2+1];
        if (!std::isfinite(x)||!std::isfinite(y)||x< -32768.f||x>32768.f||y< -32768.f||y>32768.f)
            throw std::runtime_error("Invalid particle quad coordinate");
        result[size_t(i)]={x/960.f-1.f,1.f-y/540.f,i<2?u0:u1,(i%2)==0?v0:v1};
    }
    return result;
}
}
