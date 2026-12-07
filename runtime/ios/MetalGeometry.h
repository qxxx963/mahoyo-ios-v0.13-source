#pragma once
#include <array>
#include <cmath>
#include <stdexcept>
namespace woh_ios {
struct Vertex {float x,y,u,v;};
using Quad=std::array<Vertex,4>;
// Same top-left pixel coordinates, rotation, signed extents and matrix1
// as upstream SceneRenderer.QuadGeometry.write. Design canvas 1920 x 1080.
inline Quad quad(float x,float y,float w,float h,float degrees,float px,float py,
                 float u0,float v0,float u1,float v1,int mode=0,float iw=1,float ih=1){
 for(float v:{x,y,w,h,degrees,px,py,u0,v0,u1,v1,iw,ih})if(!std::isfinite(v))throw std::runtime_error("Nonfinite layer geometry");
 if(mode!=0&&(mode!=1||iw<=0||ih<=0))throw std::runtime_error("Unsupported native matrix mode or intrinsic extent");
 float c=std::cos(std::fmod(degrees,360.f)*.017453292519943295f),s=std::sin(std::fmod(degrees,360.f)*.017453292519943295f);
 Quad result{};
 for(int i=0;i<4;++i){float dx=(i>=2?1.f:0.f)-px,dy=(i%2?1.f:0.f)-py;
 float vx=x+w*px+c*w*dx-s*(mode==1?w*ih/iw:h)*dy;
 float vy=y+h*py+s*(mode==1?h*iw/ih:w)*dx+c*h*dy;
 result[i]={vx/960.f-1.f,1.f-vy/540.f,i>=2?u1:u0,i%2?v1:v0};
 }
 return result;
}
}
