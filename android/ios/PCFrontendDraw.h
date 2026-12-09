#pragma once
#import <UIKit/UIKit.h>
#include "PCFrontendSprites.h"
// Transient draw list. Original atlases remain whole; only small glyph bitmaps
// are rasterized on CPU. Source images are deduplicated within each submission.
struct WOHFrontendDraw {
 std::vector<woh_ios::FrontendSprite> sprites;
 __strong NSMutableArray<UIImage *> *images=[NSMutableArray new];
 double alpha=1,offsetX=0;
 void solid(woh_ios::CanvasRect r,float red,float green,float blue,double a=1){r.x+=offsetX;if(woh_ios::finiteRect(r))sprites.push_back({-1,r,{},{},alpha*a,{red,green,blue}});}
 bool art(UIImage *image,woh_ios::CanvasRect dst,woh_ios::CanvasRect src,woh_ios::CanvasRect cell,double a=1){
  CGImageRef cg=image.CGImage;if(!cg)return false;dst.x+=offsetX;woh_ios::FrontendSprite s{0,dst,src,cell,alpha*a};if(!woh_ios::validFrontendSprite(s,(int)CGImageGetWidth(cg),(int)CGImageGetHeight(cg)))return false;
  NSUInteger n=[images indexOfObjectIdenticalTo:image];if(n==NSNotFound){n=images.count;[images addObject:image];}s.image=(int)n;sprites.push_back(s);return true;
 }
 bool atlas(UIImage *image,int w,int h,woh_ios::CanvasRect crop,woh_ios::CanvasRect dst,bool fit=false,double a=1){if(!image.CGImage||CGImageGetWidth(image.CGImage)!=(size_t)w||CGImageGetHeight(image.CGImage)!=(size_t)h)return false;return art(image,fit?woh_ios::fitFrontendArt(dst,crop.w,crop.h):dst,crop,crop,a);}
 bool full(UIImage *image,woh_ios::CanvasRect dst,bool fit=false,double a=1){if(!image.CGImage)return false;double w=CGImageGetWidth(image.CGImage),h=CGImageGetHeight(image.CGImage);return art(image,fit?woh_ios::fitFrontendArt(dst,w,h):dst,{0,0,w,h},{0,0,w,h},a);}
};
