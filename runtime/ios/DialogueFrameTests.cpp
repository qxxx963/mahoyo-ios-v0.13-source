#include "DialogueFrame.h"
#include <cassert>
#include <iostream>
int main(){uint8_t black[]={0,0,0,255};woh_ios::removeDialogueBackdrop(black);assert(black[3]==0);uint8_t a[]={100,50,0,200};woh_ios::removeDialogueBackdrop(a);assert(a[0]==255&&a[1]==128&&a[2]==0&&a[3]==78);uint8_t white[]={255,255,255,90};woh_ios::removeDialogueBackdrop(white);assert(white[0]==255&&white[3]==90);for(int alpha=0;alpha<=255;alpha+=17)for(int r=0;r<=255;r+=17)for(int g=0;g<=255;g+=17)for(int b=0;b<=255;b+=17){uint8_t x[]={(uint8_t)r,(uint8_t)g,(uint8_t)b,(uint8_t)alpha};woh_ios::removeDialogueBackdrop(x);assert(x[3]<=alpha);for(int i=0;i<3;++i){int orig=i==0?r:i==1?g:b;assert(std::abs(x[i]*x[3]/255.-orig*alpha/255.)<1.1);}}std::cout<<"Dialogue ornament reconstruction passed\n";}
