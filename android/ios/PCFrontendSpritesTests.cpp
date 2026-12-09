#include "PCFrontendSprites.h"
#include "PCSystemMenu.h"
#include <cassert>
#include <iostream>
using namespace woh_ios;
static bool near(double a,double b){return std::abs(a-b)<1e-7;}
int main(){for(int row:{0,1,2,3,4}){auto b=configAudioSliderRect(row),hit=configAudioHitRect(row);for(int i=0;i<=100;++i){auto f=configTextSlider(b,i,0,100);assert(near(configTextSliderValue(b,f.knob.x+32,0,100),i));assert(f.knob.y>=hit.y&&f.knob.y+64<=hit.y+hit.h);}}
 {using namespace woh_ios;auto b=configTextSliderRect(0);for(int i=0;i<=100;++i){auto f=configTextSlider(b,i,0,100);assert(std::abs(configTextSliderValue(b,f.knob.x+32,0,100)-i)<1e-8);}assert(configTextSliderValue(b,0,0,100)==0&&configTextSliderValue(b,1920,0,100)==100);}

 for(int i=0;i<15;++i){auto c=knifeVoiceCard(i),p=knifeVoicePortrait(i);assert(c.x>=0&&c.y>=0&&c.x+c.w<=1920&&c.y+c.h<=898&&pcMenuCropFits(p,840,648));CanvasRect b{c.x+104,c.y,320,110};for(int v=0;v<=100;++v){auto g=frontendSlider(b,v,0,100);assert(near(frontendSliderValue(b,g.knob.x+g.knob.w/2,0,100),v));assert(g.knob.x>=b.x-1e-7&&g.knob.x+g.knob.w<=b.x+b.w+1e-7);}}
 assert(knifeScreenDuration("pcSystem",false)==300&&knifeScreenDuration("pcSystem",true)==200&&near(knifeScreenDuration("history",true),1000./3)&&near(knifeScreenDuration("save",false),1000./1.44));assert(knifeSlotAlpha(1)==1&&knifeSlotAlpha(.5)==127./255.);for(int i=0;i<24;++i){assert(knifeCardAlpha(0,i,24)==0&&knifeCardAlpha(1,i,24)==1);}
 CanvasRect row=configSliderRect(0);
 assert(frontendSlider(row,100,0,100).track.w==896);
 assert(configTabRect(0).x>=0&&configTabRect(4).x+configTabRect(4).w<=1920);
 for(int i=0;i<savePageSize;++i){auto r=saveCardRect(i),t=saveThumbnailRect(r);assert(t.y>=r.y&&t.y+t.h<=r.y+r.h&&t.w==248&&t.h==140);}
 for(int flags=0;flags<64;++flags)assert(canReuseMenuScene(flags&1,flags&2,flags&4,flags&8,flags&16,flags&32)==(flags==15));
 for(int i=0;i<=1000;++i){double value=i/10.;auto g=frontendSlider(row,value,0,100);assert(near(g.t,value/100));assert(near(g.fill.w,g.track.w*g.t));assert(near(g.knob.x+32,g.track.x+g.fill.w));assert(near(frontendSliderValue(row,g.knob.x+32,0,100),value));if(i){FrontendSprite s{0,g.fill,g.fillSample,configRailCrop(true),1};assert(validFrontendSprite(s,896,68));auto uv=pcMenuUV(s.cell,896,68,true);assert(uv[1]>0&&uv[3]<.5&&uv[0]<uv[2]);}else assert(!finiteRect(g.fill));}
 auto tiny=frontendSlider(row,.0001,0,100);assert(tiny.fillSample.w<1&&validFrontendSprite({0,tiny.fill,tiny.fillSample,configRailCrop(true),1},896,68));
 assert(frontendSliderValue(row,-200,500,10000)==500);assert(frontendSliderValue(row,3000,500,10000)==10000);assert(frontendSliderValue(row,NAN,0,100)==0);assert(frontendSliderValue({0,0,100,10},20,0,100)==0);
 for(bool active:{false,true}){auto cell=configKnobCrop(active);assert(validFrontendSprite({0,{0,0,64,64},cell,cell,1},64,132));for(int p=0;p<savePageCount;++p)for(int i=0;i<savePageSize;++i){auto r=saveCardRect(i),c=saveGridFrameCrop(active,true);assert(saveSlotAt(p,i)==p*savePageSize+i+1);assert(validFrontendSprite({1,r,c,c,active?1.:.4},872,204));}}
 auto fit=fitFrontendArt({0,0,320,180},1560,240);assert(near(fit.w,320)&&near(fit.y+fit.h/2,90));assert(!finiteRect(fitFrontendArt({0,0,320,180},0,180)));
 FrontendSprite good{0,{0,0,100,100},{0,0,10,10},{0,0,10,10},1};assert(validFrontendSprite(good,10,10));auto bad=good;bad.src.x=-1;assert(!validFrontendSprite(bad,10,10));bad=good;bad.src.w=11;assert(!validFrontendSprite(bad,10,10));bad=good;bad.dst.x=NAN;assert(!validFrontendSprite(bad,10,10));bad=good;bad.cell.w=.5;assert(!validFrontendSprite(bad,10,10));bad=good;bad.alpha=1.01;assert(!validFrontendSprite(bad,10,10));bad=good;bad.image=-2;assert(!validFrontendSprite(bad,10,10));FrontendSprite solid{-1,{0,0,1920,1080},{},{},.96,{.025f,.045f,.075f}};assert(validFrontendSprite(solid,1,1));solid.tint[1]=NAN;assert(!validFrontendSprite(solid,1,1));
 // Runtime mode/overlay gating: no stale draw list may cross a scene change.
 for(auto scene:{"play","title","history","gallery","music","archive","teatime","movie",""})for(auto style:{"settings","save","load","history","gallery","fullCG","music","archive","extra","choice","wik","teatime",""}){
  std::string_view m=scene,k=style;bool expected=((k=="settings"||k=="save"||k=="load")&&(m=="play"||m=="title"))||(k=="save"&&m=="teatime")||(k=="teatime"&&m=="teatime")||((k=="choice"||k=="wik")&&m=="play")||(k=="history"&&m=="history")||((k=="gallery"||k=="fullCG")&&m=="gallery")||(k=="music"&&m=="music")||(k=="archive"&&m=="archive")||(k=="extra"&&m=="title");assert(frontendStyleAllowed(k,m)==expected);
  for(auto current:{"play","title","history","gallery","music","archive","teatime",""})assert(frontendSceneMatches(m,current)==(frontendSceneAllowed(current)&&m==current));
 }
 for(int page=0;page<galleryPageCount;++page){for(int i=0;i<galleryCellsOnPage(page);++i){auto card=galleryCardRect(i),thumb=galleryThumbRect(card);assert(card.contains(thumb.x,thumb.y));assert(thumb.x+thumb.w<=card.x+card.w&&thumb.y+thumb.h<=card.y+card.h);assert(galleryIdAt(page,i)==page*20+i);auto fit=fitFrontendArt(thumb,1920,1080);assert(near(fit.w,336)&&near(fit.h,189));assert(validFrontendSprite({0,thumb,{0,0,336,189},{0,0,336,189},1},336,189));}for(bool active:{false,true}){auto c=galleryPageCrop(page,active);assert(validFrontendSprite({0,galleryPageRect(page),c,c,1},1656,234));}}
 for(int i=0;i<musicPageSize;++i){auto b=musicTrackRect(i);auto edges=frontendOutline(b,2);for(auto e:edges){assert(finiteRect(e));assert(e.x>=b.x&&e.y>=b.y&&e.x+e.w<=b.x+b.w&&e.y+e.h<=b.y+b.h);}for(int page=0;page<musicPageCount;++page)assert(musicRowAt(page,i)==(page*musicPageSize+i<56?page*musicPageSize+i:-1));}
 for(int col=0;col<5;++col)for(bool active:{false,true}){auto c=musicControlCrop(col,active);assert(validFrontendSprite({0,{0,0,137,68},c,c,1},688,184));}
 for(int i=0;i<4;++i){auto dst=teatimeButtonRect(i);assert(finiteRect(dst)&&dst.x>=0&&dst.y>=0&&dst.x+dst.w<=1920&&dst.y+dst.h<=1080);for(int j=0;j<4;++j){auto c=teatimeButtonCrop(j);assert(validFrontendSprite({0,dst,c,c,1},440,457));}for(bool white:{false,true}){assert(!teatimeAsset(teatimeKeys[i],white).empty());for(bool pressed:{false,true})for(bool enabled:{false,true}){int row=teatimeStateRow(white,pressed,enabled);assert(row>=0&&row<4);}}}
 assert(teatimeButtonRect(0).x==1528&&teatimeButtonRect(3).y==872);assert(teatimeStateRow(false,false,true)==2&&teatimeStateRow(true,true,true)==0&&teatimeStateRow(false,false,true,true)==1&&teatimeStateRow(true,false,false)==3);
 assert(!finiteRect(teatimeButtonCrop(-1))&&!finiteRect(teatimeButtonCrop(4))&&!finiteRect(teatimeButtonRect(4)));assert(teatimeAsset("../bad",false).empty());
 assert(frontendContextMatches("epoch/play/wik164/3","epoch/play/wik164/3"));assert(!frontendContextMatches("epoch/play/wik164/3","epoch/play/wik164/4"));assert(!frontendContextMatches("epoch/play/text161/3","epoch/play/wik164/3"));assert(!frontendContextMatches("epoch/teatime/teatime/5/1","epoch/teatime/teatime/5/2"));assert(!frontendContextMatches("",""));assert(frontendOpacity(NAN)==0&&frontendOpacity(-1)==0&&frontendOpacity(2)==1&&near(frontendOpacity(.375),.375));
 std::cout<<"PASS: tea atlas crop bounds, native modal and choice scene gates, revision isolation and opacity\n";
 std::cout<<"PASS: scene/style gate, 401 gallery positions, 56 playable track positions, page crops, highlights and music controls\n";
 std::cout<<"PASS: 1001 slider positions and inverse mapping, subpixel filled rail, UV cell isolation, 120 save slots, aspect fit and invalid sprite rejection\n";
}
