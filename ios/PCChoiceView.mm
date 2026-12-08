#import "PCChoiceView.h"
#import "SystemSoundEvent.h"
#import "SceneView.h"
#include "PCChoiceLayout.h"
#include "PCFrontendDraw.h"
#include "WikFrontend.h"
#include <vector>
using namespace woh_ios;
@interface PCChoiceImage : NSObject
@property(nonatomic,strong) UIImage *mono,*color;
@property(nonatomic,strong) NSData *alpha;
@property(nonatomic) int width,height;
@end
@implementation PCChoiceImage
@end
// Convert to a known 32-bit format before extracting alpha. No assumption about the source byte order.
static NSData *Alpha(UIImage *image,int *width,int *height){CGImageRef img=image.CGImage;if(!img)return nil;size_t w=CGImageGetWidth(img),h=CGImageGetHeight(img);if(!w||!h||w*h>16*1024*1024)return nil;std::vector<uint8_t> rgba(w*h*4);CGColorSpaceRef cs=CGColorSpaceCreateDeviceRGB();CGContextRef c=cs?CGBitmapContextCreate(rgba.data(),w,h,8,w*4,cs,kCGImageAlphaPremultipliedLast|kCGBitmapByteOrder32Big):NULL;if(cs)CGColorSpaceRelease(cs);if(!c)return nil;CGContextSetBlendMode(c,kCGBlendModeCopy);CGContextDrawImage(c,CGRectMake(0,0,w,h),img);CGContextRelease(c);NSMutableData *a=[NSMutableData dataWithLength:w*h];auto dst=(uint8_t *)a.mutableBytes;for(size_t i=0;i<w*h;i++)dst[i]=rgba[4*i+3];*width=(int)w;*height=(int)h;return a;}
@implementation PCChoiceView {std::vector<PCChoiceSprite> _sprites;NSMutableDictionary<NSNumber *,PCChoiceImage *> *_images;NSUInteger _generation;PCChoicePress _press;UITouch *_activeTouch;BOOL _ready;__weak SceneView *_metalScene;}
- (instancetype)initWithFrame:(CGRect)frame {if((self=[super initWithFrame:frame])){self.backgroundColor=UIColor.clearColor;self.opaque=NO;self.hidden=YES;self.contentMode=UIViewContentModeRedraw;self.multipleTouchEnabled=YES;_press.cancel();}return self;}
- (void)clearChoice {[_metalScene clearPCMenuForOwner:self];_metalScene=nil;++_generation;_sprites.clear();_images=nil;_activeTouch=nil;_press.cancel();_ready=NO;self.hidden=YES;[self setNeedsDisplay];}
- (void)showChoice:(NSDictionary *)choice language:(NSString *)language scene:(SceneView *)scene {
 [self clearChoice];_metalScene=scene;self.hidden=NO;NSArray *items=[choice[@"items"] isKindOfClass:NSArray.class]?choice[@"items"]:@[];
 if(![choice[@"coordinateUnits"] isEqual:@"parent-canvas-pixels"]||[choice[@"canvasWidth"] intValue]!=1920||[choice[@"canvasHeight"] intValue]!=1080||items.count!=14){if(self.onError)self.onError(@"原版 WIK 坐标数据无效");return;}
 for(id obj in items){if(![obj isKindOfClass:NSDictionary.class])return;NSDictionary *i=obj;PCChoiceSprite s{[i[@"ordinal"] intValue],[i[@"x"] intValue],[i[@"y"] intValue],[i[@"width"] intValue],[i[@"height"] intValue],[i[@"priority"] intValue],[i[@"enabled"] boolValue]};NSString *mono=i[@"image"],*color=i[@"colorImage"];if(![mono isKindOfClass:NSString.class]||![color isKindOfClass:NSString.class]||wikImageName(s.ordinal,true)!=mono.UTF8String||wikImageName(s.ordinal,false)!=color.UTF8String||[i[@"hitMode"] intValue]!=1||[i[@"anchorX"] intValue]!=0||[i[@"anchorY"] intValue]!=0||[i[@"sourceWidth"] intValue]!=s.w||[i[@"sourceHeight"] intValue]!=s.h){if(self.onError)self.onError(@"原版 WIK 资源描述不兼容");return;}_sprites.push_back(s);}
 if(!pcChoiceLayoutValid(_sprites)){_sprites.clear();if(self.onError)self.onError(@"原版 WIK 图层顺序无效");return;}_sprites=pcChoiceDrawOrder(_sprites);_images=[NSMutableDictionary new];NSUInteger generation=_generation;__weak PCChoiceView *weakSelf=self;
 for(NSDictionary *i in items){NSNumber *key=i[@"ordinal"];NSString *mono=i[@"image"],*color=i[@"colorImage"];
  [scene loadExtraImage:mono language:language crop:CGRectZero maxSize:1920 completion:^(UIImage *image){PCChoiceView *v=weakSelf;if(!v||v->_generation!=generation)return;int w=0,h=0;NSData *alpha=Alpha(image,&w,&h);if(!alpha||w!=[i[@"width"] intValue]||h!=[i[@"height"] intValue]){if(v.onError)v.onError([@"无法读取原版选项：" stringByAppendingString:mono]);return;}PCChoiceImage *entry=[PCChoiceImage new];entry.mono=image;entry.alpha=alpha;entry.width=w;entry.height=h;v->_images[key]=entry;v->_ready=v->_images.count==14;[v setNeedsDisplay];
   [scene loadExtraImage:color language:language crop:CGRectZero maxSize:1920 completion:^(UIImage *colored){PCChoiceView *owner=weakSelf;if(!owner||owner->_generation!=generation)return;if(colored.CGImage&&CGImageGetWidth(colored.CGImage)==(size_t)entry.width&&CGImageGetHeight(colored.CGImage)==(size_t)entry.height)entry.color=colored;[owner setNeedsDisplay];}];
  }];
 }
}
- (void)willMoveToWindow:(UIWindow *)newWindow {if(!newWindow)[_metalScene clearPCMenuForOwner:self];[super willMoveToWindow:newWindow];}
- (void)drawRect:(CGRect)rect {
 if(_ready&&!self.hidden&&self.window&&_metalScene){WOHFrontendDraw d;bool valid=true;for(auto s:_sprites){PCChoiceImage *entry=_images[@(s.ordinal)];UIImage *image=s.ordinal==_press.highlighted&&entry.color?entry.color:entry.mono;if(!d.full(image,{double(s.x),double(s.y),double(s.w),double(s.h)}))valid=false;}if(valid&&[_metalScene showFrontendSprites:d.sprites images:d.images style:@"wik" owner:self])return;}
 [_metalScene clearPCMenuForOwner:self];auto fit=gameCanvas(self.bounds.size.width,self.bounds.size.height);if(fit.w<=0)return;CGContextRef c=UIGraphicsGetCurrentContext();if(!c)return;CGContextSaveGState(c);CGContextTranslateCTM(c,fit.x,fit.y);CGContextScaleCTM(c,fit.w/1920.,fit.h/1080.);CGContextClipToRect(c,CGRectMake(0,0,1920,1080));for(auto s:_sprites){PCChoiceImage *entry=_images[@(s.ordinal)];UIImage *image=s.ordinal==_press.highlighted&&entry.color?entry.color:entry.mono;[image drawInRect:CGRectMake(s.x,s.y,s.w,s.h)];}CGContextRestoreGState(c);}
- (NSInteger)hit:(UITouch *)touch {return [self hitPoint:[touch locationInView:self]];}
- (NSInteger)hitPoint:(CGPoint)p {if(!_ready)return -1;auto fit=gameCanvas(self.bounds.size.width,self.bounds.size.height);if(!fit.contains(p.x,p.y))return -1;double x=designX(fit,p.x),y=designY(fit,p.y);for(auto it=_sprites.rbegin();it!=_sprites.rend();++it){auto s=*it;PCChoiceImage *entry=_images[@(s.ordinal)];int px,py;if(!entry||!pcChoicePixel(s,x,y,entry.width,entry.height,px,py))continue;const auto *a=(const uint8_t *)entry.alpha.bytes;if(a&&a[size_t(py)*entry.width+px]>0)return s.ordinal;}return -1;}
- (void)mouseHoverAt:(CGPoint)p playSound:(BOOL)playSound {int h=(int)[self hitPoint:p];if(!_activeTouch&&_press.origin<0&&_press.highlighted!=h){_press.highlighted=h;if(playSound&&h>=0)WOHPostSystemSound(self,woh_ios::SystemSound::Choose);[self setNeedsDisplay];}}
- (void)mouseLeave {if(_press.origin<0&&_press.highlighted>=0){_press.cancel();[self setNeedsDisplay];}}
- (void)mouseClickAt:(CGPoint)p {NSInteger h=[self hitPoint:p];if(!_activeTouch&&h>=0&&self.onSelect){_press.cancel();[self setNeedsDisplay];self.onSelect(h);}}
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {if(_activeTouch||touches.count!=1||[event touchesForView:self].count>1){_activeTouch=nil;_press.cancel();[self setNeedsDisplay];return;}_activeTouch=touches.anyObject;_press.begin((int)[self hit:_activeTouch]);[self setNeedsDisplay];}
- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {if(!_activeTouch||![touches containsObject:_activeTouch])return;_press.move((int)[self hit:_activeTouch]);[self setNeedsDisplay];}
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {if(!_activeTouch||![touches containsObject:_activeTouch])return;UITouch *touch=_activeTouch;_activeTouch=nil;NSInteger ordinal=_press.end((int)[self hit:touch]);[self setNeedsDisplay];if(ordinal>=0&&self.onSelect)self.onSelect(ordinal);}
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {_activeTouch=nil;_press.cancel();[self setNeedsDisplay];}
@end
