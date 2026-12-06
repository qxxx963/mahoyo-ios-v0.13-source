#pragma once
#include "WindowGeometry.h"
namespace woh_ios {
inline bool ownWindowWave(int preset,int blend,int flag,bool hasChildren){return !hasChildren&&(preset==43||preset==44)&&blend==0&&flag==0;}
inline bool childWindowWave(int preset,int blend,int flag,int color,int rgb,int brightness,int contrast,const WindowSpec& parent,int parentBlend,int parentFlag,int parentColor,int parentRGB,bool parentWave){
 if(parentWave||flag!=0)return false;
 if(preset==6)return blend==19;
 if(preset!=20&&preset!=35)return false;
 if(parentBlend||parentFlag||parentColor||parentRGB||parent.x||parent.y||parent.width!=1920||parent.height!=1080||parent.mode||parent.soft)return false;
 if(preset==20)return blend==11&&color==1&&rgb==0xff1313;
 return blend==0&&color==0&&rgb==0&&brightness==0&&contrast==0;
}
}
