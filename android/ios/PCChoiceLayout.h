#pragma once
#include "GameCanvas.h"
#include <vector>
#include <algorithm>
#include <cstdint>
namespace woh_ios {
struct PCChoiceSprite {int ordinal,x,y,w,h,priority;bool enabled;};
inline bool pcChoiceLayoutValid(const std::vector<PCChoiceSprite>& sprites){
 if(sprites.size()!=14)return false;unsigned ord=0,pri=0;
 for(auto s:sprites){if(s.ordinal<0||s.ordinal>=14||s.priority<0||s.priority>=14||s.w<=0||s.h<=0||s.w>4096||s.h>4096||s.x< -1920||s.x>=1920||s.y< -1080||s.y>=1080||!s.enabled)return false;
 if((ord&(1u<<s.ordinal))||(pri&(1u<<s.priority)))return false;ord|=1u<<s.ordinal;pri|=1u<<s.priority;}
 return true;
}
inline std::vector<PCChoiceSprite> pcChoiceDrawOrder(std::vector<PCChoiceSprite> s){std::sort(s.begin(),s.end(),[](auto a,auto b){return a.priority<b.priority;});return s;}
// Selection must finish on the same opaque sprite on which it began.
struct PCChoicePress {
 int origin=-1, highlighted=-1;
 void begin(int hit){origin=highlighted=hit>=0&&hit<14?hit:-1;}
 void move(int hit){highlighted=origin>=0&&hit==origin?origin:-1;}
 int end(int hit){int selected=origin>=0&&hit==origin?origin:-1;cancel();return selected;}
 void cancel(){origin=highlighted=-1;}
};
inline bool pcChoicePixel(PCChoiceSprite s,double x,double y,int width,int height,int& px,int& py){if(width<=0||height<=0||s.w<=0||s.h<=0||!std::isfinite(x)||!std::isfinite(y)||x<s.x||y<s.y||x>=s.x+s.w||y>=s.y+s.h||x<0||x>=1920||y<0||y>=1080)return false;px=std::min(width-1,int((x-s.x)*width/s.w));py=std::min(height-1,int((y-s.y)*height/s.h));return true;}
}
