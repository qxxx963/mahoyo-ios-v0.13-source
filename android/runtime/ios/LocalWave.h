#pragma once
// Geometry and Native258 preset constants ported from Android WaveMesh.java.
#include "MetalGeometry.h"
#include <algorithm>
#include <cstdint>
#include <vector>
namespace woh_ios::local_wave {
inline constexpr int BATCH_HEIGHT[]={32,32,16,64,256,256,256,4,64,64,256,16,4,64,64,64,128,64,64,8,8,64,64,64,64};
inline constexpr float BATCH_PARAMS[][10]={
        {1.0f,0.0f,3.0f,0.0f,0.0f,0.0f,18.75f,4.0f,0.07200000435113907f,0.0f},
        {1.0f,0.0f,3.0f,0.0f,0.0f,0.0f,18.75f,4.0f,0.07200000435113907f,0.0f},
        {1.0f,0.0f,4.0f,2.0f,0.0f,1.0f,37.5f,2.0f,0.14400000870227814f,0.0f},
        {1.0f,0.0f,2.0f,3.0f,0.0f,1.0f,37.5f,0.4000000059604645f,0.14400000870227814f,0.0f},
        {1.0f,0.0f,3.0f,2.0f,0.0f,3.0f,18.75f,1.0f,0.07200000435113907f,0.0f},
        {1.0f,0.0f,3.0f,0.0f,0.0f,0.0f,18.75f,1.600000023841858f,0.14400000870227814f,0.0f},
        {1.0f,0.0f,2.0f,0.0f,0.0f,0.0f,18.75f,1.600000023841858f,0.14400000870227814f,0.0f},
        {1.0f,0.0f,1.0f,100.0f,1.0f,1.0f,11.25f,1.2000000476837158f,0.7200000286102295f,0.0f},
        {1.0f,0.0f,1.0f,1.0f,10.0f,3.0f,3.75f,1.2000000476837158f,0.7200000286102295f,0.0f},
        {1.0f,0.0f,1.0f,1.0f,10.0f,3.0f,3.75f,1.2000000476837158f,0.7200000286102295f,0.0f},
        {1.0f,0.0f,1.0f,1.0f,10.0f,3.0f,3.75f,1.2000000476837158f,0.7200000286102295f,0.0f},
        {1.0f,10.0f,1.0f,0.0f,0.0f,0.0f,18.75f,1.399999976158142f,0.36000001430511475f,100.0f}
,
        {1.0f,1.0f,1.0f,0.0f,0.0f,0.0f,2.8125f,120.0f,7.200000286102295f,0.0f},
        {1.0f,1.0f,1.0f,0.0f,0.0f,0.0f,16.875f,6.0f,1.0800000429153442f,3000.0f},
        {1.0f,0.0f,1.0f,5.0f,0.0f,2.0f,0.375f,4.0f,2.1600000858306885f,0.0f},
        {1.0f,0.0f,1.0f,5.0f,0.0f,2.0f,0.375f,4.0f,2.1600000858306885f,0.0f},
        {1.0f,1.0f,2.0f,2.0f,1.0f,2.0f,5.625f,2.0f,0.7200000286102295f,0.0f}
,
        {1.0f,1.0f,1.0f,0.0f,0.0f,0.0f,1.875f,10.0f,0.7200000286102295f,0.0f},
        {1.0f,1.0f,1.0f,0.0f,0.0f,0.0f,1.875f,10.0f,0.7200000286102295f,0.0f},
        {1.0f,1.0f,1.0f,0.0f,0.0f,0.0f,93.75f,10.0f,0.7200000286102295f,0.0f},
        {1.0f,1.0f,1.0f,0.0f,0.0f,0.0f,93.75f,10.0f,0.7200000286102295f,0.0f},
        {1.0f,1.0f,1.0f,0.0f,0.0f,0.0f,9.375f,3.0f,0.7200000286102295f,0.0f},
        {1.0f,1.0f,1.0f,0.0f,0.0f,0.0f,9.375f,3.0f,0.7200000286102295f,0.0f},
        {1.0f,1.0f,1.0f,0.0f,0.0f,0.0f,9.375f,3.0f,0.7200000286102295f,0.0f},
        {1.0f,1.0f,1.0f,0.0f,0.0f,0.0f,9.375f,3.0f,0.7200000286102295f,0.0f}
    };
inline int64_t signedElapsed(uint32_t t){return t<=INT32_MAX?int64_t(t):int64_t(t)-4294967296LL;}
struct Spec {
 int preset; float strength; uint32_t elapsed;
 Spec(int p,float s,uint32_t e):preset(p),strength(s),elapsed(e){if(p<2||p>48||p==9||!std::isfinite(s)||s<0||s>1)throw std::runtime_error("Unreviewed native wave preset/strength");}
 int cellHeight()const{if(preset>=24)return BATCH_HEIGHT[preset-24];return preset==13||preset==14||preset==18||preset==20?64:preset==10?32:preset==4||preset==5||preset==7||preset==8?128:256;}
};
inline int cells(int w,int h,const Spec &s){if(w<=0||h<=0||w>16384||h>16384)throw std::runtime_error("Invalid wave bitmap extent");int n=((w+511)/512)*((h+s.cellHeight()-1)/s.cellHeight());if(n>=1000&&!((s.preset==31&&n<=1590)||(s.preset==36&&n<=5084)||((s.preset==43||s.preset==44)&&n<=3051)))throw std::runtime_error("Unreviewed wave mesh size");return n;}
inline float rootOpacity(double a){int fixed=int(float(std::clamp(a,0.,1.)*65536.));return ((fixed*255)>>16)*(1.f/255.f);}
    inline std::array<float,2> delta(const Spec &spec,float y){
        if(spec.preset>=24&&spec.preset<=48){
            const float* p=BATCH_PARAMS[spec.preset-24];float phase=(p[7]*y+float(signedElapsed(spec.elapsed))*p[8])*.004363323f,k=spec.strength*p[6];
            return {(std::cos(p[0]*phase+p[1])*p[2])*k,(std::cos(p[3]*phase+p[4])*p[5])*k};
        }
        if(spec.preset==23){
            float phase=(1.2000000476837158f*y+float(signedElapsed(spec.elapsed))*.7200000286102295f)*.004363323f,k=spec.strength*5.625f;
            return {std::cos(phase)*k,(std::cos(2.f*phase+10.f)*2.f)*k};
        }
        if(spec.preset==22){
            float phase=(1.2000000476837158f*y+float(signedElapsed(spec.elapsed))*.7200000286102295f)*.004363323f,k=spec.strength*56.25f;
            return {(std::cos(2.f*phase+1.f)*2.f)*k,0.f*k};
        }
        if(spec.preset==21){
            float phase=(1.2000000476837158f*y+float(signedElapsed(spec.elapsed))*.7200000286102295f)*.004363323f,k=spec.strength*5.625f;
            return {(std::cos(phase+1.f)*2.f)*k,0.f*k};
        }
        if(spec.preset==20){
            float phase=(1.2000000476837158f*y+float(signedElapsed(spec.elapsed))*.7200000286102295f)*.004363323f,k=spec.strength*7.5f;
            return {std::cos(phase)*k,(std::cos(phase+1.f)*2.f)*k};
        }
        if(spec.preset==19){
            float phase=(1.2000000476837158f*y+float(signedElapsed(spec.elapsed))*.7200000286102295f)*.004363323f,k=spec.strength*3.75f;
            return {(std::cos(phase+1.f)*4.f)*k,0.f*k};
        }
        if(spec.preset==18){
            float phase=(2.f*y+float(signedElapsed(spec.elapsed))*.7200000286102295f)*.004363323f,k=spec.strength*11.25f;
            return {std::cos(phase)*k,(std::cos(phase)*2.f)*k};
        }
        if(spec.preset==17){
            float phase=(y+float(signedElapsed(spec.elapsed))*.7200000286102295f)*.004363323f,k=spec.strength*1.875f;
            return {std::cos(phase)*k,(std::cos(phase+1.f)*8.f)*k};
        }
        if(spec.preset==16){
            float phase=(2.f*y+float(signedElapsed(spec.elapsed))*.7200000286102295f)*.004363323f,k=spec.strength*37.5f;
            return {std::cos(2.f*phase)*k,0.f*k};
        }
        if(spec.preset==15){
            float phase=(y+float(signedElapsed(spec.elapsed))*.7200000286102295f)*.004363323f,k=spec.strength*37.5f;
            return {(std::cos(phase)*2.f)*k,0.f*k};
        }
        if(spec.preset==14){
            float phase=(y+float(signedElapsed(spec.elapsed))*.7200000286102295f)*.004363323f,k=spec.strength*18.75f;
            return {std::cos(phase)*k,std::cos(2.f*phase)*k};
        }
        if(spec.preset==13){
            float phase=(1.600000023841858f*y+float(signedElapsed(spec.elapsed))*.7200000286102295f)*.004363323f,k=spec.strength*37.5f;
            return {std::cos(phase)*k,std::cos(phase+2.f)*k};
        }
        if(spec.preset==12){
            float phase=(y+float(signedElapsed(spec.elapsed))*.7200000286102295f)*.004363323f,k=spec.strength*3.75f;
            return {std::cos(phase)*k,(std::cos(phase+1.f)*2.f)*k};
        }
        if(spec.preset==10){
            //141E80 normalizes raw p0/p2 zero to one; native 512x32 mode26.
            float phase=(10.f*y+float(signedElapsed(spec.elapsed))*1.440000057220459f)*.004363323f,k=spec.strength*11.25f;
            return {std::cos(phase)*k,std::cos(phase+1.f)*k};
        }
        if(spec.preset==11){
            //p9=900 is retained by the original setter but unread by the
            //reviewed complete780E0 consumer. Do not reinterpret as a pivot.
            float phase=(1.2000000476837158f*y+float(signedElapsed(spec.elapsed))*.7200000286102295f)*.004363323f,k=spec.strength*5.625f;
            return {std::cos(phase)*k,(std::cos(3.f*phase+1.f)*2.f)*k};
        }
        float p0=spec.preset==3||spec.preset==5?2:1,p1=spec.preset==4?10:1,p2=spec.preset==8?-10:spec.preset==7?10:spec.preset==6?20:2,p3=spec.preset==7||spec.preset==8?0:spec.preset==2||spec.preset==6?2:spec.preset==4?0:1,p4=spec.preset==4||spec.preset==7||spec.preset==8?0:1,p5=spec.preset==7||spec.preset==8?0:spec.preset==6?20:spec.preset==4?0:2;
        float phase=(1.2000000476837158f*y+float(signedElapsed(spec.elapsed))*.7200000286102295f)*.004363323f,k=spec.strength*(spec.preset==6?.375f:1.875f);
        return {(std::cos(p0*phase+p1)*p2)*k,(std::cos(p3*phase+p4)*p5)*k};
    }

inline std::vector<Vertex> mesh(int w,int h,const Spec &s,const Quad &b){
 std::vector<Vertex> out;out.reserve(cells(w,h,s)*6);
 // Native partial last tile intentionally extends to a full cell, as in WaveMesh.write.
 auto emit=[&](float x,float y,float qx,float qy){float sx=x/w,sy=y/h;out.push_back({b[0].x+(b[2].x-b[0].x)*sx+(b[1].x-b[0].x)*sy,b[0].y+(b[2].y-b[0].y)*sx+(b[1].y-b[0].y)*sy,b[0].u+(b[2].u-b[0].u)*qx/w,b[0].v+(b[1].v-b[0].v)*qy/h});};
 auto top=delta(s,0);
 for(int row=0;row<(h+s.cellHeight()-1)/s.cellHeight();++row){float y0=row*float(s.cellHeight()),y1=y0+std::min(s.cellHeight(),h);auto bot=delta(s,y1);
 for(int col=0;col<(w+511)/512;++col){float x0=col*512.f,x1=x0+std::min(512,w);auto t=[&](float x){emit(x+top[0],y0+top[1],x,y0);};auto d=[&](float x){emit(x+bot[0],y1+bot[1],x,y1);};t(x0);d(x0);t(x1);t(x1);d(x0);d(x1);}top=bot;}
 return out;
}
inline bool quantizedRoot(int preset,int blend){return (preset>=24&&preset<=48)||(preset==19&&blend==16)||(preset==22&&blend==17)||(preset==23&&blend==22);}
}
