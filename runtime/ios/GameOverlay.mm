#import "GameOverlay.h"
#include "GameCanvas.h"
#include "PCMenuLayout.h"
#include "PCFrontendLayout.h"
#include "PCMenuMotion.h"
#import <QuartzCore/QuartzCore.h>
#include <algorithm>
NSDictionary *WOHMenuItem(NSString *key,NSString *label,CGRect rect,BOOL enabled){return @{@"key":key,@"label":label,@"rect":[NSValue valueWithCGRect:rect],@"enabled":@(enabled)};}
NSDictionary *WOHSliderItem(NSString *key,NSString *label,CGRect rect,double value,double low,double high,NSString *caption){return @{@"key":key,@"label":label,@"rect":[NSValue valueWithCGRect:rect],@"enabled":@YES,@"slider":@YES,@"value":@(value),@"min":@(low),@"max":@(high),@"caption":caption};}
static UIColor *Gold(){return [UIColor colorWithRed:.79 green:.72 blue:.53 alpha:1];}
static UIColor *Ivory(){return [UIColor colorWithRed:.94 green:.92 blue:.85 alpha:1];}
static void Text(NSString *s,CGRect r,CGFloat size,UIColor *color,NSTextAlignment align){NSMutableParagraphStyle *p=[NSMutableParagraphStyle new];p.alignment=align;p.lineBreakMode=NSLineBreakByTruncatingTail;UIFont *font=[UIFont fontWithName:@"STSongti-SC-Regular" size:size]?:[UIFont systemFontOfSize:size weight:UIFontWeightRegular];[s drawInRect:r withAttributes:@{NSFontAttributeName:font,NSForegroundColorAttributeName:color,NSParagraphStyleAttributeName:p}];}
static CGRect Rect(woh_ios::CanvasRect r){return CGRectMake(r.x,r.y,r.w,r.h);}
static UIImage *Crop(UIImage *image,woh_ios::CanvasRect r){CGImageRef source=image.CGImage;if(!source||!woh_ios::pcMenuCropFits(r,(int)CGImageGetWidth(source),(int)CGImageGetHeight(source)))return nil;CGImageRef part=CGImageCreateWithImageInRect(source,Rect(r));if(!part)return nil;UIImage *out=[UIImage imageWithCGImage:part scale:1 orientation:UIImageOrientationUp];CGImageRelease(part);return out;}
static UIImage *Atlas(UIImage *image,int w,int h,woh_ios::CanvasRect crop){if(!image||!woh_ios::atlasSize(image.size.width,image.size.height,w,h))return nil;return Crop(image,crop);}
static void FitArt(UIImage *image,CGRect r){if(!image||image.size.width<=0||image.size.height<=0)return;CGFloat k=MIN(r.size.width/image.size.width,r.size.height/image.size.height);CGSize d=CGSizeMake(image.size.width*k,image.size.height*k);[image drawInRect:CGRectMake(CGRectGetMidX(r)-d.width/2,CGRectGetMidY(r)-d.height/2,d.width,d.height)];}
@implementation WOHGameOverlay {
 NSString *_tracking,*_focusKey,*_artStyle; BOOL _insideTracking;
 NSUInteger _artGeneration;NSMutableDictionary<NSString *,UIImage *> *_art;
 NSMutableDictionary<NSString *,UIImage *> *_normalSprites,*_disabledSprites,*_focusSprites,*_pressedSprites;
 CADisplayLink *_motionLink; CFTimeInterval _motionStart;
 double _menuMs,_exitStartMs,_pageMs; int _pageDirection;
 NSInteger _pageIndex; BOOL _entering,_exiting,_pageChanging;
 void (^_exitCompletion)(void);
}
- (void)stopMotion {[_motionLink invalidate];_motionLink=nil;}
- (void)ensureMotion {if(_motionLink)return;_motionLink=[CADisplayLink displayLinkWithTarget:self selector:@selector(stepMotion:)];[_motionLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];}
- (void)stepMotion:(CADisplayLink *)link {
 const double elapsed=MAX(0.,(link.timestamp-_motionStart)*1000.);
 if(_entering){_menuMs=MIN(elapsed,woh_ios::pcMenuEntryMs);if(woh_ios::menuInputReady(_menuMs))_entering=NO;}
 if(_exiting){_menuMs=MAX(0.,_exitStartMs-elapsed);if(_menuMs<=0){_exiting=NO;void (^done)(void)=_exitCompletion;_exitCompletion=nil;[self stopMotion];[self setNeedsDisplay];if(done)done();return;}}
 if(_pageChanging){_pageMs=MIN(elapsed,woh_ios::portPageMs);if(_pageMs>=woh_ios::portPageMs)_pageChanging=NO;}
 [self setNeedsDisplay];if(!_entering&&!_exiting&&!_pageChanging)[self stopMotion];
}
- (void)playEntrance {
 [self stopMotion];_exiting=NO;_exitCompletion=nil;_pageChanging=NO;_pageMs=woh_ios::portPageMs;
 _entering=!UIAccessibilityIsReduceMotionEnabled();_menuMs=_entering?0:woh_ios::pcMenuEntryMs;
 _motionStart=CACurrentMediaTime();if(_entering)[self ensureMotion];[self setNeedsDisplay];
}
- (void)playExitWithCompletion:(void (^)(void))completion {
 if(_exiting)return;_entering=NO;_pageChanging=NO;_tracking=nil;_focusKey=nil;self.userInteractionEnabled=NO;
 _exitStartMs=_menuMs;_exitCompletion=[completion copy];_motionStart=CACurrentMediaTime();
 if(UIAccessibilityIsReduceMotionEnabled()||_exitStartMs<=0){[self stopMotion];_menuMs=0;void (^done)(void)=_exitCompletion;_exitCompletion=nil;if(done)done();return;}
 _exiting=YES;[self ensureMotion];[self setNeedsDisplay];
}
- (void)willMoveToWindow:(UIWindow *)newWindow {if(!newWindow){[self stopMotion];_entering=_exiting=_pageChanging=NO;_exitCompletion=nil;_menuMs=woh_ios::pcMenuEntryMs;_pageMs=woh_ios::portPageMs;}[super willMoveToWindow:newWindow];}
- (void)startPageMotion:(int)direction {if(_entering||_exiting||UIAccessibilityIsReduceMotionEnabled())return;_tracking=nil;_focusKey=nil;_pageChanging=YES;_pageMs=0;_pageDirection=direction;_motionStart=CACurrentMediaTime();[self ensureMotion];[self setNeedsDisplay];}
- (BOOL)acceptsMenuTouches {return !_entering&&!_exiting&&!_pageChanging;}

- (void)configureOriginalArt:(NSString *)style loader:(WOHOriginalArtLoader)loader {
 if(loader&&[_artStyle isEqual:style]&&([style isEqual:@"save"]||[style isEqual:@"load"]))return;
 _artStyle=[style copy];NSUInteger generation=++_artGeneration;_art=[NSMutableDictionary new];_normalSprites=[NSMutableDictionary new];_disabledSprites=[NSMutableDictionary new];_focusSprites=[NSMutableDictionary new];_pressedSprites=[NSMutableDictionary new];_originalTitle=nil;_tracking=nil;_focusKey=nil;_pageIndex=-1;[self setItems:_items];[self setNeedsDisplay];if(!loader)return;
 NSDictionary<NSString *,NSString *> *resources=nil;
 if([style isEqual:@"pcSystem"])resources=@{@"window":@"menu_window.cbg",@"title":@"midasi_system_ja.cbg",@"atlas":@"menu_btn_ja.cbg"};
 else if([style isEqual:@"settings"])resources=@{@"background":@"bg_backlog.cbg",@"frame":@"conf_frame.cbg",@"title":@"conf_title_ja.cbg",@"rail":@"conf_sbar.cbg",@"knob":@"conf_sbtn.cbg",@"tabs":@"btn_base0_ja.cbg",@"reset":@"btn_default_ja.cbg",@"toggle":@"btn_base2_ja.cbg"};
 else if([style isEqual:@"history"])resources=@{@"background":@"bg_backlog.cbg",@"title":@"back_title_ja.cbg"};
 else if([style isEqual:@"save"]||[style isEqual:@"load"])resources=@{@"background":[style isEqual:@"save"]?@"bg_save.cbg":@"bg_load.cbg",@"slotFrame":@"save_win.cbg",@"title":@"title_ja.cbg",@"pageArrow":@"save_page_win.cbg",@"pageNumbers":@"save_page_btn_ja.cbg"};
 else if([style isEqual:@"music"])resources=@{@"background":@"bg_backlog.cbg",@"title":@"mu_title_ja.cbg",@"musicButtons":@"mu_btn_ja.cbg"};
 else if([style isEqual:@"archive"])resources=@{@"background":@"archive_background.cbg",@"title":@"archive_title_ja.cbg"};
 else if([style isEqual:@"choice"])resources=@{@"genericButton":@"btn_base3.cbg"};
 else if([style isEqual:@"extra"])resources=@{@"extraAtlas":@"extra_menu_ja.cbg"};
 else if([style isEqual:@"gallery"])resources=@{@"background":@"bg_backlog.cbg",@"title":@"cg_title_ja.cbg",@"cgNumbers":@"cg_page_btn_ja.cbg",@"cgArrows":@"cg_page_win.cbg",@"cgLocked":@"cg_nodata_ja.cbg",@"cgCursor":@"cg_cursol.cbg"};
 __weak WOHGameOverlay *weakSelf=self;
 for(NSString *role in resources)loader(resources[role],^(UIImage *image){WOHGameOverlay *s=weakSelf;if(!s||s->_artGeneration!=generation||!image)return;
   if([role isEqual:@"atlas"]){CGImageRef cg=image.CGImage;if(!cg||!woh_ios::pcMenuAtlasFits((int)CGImageGetWidth(cg),(int)CGImageGetHeight(cg)))return;NSMutableDictionary *normal=[NSMutableDictionary new],*disabled=[NSMutableDictionary new],*focused=[NSMutableDictionary new],*pressed=[NSMutableDictionary new];for(auto b:woh_ios::pcMenuButtons){NSString *key=[[NSString alloc]initWithBytes:b.key.data() length:b.key.size() encoding:NSUTF8StringEncoding];UIImage *a=Crop(image,woh_ios::pcMenuCrop(b,woh_ios::PCMenuState::Normal)),*d=Crop(image,woh_ios::pcMenuCrop(b,woh_ios::PCMenuState::Disabled)),*f=Crop(image,woh_ios::pcMenuCrop(b,woh_ios::PCMenuState::Focused)),*p=Crop(image,woh_ios::pcMenuCrop(b,woh_ios::PCMenuState::Pressed));if(!a||!d||!f||!p)return;normal[key]=a;disabled[key]=d;focused[key]=f;pressed[key]=p;}s->_normalSprites=normal;s->_disabledSprites=disabled;s->_focusSprites=focused;s->_pressedSprites=pressed;}
   else {if([style isEqual:@"history"]&&[role isEqual:@"frame"]&&!(image.size.width>=1280&&image.size.height>=640))return;s->_art[role]=image;}[s setNeedsDisplay];});
}
- (void)drawPCSystem:(CGContextRef)c {
 auto panel=woh_ios::pcMenuPanel(_menuMs),heading=woh_ios::pcMenuTitle(_menuMs);
 CGContextSetFillColorWithColor(c,[UIColor colorWithWhite:0 alpha:.42*panel.alpha].CGColor);CGContextFillRect(c,CGRectMake(0,0,1920,1080));
 UIImage *window=_art[@"window"],*title=_art[@"title"];
 CGContextSaveGState(c);CGContextSetAlpha(c,panel.alpha);
 if(window&&window.size.width<=700&&window.size.height<=1080)[window drawAtPoint:CGPointMake(woh_ios::pcMenuWindowX,0)];
 else {CGContextSetFillColorWithColor(c,[UIColor colorWithRed:.04 green:.055 blue:.07 alpha:.96].CGColor);CGContextFillRect(c,CGRectMake(1220,0,700,1080));}
 CGContextRestoreGState(c);CGContextSaveGState(c);CGContextSetAlpha(c,heading.alpha);CGContextTranslateCTM(c,heading.offsetX,0);
 if(title&&title.size.width<=560&&title.size.height<=104)[title drawAtPoint:CGPointMake(woh_ios::pcMenuTitleX,woh_ios::pcMenuTitleY)];else Text(_heading?:@"系统菜单",CGRectMake(1240,20,660,65),38,Ivory(),NSTextAlignmentCenter);
 CGContextRestoreGState(c);
 int index=0;for(NSDictionary *i in _items){auto motion=woh_ios::pcMenuButtonMotion(_menuMs,index++);if(motion.alpha<=0)continue;CGRect b=CGRectOffset([i[@"rect"] CGRectValue],motion.offsetX,0);BOOL enabled=[i[@"enabled"] boolValue];NSString *key=i[@"key"];BOOL pressed=enabled&&_insideTracking&&[_tracking isEqual:key],focused=enabled&&[_focusKey isEqual:key];UIImage *sprite=(enabled?(pressed?_pressedSprites:focused?_focusSprites:_normalSprites):_disabledSprites)[key];
 CGContextSaveGState(c);CGContextSetAlpha(c,motion.alpha);
 if(sprite)[sprite drawInRect:b];else{CGContextSetFillColorWithColor(c,[UIColor colorWithWhite:pressed?.30:focused?.22:.12 alpha:.75].CGColor);CGContextFillRect(c,CGRectInset(b,4,4));Text(i[@"label"],CGRectInset(b,12,MAX(4,(b.size.height-49)/2)),36,enabled?Ivory():UIColor.grayColor,NSTextAlignmentCenter);}CGContextRestoreGState(c);}
}

- (instancetype)initWithFrame:(CGRect)frame {if((self=[super initWithFrame:frame])){self.opaque=NO;self.backgroundColor=UIColor.clearColor;self.contentMode=UIViewContentModeRedraw;self.multipleTouchEnabled=NO;_menuMs=woh_ios::pcMenuEntryMs;_pageMs=woh_ios::portPageMs;_pageIndex=-1;}return self;}
- (void)setItems:(NSArray<NSDictionary *> *)items {
 NSInteger next=-1;for(NSDictionary *i in items){if([i[@"current"] boolValue]&&(i[@"page"]||i[@"cgPage"]||i[@"viewPage"])){next=[(i[@"page"]?:i[@"cgPage"]?:i[@"viewPage"]) integerValue];break;}if([i[@"selected"] boolValue]&&i[@"tab"]){next=[i[@"tab"] integerValue];break;}}
 NSInteger old=_pageIndex;_pageIndex=next;_items=[items copy];if(old>=0&&next>=0&&old!=next)[self startPageMotion:next>old?1:-1];[self setNeedsDisplay];
}
- (void)setOriginalTitle:(UIImage *)originalTitle {_originalTitle=originalTitle;[self setNeedsDisplay];}
- (void)setHeading:(NSString *)heading {_heading=[heading copy];[self setNeedsDisplay];}
- (void)setSubtitle:(NSString *)subtitle {_subtitle=[subtitle copy];[self setNeedsDisplay];}
- (void)drawRect:(CGRect)dirty {
 CGContextRef c=UIGraphicsGetCurrentContext();if(!c)return;auto r=woh_ios::gameCanvas(self.bounds.size.width,self.bounds.size.height);if(r.w<=0)return;
 CGContextSaveGState(c);CGContextTranslateCTM(c,r.x,r.y);CGContextScaleCTM(c,r.w/1920,r.h/1080);CGContextClipToRect(c,CGRectMake(0,0,1920,1080));
 if([_artStyle isEqual:@"pcSystem"]){[self drawPCSystem:c];CGContextRestoreGState(c);return;}
 BOOL fading=_menuMs<woh_ios::pcMenuEntryMs;if(fading){CGContextSetAlpha(c,woh_ios::motionProgress(_menuMs,woh_ios::pcMenuEntryMs));CGContextBeginTransparencyLayer(c,NULL);}
 BOOL settings=[_artStyle isEqual:@"settings"],history=[_artStyle isEqual:@"history"],saving=[_artStyle isEqual:@"save"],slots=saving||[_artStyle isEqual:@"load"],extra=[_artStyle isEqual:@"extra"],gallery=[_artStyle isEqual:@"gallery"],music=[_artStyle isEqual:@"music"],archive=[_artStyle isEqual:@"archive"],choice=[_artStyle isEqual:@"choice"];
 UIImage *background=_art[@"background"],*frame=_art[@"frame"],*title=_art[@"title"]?:_originalTitle;
 if(!extra&&!choice){CGContextSetFillColorWithColor(c,[UIColor colorWithRed:.025 green:.045 blue:.075 alpha:.96].CGColor);CGContextFillRect(c,CGRectMake(0,0,1920,1080));FitArt(background,CGRectMake(0,0,1920,1080));}
 else {CGContextSetFillColorWithColor(c,[UIColor colorWithWhite:0 alpha:.25].CGColor);CGContextFillRect(c,CGRectMake(0,0,1920,1080));}
 if(settings&&woh_ios::atlasSize(frame.size.width,frame.size.height,1820,936))[frame drawAtPoint:CGPointMake(50,72)];
 else if(!background&&!extra&&!choice){CGContextSetStrokeColorWithColor(c,Gold().CGColor);CGContextSetLineWidth(c,2);CGContextStrokeRect(c,CGRectMake(32,32,1856,1016));}
 if(slots)title=Atlas(title,1920,152,woh_ios::saveTitleCrop(saving));
 if(history&&woh_ios::atlasSize(title.size.width,title.size.height,1920,76))[title drawAtPoint:CGPointZero];
 else if(slots&&title)[title drawAtPoint:CGPointMake(0,20)];
 else if(settings&&title)FitArt(title,CGRectMake(90,80,600,88));
 else if((gallery||music||archive)&&title)FitArt(title,CGRectMake(60,0,600,88));
 else if(gallery)Text(_heading?:@"CG",CGRectMake(60,10,600,72),48,Ivory(),NSTextAlignmentLeft);
 else if(!extra||!_art[@"extraAtlas"]){if(title)FitArt(title,CGRectMake(88,62,1744,100));else Text(_heading?:@"",CGRectMake(88,72,1744,78),58,Ivory(),NSTextAlignmentCenter);}
 if(!slots&&!settings&&!history&&!extra&&!gallery&&!music&&!archive&&!choice)Text(_subtitle?:@"",CGRectMake(90,154,1740,45),28,Gold(),NSTextAlignmentCenter);
 for(NSDictionary *i in _items){
  CGRect b=[i[@"rect"] CGRectValue];NSString *key=i[@"key"];BOOL enabled=[i[@"enabled"] boolValue],pressed=enabled&&_insideTracking&&[_tracking isEqual:key];
  CGContextSaveGState(c);BOOL moving=_pageChanging&&([i[@"slot"] boolValue]||[i[@"cg"] boolValue]||[i[@"slider"] boolValue]||[i[@"musicTrack"] boolValue]||[i[@"archiveEntry"] boolValue]);if(moving){auto m=woh_ios::portPageMotion(_pageMs,_pageDirection);CGContextSetAlpha(c,m.alpha);CGContextTranslateCTM(c,m.offsetX,0);CGContextBeginTransparencyLayer(c,NULL);}UIColor *ink=enabled?Ivory():[UIColor colorWithWhite:.44 alpha:1];
  if([i[@"info"] boolValue]){Text(i[@"label"],b,36,Ivory(),NSTextAlignmentLeft);
  }else if([i[@"musicTrack"] boolValue]){
   if(pressed||[i[@"currentTrack"] boolValue]){CGContextSetFillColorWithColor(c,[UIColor colorWithRed:.16 green:.45 blue:.54 alpha:.65].CGColor);CGContextFillRect(c,b);CGContextSetStrokeColorWithColor(c,[UIColor colorWithRed:.5 green:.9 blue:.95 alpha:1].CGColor);CGContextSetLineWidth(c,2);CGContextStrokeRect(c,b);}
   UIImage *track=i[@"thumbnail"];if(track)FitArt(track,CGRectInset(b,12,10));else Text(i[@"label"],CGRectInset(b,12,25),32,ink,NSTextAlignmentLeft);
  }else if([i[@"archiveEntry"] boolValue]){
   CGContextSetFillColorWithColor(c,[UIColor colorWithWhite:pressed?.25:.06 alpha:.7].CGColor);CGContextFillRect(c,b);UIImage *thumb=i[@"thumbnail"];if(thumb)FitArt(thumb,CGRectMake(b.origin.x+12,b.origin.y+8,190,b.size.height-16));Text(i[@"label"],CGRectMake(b.origin.x+210,b.origin.y+38,b.size.width-220,b.size.height-46),29,ink,NSTextAlignmentLeft);
  }else if([i[@"slider"] boolValue]){
   Text(i[@"label"],CGRectMake(b.origin.x,b.origin.y,b.size.width,42),32,ink,NSTextAlignmentLeft);
   CGFloat lo=b.origin.x+8,hi=CGRectGetMaxX(b)-180,y=b.origin.y+64;double t=woh_ios::sliderProgress([i[@"value"] doubleValue],[i[@"min"] doubleValue],[i[@"max"] doubleValue]);
   UIImage *rail=Atlas(_art[@"rail"],896,68,woh_ios::configRailCrop(NO)),*lit=Atlas(_art[@"rail"],896,68,woh_ios::configRailCrop(YES)),*knob=Atlas(_art[@"knob"],64,132,woh_ios::configKnobCrop(pressed));
   if(rail&&lit){CGRect track=CGRectMake(lo,y-17,hi-lo,34);[rail drawInRect:track];CGContextSaveGState(c);CGContextClipToRect(c,CGRectMake(lo,y-17,(hi-lo)*t,34));[lit drawInRect:track];CGContextRestoreGState(c);}
   else{CGContextSetStrokeColorWithColor(c,[UIColor colorWithWhite:.36 alpha:1].CGColor);CGContextSetLineWidth(c,5);CGContextMoveToPoint(c,lo,y);CGContextAddLineToPoint(c,hi,y);CGContextStrokePath(c);CGContextSetStrokeColorWithColor(c,Gold().CGColor);CGContextMoveToPoint(c,lo,y);CGContextAddLineToPoint(c,lo+(hi-lo)*t,y);CGContextStrokePath(c);}
   if(knob)FitArt(knob,CGRectMake(lo+(hi-lo)*t-32,y-32,64,64));else{CGContextSetFillColorWithColor(c,Ivory().CGColor);CGContextFillEllipseInRect(c,CGRectMake(lo+(hi-lo)*t-13,y-13,26,26));}
   Text(i[@"caption"],CGRectMake(hi+20,y-22,155,48),28,ink,NSTextAlignmentRight);
  }else if([i[@"cg"] boolValue]){
   BOOL locked=[i[@"locked"] boolValue];UIImage *thumb=i[@"thumbnail"];if(locked)thumb=_art[@"cgLocked"];
   CGRect tr=CGRectMake(b.origin.x+12,b.origin.y+13.5,336,189);if(thumb)FitArt(thumb,locked?b:tr);else {CGContextSetFillColorWithColor(c,[UIColor colorWithWhite:.1 alpha:.9].CGColor);CGContextFillRect(c,tr);Text(i[@"label"],CGRectOffset(tr,0,68),28,ink,NSTextAlignmentCenter);}
   if((pressed||[i[@"focus"] boolValue])&&_art[@"cgCursor"])FitArt(_art[@"cgCursor"],tr);
  }else if([i[@"slot"] boolValue]){
   UIImage *slotFrame=Atlas(_art[@"slotFrame"],1560,516,woh_ios::saveFrameCrop(pressed));
   if(slotFrame)[slotFrame drawInRect:b];else{CGContextSetFillColorWithColor(c,[UIColor colorWithRed:.08 green:.12 blue:.16 alpha:.9].CGColor);CGContextFillRect(c,b);CGContextSetStrokeColorWithColor(c,Gold().CGColor);CGContextStrokeRect(c,b);}
   UIImage *thumb=i[@"thumbnail"];CGRect tr=CGRectMake(b.origin.x+64,b.origin.y+53,320,180);if(thumb)FitArt(thumb,tr);else Text([i[@"empty"] boolValue]?@"NO DATA":@"—",CGRectOffset(tr,0,66),30,ink,NSTextAlignmentCenter);
   Text(i[@"label"],CGRectMake(b.origin.x+70,b.origin.y+16,b.size.width-140,38),28,ink,NSTextAlignmentLeft);Text(i[@"date"]?:@"",CGRectMake(b.origin.x+420,b.origin.y+85,b.size.width-480,40),34,ink,NSTextAlignmentLeft);
  }else{
   UIImage *sprite=nil;
   if(slots&&([key isEqual:@"prev"]||[key isEqual:@"next"]))sprite=Atlas(_art[@"pageArrow"],168,168,woh_ios::saveArrowCrop([key isEqual:@"next"],pressed));
   else if(slots&&i[@"page"])sprite=Atlas(_art[@"pageNumbers"],1293,264,woh_ios::saveNumberCrop([i[@"page"] intValue],[i[@"current"] boolValue],pressed));
   else if(gallery&&i[@"cgPage"])sprite=Atlas(_art[@"cgNumbers"],1656,234,woh_ios::galleryPageCrop([i[@"cgPage"] intValue],pressed||[i[@"current"] boolValue]));
   else if(gallery&&([key isEqual:@"prev"]||[key isEqual:@"next"]))sprite=Atlas(_art[@"cgArrows"],160,152,woh_ios::galleryArrowCrop([key isEqual:@"next"],pressed));
   else if(music&&i[@"musicColumn"])sprite=Atlas(_art[@"musicButtons"],688,184,woh_ios::musicControlCrop([i[@"musicColumn"] intValue],pressed||[i[@"selected"] boolValue]));
   else if(settings&&i[@"toggle"])sprite=Atlas(_art[@"toggle"],940,364,woh_ios::configToggleCrop([i[@"value"] boolValue],pressed));
   else if(choice&&_art[@"genericButton"])sprite=nil;
   else if(settings&&i[@"tab"])sprite=Atlas(_art[@"tabs"],1648,384,woh_ios::configTabCrop([i[@"tab"] intValue],[i[@"selected"] boolValue],pressed));
   else if(settings&&[key isEqual:@"reset"])sprite=Atlas(_art[@"reset"],608,420,woh_ios::configResetCrop(pressed));
   else if(extra&&i[@"extraRow"])sprite=Atlas(_art[@"extraAtlas"],1224,1104,woh_ios::extraMenuCrop([i[@"extraRow"] intValue],pressed));
   if(choice&&_art[@"genericButton"]&&[key hasPrefix:@"choice"]){UIImage *base=Atlas(_art[@"genericButton"],604,252,woh_ios::choiceButtonCrop(pressed));if(base){[base drawInRect:b];Text(i[@"label"],CGRectInset(b,18,25),36,ink,NSTextAlignmentCenter);CGContextRestoreGState(c);continue;}}
   if(sprite){CGContextSaveGState(c);CGContextSetAlpha(c,enabled?1.:.4);FitArt(sprite,b);CGContextRestoreGState(c);}
   else{CGContextSetFillColorWithColor(c,[UIColor colorWithRed:pressed?.23:.13 green:pressed?.28:.18 blue:pressed?.34:.25 alpha:1].CGColor);CGContextFillRect(c,b);CGContextSetStrokeColorWithColor(c,[Gold() colorWithAlphaComponent:enabled?.8:.25].CGColor);CGContextSetLineWidth(c,1.5);CGContextStrokeRect(c,b);Text(i[@"label"],CGRectInset(b,12,MAX(4,(b.size.height-49)/2)),36,ink,NSTextAlignmentCenter);}
  }
  if(moving)CGContextEndTransparencyLayer(c);CGContextRestoreGState(c);
 }
 if(fading)CGContextEndTransparencyLayer(c);CGContextRestoreGState(c);
}
- (CGPoint)design:(UITouch *)touch {CGPoint p=[touch locationInView:self];auto r=woh_ios::gameCanvas(self.bounds.size.width,self.bounds.size.height);return CGPointMake(woh_ios::designX(r,p.x),woh_ios::designY(r,p.y));}
- (NSDictionary *)itemAt:(CGPoint)p {for(NSDictionary *i in _items)if([i[@"enabled"] boolValue]&&CGRectContainsPoint([i[@"rect"] CGRectValue],p))return i;return nil;}
- (void)adjust:(CGPoint)p {for(NSDictionary *i in _items)if([i[@"key"] isEqual:_tracking]&&[i[@"slider"] boolValue]){CGRect b=[i[@"rect"] CGRectValue];double lo=b.origin.x+8,hi=CGRectGetMaxX(b)-180,t=std::clamp((p.x-lo)/(hi-lo),0.,1.);if(self.onAdjust)self.onAdjust(_tracking,[i[@"min"] doubleValue]+t*([i[@"max"] doubleValue]-[i[@"min"] doubleValue]));break;}}
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {if(![self acceptsMenuTouches])return;CGPoint p=[self design:touches.anyObject];NSDictionary *i=[self itemAt:p];_tracking=i[@"key"];_focusKey=_tracking;_insideTracking=_tracking!=nil;[self setNeedsDisplay];if([i[@"slider"] boolValue])[self adjust:p];}
- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {if(![self acceptsMenuTouches]||!_tracking)return;CGPoint p=[self design:touches.anyObject];NSDictionary *i=[self itemAt:p];_focusKey=i[@"key"];_insideTracking=[_tracking isEqual:_focusKey];[self adjust:p];[self setNeedsDisplay];}
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {CGPoint p=[self design:touches.anyObject];NSDictionary *i=[self itemAt:p];NSString *key=_tracking;_tracking=nil;_focusKey=nil;_insideTracking=NO;[self setNeedsDisplay];if([self acceptsMenuTouches]&&key&&![i[@"slider"] boolValue]&&[key isEqual:i[@"key"]]&&self.onSelect)self.onSelect(key);}
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {_tracking=nil;_focusKey=nil;_insideTracking=NO;[self setNeedsDisplay];}
@end
