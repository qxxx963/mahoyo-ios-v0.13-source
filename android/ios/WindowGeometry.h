#pragma once
#include <array>
#include <stdexcept>
#include <cstdint>
namespace woh_ios {
// Matches WindowMask.Spec's signed quads and atlas selection.
struct WindowSpec {
 int x,y,width,height,soft,mode,atlas;bool edgeX,edgeY;
 WindowSpec(int X,int Y,int W,int H,int S,int M):x(X),y(Y),width(W),height(H),soft(S),mode(M),atlas(512),edgeX(W<1920),edgeY(H<1080){
  if(W<=0||W>=4096||H<=0||H>=2048||S<0||S>=4096||X<-65536||X>65536||Y<-65536||Y>65536)throw std::runtime_error("Invalid native window bounds");
  for(int side:{20,64,80,128,256,512})if(S<=side/2){atlas=side;break;}
 }
 bool hasEdges()const{return soft&&(edgeX||edgeY);}
 uint32_t color()const{switch(mode){case 1:return 0xff000000;case 2:return 0xffffffff;case 3:return 0xffff0000;case 4:return 0xff2d1300;case 5:return 0xfff6f4e8;default:return 0;}}
 std::array<float,4> center()const{return {float(x+(edgeX?soft:0)),float(y+(edgeY?soft:0)),float(x+width-(edgeX?soft:0)),float(y+height-(edgeY?soft:0))};}
 struct Patch{std::array<float,4> dst,src;};
 struct Patches{std::array<Patch,8> items{};int count=0;};
 Patches patches(bool inverse=false)const{
  Patches out;if(!hasEdges())return out;auto b=inverse?center():std::array<float,4>{float(x),float(y),float(x+width),float(y+height)};
  float xs[]={b[0],b[0]+soft,b[2]-soft,b[2]},ys[]={b[1],b[1]+soft,b[3]-soft,b[3]};int n=atlas/2;
  const int cells[8][2]={{0,0},{1,0},{2,0},{0,1},{2,1},{0,2},{1,2},{2,2}},src[8][4]={{0,0,n,n},{n-1,0,n,n},{n,0,2*n,n},{0,n-1,n,n},{n,n-1,2*n,n},{0,n,n,2*n},{n-1,n,n,2*n},{n,n,2*n,2*n}};
  const bool enabled[]={true,edgeY,true,edgeX,edgeX,true,edgeY,true};
  for(int i=0;i<8;i++)if(enabled[i]){int c=cells[i][0],r=cells[i][1];out.items[out.count++]={{xs[c],ys[r],xs[c+1],ys[r+1]},{float(edgeX?src[i][0]:n-1),float(edgeY?src[i][1]:n-1),float(edgeX?src[i][2]:n),float(edgeY?src[i][3]:n)}};}return out;
 }
};
inline bool supportedWindowChild(int blend,int flag){switch(blend){case 0:case 1:case 11:case 16:case 19:case 22:return flag==0;case 17:return flag==0||flag==1;case 5:return flag==1;case 4:case 6:case 7:case 10:case 12:case 13:case 14:case 15:case 18:case 20:case 21:case 23:case 24:case 25:return flag==0;default:return false;}}
}
