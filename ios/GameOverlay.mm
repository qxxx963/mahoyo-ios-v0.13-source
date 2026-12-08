#import "GameOverlay.h"
#import "SystemSoundEvent.h"
#import "SceneView.h"
#import "NativeTextRenderer.h"
#include "PCSystemMenu.h"
#include "PCFrontendDraw.h"
#include "GameCanvas.h"
#include "PCMenuLayout.h"
#include "PCFrontendLayout.h"
#include "ArchiveShelf.h"
#include "PCMenuMotion.h"
#include "PCExtraScreenMotion.h"
#include "PCSaveMotion.h"
#include "HistoryFrontend.h"
#import <QuartzCore/QuartzCore.h>
#include <algorithm>
NSDictionary *WOHMenuItem(NSString *key,NSString *label,CGRect rect,BOOL enabled){return @{@"key":key,@"label":label,@"rect":[NSValue valueWithCGRect:rect],@"enabled":@(enabled)};}
NSDictionary *WOHSliderItem(NSString *key,NSString *label,CGRect rect,double value,double low,double high,NSString *caption){return @{@"key":key,@"label":label,@"rect":[NSValue valueWithCGRect:rect],@"enabled":@YES,@"slider":@YES,@"value":@(value),@"min":@(low),@"max":@(high),@"caption":caption};}
static UIColor *Gold(){return [UIColor colorWithRed:.79 green:.72 blue:.53 alpha:1];}
static UIColor *Ivory(){return [UIColor colorWithRed:.94 green:.92 blue:.85 alpha:1];}
static UIColor *FooterInk(){return [UIColor colorWithRed:171./255 green:233./255 blue:238./255 alpha:1];}
static void DrawLabel(NSString *s,CGRect r,CGFloat size,UIColor *color,NSTextAlignment align,NSString *language){NSMutableParagraphStyle *p=[NSMutableParagraphStyle new];p.alignment=align;p.lineBreakMode=NSLineBreakByTruncatingTail;UIFont *font=WOHTextFont(language,size,NO);[s drawInRect:r withAttributes:@{NSFontAttributeName:font,NSForegroundColorAttributeName:color,NSParagraphStyleAttributeName:p}];}
static UIImage *Crop(UIImage *image,woh_ios::CanvasRect r){CGImageRef source=image.CGImage;if(!source||!woh_ios::pcMenuCropFits(r,(int)CGImageGetWidth(source),(int)CGImageGetHeight(source)))return nil;CGImageRef part=CGImageCreateWithImageInRect(source,CGRectMake(r.x,r.y,r.w,r.h));if(!part)return nil;UIImage *out=[UIImage imageWithCGImage:part scale:1 orientation:UIImageOrientationUp];CGImageRelease(part);return out;}
static UIImage *Atlas(UIImage *image,int w,int h,woh_ios::CanvasRect crop){if(!image||!woh_ios::atlasSize(image.size.width,image.size.height,w,h))return nil;return Crop(image,crop);}
static void FitArt(UIImage *image,CGRect r){if(!image||image.size.width<=0||image.size.height<=0)return;CGFloat k=MIN(r.size.width/image.size.width,r.size.height/image.size.height);CGSize d=CGSizeMake(image.size.width*k,image.size.height*k);[image drawInRect:CGRectMake(CGRectGetMidX(r)-d.width/2,CGRectGetMidY(r)-d.height/2,d.width,d.height)];}
@implementation WOHGameOverlay {
 NSString *_tracking,*_focusKey,*_hoverKey,*_artStyle,*_textLanguage; BOOL _insideTracking,_multiTouchCancelled;
 __weak UITouch *_activeTouch;
 NSUInteger _artGeneration;NSMutableDictionary<NSString *,UIImage *> *_art;
 BOOL _extraArtPending; NSUInteger _extraArtRemaining;
 NSMutableDictionary<NSString *,UIImage *> *_normalSprites,*_disabledSprites,*_focusSprites,*_pressedSprites;
 CADisplayLink *_motionLink; CFTimeInterval _motionStart;
 woh_ios::MenuTransition _motion;
 woh_ios::PCSystemMenuInput _pcInput;
 NSCache<NSArray *,UIImage *> *_frontendLabels;
 double _pageMs; int _pageDirection;
 NSInteger _pageIndex; BOOL _pageChanging; NSArray<NSDictionary *> *_galleryOldItems;
 BOOL _archiveChanging,_archiveOpening; double _archiveMs; CFTimeInterval _archiveStart;
 NSArray<NSDictionary *> *_archiveOldItems;
 void (^_exitCompletion)(void);
}
- (void)stopMotion {[_motionLink invalidate];_motionLink=nil;}
- (void)ensureMotion {if(_motionLink)return;_motionLink=[CADisplayLink displayLinkWithTarget:self selector:@selector(stepMotion:)];[_motionLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];}
- (void)publishHistoryMotion {
 if([_artStyle isEqual:@"history"]&&self.onHistoryVisibility)self.onHistoryVisibility(woh_ios::motionProgress(_motion.ms,woh_ios::pcMenuEntryMs),[self acceptsMenuTouches]);
}
- (void)stepMotion:(CADisplayLink *)link {
 const double elapsed=MAX(0.,(link.timestamp-_motionStart)*1000.);
 BOOL closing=_motion.phase==woh_ios::MenuPhase::Exiting;BOOL slots=[_artStyle isEqual:@"save"]||[_artStyle isEqual:@"load"];double duration=slots&&!closing?woh_ios::pcSaveEntryMs:[_artStyle isEqual:@"gallery"]?woh_ios::pcGallerySceneMs:[_artStyle isEqual:@"settings"]?woh_ios::pcSettingsFadeMs:woh_ios::knifeScreenDuration(_artStyle.UTF8String?:"",closing);if([_artStyle isEqual:@"history"]&&_motion.moving()){
  _motion.ms=woh_ios::pcMenuEntryMs*woh_ios::pcHistoryVisibility(elapsed,closing,_motion.start/woh_ios::pcMenuEntryMs);
  if(closing&&_motion.ms<=0)_motion.phase=woh_ios::MenuPhase::Closed;
  else if(!closing&&_motion.ms>=woh_ios::pcMenuEntryMs)_motion.phase=woh_ios::MenuPhase::Open;
 }else if([_artStyle isEqual:@"extra"]&&_extraFromTitle)_motion.advanceExtra(elapsed);else if(closing&&([_artStyle isEqual:@"gallery"]||[_artStyle isEqual:@"settings"])){_motion.ms=std::max(0.,_motion.start*(1.-woh_ios::recordedProgress(elapsed,duration)));if(_motion.ms<=0)_motion.phase=woh_ios::MenuPhase::Closed;}else _motion.advance(elapsed*woh_ios::pcMenuEntryMs/duration);
 [self publishHistoryMotion];
 if(closing&&_motion.phase==woh_ios::MenuPhase::Closed){void (^done)(void)=_exitCompletion;_exitCompletion=nil;[self stopMotion];[self setNeedsDisplay];if(done)done();return;}
 if(_pageChanging){double pageDuration=slots?woh_ios::pcSavePageMs:[_artStyle isEqual:@"gallery"]?woh_ios::pcGalleryPageMs:woh_ios::portPageMs;_pageMs=MIN(elapsed,pageDuration);if(_pageMs>=pageDuration){_pageChanging=NO;_galleryOldItems=nil;}}
 if(_archiveChanging){_archiveMs=MAX(0.,(link.timestamp-_archiveStart)*1000.);if(_archiveMs>=woh_ios::archiveChapterMotionMs){_archiveChanging=NO;_archiveOldItems=nil;}}
 [self setNeedsDisplay];if(!_motion.moving()&&!_pageChanging&&!_archiveChanging)[self stopMotion];
}
- (void)playEntrance {
 [self stopMotion];_archiveChanging=NO;_archiveOldItems=nil;_exitCompletion=nil;_pageChanging=NO;_galleryOldItems=nil;_pageMs=woh_ios::portPageMs;_pcInput.cancel();_activeTouch=nil;_tracking=nil;_focusKey=nil;_hoverKey=nil;_insideTracking=NO;self.userInteractionEnabled=YES;
 _motion.enter(UIAccessibilityIsReduceMotionEnabled());_motionStart=CACurrentMediaTime();if(_motion.moving())[self ensureMotion];[self publishHistoryMotion];[self setNeedsDisplay];
}
- (void)playExitWithCompletion:(void (^)(void))completion {
 if(_motion.phase==woh_ios::MenuPhase::Exiting)return;
 if([_artStyle isEqual:@"extra"]){_extraFromTitle=YES;[self.metalScene setTitleMenuSuppressed:NO];}
 _pageChanging=NO;_galleryOldItems=nil;_tracking=nil;_focusKey=nil;_hoverKey=nil;_insideTracking=NO;_pcInput.cancel();_activeTouch=nil;self.userInteractionEnabled=YES;
 _exitCompletion=[completion copy];_motionStart=CACurrentMediaTime();_motion.exit(UIAccessibilityIsReduceMotionEnabled());
 [self publishHistoryMotion];
 if(!_motion.moving()){[self stopMotion];void (^done)(void)=_exitCompletion;_exitCompletion=nil;if(done)done();return;}
 [self ensureMotion];[self setNeedsDisplay];
}
- (void)setHidden:(BOOL)hidden { [super setHidden:hidden]; if(hidden){[self stopMotion];_archiveChanging=NO;_archiveOldItems=nil;_exitCompletion=nil;_pageChanging=NO;_galleryOldItems=nil;_motion.enter(true);_activeTouch=nil;_pcInput.cancel();_tracking=nil;_focusKey=nil;_hoverKey=nil;_insideTracking=NO;[self.metalScene clearPCMenuForOwner:self];if(self.onHistoryGPU)self.onHistoryGPU(NO);} else [self setNeedsDisplay]; }
- (void)willMoveToWindow:(UIWindow *)newWindow {if(!newWindow){_activeTouch=nil;_tracking=nil;_focusKey=nil;_hoverKey=nil;_insideTracking=NO;[self.metalScene clearPCMenuForOwner:self];[self stopMotion];_archiveChanging=NO;_archiveOldItems=nil;_pageChanging=NO;_exitCompletion=nil;_motion.enter(true);_pcInput.cancel();_pageMs=woh_ios::portPageMs;}[super willMoveToWindow:newWindow];}
- (void)startPageMotion:(int)direction {if(!_motion.acceptsInput()||UIAccessibilityIsReduceMotionEnabled()){_galleryOldItems=nil;return;}_activeTouch=nil;_pcInput.cancel();_tracking=nil;_focusKey=nil;_hoverKey=nil;_insideTracking=NO;_pageChanging=YES;_pageMs=0;_pageDirection=direction;_motionStart=CACurrentMediaTime();[self ensureMotion];[self setNeedsDisplay];}
- (BOOL)originalArtReady {return !_extraArtPending;}
- (BOOL)acceptsMenuTouches {return !_extraArtPending&&_motion.acceptsInput()&&!_pageChanging&&!_archiveChanging;}

- (NSString *)originalArtStyle {return _artStyle;}
- (void)reloadOriginalArtWithLoader:(WOHOriginalArtLoader)loader {NSString *style=[_artStyle copy];if(!style.length||!loader)return;_artStyle=nil;[self configureOriginalArt:style loader:loader];}
- (void)configureOriginalArt:(NSString *)style loader:(WOHOriginalArtLoader)loader {
 BOOL initialSettings=[style isEqual:@"settings"]&&![_artStyle isEqual:@"settings"];
 if(loader&&[_artStyle isEqual:style]&&([style isEqual:@"save"]||[style isEqual:@"load"]))return;
 [self.metalScene clearPCMenuForOwner:self];_activeTouch=nil;_pcInput.cancel();_artStyle=[style copy];_archiveChanging=NO;_archiveOldItems=nil;_extraArtPending=NO;_extraArtRemaining=0;NSUInteger generation=++_artGeneration;_art=[NSMutableDictionary new];_normalSprites=[NSMutableDictionary new];_disabledSprites=[NSMutableDictionary new];_focusSprites=[NSMutableDictionary new];_pressedSprites=[NSMutableDictionary new];_originalTitle=nil;_tracking=nil;_focusKey=nil;_hoverKey=nil;_pageIndex=-1;[self setItems:_items];[self setNeedsDisplay];if(!loader)return;
 NSDictionary<NSString *,NSString *> *resources=nil;
 if([style isEqual:@"pcSystem"])resources=@{@"window":@"menu_window.cbg",@"title":@"midasi_system_ja.cbg",@"atlas":@"menu_btn_ja.cbg"};
 else if([style isEqual:@"settings"])resources=@{@"background":@"bg_backlog.cbg",@"frame":@"conf_frame.cbg",@"title":@"conf_title_ja.cbg",@"rail":@"conf_sbar.cbg",@"knob":@"conf_sbtn.cbg",@"tabs":@"btn_base0_ja.cbg",@"reset":@"btn_default_ja.cbg",@"toggle":@"btn_base2_ja.cbg",@"voiceOn":@"face_on_ja.cbg",@"voiceOff":@"face_off_ja.cbg",@"voiceUnknownOn":@"face2_on_ja.cbg",@"voiceUnknownOff":@"face2_off_ja.cbg",@"voiceRail":@"conf_sbar2.cbg",@"voiceCursor":@"face_cursor.cbg",@"audioLabels":@"panel1_ja.cbg",@"textLabels":@"panel3_ja.cbg",@"configManual":@"conf_manual1_ja.cbg",@"configBase":@"btn_base3.cbg",@"configLanguage":@"mode1.cbg",@"configBand":@"conf_band.cbg",@"configLine":@"conf_line.cbg",@"configEnds":@"conf_stxt01_ja.cbg",@"configSpeedEnds":@"conf_stxt2_ja.cbg"};
 else if([style isEqual:@"history"])resources=@{@"background":@"bg_backlog.cbg",@"title":@"back_title_ja.cbg",@"historyGuide":@"04_02_help_ja_2.cbg"};
 else if([style isEqual:@"save"]||[style isEqual:@"load"])resources=@{@"background":[style isEqual:@"save"]?@"bg_save.cbg":@"bg_load.cbg",@"slotFrame":@"save_win.cbg",@"gridFrame":@"thumb_frame.cbg",@"emptyThumb":@"thumbnail_ja.cbg",@"title":@"title_ja.cbg",@"pageArrow":@"save_page_win.cbg",@"pageNumbers":@"save_page_btn_ja.cbg",@"saveGuide":@"02_01_help_ja_2.cbg"};
 else if([style isEqual:@"music"]){NSMutableDictionary *r=[@{@"background":@"bg_backlog.cbg",@"title":@"mu_title_ja.cbg",@"musicButtons":@"mu_btn_ja.cbg",@"musicBar":@"mu_bar.cbg",@"musicBlank":@"mu_text0.cbg",@"musicPages":@"cg_page_btn_ja.cbg",@"musicArrows":@"save_page_win.cbg",@"musicGuide":@"08_03_help_ja_2.cbg",@"musicComposer":@"mu_bartext_composer_ja.cbg"} mutableCopy];NSArray *states=@[@"select",@"selecting",@"b_select",@"b_selecting"];for(int p=0;p<3;++p){r[[NSString stringWithFormat:@"musicTitle%d",p]]=[NSString stringWithFormat:@"mu_bartext%d_ja.cbg",p+1];for(int st=0;st<4;++st)r[[NSString stringWithFormat:@"musicTrack%d_%d",p,st]]=[NSString stringWithFormat:@"mu_text%d_%@_ja.cbg",p+1,states[st]];}resources=r;}
 else if([style isEqual:@"archive"]){NSMutableDictionary *r=[@{@"background":@"archive_background.cbg",@"title":@"archive_title_ja.cbg",@"archiveFrame":@"archive_frame.cbg",@"archiveBack":@"archive_back_ja.cbg",@"archiveWindow":@"archive_window_ja.cbg",@"archiveRead":@"archive_read_ja.cbg",@"archiveReturn":@"archive_return_ja.cbg",@"archiveSelection":@"archive_txtsentaku.cbg",@"archiveLine":@"archive_line.cbg",@"archiveSlider":@"archive_window_slider.cbg",@"archiveUnread":@"archive_unread_ja.cbg",@"archiveWaku":@"archive_window_waku.cbg"} mutableCopy];for(int g=0;g<20;++g)r[[NSString stringWithFormat:@"book%d",g]]=[NSString stringWithUTF8String:woh_ios::archiveBookAsset(g).c_str()];for(auto gap:woh_ios::archiveGaps)r[[NSString stringWithFormat:@"gap%d",gap.number]]=[NSString stringWithUTF8String:woh_ios::archiveGapAsset(gap.number).c_str()];r[@"gap21"]=@"archive_bookshadow21.cbg";resources=r;}
 else if([style isEqual:@"choice"])resources=@{@"genericButton":@"btn_base3.cbg"};
 else if([style isEqual:@"teatime"]||[style isEqual:@"teatimeWhite"]){BOOL white=[style isEqual:@"teatimeWhite"];NSMutableDictionary *r=[NSMutableDictionary new];for(auto key:woh_ios::teatimeKeys){auto name=woh_ios::teatimeAsset(key,white);r[[NSString stringWithUTF8String:std::string(key).c_str()]]=[NSString stringWithUTF8String:name.c_str()];}resources=r;[self stopMotion];_motion.enter(true);_pageChanging=NO;_pageMs=woh_ios::portPageMs;}
 else if([style isEqual:@"extra"])resources=@{@"extraAtlas":@"extra_menu_ja.cbg",@"background":@"title_bg1.cbg",@"titleLogo":@"title_titlelogo_ja.cbg",@"titleSince":@"title_since.cbg",@"titleAtlas":@"title_menu_ja.cbg"};
 else if([style isEqual:@"gallery"])resources=@{@"background":@"bg_load.cbg",@"title":@"cg_title_ja.cbg",@"cgNumbers":@"cg_page_btn_ja.cbg",@"cgArrows":@"cg_page_win.cbg",@"cgLocked":@"cg_nodata_ja.cbg",@"cgCursor":@"cg_cursol.cbg",@"cgGrass1":@"kusa1.cbg",@"cgGrass2":@"kusa2.cbg",@"cgGuide":@"08_02_help_ja_2.cbg"};
 // Batch title, archive and music artwork; the scene curtain waits for all
 // callbacks, including missing optional art, before revealing its new screen.
 BOOL teaBatch=[style isEqual:@"teatime"]||[style isEqual:@"teatimeWhite"];
 BOOL extraBatch=teaBatch||[style isEqual:@"extra"]||[style isEqual:@"archive"]||[style isEqual:@"music"]||[style isEqual:@"gallery"]||initialSettings||[style isEqual:@"save"]||[style isEqual:@"load"];
 if(extraBatch){_extraArtPending=YES;_extraArtRemaining=resources.count;[self stopMotion];}
 __weak WOHGameOverlay *weakSelf=self;
 for(NSString *role in resources)loader(resources[role],^(UIImage *image){WOHGameOverlay *s=weakSelf;if(!s||s->_artGeneration!=generation)return;
   if(extraBatch){if(image)s->_art[role]=image;if(s->_extraArtRemaining&&--s->_extraArtRemaining==0){if([style isEqual:@"extra"]){UIImage *atlas=s->_art[@"extraAtlas"],*titleAtlas=s->_art[@"titleAtlas"];if(!woh_ios::atlasSize(atlas.size.width,atlas.size.height,1224,1104)||!s->_art[@"background"]||!s->_art[@"titleLogo"]||!woh_ios::atlasSize(titleAtlas.size.width,titleAtlas.size.height,991,1068)){// Keep the title visible and input blocked until the owner rolls back.
 dispatch_async(dispatch_get_main_queue(),^{WOHGameOverlay *m=weakSelf;if(m&&m->_artGeneration==generation&&m.onOriginalArtFailure)m.onOriginalArtFailure(@"原版阅览贴图缺失或尺寸不符，请检查已导入的游戏资源。");});return;}}s->_extraArtPending=NO;if(s.window&&!s.hidden){if([style isEqual:@"extra"])[s.metalScene setTitleMenuSuppressed:YES];if(teaBatch)[s setNeedsDisplay];else [s playEntrance];}}return;}
   if(!image)return;
   if([role isEqual:@"atlas"]){CGImageRef cg=image.CGImage;if(!cg||!woh_ios::pcMenuAtlasFits((int)CGImageGetWidth(cg),(int)CGImageGetHeight(cg)))return;NSMutableDictionary *normal=[NSMutableDictionary new],*disabled=[NSMutableDictionary new],*focused=[NSMutableDictionary new],*pressed=[NSMutableDictionary new];for(auto b:woh_ios::pcMenuButtons){NSString *key=[[NSString alloc]initWithBytes:b.key.data() length:b.key.size() encoding:NSUTF8StringEncoding];UIImage *a=Crop(image,woh_ios::pcMenuCrop(b,woh_ios::PCMenuState::Normal)),*d=Crop(image,woh_ios::pcMenuCrop(b,woh_ios::PCMenuState::Disabled)),*f=Crop(image,woh_ios::pcMenuCrop(b,woh_ios::PCMenuState::Focused)),*p=Crop(image,woh_ios::pcMenuCrop(b,woh_ios::PCMenuState::Pressed));if(!a||!d||!f||!p)return;normal[key]=a;disabled[key]=d;focused[key]=f;pressed[key]=p;}s->_art[@"atlas"]=image;s->_normalSprites=normal;s->_disabledSprites=disabled;s->_focusSprites=focused;s->_pressedSprites=pressed;}
   else {if([style isEqual:@"history"]&&[role isEqual:@"frame"]&&!(image.size.width>=1280&&image.size.height>=640))return;s->_art[role]=image;}[s setNeedsDisplay];});
}
- (void)drawPCSystem:(CGContextRef)c {
 auto Text=[&](NSString *text,CGRect rect,CGFloat sz,UIColor *ink,NSTextAlignment align){DrawLabel(text,rect,sz,ink,align,self.textLanguage);};
 auto panel=woh_ios::pcMenuPanel(_motion.ms),heading=woh_ios::pcMenuTitle(_motion.ms);
 CGContextSetFillColorWithColor(c,[UIColor colorWithWhite:0 alpha:.42*panel.alpha].CGColor);CGContextFillRect(c,CGRectMake(0,0,1920,1080));
 UIImage *window=_art[@"window"],*title=_art[@"title"];
 CGContextSaveGState(c);CGContextSetAlpha(c,panel.alpha);
 if(window&&window.size.width<=700&&window.size.height<=1080)[window drawAtPoint:CGPointMake(woh_ios::pcMenuWindowX,0)];
 else {CGContextSetFillColorWithColor(c,[UIColor colorWithRed:.04 green:.055 blue:.07 alpha:.96].CGColor);CGContextFillRect(c,CGRectMake(1220,0,700,1080));}
 CGContextRestoreGState(c);CGContextSaveGState(c);CGContextSetAlpha(c,heading.alpha);CGContextTranslateCTM(c,heading.offsetX,0);
 if(title&&title.size.width<=560&&title.size.height<=104)[title drawAtPoint:CGPointMake(woh_ios::pcMenuTitleX,woh_ios::pcMenuTitleY)];else Text(_heading?:@"系统菜单",CGRectMake(1240,20,660,65),38,Ivory(),NSTextAlignmentCenter);
 CGContextRestoreGState(c);
 int index=0;for(NSDictionary *i in _items){auto motion=woh_ios::pcMenuButtonMotion(_motion.ms,index++);if(motion.alpha<=0)continue;CGRect b=CGRectOffset([i[@"rect"] CGRectValue],motion.offsetX,0);BOOL enabled=[i[@"enabled"] boolValue];NSString *key=i[@"key"];auto state=_pcInput.state(index-1);BOOL pressed=state==woh_ios::PCMenuState::Pressed,focused=state==woh_ios::PCMenuState::Focused;UIImage *sprite=(enabled?(pressed?_pressedSprites:focused?_focusSprites:_normalSprites):_disabledSprites)[key];
 CGContextSaveGState(c);CGContextSetAlpha(c,motion.alpha);
 if(sprite)[sprite drawInRect:b];else{CGContextSetFillColorWithColor(c,[UIColor colorWithWhite:pressed?.30:focused?.22:.12 alpha:.75].CGColor);CGContextFillRect(c,CGRectInset(b,4,4));Text(i[@"label"],CGRectInset(b,12,MAX(4,(b.size.height-49)/2)),36,enabled?Ivory():UIColor.grayColor,NSTextAlignmentCenter);}CGContextRestoreGState(c);}
}

- (instancetype)initWithFrame:(CGRect)frame {if((self=[super initWithFrame:frame])){self.opaque=NO;self.backgroundColor=UIColor.clearColor;self.contentMode=UIViewContentModeRedraw;self.multipleTouchEnabled=YES;_motion.ms=woh_ios::pcMenuEntryMs;_runtimeOpacity=1;_pageMs=woh_ios::portPageMs;_pageIndex=-1;}return self;}
- (void)setItems:(NSArray<NSDictionary *> *)items {
 if([_artStyle isEqual:@"archive"]&&[self acceptsMenuTouches]&&!UIAccessibilityIsReduceMotionEnabled()){
  BOOL oldPanel=NO,newPanel=NO,oldShelf=NO,newShelf=NO;
  for(NSDictionary *i in _items){oldPanel|=[i[@"archiveWindow"] boolValue];oldShelf|=[i[@"archiveShelfFrame"] boolValue];}
  for(NSDictionary *i in items){newPanel|=[i[@"archiveWindow"] boolValue];newShelf|=[i[@"archiveShelfFrame"] boolValue];}
  if(oldShelf&&newShelf&&oldPanel!=newPanel){_archiveOpening=newPanel;_archiveChanging=YES;_archiveMs=0;_archiveStart=CACurrentMediaTime();_archiveOldItems=newPanel?nil:[_items copy];_activeTouch=nil;_tracking=nil;_focusKey=nil;_hoverKey=nil;_insideTracking=NO;[self ensureMotion];}
 }
 NSInteger next=-1;for(NSDictionary *i in items){if([i[@"current"] boolValue]&&(i[@"page"]||i[@"cgPage"]||i[@"viewPage"])){next=[(i[@"page"]?:i[@"cgPage"]?:i[@"viewPage"]) integerValue];break;}if([i[@"selected"] boolValue]&&i[@"tab"]){next=[i[@"tab"] integerValue];break;}}
 NSInteger old=_pageIndex;if(([_artStyle isEqual:@"gallery"]||[_artStyle isEqual:@"save"]||[_artStyle isEqual:@"load"])&&old>=0&&next>=0&&old!=next)_galleryOldItems=[_items copy];_pageIndex=next;_items=[items copy];if(_hoverKey){BOOL valid=NO;for(NSDictionary *i in _items)if([i[@"key"] isEqual:_hoverKey]&&[i[@"enabled"] boolValue]){valid=YES;break;}if(!valid)_hoverKey=nil;}if(_tracking){BOOL found=NO;for(NSDictionary *i in _items)if([i[@"key"] isEqual:_tracking]&&[i[@"enabled"] boolValue]){found=YES;break;}if(!found){_tracking=nil;_focusKey=nil;_hoverKey=nil;_insideTracking=NO;}}std::array<bool,woh_ios::pcMenuButtons.size()> enabled{};for(NSDictionary *i in _items){NSString *key=i[@"key"];if(!key.length)continue;for(size_t j=0;j<woh_ios::pcMenuButtons.size();++j)if(woh_ios::pcMenuButtons[j].key==key.UTF8String)enabled[j]=[i[@"enabled"] boolValue];}_pcInput.setEnabled(enabled);if(old>=0&&next>=0&&old!=next){int direction=next>old?1:-1;if([_artStyle isEqual:@"save"]||[_artStyle isEqual:@"load"]){if(old==woh_ios::savePageCount-1&&next==0)direction=1;else if(old==0&&next==woh_ios::savePageCount-1)direction=-1;}else if([_artStyle isEqual:@"music"]){if(old==woh_ios::musicPageCount-1&&next==0)direction=1;else if(old==0&&next==woh_ios::musicPageCount-1)direction=-1;}else if([_artStyle isEqual:@"gallery"]){if(old==woh_ios::galleryPageCount-1&&next==0)direction=1;else if(old==0&&next==woh_ios::galleryPageCount-1)direction=-1;}[self startPageMotion:direction];}[self setNeedsDisplay];
}
- (void)setRuntimeOpacity:(double)runtimeOpacity {_runtimeOpacity=woh_ios::frontendOpacity(runtimeOpacity);[self setNeedsDisplay];}
- (void)setHistoryViewport:(UIImage *)historyViewport {_historyViewport=historyViewport;[self setNeedsDisplay];}
- (void)setOriginalTitle:(UIImage *)originalTitle {_originalTitle=originalTitle;[self setNeedsDisplay];}
- (NSString *)textLanguage {return _textLanguage?:@"zh-Hans";}
- (void)setTextLanguage:(NSString *)textLanguage {if([_textLanguage isEqual:textLanguage])return;_textLanguage=[textLanguage copy];[_frontendLabels removeAllObjects];[self setNeedsDisplay];}
- (void)setHeading:(NSString *)heading {_heading=[heading copy];[self setNeedsDisplay];}
- (void)setSubtitle:(NSString *)subtitle {_subtitle=[subtitle copy];[self setNeedsDisplay];}
- (UIImage *)frontendLabel:(NSString *)label size:(CGFloat)size rect:(woh_ios::CanvasRect)r enabled:(BOOL)enabled alignment:(NSTextAlignment)alignment paper:(BOOL)paper cyan:(BOOL)cyan {
 if(!label.length||!woh_ios::finiteRect(r)||r.w>1920||r.h>1080)return nil;
 if(!_frontendLabels){_frontendLabels=[NSCache new];_frontendLabels.totalCostLimit=8*1024*1024;}
 CGSize sizePx=CGSizeMake(ceil(r.w),ceil(r.h));NSArray *key=@[label,@(size),@(sizePx.width),@(sizePx.height),@(enabled),@(alignment),@(paper),@(cyan),self.textLanguage?:@"zh-Hans",@(WOHFontRevision())];UIImage *image=[_frontendLabels objectForKey:key];if(image)return image;
 UIGraphicsImageRendererFormat *format=[UIGraphicsImageRendererFormat defaultFormat];format.scale=1;format.opaque=NO;
 UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc]initWithSize:sizePx format:format];image=[renderer imageWithActions:^(UIGraphicsImageRendererContext *context){DrawLabel(label,CGRectMake(0,0,sizePx.width,sizePx.height),size,paper?[UIColor colorWithRed:.25 green:.15 blue:.09 alpha:(enabled?1:.52)]:(enabled?(cyan?FooterInk():Ivory()):[UIColor colorWithWhite:.44 alpha:1]),alignment,self.textLanguage);}];
 if(image)[_frontendLabels setObject:image forKey:key cost:(NSUInteger)(sizePx.width*sizePx.height*4)];return image;
}
// The same bounded two-line image is used by GPU and CPU paths.
- (UIImage *)saveDetailPreview:(NSString *)text rect:(woh_ios::CanvasRect)r {
 if(!text.length||r.w<=0||r.h<=0)return nil;
 if(!_frontendLabels){_frontendLabels=[NSCache new];_frontendLabels.totalCostLimit=8*1024*1024;}
 NSArray *key=@[@"save-detail",text,@(r.w),@(r.h),self.textLanguage?:@"zh-Hans",@(WOHFontRevision())];UIImage *cached=[_frontendLabels objectForKey:key];if(cached)return cached;
 UIGraphicsImageRendererFormat *f=[UIGraphicsImageRendererFormat defaultFormat];f.scale=1;f.opaque=NO;
 UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc]initWithSize:CGSizeMake(r.w,r.h) format:f];
 UIImage *img=[renderer imageWithActions:^(UIGraphicsImageRendererContext *context){NSMutableParagraphStyle *style=[NSMutableParagraphStyle new];style.lineBreakMode=NSLineBreakByCharWrapping;style.maximumLineHeight=47;style.minimumLineHeight=47;UIFont *font=WOHTextFont(self.textLanguage,36,NO);[text drawWithRect:CGRectMake(0,0,r.w,94) options:NSStringDrawingUsesLineFragmentOrigin|NSStringDrawingTruncatesLastVisibleLine attributes:@{NSFontAttributeName:font,NSForegroundColorAttributeName:Ivory(),NSParagraphStyleAttributeName:style} context:nil];}];
 if(img)[_frontendLabels setObject:img forKey:key cost:(NSUInteger)(r.w*r.h*4)];return img;
}
- (BOOL)drawFrontendMetal {
 BOOL settings=[_artStyle isEqual:@"settings"],saving=[_artStyle isEqual:@"save"],slots=saving||[_artStyle isEqual:@"load"];
 BOOL history=[_artStyle isEqual:@"history"],gallery=[_artStyle isEqual:@"gallery"],music=[_artStyle isEqual:@"music"],archive=[_artStyle isEqual:@"archive"],extra=[_artStyle isEqual:@"extra"],choice=[_artStyle isEqual:@"choice"],teaWhite=[_artStyle isEqual:@"teatimeWhite"],tea=teaWhite||[_artStyle isEqual:@"teatime"];
 if((!settings&&!slots&&!history&&!gallery&&!music&&!archive&&!extra&&!choice&&!tea)||self.hidden||!self.window||!self.metalScene)return NO;
 // Do not switch to the GPU until the primary original resources are loaded.
 if(choice?!_art[@"genericButton"]:tea?NO:extra?(!_art[@"extraAtlas"]||!_art[@"background"]||!_art[@"titleLogo"]):(!_art[@"background"]||(settings&&(!_art[@"title"]||!_art[@"frame"]))||(slots&&(!_art[@"title"]||!_art[@"slotFrame"]||!_art[@"gridFrame"]||!_art[@"emptyThumb"]))||(history&&(!_art[@"title"]||!_historyViewport))||(gallery&&!_art[@"cgNumbers"])||(music&&!_art[@"musicButtons"])))return NO;
 WOHFrontendDraw d;d.alpha=tea?_runtimeOpacity:woh_ios::motionProgress(_motion.ms,woh_ios::pcMenuEntryMs);
 auto rect=[](CGRect r){return woh_ios::CanvasRect{r.origin.x,r.origin.y,r.size.width,r.size.height};};
 auto label=[&](NSString *text,woh_ios::CanvasRect r,CGFloat size,BOOL enabled,NSTextAlignment align){if(text.length)d.full([self frontendLabel:text size:size rect:r enabled:enabled alignment:align paper:NO cyan:NO],r);};
 if(tea){/* The runtime already draws the tea background. */}
 else if(extra){d.full(_art[@"background"],{0,0,1920,1080});auto l=mahoyo::title_frontend::logo,c=mahoyo::title_frontend::since;d.full(_art[@"titleLogo"],{double(l.x),double(l.y),double(l.w),double(l.h)});d.full(_art[@"titleSince"],{double(c.x),double(c.y),double(c.w),double(c.h)});}
 else if(choice)d.solid({0,0,1920,1080},0,0,0,.25);
 else {d.solid({0,0,1920,1080},.025,.045,.075,.96);d.full(_art[@"background"],{0,0,1920,1080},true);}
 if(gallery){auto r=woh_ios::galleryDecorationRect(0);d.art(_art[@"cgGrass1"],{r.x,0,r.w,r.h+r.y},{0,-r.y,r.w,r.h+r.y},{0,0,r.w,r.h});d.full(_art[@"cgGrass2"],woh_ios::galleryDecorationRect(1));}
 if(settings){if(!d.atlas(_art[@"frame"],1820,936,{0,0,1820,936},woh_ios::configFrameRect()))return NO;d.full(_art[@"title"],{60,0,600,76},true);}
 else if(slots){if(!d.atlas(_art[@"title"],1920,152,woh_ios::saveTitleCrop(saving),{0,0,1920,76}))return NO;}
 else if(history){if(!d.atlas(_art[@"title"],1920,76,{0,0,1920,76},{0,0,1920,76})||!d.full(_historyViewport,woh_ios::historyContentRect()))return NO;d.full(_art[@"historyGuide"],woh_ios::historyGuideRect());}
 else if(archive){/* Shelf frame and title are painted above books. */}
 else if(music){d.full(_art[@"title"],{60,0,760,88},true);d.full(_art[@"musicBar"],woh_ios::musicBarRect());d.full(_art[@"musicGuide"],woh_ios::musicGuideRect());}
 else if(!extra&&!choice&&!tea){if(!d.full(_art[@"title"]?:_originalTitle,{60,0,600,88},true))label(_heading,{60,10,600,72},48,YES,NSTextAlignmentLeft);if(gallery)d.full(_art[@"cgGuide"],woh_ios::galleryGuideRect());}
 NSInteger configFocus=-1;if(settings&&(_tracking||_hoverKey))for(NSDictionary *item in _items)if([item[@"key"] isEqual:(_tracking?:_hoverKey)]&&item[@"configRow"]){configFocus=[item[@"configRow"] integerValue];break;}
 double global=d.alpha;
 for(NSDictionary *i in _items){auto b=rect([i[@"rect"] CGRectValue]);NSString *key=i[@"key"];BOOL enabled=[i[@"enabled"] boolValue],hovered=enabled&&!_activeTouch&&[_hoverKey isEqual:key],down=enabled&&_insideTracking&&[_tracking isEqual:key],pressed=down||hovered;d.alpha=global;d.offsetX=0;
  if(tea&&i[@"opacity"])d.alpha*=woh_ios::frontendOpacity([i[@"opacity"] doubleValue]);
  if(_pageChanging&&([i[@"slot"] boolValue]||i[@"configManual"]||i[@"configDecoration"]||i[@"configRow"]||i[@"configLanguagePlate"]||i[@"textLabel"]||i[@"audioLabel"]||i[@"configVoiceFace"]||[i[@"slider"] boolValue]||[i[@"cg"] boolValue]||[i[@"musicTrack"] boolValue]||[i[@"archiveEntry"] boolValue])){auto m=woh_ios::portPageMotion(_pageMs,_pageDirection);d.alpha*=m.alpha;d.offsetX=m.offsetX;}
  if(settings&&i[@"configManual"]){d.full(_art[@"configManual"],b);continue;}
  if(settings&&i[@"configDecoration"]){if(configFocus==[i[@"configDecoration"] integerValue])d.atlas(_art[@"configBand"],1752,120,woh_ios::configBandCrop(),b);d.full(_art[@"configLine"],woh_ios::configLineRect(b));continue;}
  if(settings&&i[@"configRadio"]){BOOL on=[i[@"configRadio"] boolValue],selected=[i[@"selected"] boolValue];if(!d.atlas(_art[@"toggle"],940,364,woh_ios::configRadioCrop(on,selected,pressed),b,false,enabled?1.:.4))label(i[@"label"],b,36,enabled,NSTextAlignmentCenter);continue;}
  if(settings&&i[@"configLanguagePlate"]){d.atlas(_art[@"configBase"],604,252,woh_ios::configLanguagePlateCrop(configFocus==4),b);if(!d.atlas(_art[@"configLanguage"],552,440,woh_ios::configLanguageNameCrop([i[@"configLanguagePlate"] intValue]),b))label(i[@"label"],b,36,YES,NSTextAlignmentCenter);continue;}
  if(settings&&i[@"configLanguageArrow"]){if(!d.atlas(_art[@"configBase"],604,252,woh_ios::configLanguageArrowCrop([i[@"configLanguageArrow"] boolValue],pressed),b))label(i[@"label"],b,36,YES,NSTextAlignmentCenter);continue;}
  if(settings&&i[@"configVoiceFace"]){int actor=[i[@"configVoiceFace"] intValue];BOOL known=[i[@"known"] boolValue],on=[i[@"voiceOn"] boolValue];NSString *role=known?(on?@"voiceOn":@"voiceOff"):(on?@"voiceUnknownOn":@"voiceUnknownOff");if(!d.atlas(_art[role],816,672,woh_ios::configVoiceFaceCrop(actor),b)){d.solid(b,.1,.2,.25);label(i[@"label"],b,24,YES,NSTextAlignmentCenter);}if(pressed)d.full(_art[@"voiceCursor"],woh_ios::configVoiceCursorRect(b));continue;}
  if(settings&&i[@"configVoiceSlider"]){int actor=[i[@"configVoiceSlider"] intValue];auto k=woh_ios::configVoiceKnobRect(actor,woh_ios::sliderProgress([i[@"value"] doubleValue],0,100));if(!d.atlas(_art[@"voiceRail"],384,64,woh_ios::configVoiceRailCrop(pressed),b))d.solid({b.x,b.y+15,b.w,2},.6,.7,.8);if(!d.atlas(_art[@"knob"],64,132,woh_ios::configKnobCrop(pressed),k))d.solid({k.x+16,k.y+16,32,32},.9,.9,.9);continue;}
  if([i[@"info"] boolValue]){BOOL drawn=i[@"textLabel"]?d.atlas(_art[@"textLabels"],416,512,woh_ios::configTextLabelCrop([i[@"textLabel"] intValue]),b):i[@"audioLabel"]?d.atlas(_art[@"audioLabels"],416,766,woh_ios::configAudioLabelCrop([i[@"audioLabel"] intValue]),b):NO;if(!drawn)label(i[@"label"],b,36,YES,NSTextAlignmentLeft);continue;}
  if([i[@"cg"] boolValue]){BOOL locked=[i[@"locked"] boolValue];auto tr=woh_ios::galleryThumbRect(b);UIImage *thumb=locked?_art[@"cgLocked"]:i[@"thumbnail"];
   if(!locked)d.solid(b,0,0,0);
   if(!(locked?d.atlas(thumb,360,216,woh_ios::galleryLockedCrop(),b):d.full(thumb,tr,true))){d.solid(tr,0,0,0);}
   if(hovered||[i[@"focus"] boolValue])d.full(_art[@"cgCursor"],tr,true);continue;
  }
  if(gallery&&[key isEqual:@"back"]){if(!_art[@"cgGuide"])label(i[@"label"],b,28,YES,NSTextAlignmentCenter);continue;}
  if([i[@"musicTrack"] boolValue]){d.alpha=woh_ios::knifeCardAlpha(global,[i[@"animationCell"] intValue],woh_ios::musicPageSize)*(_pageChanging?woh_ios::portPageMotion(_pageMs,_pageDirection).alpha:1.);
   if([i[@"locked"] boolValue]&&d.atlas(_art[@"musicBlank"],536,296,woh_ios::musicBlankCrop(),b))continue;
   int row=[i[@"nativeMusicRow"] intValue];if(![i[@"locked"] boolValue]&&woh_ios::musicNativeValid(row)){auto r=woh_ios::musicNativeRows[row];int state=woh_ios::musicNativeTrackState([i[@"currentTrack"] boolValue],pressed);UIImage *tex=_art[[NSString stringWithFormat:@"musicTrack%d_%d",r.atlas,state]];if(d.atlas(tex,woh_ios::musicNativeTrackWidth(r.atlas),woh_ios::musicNativeTrackHeight(r.atlas),woh_ios::musicNativeTrackCrop(row),b))continue;}if(![i[@"locked"] boolValue])label(i[@"label"],b,28,enabled,NSTextAlignmentLeft);continue;
  }
  if(music&&i[@"musicPlayingRow"]){int row=[i[@"musicPlayingRow"] intValue];if(woh_ios::musicNativeValid(row)){int p=woh_ios::musicNativeRows[row].atlas;d.atlas(_art[[NSString stringWithFormat:@"musicTitle%d",p]],woh_ios::musicNativeTitleWidth(p),woh_ios::musicNativeTitleHeight(p),woh_ios::musicNativeTitleCrop(row),woh_ios::musicNativeTitleRect(row));d.atlas(_art[@"musicComposer"],616,232,woh_ios::musicNativeComposerCrop(row),woh_ios::musicNativeComposerRect());}continue;}
  if(music&&[key isEqual:@"back"]){if(!_art[@"musicGuide"])label(i[@"label"],b,26,YES,NSTextAlignmentCenter);continue;}
  if(archive&&[i[@"archiveGap"] boolValue]){d.full(_art[key],b);continue;}
  if(archive&&[i[@"archiveShelfFrame"] boolValue]){d.full(_art[@"archiveFrame"],b);d.full(_art[@"title"],woh_ios::archiveTitleRect());continue;}
  if(archive&&i[@"archiveBook"]){int g=[i[@"archiveBook"] intValue];if(woh_ios::archiveGroupValid(g)){auto book=woh_ios::archiveBooks[g];int state=woh_ios::archiveBookState([i[@"unlocked"] boolValue],down,hovered||[i[@"selected"] boolValue]);if(d.atlas(_art[key],book.w*4,book.h,woh_ios::archiveBookCrop(g,state),b))continue;}label(i[@"label"],b,22,enabled,NSTextAlignmentCenter);continue;}
  if(archive&&[i[@"archiveWindow"] boolValue]){if(!d.full(_art[@"archiveWindow"],b))d.solid(b,.25,.18,.12);continue;}
  if(archive&&[i[@"archiveHeader"] boolValue]){if(!d.full(i[@"thumbnail"],b,true))label(i[@"label"],b,25,YES,NSTextAlignmentCenter);continue;}
  if(archive&&[i[@"archivePreview"] boolValue]){d.full(i[@"thumbnail"],b,true);continue;}
  if(archive&&[i[@"archiveRim"] boolValue]){d.full(_art[@"archiveWaku"],b);continue;}
  if(archive&&[i[@"archiveScroll"] boolValue]){d.atlas(_art[@"archiveSlider"],128,56,woh_ios::archiveSliderCrop([i[@"scrollEnabled"] boolValue]),b);continue;}
  if(archive&&[i[@"archiveChapter"] boolValue]){BOOL selected=[i[@"selected"] boolValue];if(pressed||selected){if(!d.atlas(_art[@"archiveSelection"],800,160,woh_ios::archiveSelectionCrop(down),b))d.solid(b,.73,.47,.23,.45);}else d.full(_art[@"archiveLine"],{b.x-15,b.y+b.h-16,800,32});auto tr=woh_ios::archiveChapterText(b);d.full([self frontendLabel:i[@"label"] size:26 rect:tr enabled:enabled alignment:NSTextAlignmentLeft paper:YES cyan:NO],tr);if([i[@"unread"] boolValue])d.full(_art[@"archiveUnread"],woh_ios::archiveUnreadRect(b),true);continue;}
  if(archive&&i[@"archiveAction"]&&d.atlas(_art[i[@"archiveAction"]],688,88,woh_ios::archiveActionCrop(enabled,pressed),b))continue;
  if(archive&&[i[@"archiveBack"] boolValue]&&d.atlas(_art[@"archiveBack"],1168,104,woh_ios::archiveBackCrop(pressed),b))continue;
  if([i[@"archiveEntry"] boolValue]){float shade=pressed?.25f:.06f;d.solid(b,shade,shade,shade,.7);d.full(i[@"thumbnail"],{b.x+12,b.y+8,190,b.h-16},true);label(i[@"label"],{b.x+210,b.y+38,b.w-220,b.h-46},29,enabled,NSTextAlignmentLeft);continue;}
  if([i[@"slider"] boolValue]){BOOL originalText=[i[@"originalTextSlider"] boolValue],originalAudio=[i[@"originalAudioSlider"] boolValue],nativeSlider=originalText||originalAudio;auto f=nativeSlider?woh_ios::configTextSlider(b,[i[@"value"] doubleValue],[i[@"min"] doubleValue],[i[@"max"] doubleValue]):woh_ios::frontendSlider(b,[i[@"value"] doubleValue],[i[@"min"] doubleValue],[i[@"max"] doubleValue]);BOOL drawn=i[@"textLabel"]?d.atlas(_art[@"textLabels"],416,512,woh_ios::configTextLabelCrop([i[@"textLabel"] intValue]),woh_ios::configTextRowLabelRect([i[@"textLabel"] intValue])):i[@"audioLabel"]?d.atlas(_art[@"audioLabels"],416,766,woh_ios::configAudioLabelCrop([i[@"audioLabel"] intValue]),woh_ios::configAudioLabelRect([i[@"audioLabel"] intValue])):NO;if(!drawn)label(i[@"label"],{b.x,b.y,b.w,42},32,enabled,NSTextAlignmentLeft);
   if(d.atlas(_art[@"rail"],896,68,woh_ios::configRailCrop(nativeSlider&&configFocus==[i[@"configRow"] integerValue]),f.track)){if(!nativeSlider&&f.t>0)d.art(_art[@"rail"],f.fill,f.fillSample,woh_ios::configRailCrop(true));}else{d.solid({f.track.x,f.track.y+14,f.track.w,5},.36,.36,.36);if(f.t>0)d.solid({f.fill.x,f.fill.y+14,f.fill.w,5},.79,.72,.53);}
   if(!d.atlas(_art[@"knob"],64,132,woh_ios::configKnobCrop(pressed),f.knob,true))d.solid({f.knob.x+19,f.knob.y+19,26,26},.94,.92,.85);
   if(nativeSlider){int row=[i[@"configRow"] intValue];for(bool high:{false,true})d.atlas(_art[originalText&&row<2?@"configSpeedEnds":@"configEnds"],244,84,woh_ios::configEndCrop(high,configFocus==row),(originalAudio?woh_ios::configAudioEndRect(row,high):woh_ios::configEndRect(row,high)));}else label(i[@"caption"],{b.x+b.w-160,b.y+42,155,48},28,enabled,NSTextAlignmentRight);continue;
  }
  if([i[@"slotDetail"] boolValue]){if(!d.atlas(_art[@"slotFrame"],1560,516,woh_ios::saveFrameCrop(saving),b))return NO;
   label(i[@"label"],woh_ios::saveDetailNumber(b),28,YES,NSTextAlignmentLeft);label(i[@"status"],woh_ios::saveDetailStatus(b),28,YES,NSTextAlignmentLeft);label(i[@"date"],woh_ios::saveDetailDate(b),28,YES,NSTextAlignmentRight);
   auto pr=woh_ios::saveDetailPreview(b);d.full([self saveDetailPreview:i[@"preview"] rect:pr],pr);continue;}
  if([i[@"slot"] boolValue]){BOOL selected=pressed||[i[@"selected"] boolValue],exists=![i[@"empty"] boolValue];
   if(!d.atlas(_art[@"gridFrame"],872,204,woh_ios::saveGridFrameCrop(selected,exists),b))return NO;
   auto tr=woh_ios::saveThumbnailRect(b);if(!d.full(i[@"thumbnail"],tr,true)&&!d.atlas(_art[@"emptyThumb"],500,284,woh_ios::saveEmptyCrop(selected,exists),tr))return NO;
   label([NSString stringWithFormat:@"No.%03d",[i[@"number"] intValue]],{b.x+16,b.y+4,b.w-32,30},22,YES,NSTextAlignmentLeft);continue;
  }
  bool drawn=false;double a=enabled?1.:.4;
  if(tea&&i[@"teaArt"]){BOOL ink=[i[@"appearanceEnabled"] boolValue];auto cell=woh_ios::teatimeButtonCrop(woh_ios::teatimeStateRow(teaWhite,down,ink,hovered||[i[@"teaFocus"] boolValue]));if(d.atlas(_art[key],woh_ios::teatimeAtlasWidth,woh_ios::teatimeAtlasHeight,cell,b))continue;}
  if(history&&[key isEqual:@"back"]){if(!_art[@"historyGuide"])label(i[@"label"],b,28,YES,NSTextAlignmentCenter);continue;}
  if(settings&&[key isEqual:@"back"]){auto tr=woh_ios::CanvasRect{b.x,b.y+8,b.w-12,b.h-16};d.full([self frontendLabel:i[@"label"] size:32 rect:tr enabled:YES alignment:NSTextAlignmentRight paper:NO cyan:pressed],tr);continue;}
  if(choice&&[key hasPrefix:@"choice"]&&d.atlas(_art[@"genericButton"],604,252,woh_ios::choiceButtonCrop(pressed),b,false,a)){label(i[@"label"],{b.x+18,b.y+25,b.w-36,b.h-50},36,enabled,NSTextAlignmentCenter);continue;}
  if(slots&&[key isEqual:@"back"]){if(!d.atlas(_art[@"saveGuide"],1920,40,woh_ios::saveBackCrop(),b))label(i[@"label"],b,26,YES,NSTextAlignmentCenter);continue;}
  if(slots&&[key isEqual:@"bookmarkLoad"]){if(!d.atlas(_art[@"pageNumbers"],1293,264,woh_ios::saveBookmarkCrop(enabled,pressed),b))label(i[@"label"],b,26,enabled,NSTextAlignmentCenter);continue;}
  if(slots&&([key isEqual:@"prev"]||[key isEqual:@"next"]))drawn=d.atlas(_art[@"pageArrow"],168,168,woh_ios::saveArrowCrop([key isEqual:@"next"],pressed),b,true,a);
  else if(slots&&i[@"page"])drawn=d.atlas(_art[@"pageNumbers"],1293,264,woh_ios::saveNumberCrop([i[@"page"] intValue],[i[@"current"] boolValue],pressed),b,true,a);
  else if(gallery&&i[@"cgPage"])drawn=d.atlas(_art[@"cgNumbers"],1656,234,woh_ios::galleryPageCrop([i[@"cgPage"] intValue],pressed||[i[@"current"] boolValue]),b,true,a);
  else if(gallery&&([key isEqual:@"prev"]||[key isEqual:@"next"]))drawn=d.atlas(_art[@"cgArrows"],160,152,woh_ios::galleryArrowCrop([key isEqual:@"next"],pressed),b,true,a);
  else if(music&&i[@"musicColumn"])drawn=d.atlas(_art[@"musicButtons"],688,184,woh_ios::musicControlCrop([i[@"musicColumn"] intValue],[i[@"selected"] boolValue],pressed),b,true,a);
  else if(music&&i[@"musicPage"])drawn=d.atlas(_art[@"musicPages"],1656,234,woh_ios::musicPageCrop([i[@"musicPage"] intValue],[i[@"current"] boolValue],pressed),b,true,a);
  else if(music&&i[@"musicArrow"])drawn=d.atlas(_art[@"musicArrows"],168,168,woh_ios::musicArrowCrop([i[@"musicArrow"] boolValue],pressed),b,false,a);
  else if(extra&&i[@"extraRow"])drawn=d.atlas(_art[@"extraAtlas"],1224,1104,woh_ios::extraMenuCrop([i[@"extraRow"] intValue],pressed),b,true,a);
  else if(settings&&i[@"toggle"])drawn=d.atlas(_art[@"toggle"],940,364,woh_ios::configToggleCrop([i[@"value"] boolValue],pressed),b,true,a);
  else if(settings&&i[@"tab"])drawn=d.atlas(_art[@"tabs"],1648,384,woh_ios::configTabCrop([i[@"tab"] intValue],[i[@"selected"] boolValue],pressed),b,true,a);
  else if(settings&&[key isEqual:@"reset"])drawn=d.atlas(_art[@"reset"],608,420,woh_ios::configResetCrop(pressed),b,true,a);
  if(!drawn){d.solid(b,pressed?.23:.13,pressed?.28:.18,pressed?.34:.25);double dy=MAX(4.,(b.h-49)/2);label(i[@"label"],{b.x+12,b.y+dy,b.w-24,b.h-2*dy},36,enabled,NSTextAlignmentCenter);}
 }
 return [self.metalScene showFrontendSprites:d.sprites images:d.images style:tea?@"teatime":_artStyle owner:self];
}

- (void)drawRect:(CGRect)dirty {
 auto Text=[&](NSString *text,CGRect rect,CGFloat sz,UIColor *ink,NSTextAlignment align){DrawLabel(text,rect,sz,ink,align,self.textLanguage);};
 CGContextRef c=UIGraphicsGetCurrentContext();if(!c)return;auto r=woh_ios::gameCanvas(self.bounds.size.width,self.bounds.size.height);if(r.w<=0)return;
 CGContextSaveGState(c);CGContextTranslateCTM(c,r.x,r.y);CGContextScaleCTM(c,r.w/1920,r.h/1080);CGContextClipToRect(c,CGRectMake(0,0,1920,1080));
 if([_artStyle isEqual:@"pcSystem"]){
  UIImage *window=_art[@"window"],*title=_art[@"title"],*atlas=_art[@"atlas"];
  auto frame=woh_ios::pcSystemFrame(_motion,_pcInput,(int)title.size.width,(int)title.size.height);
  if(self.window&&[self.metalScene showPCMenuFrame:frame window:window title:title atlas:atlas owner:self]){CGContextRestoreGState(c);return;}
  [self.metalScene clearPCMenuForOwner:self];[self drawPCSystem:c];CGContextRestoreGState(c);return;
 }
 // Title extras and archive load many independent art assets. Keep a single
 // compositor for these screens: a transparent UIKit frame must never expose
 // an older Metal drawable while the next page is being uploaded.
 BOOL slotScene=[_artStyle isEqual:@"save"]||[_artStyle isEqual:@"load"];
 BOOL teaScene=[_artStyle isEqual:@"teatime"]||[_artStyle isEqual:@"teatimeWhite"];
 BOOL stableMenu=[_artStyle isEqual:@"extra"]||[_artStyle isEqual:@"archive"]||slotScene;
 if(_extraArtPending&&(teaScene||[_artStyle isEqual:@"extra"]||[_artStyle isEqual:@"settings"])){CGContextRestoreGState(c);return;}
 BOOL gpu=!stableMenu&&!teaScene&&![_artStyle isEqual:@"history"]&&![_artStyle isEqual:@"gallery"]&&![_artStyle isEqual:@"settings"]&&[self drawFrontendMetal];if([_artStyle isEqual:@"history"]&&self.onHistoryGPU)self.onHistoryGPU(gpu);
 if(gpu){CGContextRestoreGState(c);return;}
 [self.metalScene clearPCMenuForOwner:self];
 BOOL teaWhite=[_artStyle isEqual:@"teatimeWhite"],tea=teaWhite||[_artStyle isEqual:@"teatime"];
 // Paint an opaque base before fading foreground art, including while the
 // title resources are still decoding. This also shields an in-flight title frame.
 if(stableMenu){BOOL extraBase=[_artStyle isEqual:@"extra"];CGContextSetFillColorWithColor(c,(extraBase?[UIColor colorWithRed:.87 green:.86 blue:.83 alpha:1]:[UIColor colorWithRed:.025 green:.045 blue:.075 alpha:1]).CGColor);CGContextFillRect(c,CGRectMake(0,0,1920,1080));if(extraBase){FitArt(_art[@"background"],CGRectMake(0,0,1920,1080));auto l=mahoyo::title_frontend::logo,cr=mahoyo::title_frontend::since;[_art[@"titleLogo"] drawInRect:CGRectMake(l.x,l.y,l.w,l.h)];[_art[@"titleSince"] drawInRect:CGRectMake(cr.x,cr.y,cr.w,cr.h)];}}
 if(slotScene&&_extraArtPending){CGContextRestoreGState(c);return;}
 double fade=tea?_runtimeOpacity:([_artStyle isEqual:@"history"]?1.:woh_ios::motionProgress(_motion.ms,woh_ios::pcMenuEntryMs));
 double saveEntryElapsed=fade*woh_ios::pcSaveEntryMs;
 if(slotScene&&_motion.phase!=woh_ios::MenuPhase::Exiting&&_motion.phase!=woh_ios::MenuPhase::Closed)fade=woh_ios::motionProgress(saveEntryElapsed,500.);
 BOOL galleryScene=[_artStyle isEqual:@"gallery"],galleryExiting=_motion.phase==woh_ios::MenuPhase::Exiting||_motion.phase==woh_ios::MenuPhase::Closed;
 double galleryMs=woh_ios::pcGallerySceneMs*(galleryExiting?1.-fade:fade);
 if(galleryScene){CGContextSetFillColorWithColor(c,UIColor.blackColor.CGColor);CGContextFillRect(c,CGRectMake(0,0,1920,1080));fade=galleryExiting?1.-woh_ios::recordedProgress(galleryMs,woh_ios::pcGallerySceneMs):woh_ios::recordedProgress(galleryMs,350.);}
 if([_artStyle isEqual:@"settings"])fade=woh_ios::settingsVisibility(fade,galleryExiting);
 BOOL nativeExtraSwitch=[_artStyle isEqual:@"extra"]&&_extraFromTitle;
 const bool returning=_motion.extraReturning();const double switchMs=_motion.extraElapsed();
 if([_artStyle isEqual:@"extra"]){
  UIImage *atlas=_art[@"titleAtlas"];BOOL titleArt=woh_ios::atlasSize(atlas.size.width,atlas.size.height,991,1068)&&_extraTitleActions.count==6;
  if(nativeExtraSwitch){fade=1.;if(titleArt){BOOL canContinue=[_extraTitleActions[0][@"enabled"] boolValue];
   for(int row=0;row<6;++row){auto m=woh_ios::pcExtraRowMotion(switchMs,returning,true,row);if(m.alpha<=0)continue;auto b=mahoyo::title_frontend::button(row),src=mahoyo::title_frontend::crop(row,row==(returning?mahoyo::title_frontend::defaultFocus(canContinue):4));UIImage *sprite=Crop(atlas,{double(src.x),double(src.y),double(src.w),double(src.h)});[sprite drawInRect:CGRectMake(b.x,b.y+m.offsetY,b.w,b.h) blendMode:kCGBlendModeNormal alpha:m.alpha*([_extraTitleActions[row][@"enabled"] boolValue]?1.:.4)];}
  }}else fade=woh_ios::portSmooth(fade);
 }
 BOOL fading=fade<1;if(fading){CGContextSetAlpha(c,fade);CGContextBeginTransparencyLayer(c,NULL);}
 BOOL settings=[_artStyle isEqual:@"settings"],history=[_artStyle isEqual:@"history"],saving=[_artStyle isEqual:@"save"],slots=saving||[_artStyle isEqual:@"load"],extra=[_artStyle isEqual:@"extra"],gallery=[_artStyle isEqual:@"gallery"],music=[_artStyle isEqual:@"music"],archive=[_artStyle isEqual:@"archive"],choice=[_artStyle isEqual:@"choice"];
 UIImage *background=_art[@"background"],*frame=_art[@"frame"],*title=_art[@"title"]?:_originalTitle;
 if(tea||extra){}else if(!extra&&!choice){CGContextSetFillColorWithColor(c,[UIColor colorWithRed:.025 green:.045 blue:.075 alpha:.96].CGColor);CGContextFillRect(c,CGRectMake(0,0,1920,1080));FitArt(background,CGRectMake(0,0,1920,1080));}
 else {CGContextSetFillColorWithColor(c,[UIColor colorWithWhite:0 alpha:.25].CGColor);CGContextFillRect(c,CGRectMake(0,0,1920,1080));}
 if(gallery){for(int i=0;i<2;++i){auto r=woh_ios::galleryDecorationRect(i);[_art[i==0?@"cgGrass1":@"cgGrass2"] drawInRect:CGRectMake(r.x,r.y,r.w,r.h)];}}
 if(settings&&woh_ios::atlasSize(frame.size.width,frame.size.height,1820,936))[frame drawAtPoint:CGPointMake(woh_ios::configFrameRect().x,woh_ios::configFrameRect().y)];
 else if(!background&&!extra&&!choice&&!tea){CGContextSetStrokeColorWithColor(c,Gold().CGColor);CGContextSetLineWidth(c,2);CGContextStrokeRect(c,CGRectMake(32,32,1856,1016));}
 if(slots)title=Atlas(title,1920,152,woh_ios::saveTitleCrop(saving));
 if(history&&woh_ios::atlasSize(title.size.width,title.size.height,1920,76))[title drawAtPoint:CGPointZero];
 else if(slots&&title)[title drawAtPoint:CGPointZero];
 else if(settings&&title)FitArt(title,CGRectMake(60,0,600,76));
 else if(archive){/* Shelf frame and title are painted above books. */}
 else if(music){if(title)FitArt(title,CGRectMake(60,0,760,88));auto bar=woh_ios::musicBarRect();FitArt(_art[@"musicBar"],CGRectMake(bar.x,bar.y,bar.w,bar.h));[_art[@"musicGuide"] drawInRect:CGRectMake(0,0,1920,40)];}
 else if(gallery&&title)FitArt(title,CGRectMake(60,0,600,88));
 else if(gallery)Text(_heading?:@"CG",CGRectMake(60,10,600,72),48,Ivory(),NSTextAlignmentLeft);
 else if(!tea&&!extra){if(title)FitArt(title,CGRectMake(88,62,1744,100));else Text(_heading?:@"",CGRectMake(88,72,1744,78),58,Ivory(),NSTextAlignmentCenter);}
 if(gallery)[_art[@"cgGuide"] drawInRect:CGRectMake(0,0,1920,40)];
 if(history)[_art[@"historyGuide"] drawInRect:CGRectMake(0,0,1920,40)];
 if(!slots&&!settings&&!history&&!extra&&!gallery&&!music&&!archive&&!choice&&!tea)Text(_subtitle?:@"",CGRectMake(90,154,1740,45),28,Gold(),NSTextAlignmentCenter);
 NSInteger configFocus=-1;if(settings&&(_tracking||_hoverKey))for(NSDictionary *item in _items)if([item[@"key"] isEqual:(_tracking?:_hoverKey)]&&item[@"configRow"]){configFocus=[item[@"configRow"] integerValue];break;}
 NSArray<NSDictionary *> *drawItems=_items;
 if(archive&&_archiveChanging&&!_archiveOpening&&_archiveOldItems.count)drawItems=_archiveOldItems;
 BOOL archiveHasPanel=NO,archivePanelLayer=NO;
 if(archive)for(NSDictionary *item in drawItems)if([item[@"archiveWindow"] boolValue]){archiveHasPanel=YES;break;}
 auto archiveMotion=woh_ios::archiveChapterMotion(_archiveChanging?_archiveMs:woh_ios::archiveChapterMotionMs,_archiveChanging?_archiveOpening:true);
 if(!archiveHasPanel)archiveMotion={0,0};
 if(gallery&&_pageChanging&&_pageMs<woh_ios::pcGalleryPageMs/2&&_galleryOldItems.count){NSMutableArray *mixed=[NSMutableArray new];for(NSDictionary *i in _galleryOldItems)if([i[@"cg"] boolValue])[mixed addObject:i];for(NSDictionary *i in _items)if(![i[@"cg"] boolValue])[mixed addObject:i];drawItems=mixed;}
 if(slots&&_pageChanging&&_pageMs<woh_ios::pcSavePageHalfMs&&_galleryOldItems.count)drawItems=_galleryOldItems;
 for(NSDictionary *i in drawItems){
  if(archive&&[i[@"archiveWindow"] boolValue]){
   // Group all chapter elements into one transparency layer; do not fade each overlapping sprite independently.
   CGContextSaveGState(c);CGContextSetFillColorWithColor(c,[UIColor colorWithWhite:0 alpha:archiveMotion.shade].CGColor);CGContextFillRect(c,CGRectMake(0,0,1920,1080));CGContextRestoreGState(c);
   CGContextSaveGState(c);CGContextSetAlpha(c,archiveMotion.panel);CGContextBeginTransparencyLayer(c,NULL);archivePanelLayer=YES;
  }
  CGRect b=[i[@"rect"] CGRectValue];NSString *key=i[@"key"];BOOL enabled=[i[@"enabled"] boolValue],hovered=enabled&&!_activeTouch&&[_hoverKey isEqual:key],down=enabled&&_insideTracking&&[_tracking isEqual:key],pressed=down||hovered;
  double extraRowAlpha=1.;
  if(slots&&[i[@"slot"] boolValue]){
   int cell=([i[@"number"] intValue]-1)%woh_ios::savePageSize;
   woh_ios::SaveCardMotion m{1,0,0};
   if(_pageChanging){BOOL incoming=_pageMs>=woh_ios::pcSavePageHalfMs;m=woh_ios::pcSavePageCard(_pageMs-(incoming?woh_ios::pcSavePageHalfMs:0.),cell,_pageDirection,incoming);}
   else if(_motion.phase==woh_ios::MenuPhase::Entering)m=woh_ios::pcSaveEnterCard(saveEntryElapsed,cell);
   if(m.alpha<=0)continue;b=CGRectOffset(b,m.dx,m.dy);extraRowAlpha=m.alpha;
  }
  if(nativeExtraSwitch&&i[@"extraRow"]){auto m=woh_ios::pcExtraRowMotion(switchMs,returning,false,[i[@"extraRow"] intValue]);if(m.alpha<=0)continue;b=CGRectOffset(b,0,m.offsetY);extraRowAlpha=m.alpha;}
  if(gallery&&i[@"galleryCell"]){int cell=[i[@"galleryCell"] intValue];extraRowAlpha*=woh_ios::gallerySceneCardVisibility(galleryMs,cell,!galleryExiting);if(_pageChanging){bool incoming=_pageMs>=woh_ios::pcGalleryPageMs/2;extraRowAlpha*=woh_ios::galleryCardVisibility(_pageMs-(incoming?woh_ios::pcGalleryPageMs/2:0.),cell,incoming,true);}if(extraRowAlpha<=0)continue;}
  CGContextSaveGState(c);BOOL rowFading=extraRowAlpha<1.;if(rowFading){CGContextSetAlpha(c,extraRowAlpha);CGContextBeginTransparencyLayer(c,NULL);}BOOL moving=_pageChanging&&!gallery&&!slots&&([i[@"slot"] boolValue]||i[@"configManual"]||i[@"configDecoration"]||i[@"configRow"]||i[@"configLanguagePlate"]||i[@"textLabel"]||i[@"audioLabel"]||i[@"configVoiceFace"]||[i[@"cg"] boolValue]||[i[@"slider"] boolValue]||[i[@"musicTrack"] boolValue]||[i[@"archiveEntry"] boolValue]);if(moving){auto m=woh_ios::portPageMotion(_pageMs,_pageDirection);CGContextSetAlpha(c,m.alpha);CGContextTranslateCTM(c,m.offsetX,0);CGContextBeginTransparencyLayer(c,NULL);}UIColor *ink=enabled?Ivory():[UIColor colorWithWhite:.44 alpha:1];
  if(settings&&i[@"configManual"]){[_art[@"configManual"] drawInRect:b];}
  else if(settings&&i[@"configDecoration"]){auto r=woh_ios::configLineRect({b.origin.x,b.origin.y,b.size.width,b.size.height});if(configFocus==[i[@"configDecoration"] integerValue])[Atlas(_art[@"configBand"],1752,120,woh_ios::configBandCrop()) drawInRect:b];[_art[@"configLine"] drawInRect:CGRectMake(r.x,r.y,r.w,r.h)];}
  else if(settings&&i[@"configRadio"]){UIImage *art=Atlas(_art[@"toggle"],940,364,woh_ios::configRadioCrop([i[@"configRadio"] boolValue],[i[@"selected"] boolValue],pressed));if(art)[art drawInRect:b blendMode:kCGBlendModeNormal alpha:enabled?1.:.4];else Text(i[@"label"],b,36,ink,NSTextAlignmentCenter);}
  else if(settings&&i[@"configLanguagePlate"]){[Atlas(_art[@"configBase"],604,252,woh_ios::configLanguagePlateCrop(configFocus==4)) drawInRect:b];UIImage *art=Atlas(_art[@"configLanguage"],552,440,woh_ios::configLanguageNameCrop([i[@"configLanguagePlate"] intValue]));if(art)[art drawInRect:b];else Text(i[@"label"],b,36,Ivory(),NSTextAlignmentCenter);}
  else if(settings&&i[@"configLanguageArrow"]){UIImage *art=Atlas(_art[@"configBase"],604,252,woh_ios::configLanguageArrowCrop([i[@"configLanguageArrow"] boolValue],pressed));if(art)[art drawInRect:b];else Text(i[@"label"],b,36,Ivory(),NSTextAlignmentCenter);}
  else if(tea&&i[@"teaArt"]){UIImage *sprite=Atlas(_art[key],woh_ios::teatimeAtlasWidth,woh_ios::teatimeAtlasHeight,woh_ios::teatimeButtonCrop(woh_ios::teatimeStateRow(teaWhite,down,[i[@"appearanceEnabled"] boolValue],hovered||[i[@"teaFocus"] boolValue])));CGContextSetAlpha(c,woh_ios::frontendOpacity([i[@"opacity"] doubleValue]));if(sprite)[sprite drawInRect:b];else Text(i[@"label"],b,36,ink,NSTextAlignmentCenter);CGContextRestoreGState(c);continue;}
  else if(archive&&[i[@"archiveGap"] boolValue]){[_art[key] drawInRect:b];}
  else if(archive&&[i[@"archiveShelfFrame"] boolValue]){[_art[@"archiveFrame"] drawInRect:b];auto q=woh_ios::archiveTitleRect();[title drawInRect:CGRectMake(q.x,q.y,q.w,q.h)];}
  else if(archive&&i[@"archiveBook"]){int g=[i[@"archiveBook"] intValue];UIImage *book=nil;if(woh_ios::archiveGroupValid(g)){auto a=woh_ios::archiveBooks[g];book=Atlas(_art[key],a.w*4,a.h,woh_ios::archiveBookCrop(g,woh_ios::archiveBookState([i[@"unlocked"] boolValue],down,hovered||[i[@"selected"] boolValue])));}if(book)[book drawInRect:b];else Text(i[@"label"],b,22,ink,NSTextAlignmentCenter);}
  else if(archive&&[i[@"archiveWindow"] boolValue]){UIImage *paper=_art[@"archiveWindow"];if(paper)[paper drawInRect:b];else{CGContextSetFillColorWithColor(c,[UIColor colorWithRed:.25 green:.18 blue:.12 alpha:1].CGColor);CGContextFillRect(c,b);}}
  else if(archive&&([i[@"archiveHeader"] boolValue]||[i[@"archivePreview"] boolValue])){UIImage *im=i[@"thumbnail"];if(im)FitArt(im,b);else if([i[@"archiveHeader"] boolValue])Text(i[@"label"],b,25,Ivory(),NSTextAlignmentCenter);}
  else if(archive&&[i[@"archiveRim"] boolValue]){[_art[@"archiveWaku"] drawInRect:b];}
  else if(archive&&[i[@"archiveScroll"] boolValue]){[Atlas(_art[@"archiveSlider"],128,56,woh_ios::archiveSliderCrop([i[@"scrollEnabled"] boolValue])) drawInRect:b];}
  else if(archive&&[i[@"archiveChapter"] boolValue]){auto rr=woh_ios::CanvasRect{b.origin.x,b.origin.y,b.size.width,b.size.height};auto cg=[](woh_ios::CanvasRect r){return CGRectMake(r.x,r.y,r.w,r.h);};if(pressed||[i[@"selected"] boolValue]){UIImage *sel=Atlas(_art[@"archiveSelection"],800,160,woh_ios::archiveSelectionCrop(down));if(sel)[sel drawInRect:b];else{CGContextSetFillColorWithColor(c,[UIColor colorWithRed:.73 green:.47 blue:.23 alpha:.45].CGColor);CGContextFillRect(c,b);}}else [_art[@"archiveLine"] drawInRect:CGRectMake(b.origin.x,CGRectGetMaxY(b)-16,b.size.width,32)];Text(i[@"label"],cg(woh_ios::archiveChapterText(rr)),26,[UIColor colorWithRed:.25 green:.15 blue:.09 alpha:(enabled?1:.52)],NSTextAlignmentLeft);if([i[@"unread"] boolValue])FitArt(_art[@"archiveUnread"],cg(woh_ios::archiveUnreadRect(rr)));}
  else if(archive&&i[@"archiveAction"]&&_art[i[@"archiveAction"]]){[Atlas(_art[i[@"archiveAction"]],688,88,woh_ios::archiveActionCrop(enabled,pressed)) drawInRect:b];}
  else if(archive&&[i[@"archiveBack"] boolValue]&&_art[@"archiveBack"]){[Atlas(_art[@"archiveBack"],1168,104,woh_ios::archiveBackCrop(pressed)) drawInRect:b];}
  else if([i[@"info"] boolValue]){UIImage *art=i[@"textLabel"]?Atlas(_art[@"textLabels"],416,512,woh_ios::configTextLabelCrop([i[@"textLabel"] intValue])):i[@"audioLabel"]?Atlas(_art[@"audioLabels"],416,766,woh_ios::configAudioLabelCrop([i[@"audioLabel"] intValue])):nil;if(art)[art drawInRect:b];else Text(i[@"label"],b,36,Ivory(),NSTextAlignmentLeft);
  }else if([i[@"musicTrack"] boolValue]){
   
   UIImage *track=nil;int row=[i[@"nativeMusicRow"] intValue];if([i[@"locked"] boolValue])track=Atlas(_art[@"musicBlank"],536,296,woh_ios::musicBlankCrop());else if(woh_ios::musicNativeValid(row)){auto r=woh_ios::musicNativeRows[row];int state=woh_ios::musicNativeTrackState([i[@"currentTrack"] boolValue],pressed);track=Atlas(_art[[NSString stringWithFormat:@"musicTrack%d_%d",r.atlas,state]],woh_ios::musicNativeTrackWidth(r.atlas),woh_ios::musicNativeTrackHeight(r.atlas),woh_ios::musicNativeTrackCrop(row));}if(track)[track drawInRect:b];else if(![i[@"locked"] boolValue])Text(i[@"label"],b,28,ink,NSTextAlignmentLeft);
  }else if(music&&i[@"musicPlayingRow"]){int row=[i[@"musicPlayingRow"] intValue];if(woh_ios::musicNativeValid(row)){int p=woh_ios::musicNativeRows[row].atlas;auto t=woh_ios::musicNativeTitleRect(row),c=woh_ios::musicNativeComposerRect();[Atlas(_art[[NSString stringWithFormat:@"musicTitle%d",p]],woh_ios::musicNativeTitleWidth(p),woh_ios::musicNativeTitleHeight(p),woh_ios::musicNativeTitleCrop(row)) drawInRect:CGRectMake(t.x,t.y,t.w,t.h)];[Atlas(_art[@"musicComposer"],616,232,woh_ios::musicNativeComposerCrop(row)) drawInRect:CGRectMake(c.x,c.y,c.w,c.h)];}
  }else if(music&&[key isEqual:@"back"]){if(!_art[@"musicGuide"])Text(i[@"label"],b,26,Ivory(),NSTextAlignmentCenter);
  }else if([i[@"archiveEntry"] boolValue]){
   CGContextSetFillColorWithColor(c,[UIColor colorWithWhite:pressed?.25:.06 alpha:.7].CGColor);CGContextFillRect(c,b);UIImage *thumb=i[@"thumbnail"];if(thumb)FitArt(thumb,CGRectMake(b.origin.x+12,b.origin.y+8,190,b.size.height-16));Text(i[@"label"],CGRectMake(b.origin.x+210,b.origin.y+38,b.size.width-220,b.size.height-46),29,ink,NSTextAlignmentLeft);
  }else if(settings&&i[@"configVoiceFace"]){int actor=[i[@"configVoiceFace"] intValue];BOOL known=[i[@"known"] boolValue],on=[i[@"voiceOn"] boolValue];NSString *role=known?(on?@"voiceOn":@"voiceOff"):(on?@"voiceUnknownOn":@"voiceUnknownOff");UIImage *face=Atlas(_art[role],816,672,woh_ios::configVoiceFaceCrop(actor));if(face)[face drawInRect:b];else{CGContextSetFillColorWithColor(c,[UIColor colorWithRed:.1 green:.2 blue:.25 alpha:1].CGColor);CGContextFillRect(c,b);Text(i[@"label"],b,24,ink,NSTextAlignmentCenter);}if(pressed){auto r=woh_ios::configVoiceCursorRect({b.origin.x,b.origin.y,b.size.width,b.size.height});[_art[@"voiceCursor"] drawInRect:CGRectMake(r.x,r.y,r.w,r.h)];}
  }else if(settings&&i[@"configVoiceSlider"]){int actor=[i[@"configVoiceSlider"] intValue];auto k=woh_ios::configVoiceKnobRect(actor,woh_ios::sliderProgress([i[@"value"] doubleValue],0,100));UIImage *rail=Atlas(_art[@"voiceRail"],384,64,woh_ios::configVoiceRailCrop(pressed)),*knob=Atlas(_art[@"knob"],64,132,woh_ios::configKnobCrop(pressed));if(rail)[rail drawInRect:b];else{CGContextSetFillColorWithColor(c,Ivory().CGColor);CGContextFillRect(c,CGRectMake(b.origin.x,b.origin.y+15,b.size.width,2));}if(knob)[knob drawInRect:CGRectMake(k.x,k.y,k.w,k.h)];else{CGContextSetFillColorWithColor(c,Ivory().CGColor);CGContextFillEllipseInRect(c,CGRectMake(k.x+16,k.y+16,32,32));}
  }else if([i[@"slider"] boolValue]){
   UIImage *audioLabel=i[@"textLabel"]?Atlas(_art[@"textLabels"],416,512,woh_ios::configTextLabelCrop([i[@"textLabel"] intValue])):i[@"audioLabel"]?Atlas(_art[@"audioLabels"],416,766,woh_ios::configAudioLabelCrop([i[@"audioLabel"] intValue])):nil;if(audioLabel){auto r=i[@"textLabel"]?woh_ios::configTextRowLabelRect([i[@"textLabel"] intValue]):woh_ios::configAudioLabelRect([i[@"audioLabel"] intValue]);[audioLabel drawInRect:CGRectMake(r.x,r.y,r.w,r.h)];}else Text(i[@"label"],CGRectMake(b.origin.x,b.origin.y,b.size.width,42),32,ink,NSTextAlignmentLeft);
   BOOL originalText=[i[@"originalTextSlider"] boolValue],originalAudio=[i[@"originalAudioSlider"] boolValue],nativeSlider=originalText||originalAudio;woh_ios::CanvasRect sr{b.origin.x,b.origin.y,b.size.width,b.size.height};auto f=nativeSlider?woh_ios::configTextSlider(sr,[i[@"value"] doubleValue],[i[@"min"] doubleValue],[i[@"max"] doubleValue]):woh_ios::frontendSlider(sr,[i[@"value"] doubleValue],[i[@"min"] doubleValue],[i[@"max"] doubleValue]);CGFloat lo=f.track.x,hi=f.track.x+f.track.w,y=f.track.y+17;double t=f.t;
   UIImage *rail=Atlas(_art[@"rail"],896,68,woh_ios::configRailCrop(NO)),*lit=Atlas(_art[@"rail"],896,68,woh_ios::configRailCrop(YES)),*knob=Atlas(_art[@"knob"],64,132,woh_ios::configKnobCrop(pressed));
   if(rail&&lit){CGRect track=CGRectMake(lo,y-17,hi-lo,34);[rail drawInRect:track];if(nativeSlider){if(configFocus==[i[@"configRow"] integerValue])[lit drawInRect:track];}else{CGContextSaveGState(c);CGContextClipToRect(c,CGRectMake(lo,y-17,(hi-lo)*t,34));[lit drawInRect:track];CGContextRestoreGState(c);}}
   else{CGContextSetStrokeColorWithColor(c,[UIColor colorWithWhite:.36 alpha:1].CGColor);CGContextSetLineWidth(c,5);CGContextMoveToPoint(c,lo,y);CGContextAddLineToPoint(c,hi,y);CGContextStrokePath(c);CGContextSetStrokeColorWithColor(c,Gold().CGColor);CGContextMoveToPoint(c,lo,y);CGContextAddLineToPoint(c,lo+(hi-lo)*t,y);CGContextStrokePath(c);}
   if(knob)FitArt(knob,CGRectMake(f.knob.x,f.knob.y,f.knob.w,f.knob.h));else{CGContextSetFillColorWithColor(c,Ivory().CGColor);CGContextFillEllipseInRect(c,CGRectMake(lo+(hi-lo)*t-13,y-13,26,26));}
   if(nativeSlider){int row=[i[@"configRow"] intValue];for(bool high:{false,true}){auto r=(originalAudio?woh_ios::configAudioEndRect(row,high):woh_ios::configEndRect(row,high));[Atlas(_art[originalText&&row<2?@"configSpeedEnds":@"configEnds"],244,84,woh_ios::configEndCrop(high,configFocus==row)) drawInRect:CGRectMake(r.x,r.y,r.w,r.h)];}}else Text(i[@"caption"],CGRectMake(CGRectGetMaxX(b)-160,y-22,155,48),28,ink,NSTextAlignmentRight);
  }else if([i[@"cg"] boolValue]){
   BOOL locked=[i[@"locked"] boolValue];UIImage *thumb=i[@"thumbnail"];if(locked)thumb=Atlas(_art[@"cgLocked"],360,216,woh_ios::galleryLockedCrop());
   CGRect tr=CGRectMake(b.origin.x+(b.size.width-336)/2,b.origin.y+(b.size.height-189)/2,336,189);if(!locked){CGContextSetFillColorWithColor(c,UIColor.blackColor.CGColor);CGContextFillRect(c,b);}if(thumb)FitArt(thumb,locked?b:tr);else {CGContextSetFillColorWithColor(c,[UIColor colorWithWhite:.1 alpha:.9].CGColor);CGContextFillRect(c,tr);}
   if((hovered||[i[@"focus"] boolValue])&&_art[@"cgCursor"])FitArt(_art[@"cgCursor"],tr);
  }else if(slots&&[key isEqual:@"back"]){UIImage *guide=Atlas(_art[@"saveGuide"],1920,40,woh_ios::saveBackCrop());if(guide)FitArt(guide,b);else Text(i[@"label"],b,26,Ivory(),NSTextAlignmentCenter);
  }else if(slots&&[key isEqual:@"bookmarkLoad"]){UIImage *plate=Atlas(_art[@"pageNumbers"],1293,264,woh_ios::saveBookmarkCrop(enabled,pressed));if(plate)FitArt(plate,b);else Text(i[@"label"],b,26,ink,NSTextAlignmentCenter);
  }else if(history&&[key isEqual:@"back"]){if(!_art[@"historyGuide"])Text(i[@"label"],b,28,Ivory(),NSTextAlignmentCenter);
  }else if(gallery&&[key isEqual:@"back"]){if(!_art[@"cgGuide"])Text(i[@"label"],b,28,Ivory(),NSTextAlignmentCenter);
  }else if([i[@"slotDetail"] boolValue]){
   UIImage *part=Atlas(_art[@"slotFrame"],1560,516,woh_ios::saveFrameCrop(saving));if(part)[part drawInRect:b];else{CGContextSetFillColorWithColor(c,[UIColor colorWithWhite:.12 alpha:.95].CGColor);CGContextFillRect(c,b);}
   woh_ios::CanvasRect pane={b.origin.x,b.origin.y,b.size.width,b.size.height};auto cg=[](woh_ios::CanvasRect r){return CGRectMake(r.x,r.y,r.w,r.h);};
   Text(i[@"label"],cg(woh_ios::saveDetailNumber(pane)),28,Ivory(),NSTextAlignmentLeft);Text(i[@"status"]?:@"",cg(woh_ios::saveDetailStatus(pane)),28,Ivory(),NSTextAlignmentLeft);Text(i[@"date"]?:@"",cg(woh_ios::saveDetailDate(pane)),28,Ivory(),NSTextAlignmentRight);
   auto pr=woh_ios::saveDetailPreview(pane);[[self saveDetailPreview:i[@"preview"] rect:pr] drawInRect:cg(pr)];
  }else if([i[@"slot"] boolValue]){
   BOOL selected=pressed||[i[@"selected"] boolValue],exists=![i[@"empty"] boolValue];UIImage *part=Atlas(_art[@"gridFrame"],872,204,woh_ios::saveGridFrameCrop(selected,exists));if(part)[part drawInRect:b];else{CGContextSetFillColorWithColor(c,[UIColor colorWithWhite:selected?.35:.12 alpha:1].CGColor);CGContextFillRect(c,b);}
   auto trDesign=woh_ios::saveThumbnailRect({b.origin.x,b.origin.y,b.size.width,b.size.height});CGRect tr=CGRectMake(trDesign.x,trDesign.y,trDesign.w,trDesign.h);UIImage *thumb=i[@"thumbnail"]?:Atlas(_art[@"emptyThumb"],500,284,woh_ios::saveEmptyCrop(selected,exists));if(thumb)FitArt(thumb,tr);else Text(exists?@"—":@"NO DATA",CGRectOffset(tr,0,50),24,Ivory(),NSTextAlignmentCenter);
   Text([NSString stringWithFormat:@"No.%03d",[i[@"number"] intValue]],CGRectMake(b.origin.x+16,b.origin.y+4,b.size.width-32,30),22,Ivory(),NSTextAlignmentLeft);
  }else if(settings&&[key isEqual:@"back"]){Text(i[@"label"],CGRectMake(b.origin.x,b.origin.y+8,b.size.width-12,b.size.height-16),32,pressed?FooterInk():Ivory(),NSTextAlignmentRight);
  }else{
   UIImage *sprite=nil;
   if(slots&&([key isEqual:@"prev"]||[key isEqual:@"next"]))sprite=Atlas(_art[@"pageArrow"],168,168,woh_ios::saveArrowCrop([key isEqual:@"next"],pressed));
   else if(slots&&i[@"page"])sprite=Atlas(_art[@"pageNumbers"],1293,264,woh_ios::saveNumberCrop([i[@"page"] intValue],[i[@"current"] boolValue],pressed));
   else if(gallery&&i[@"cgPage"])sprite=Atlas(_art[@"cgNumbers"],1656,234,woh_ios::galleryPageCrop([i[@"cgPage"] intValue],pressed||[i[@"current"] boolValue]));
   else if(gallery&&([key isEqual:@"prev"]||[key isEqual:@"next"]))sprite=Atlas(_art[@"cgArrows"],160,152,woh_ios::galleryArrowCrop([key isEqual:@"next"],pressed));
   else if(music&&i[@"musicColumn"])sprite=Atlas(_art[@"musicButtons"],688,184,woh_ios::musicControlCrop([i[@"musicColumn"] intValue],[i[@"selected"] boolValue],pressed));
   else if(music&&i[@"musicPage"])sprite=Atlas(_art[@"musicPages"],1656,234,woh_ios::musicPageCrop([i[@"musicPage"] intValue],[i[@"current"] boolValue],pressed));
   else if(music&&i[@"musicArrow"])sprite=Atlas(_art[@"musicArrows"],168,168,woh_ios::musicArrowCrop([i[@"musicArrow"] boolValue],pressed));
   else if(settings&&i[@"toggle"])sprite=Atlas(_art[@"toggle"],940,364,woh_ios::configToggleCrop([i[@"value"] boolValue],pressed));
   else if(choice&&_art[@"genericButton"])sprite=nil;
   else if(settings&&i[@"tab"])sprite=Atlas(_art[@"tabs"],1648,384,woh_ios::configTabCrop([i[@"tab"] intValue],[i[@"selected"] boolValue],pressed));
   else if(settings&&[key isEqual:@"reset"])sprite=Atlas(_art[@"reset"],608,420,woh_ios::configResetCrop(pressed));
   else if(extra&&i[@"extraRow"])sprite=Atlas(_art[@"extraAtlas"],1224,1104,woh_ios::extraMenuCrop([i[@"extraRow"] intValue],pressed));
   if(choice&&_art[@"genericButton"]&&[key hasPrefix:@"choice"]){UIImage *base=Atlas(_art[@"genericButton"],604,252,woh_ios::choiceButtonCrop(pressed));if(base){[base drawInRect:b];Text(i[@"label"],CGRectInset(b,18,25),36,ink,NSTextAlignmentCenter);CGContextRestoreGState(c);continue;}}
   if(sprite){CGContextSaveGState(c);CGContextSetAlpha(c,enabled?1.:.4);FitArt(sprite,b);CGContextRestoreGState(c);}
   else if(extra){Text(i[@"label"],CGRectInset(b,0,MAX(0.,(b.size.height-38.)/2)),30,pressed?[UIColor colorWithRed:.15 green:.32 blue:.62 alpha:1]:[UIColor colorWithWhite:.16 alpha:1],NSTextAlignmentCenter);}
   else{CGContextSetFillColorWithColor(c,[UIColor colorWithRed:pressed?.23:.13 green:pressed?.28:.18 blue:pressed?.34:.25 alpha:1].CGColor);CGContextFillRect(c,b);CGContextSetStrokeColorWithColor(c,[Gold() colorWithAlphaComponent:enabled?.8:.25].CGColor);CGContextSetLineWidth(c,1.5);CGContextStrokeRect(c,b);Text(i[@"label"],CGRectInset(b,12,MAX(4,(b.size.height-49)/2)),36,ink,NSTextAlignmentCenter);}
  }
  if(moving)CGContextEndTransparencyLayer(c);if(rowFading)CGContextEndTransparencyLayer(c);CGContextRestoreGState(c);
 }
 if(archivePanelLayer){CGContextEndTransparencyLayer(c);CGContextRestoreGState(c);}
 if(fading)CGContextEndTransparencyLayer(c);CGContextRestoreGState(c);
}
- (CGPoint)design:(UITouch *)touch {CGPoint p=[touch locationInView:self];auto r=woh_ios::gameCanvas(self.bounds.size.width,self.bounds.size.height);return CGPointMake(woh_ios::designX(r,p.x),woh_ios::designY(r,p.y));}
- (NSDictionary *)itemAt:(CGPoint)p {for(NSDictionary *i in ([_artStyle isEqual:@"archive"]?[_items reverseObjectEnumerator]:[_items objectEnumerator]))if([i[@"enabled"] boolValue]&&CGRectContainsPoint([(i[@"hitRect"]?:i[@"rect"]) CGRectValue],p))return i;return nil;}
- (void)adjust:(CGPoint)p {for(NSDictionary *i in _items)if([i[@"key"] isEqual:_tracking]&&[i[@"slider"] boolValue]){CGRect b=[i[@"rect"] CGRectValue];if([i[@"archiveScroll"] boolValue]){if(self.onAdjust)self.onAdjust(_tracking,woh_ios::archiveScrollAt([i[@"archiveCount"] intValue],[i[@"archiveGroup"] intValue],p.y));break;}if(i[@"configVoiceSlider"]){if(self.onAdjust)self.onAdjust(_tracking,woh_ios::configVoicePercent([i[@"configVoiceSlider"] intValue],p.x));break;}if([i[@"originalTextSlider"] boolValue]||[i[@"originalAudioSlider"] boolValue]){if(self.onAdjust)self.onAdjust(_tracking,woh_ios::configTextSliderValue({b.origin.x,b.origin.y,b.size.width,b.size.height},p.x,[i[@"min"] doubleValue],[i[@"max"] doubleValue]));break;}if(self.onAdjust)self.onAdjust(_tracking,woh_ios::frontendSliderValue({b.origin.x,b.origin.y,b.size.width,b.size.height},p.x,[i[@"min"] doubleValue],[i[@"max"] doubleValue]));break;}}
- (void)selectWithSound:(NSString *)key {if(!self.onSelect||!key.length)return;if(!([key isEqual:@"back"]&&([_artStyle isEqual:@"archive"]||[_artStyle isEqual:@"gallery"]||[_artStyle isEqual:@"music"])))WOHPostSystemSound(self,woh_ios::selectionSound(_artStyle.UTF8String?:"",key.UTF8String?:""));self.onSelect(key);}
// Virtual pointer uses the same item hit regions and action callbacks as direct touch.
- (void)mouseHoverAt:(CGPoint)p playSound:(BOOL)playSound {auto r=woh_ios::gameCanvas(self.bounds.size.width,self.bounds.size.height);if(![self acceptsMenuTouches]||_activeTouch||!r.contains(p.x,p.y)){[self mouseLeave];return;}p=CGPointMake(woh_ios::designX(r,p.x),woh_ios::designY(r,p.y));if([_artStyle isEqual:@"pcSystem"]){int f=_pcInput.hit(p.x,p.y);if(_pcInput.focus!=f){_pcInput.focus=f;if(playSound&&f>=0)WOHPostSystemSound(self,woh_ios::SystemSound::Choose);[self setNeedsDisplay];}return;}NSString *key=[self itemAt:p][@"key"];if(_hoverKey!=key&&![_hoverKey isEqual:key]){_hoverKey=[key copy];if(playSound&&key.length)WOHPostSystemSound(self,woh_ios::hoverSound(_artStyle.UTF8String?:""));[self setNeedsDisplay];}}
- (void)mouseLeave {BOOL changed=_hoverKey!=nil;_hoverKey=nil;if(_pcInput.focus>=0&&_pcInput.tracking<0){_pcInput.cancel();changed=YES;}if(changed)[self setNeedsDisplay];}
- (void)mouseClickAt:(CGPoint)p {auto r=woh_ios::gameCanvas(self.bounds.size.width,self.bounds.size.height);if(![self acceptsMenuTouches]||_activeTouch||!r.contains(p.x,p.y))return;p=CGPointMake(woh_ios::designX(r,p.x),woh_ios::designY(r,p.y));if([_artStyle isEqual:@"pcSystem"]){_pcInput.begin(p.x,p.y,true);int selected=_pcInput.end(p.x,p.y,true);[self setNeedsDisplay];if(selected>=0&&self.onSelect){auto k=woh_ios::pcMenuButtons[selected].key;[self selectWithSound:[[NSString alloc]initWithBytes:k.data() length:k.size() encoding:NSUTF8StringEncoding]];}return;}NSDictionary *i=[self itemAt:p];NSString *key=i[@"key"];if(!key)return;if([i[@"slider"] boolValue]){_tracking=key;[self adjust:p];_tracking=nil;if([key isEqual:@"systemSE"])WOHPostSystemSound(self,woh_ios::SystemSound::Choose);[self setNeedsDisplay];}else if(self.onSelect)[self selectWithSound:key];}
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {if(touches.count!=1||_activeTouch||[event touchesForView:self].count>1){_multiTouchCancelled=YES;_activeTouch=nil;_pcInput.cancel();_tracking=nil;_focusKey=nil;_hoverKey=nil;_insideTracking=NO;[self setNeedsDisplay];return;}if(![self acceptsMenuTouches])return;_multiTouchCancelled=NO;_hoverKey=nil;UITouch *touch=touches.anyObject;_activeTouch=touch;CGPoint p=[self design:touch];if([_artStyle isEqual:@"pcSystem"]){_pcInput.begin(p.x,p.y,true);[self setNeedsDisplay];return;}NSDictionary *i=[self itemAt:p];_tracking=i[@"key"];_focusKey=_tracking;_insideTracking=_tracking!=nil;[self setNeedsDisplay];if([i[@"slider"] boolValue])[self adjust:p];}
- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {UITouch *touch=_activeTouch;if(!touch||![touches containsObject:touch]||![self acceptsMenuTouches])return;CGPoint p=[self design:touch];if([_artStyle isEqual:@"pcSystem"]){_pcInput.move(p.x,p.y,true);[self setNeedsDisplay];return;}if(!_tracking)return;NSDictionary *i=[self itemAt:p];_focusKey=i[@"key"];_insideTracking=[_tracking isEqual:_focusKey];[self adjust:p];[self setNeedsDisplay];}
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {UITouch *touch=_activeTouch;if(_multiTouchCancelled||!touch||![touches containsObject:touch])return;_activeTouch=nil;CGPoint p=[self design:touch];if([_artStyle isEqual:@"pcSystem"]){int selected=_pcInput.end(p.x,p.y,[self acceptsMenuTouches]);[self setNeedsDisplay];if(selected>=0&&self.onSelect){auto k=woh_ios::pcMenuButtons[selected].key;NSString *key=[[NSString alloc]initWithBytes:k.data() length:k.size() encoding:NSUTF8StringEncoding];[self selectWithSound:key];}return;}NSDictionary *i=[self itemAt:p];NSString *key=_tracking;_tracking=nil;_focusKey=nil;_hoverKey=nil;_insideTracking=NO;[self setNeedsDisplay];if([self acceptsMenuTouches]&&[key isEqual:@"systemSE"])WOHPostSystemSound(self,woh_ios::SystemSound::Choose);if([self acceptsMenuTouches]&&key&&![i[@"slider"] boolValue]&&[key isEqual:i[@"key"]]&&self.onSelect)[self selectWithSound:key];}
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {if(_activeTouch&&![touches containsObject:_activeTouch])return;_activeTouch=nil;_pcInput.cancel();_tracking=nil;_focusKey=nil;_hoverKey=nil;_insideTracking=NO;[self setNeedsDisplay];}
@end
