#include "MaskPreview.h"
#include <iostream>
int main(){using woh_ios::maskOpacity;
 if(maskOpacity(0,0,256)!=255||maskOpacity(255,256,256)!=0||maskOpacity(128,0,0)!=255||maskOpacity(128,1,0)!=0)return 1;
 for(int s:{1,64,128,256})for(int r=0;r<256;r++){int last=255;for(int p=0;p<=256;p++){int now=maskOpacity(r,p,s);if(now>last)return 2;last=now;}}
 if(maskOpacity(128,128,256)<127||maskOpacity(128,128,256)>130)return 3;
 std::cout<<"Mask preview tests passed\n";return 0;}
