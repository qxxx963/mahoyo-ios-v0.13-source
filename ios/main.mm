#include "RenderTimingPolicy.h"
#include "FrontendUpdatePolicy.h"
#import <UIKit/UIKit.h>
#include "vm/arithmetic_jit.h"
#include <cstring>
#include <cmath>
#include <fstream>
#include <iomanip>
#include <filesystem>
#include "HistoryFrontend.h"
#include "SavePreview.h"
#include "ReadingPanel.h"
#include "RewindHold.h"
#include "WikFrontend.h"
#include "PCExtraScreenMotion.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import "RuntimeSession.h"
#import "Importer.h"
#import "SceneView.h"
#import "ExtraPanel.h"
#import "NativeTextRenderer.h"
#import "MediaSession.h"
#import "SystemSoundEvent.h"
#import "SettingsPanel.h"
#import "GameOverlay.h"
#import "PCChoiceView.h"
#include "GameCanvas.h"
#include "PCMenuLayout.h"
#include "MenuPause.h"
#include "ToolsDrawer.h"
#include "WarmImages.h"
#include "PerformanceHUDPolicy.h"
#include "MouseMode.h"
#include "InputRegionFrontend.h"
#include "PCFrontendLayout.h"
#include "FrontendLanguage.h"
#import <QuartzCore/QuartzCore.h>
#import <mach/mach.h>
#include <sys/resource.h>
static NSInteger WOHStoredLanguageIndex(){id stored=[NSUserDefaults.standardUserDefaults objectForKey:@"woh.uiLanguage"];if(![stored isKindOfClass:NSNumber.class])return woh_ios::defaultLanguageIndex;double n=[stored doubleValue];if(!std::isfinite(n)||n<0||n>3||floor(n)!=n)return woh_ios::defaultLanguageIndex;return (NSInteger)n;}
// Read the confirmed original menu-message key from the installed game metadata.
static NSString *WOHGameMessage(NSString *keyName, NSString *lang, NSString *fallback){
 /* Original text keys are resolved from the installed game, not bundled. */
 try{NSURL *url=[Importer.destination URLByAppendingPathComponent:@"meta/language-messages.tsv"];if(!url.fileSystemRepresentation)return fallback;std::filesystem::path p(url.fileSystemRepresentation);if(!std::filesystem::exists(p)||std::filesystem::file_size(p)>4*1024*1024)return fallback;
 std::ifstream in(p);std::string tag,key,locale,text;if(!std::getline(in,tag)||tag!="WOHMESSAGES1")return fallback;
 for(size_t n=0;n<4096&&(in>>key>>locale>>std::quoted(text));++n)if(key==keyName.UTF8String&&locale==lang.UTF8String&&text.size()<=4096){NSString *value=[NSString stringWithUTF8String:text.c_str()];if(value.length)return [value stringByReplacingOccurrencesOfString:@"^" withString:@"\n"];}
 }catch(const std::exception&){}return fallback;
}
static BOOL WOHSaveIdentityMatches(NSDictionary *a,NSDictionary *b){
 if(![a[NSFileType] isEqual:NSFileTypeRegular]||![b[NSFileType] isEqual:NSFileTypeRegular]||![a[NSFileSize] unsignedLongLongValue]||![a[NSFileSize] isEqual:b[NSFileSize]]||![a[NSFileModificationDate] isEqual:b[NSFileModificationDate]])return NO;
 return (!a[NSFileSystemFileNumber]&&!b[NSFileSystemFileNumber])||[a[NSFileSystemFileNumber] isEqual:b[NSFileSystemFileNumber]];
}
// Shared in-game confirmation. Uses installed original PC atlas; layout follows
// knife's dialog 23 geometry pending PC screenshot/anchor validation. No fake thumbnail.
@interface WOHGameConfirmController : UIViewController
@property(nonatomic,copy) WOHOriginalArtLoader artLoader;
@property(nonatomic,copy) NSString *message;
@property(nonatomic,copy) NSString *textLanguage;
@property(nonatomic,copy) NSString *yesText;
@property(nonatomic,copy) NSString *noText;
@property(nonatomic,copy) void (^onAnswer)(BOOL yes);
@property(nonatomic) BOOL defaultNo;
@property(nonatomic,strong) UIImage *historyThumbnail;
@end
@implementation WOHGameConfirmController {
 UIImageView *_panel,*_historyPreviewFrame,*_historyPreviewImage;
 UILabel *_messageLabel;
 UIButton *_yesButton,*_noButton;
 UIView *_content;
 BOOL _answered,_ready,_entered,_appeared;
 NSUInteger _pendingArt;
 BOOL _selectedNo;
}
- (void)viewDidLoad {
 [super viewDidLoad];self.view.backgroundColor=UIColor.clearColor;self.view.accessibilityViewIsModal=YES;_selectedNo=self.defaultNo;_content=[[UIView alloc]initWithFrame:self.view.bounds];_content.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;_content.alpha=0;[self.view addSubview:_content];
 _panel=[UIImageView new];_panel.backgroundColor=[UIColor colorWithRed:.03 green:.13 blue:.18 alpha:.97];_panel.contentMode=UIViewContentModeScaleToFill;[_content addSubview:_panel];
 _messageLabel=[UILabel new];_messageLabel.text=self.message;_messageLabel.numberOfLines=0;_messageLabel.textColor=UIColor.whiteColor;_messageLabel.textAlignment=NSTextAlignmentCenter;_messageLabel.adjustsFontSizeToFitWidth=YES;_messageLabel.minimumScaleFactor=.7;[_content addSubview:_messageLabel];
 _yesButton=[self answerButton:YES];_noButton=[self answerButton:NO];_yesButton.enabled=_noButton.enabled=NO;
 UITapGestureRecognizer *back=[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(confirmBack:)];back.numberOfTouchesRequired=2;back.cancelsTouchesInView=YES;back.delaysTouchesEnded=YES;[self.view addGestureRecognizer:back];
 if(self.historyThumbnail){_historyPreviewFrame=[UIImageView new];_historyPreviewFrame.hidden=YES;[_content addSubview:_historyPreviewFrame];_historyPreviewImage=[[UIImageView alloc]initWithImage:self.historyThumbnail];_historyPreviewImage.contentMode=UIViewContentModeScaleAspectFit;[_historyPreviewFrame addSubview:_historyPreviewImage];}
 __weak WOHGameConfirmController *weakSelf=self;
 if(self.artLoader){
   _pendingArt=self.historyThumbnail?3:2;
   if(self.historyThumbnail)self.artLoader(@"qload_frame_ja.cbg",^(UIImage *image){WOHGameConfirmController *s=weakSelf;if(!s||s->_entered)return;if(image&&woh_ios::atlasSize(image.size.width,image.size.height,320,216)){s->_historyPreviewFrame.image=image;s->_historyPreviewFrame.hidden=NO;}[s confirmArtFinished];});
   self.artLoader(@"dialog_win.cbg",^(UIImage *image){WOHGameConfirmController *s=weakSelf;if(!s||s->_entered)return;if(image&&woh_ios::atlasSize(image.size.width,image.size.height,928,336)){s->_panel.image=image;s->_panel.backgroundColor=UIColor.clearColor;}[s confirmArtFinished];});
   self.artLoader(@"dialog_btn_ja.cbg",^(UIImage *image){WOHGameConfirmController *s=weakSelf;if(!s||s->_entered)return;if(!image.CGImage||!woh_ios::atlasSize(image.size.width,image.size.height,516,128)){[s confirmArtFinished];return;}
     for(bool yes:{false,true}){UIButton *b=yes?s->_yesButton:s->_noButton;UIImage *cells[3]={nil,nil,nil};for(int state=0;state<3;++state){auto crop=woh_ios::historyDialogButtonCrop(yes,state);CGImageRef cg=CGImageCreateWithImageInRect(image.CGImage,CGRectMake(crop.x,crop.y,crop.w,crop.h));if(cg){cells[state]=[UIImage imageWithCGImage:cg scale:1 orientation:UIImageOrientationUp];CGImageRelease(cg);}}
       if(!cells[0]||!cells[1]||!cells[2])continue;[b setTitle:nil forState:UIControlStateNormal];b.backgroundColor=UIColor.clearColor;b.layer.borderWidth=0;[b setBackgroundImage:(yes!=s->_selectedNo)?cells[1]:cells[0] forState:UIControlStateNormal];[b setBackgroundImage:cells[1] forState:UIControlStateHighlighted];[b setBackgroundImage:cells[2] forState:UIControlStateFocused];
     }
     [s confirmArtFinished];
   });
 }
}
- (UIButton *)answerButton:(BOOL)yes {
 UIButton *b=[UIButton buttonWithType:UIButtonTypeCustom];b.tag=yes?1:0;NSString *label=yes?self.yesText:self.noText;[b setTitle:label forState:UIControlStateNormal];b.accessibilityLabel=label;[b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];b.backgroundColor=[UIColor colorWithRed:.05 green:.23 blue:.29 alpha:1];b.layer.borderColor=[UIColor colorWithRed:.45 green:.8 blue:.83 alpha:1].CGColor;b.layer.borderWidth=1.;[b addTarget:self action:@selector(answer:) forControlEvents:UIControlEventTouchUpInside];[_content addSubview:b];return b;
}
- (void)viewDidLayoutSubviews {
 [super viewDidLayoutSubviews];auto canvas=woh_ios::gameCanvas(self.view.bounds.size.width,self.view.bounds.size.height);CGFloat k=canvas.w/1920.;auto rect=[&](woh_ios::CanvasRect r){return CGRectMake(canvas.x+r.x*k,canvas.y+r.y*k,r.w*k,r.h*k);};
 if(_historyPreviewFrame){_historyPreviewFrame.frame=CGRectMake(canvas.x+800*k,canvas.y+100*k,320*k,216*k);_historyPreviewImage.frame=CGRectMake(36*k,38*k,248*k,140*k);}
 _panel.frame=rect(woh_ios::historyDialogFrame());_messageLabel.frame=rect(woh_ios::historyDialogTextRect());_messageLabel.font=WOHTextFont(self.textLanguage,MAX(10.,32*k),NO);_yesButton.frame=rect(woh_ios::historyDialogButtonRect(true));_noButton.frame=rect(woh_ios::historyDialogButtonRect(false));_yesButton.titleLabel.font=_noButton.titleLabel.font=WOHTextFont(self.textLanguage,MAX(10.,30*k),NO);
}
- (void)viewDidAppear:(BOOL)animated {
 [super viewDidAppear:animated];_appeared=YES;[self beginConfirmEntrance];
 if(!_entered){__weak WOHGameConfirmController *weakSelf=self;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(1.*NSEC_PER_SEC)),dispatch_get_main_queue(),^{WOHGameConfirmController *s=weakSelf;if(s&&!s->_entered){s->_pendingArt=0;[s beginConfirmEntrance];}});}
}
- (void)confirmArtFinished {if(_pendingArt)--_pendingArt;[self beginConfirmEntrance];}
- (void)beginConfirmEntrance {
 if(_entered||!_appeared||_pendingArt)return;_entered=YES;
 [UIView animateWithDuration:(UIAccessibilityIsReduceMotionEnabled()?0.:woh_ios::gameDialogFadeSeconds()) delay:0 options:UIViewAnimationOptionCurveLinear animations:^{self->_content.alpha=1;} completion:^(__unused BOOL done){if(!self->_answered){self->_ready=YES;self->_yesButton.enabled=self->_noButton.enabled=YES;}}];
}
- (void)answer:(UIButton *)sender {
 if(_answered||!_ready)return;_answered=YES;_ready=NO;_yesButton.enabled=_noButton.enabled=NO;BOOL yes=sender.tag==1;WOHPostSystemSound(self.view,yes?woh_ios::SystemSound::Confirm:woh_ios::SystemSound::Cancel);void (^completion)(BOOL)=[self.onAnswer copy];self.onAnswer=nil;
 [UIView animateWithDuration:(UIAccessibilityIsReduceMotionEnabled()?0.:woh_ios::gameDialogFadeSeconds()) delay:0 options:UIViewAnimationOptionCurveLinear animations:^{self->_content.alpha=0;} completion:^(__unused BOOL done){[self dismissViewControllerAnimated:NO completion:^{if(completion)completion(yes);}];}];
}
- (void)confirmBack:(UITapGestureRecognizer *)gesture {if(gesture.state==UIGestureRecognizerStateRecognized)[self accessibilityPerformEscape];}
- (BOOL)accessibilityPerformEscape {if(!_ready||_answered||!self.view.window)return NO;[self answer:_noButton];return YES;}
@end
// Shared original-art modal. One tap answers on iOS; opening/closing retain the touch shield.
static void WOHPresentGameConfirmWithThumbnail(UIViewController *owner, WOHOriginalArtLoader loader, NSString *lang, NSString *key, NSString *fallback, BOOL defaultNo, UIImage *thumbnail, void (^answer)(BOOL)) {
 if(!owner||owner.presentedViewController||!owner.view.window){if(answer)answer(NO);return;}
 WOHGameConfirmController *dialog=[WOHGameConfirmController new];dialog.modalPresentationStyle=UIModalPresentationOverFullScreen;dialog.modalInPresentation=YES;dialog.artLoader=loader;dialog.defaultNo=defaultNo;dialog.textLanguage=lang;dialog.historyThumbnail=thumbnail;
 dialog.message=WOHGameMessage(key,lang,fallback);
 dialog.yesText=@{@"zh-Hans":@"是",@"zh-Hant":@"是",@"ja":@"はい",@"en":@"Yes"}[lang]?:@"Yes";dialog.noText=@{@"zh-Hans":@"否",@"zh-Hant":@"否",@"ja":@"いいえ",@"en":@"No"}[lang]?:@"No";
 dialog.onAnswer=answer;[owner presentViewController:dialog animated:NO completion:nil];
}
static void WOHPresentGameConfirm(UIViewController *owner, WOHOriginalArtLoader loader, NSString *lang, NSString *key, NSString *fallback, BOOL defaultNo, void (^answer)(BOOL)) {WOHPresentGameConfirmWithThumbnail(owner,loader,lang,key,fallback,defaultNo,nil,answer);}
static NSString *WOHHistoryCaptureKey(NSDictionary *state,NSString *captureId){if(![captureId isKindOfClass:NSString.class]||!captureId.length||[captureId isEqual:@"0"])return nil;return [NSString stringWithFormat:@"%@/%@/%@",state[@"runtimeEpoch"],state[@"language"],captureId];}
static NSString *WOHConfirmFallback(NSString *lang, NSArray<NSString *> *texts){NSUInteger i=[@[@"zh-Hans",@"zh-Hant",@"ja",@"en"] indexOfObject:lang?:@""];return texts[i<4?i:0];}
// TextKit remains responsible for scroll/link hit-testing. The background of each
// group uses a single verified PC atlas cell, not the three-state strip.
@interface WOHHistoryLayoutManager : NSLayoutManager
@property(nonatomic,strong) UIImage *groupFrame;
@property(nonatomic,copy) NSArray<NSValue *> *groupRanges;
@end
@implementation WOHHistoryLayoutManager
- (void)drawBackgroundForGlyphRange:(NSRange)glyphsToShow atPoint:(CGPoint)origin {
 if(self.groupFrame&&self.textContainers.count){NSTextContainer *container=self.textContainers.firstObject;NSRange visibleChars=[self characterRangeForGlyphRange:glyphsToShow actualGlyphRange:NULL];
  for(NSValue *entry in self.groupRanges){NSRange chars=entry.rangeValue;if(!chars.length||NSMaxRange(chars)>self.textStorage.length||!NSIntersectionRange(chars,visibleChars).length)continue;NSRange glyphs=[self glyphRangeForCharacterRange:chars actualCharacterRange:NULL];if(!NSIntersectionRange(glyphs,glyphsToShow).length)continue;
   CGRect bounds=[self boundingRectForGlyphRange:glyphs inTextContainer:container];if(CGRectIsEmpty(bounds)||!std::isfinite(bounds.size.height))continue;
   CGRect frame=CGRectMake(origin.x-12,origin.y+CGRectGetMinY(bounds),container.size.width+24,MAX(1,CGRectGetHeight(bounds)));
   [self.groupFrame drawInRect:frame];
  }
 }
 [super drawBackgroundForGlyphRange:glyphsToShow atPoint:origin];
}
@end
@interface WOHHistoryInk : UIView
@property(nonatomic,strong) NSLayoutManager *layout;
@property(nonatomic) CGFloat scrollY;
@property(nonatomic) BOOL gpuComposited;
- (void)drawViewport:(CGRect)rect;
@end
@implementation WOHHistoryInk
- (void)setGpuComposited:(BOOL)gpuComposited {if(_gpuComposited==gpuComposited)return;_gpuComposited=gpuComposited;[self setNeedsDisplay];}
- (void)drawRect:(CGRect)rect {if(!_gpuComposited)[self drawViewport:rect];}
- (void)drawViewport:(CGRect)rect {NSLayoutManager *lm=self.layout;if(!lm.textContainers.count)return;NSTextContainer *tc=lm.textContainers.firstObject;CGFloat y=self.scrollY;NSRange glyphs=[lm glyphRangeForBoundingRect:CGRectOffset(rect,-24,y-16) inTextContainer:tc];[lm drawBackgroundForGlyphRange:glyphs atPoint:CGPointMake(24,16-y)];[lm drawGlyphsForGlyphRange:glyphs atPoint:CGPointMake(24,16-y)];}
@end
@interface WOHHistoryCanvas : UIScrollView
@property(nonatomic,copy) NSAttributedString *attributedText;
@property(nonatomic,readonly) NSTextStorage *textStorage;
@property(nonatomic,copy) void (^onLink)(NSURL *url);
@property(nonatomic,copy) void (^onViewport)(UIImage *image);
- (void)setGPUComposited:(BOOL)composited;
- (instancetype)initWithLayout:(NSLayoutManager *)layout storage:(NSTextStorage *)storage;
- (void)scrollRangeToVisible:(NSRange)range;
- (void)refreshInk;
- (void)setScrollbarAtlas:(UIImage *)image;
@end
@implementation WOHHistoryCanvas {WOHHistoryInk *_ink;NSLayoutManager *_layout;NSTextStorage *_storage;NSTextContainer *_container;CGFloat _lastWidth;CGRect _lastViewport;BOOL _viewportDirty;UIView *_scrollRail;UIImageView *_railArt,*_knobArt;}
- (instancetype)initWithLayout:(NSLayoutManager *)layout storage:(NSTextStorage *)storage {if((self=[super initWithFrame:CGRectZero])){_layout=layout;_storage=storage;_container=layout.textContainers.firstObject;_ink=[WOHHistoryInk new];_ink.layout=layout;_ink.opaque=NO;_ink.backgroundColor=UIColor.clearColor;[_ink addGestureRecognizer:[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(linkTap:)]];[self addSubview:_ink];self.backgroundColor=UIColor.clearColor;self.showsVerticalScrollIndicator=NO;self.alwaysBounceVertical=YES;self.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;
 _scrollRail=[UIView new];_scrollRail.backgroundColor=UIColor.clearColor;_scrollRail.hidden=YES;[self addSubview:_scrollRail];
 _railArt=[UIImageView new];_knobArt=[UIImageView new];_railArt.userInteractionEnabled=NO;_knobArt.userInteractionEnabled=NO;[_scrollRail addSubview:_railArt];[_scrollRail addSubview:_knobArt];
 UIPanGestureRecognizer *drag=[[UIPanGestureRecognizer alloc]initWithTarget:self action:@selector(scrollRailGesture:)];[_scrollRail addGestureRecognizer:drag];[self.panGestureRecognizer requireGestureRecognizerToFail:drag];
 UITapGestureRecognizer *tap=[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(scrollRailGesture:)];[_scrollRail addGestureRecognizer:tap];[tap requireGestureRecognizerToFail:drag];}return self;}
- (NSTextStorage *)textStorage{return _storage;}
- (NSAttributedString *)attributedText{return [_storage copy];}
- (void)setAttributedText:(NSAttributedString *)value {NSMutableAttributedString *copy=[value mutableCopy];[copy enumerateAttribute:NSLinkAttributeName inRange:NSMakeRange(0,copy.length) options:0 usingBlock:^(id link,NSRange range,BOOL *stop){if(link){[copy addAttribute:NSForegroundColorAttributeName value:[UIColor colorWithRed:.60 green:.90 blue:1 alpha:1] range:range];}}];[_storage setAttributedString:copy];[self refreshInk];}
- (void)layoutSubviews {[super layoutSubviews];if(fabs(_lastWidth-self.bounds.size.width)>.1){_lastWidth=self.bounds.size.width;[self refreshInk];}else [self updateViewport];}
- (void)refreshInk {_viewportDirty=YES;CGFloat width=MAX(1,self.bounds.size.width);_container.size=CGSizeMake(MAX(1,width-48-woh_ios::historyRailReserve*width/woh_ios::historyContentRect().w),CGFLOAT_MAX);[_layout ensureLayoutForTextContainer:_container];CGFloat height=MAX(self.bounds.size.height,CGRectGetMaxY([_layout usedRectForTextContainer:_container])+32);self.contentSize=CGSizeMake(width,height);[self updateViewport];}
- (void)setGPUComposited:(BOOL)composited {_ink.gpuComposited=composited;}
- (void)setHidden:(BOOL)hidden {BOOL changed=hidden!=self.hidden;[super setHidden:hidden];if(changed&&!hidden){_viewportDirty=YES;[self setNeedsLayout];}}
- (void)setScrollbarAtlas:(UIImage *)image {
 _railArt.image=nil;_knobArt.image=nil;_scrollRail.hidden=YES;
 if(image&&image.CGImage&&woh_ios::atlasSize(image.size.width,image.size.height,128,1024)){
   for(bool knob:{false,true}){auto r=knob?woh_ios::historyKnobCrop():woh_ios::historyRailCrop();CGImageRef cg=CGImageCreateWithImageInRect(image.CGImage,CGRectMake(r.x,r.y,r.w,r.h));if(cg){UIImage *part=[UIImage imageWithCGImage:cg scale:1 orientation:UIImageOrientationUp];CGImageRelease(cg);if(knob)_knobArt.image=part;else _railArt.image=part;}}
 }
 [self updateViewport];
}
- (void)scrollRailGesture:(UIGestureRecognizer *)gesture {
 if(gesture.state!=UIGestureRecognizerStateBegan&&gesture.state!=UIGestureRecognizerStateChanged&&gesture.state!=UIGestureRecognizerStateEnded)return;
 auto r=woh_ios::historyRailRect();CGFloat h=_scrollRail.bounds.size.height;if(h<=0)return;CGFloat y=[gesture locationInView:_scrollRail].y*r.h/h+r.y;
 double p=woh_ios::historyDragProgress(y);CGFloat maxOffset=MAX(0,self.contentSize.height-self.bounds.size.height);[self setContentOffset:CGPointMake(0,p*maxOffset) animated:NO];
}
- (void)updateScrollbar {
 auto design=woh_ios::historyContentRect(),r=woh_ios::historyRailRect();CGFloat sx=self.bounds.size.width/design.w,sy=self.bounds.size.height/design.h;
 _scrollRail.hidden=!_railArt.image||!_knobArt.image||sx<=0||sy<=0;
 if(_scrollRail.hidden)return;
 // 62 design pixels reserved for the track and touch area. It stays fixed while content scrolls.
 _scrollRail.frame=CGRectMake(r.x*sx,self.contentOffset.y+r.y*sy,(design.w-r.x)*sx,r.h*sy);
 _railArt.frame=CGRectMake(0,0,r.w*sx,r.h*sy);
 auto k=woh_ios::historyKnobRect(woh_ios::historyScrollProgress(self.contentOffset.y,self.contentSize.height,self.bounds.size.height));
 _knobArt.frame=CGRectMake((k.x-r.x)*sx,(k.y-r.y)*sy,k.w*sx,k.h*sy);
}
- (void)updateViewport {[self updateScrollbar];CGRect frame=CGRectMake(0,self.contentOffset.y,self.bounds.size.width,self.bounds.size.height);if(!CGRectEqualToRect(_ink.frame,frame))_ink.frame=frame;_ink.scrollY=self.contentOffset.y;[_ink setNeedsDisplay];
 if(!self.onViewport||self.hidden||!self.window||frame.size.width<=0||frame.size.height<=0)return;
 if(!_viewportDirty&&CGRectEqualToRect(frame,_lastViewport))return;_lastViewport=frame;_viewportDirty=NO;
 // Only the visible scroll region, never the complete backlog. Keep the UIKit
 // hit-test view in place even when Metal composites its rasterized ink.
 UIGraphicsImageRendererFormat *format=[UIGraphicsImageRendererFormat defaultFormat];format.opaque=NO;
 auto design=woh_ios::historyContentRect();format.scale=MIN(self.window.screen.scale,MIN(design.w/frame.size.width,design.h/frame.size.height));
 UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc]initWithSize:frame.size format:format];
 UIImage *image=[renderer imageWithActions:^(UIGraphicsImageRendererContext *context){[_ink drawViewport:CGRectMake(0,0,frame.size.width,frame.size.height)];}];
 self.onViewport(image);
}
- (void)scrollRangeToVisible:(NSRange)range {if(!range.length||NSMaxRange(range)>_storage.length)return;NSRange glyphs=[_layout glyphRangeForCharacterRange:range actualCharacterRange:NULL];CGRect b=[_layout boundingRectForGlyphRange:glyphs inTextContainer:_container];[self scrollRectToVisible:CGRectOffset(b,24,16) animated:NO];}
- (void)linkTap:(UITapGestureRecognizer *)tap {CGPoint p=[tap locationInView:_ink];p.x-=24;p.y+=_ink.scrollY-16;if(p.x<0||p.y<0||!_layout.numberOfGlyphs)return;NSUInteger glyph=[_layout glyphIndexForPoint:p inTextContainer:_container fractionOfDistanceThroughGlyph:NULL];if(glyph>=_layout.numberOfGlyphs)return;CGRect rect=[_layout boundingRectForGlyphRange:NSMakeRange(glyph,1) inTextContainer:_container];if(!CGRectContainsPoint(CGRectInset(rect,-2,-2),p))return;NSUInteger ch=[_layout characterIndexForGlyphAtIndex:glyph];if(ch>=_storage.length)return;id link=[_storage attribute:NSLinkAttributeName atIndex:ch effectiveRange:NULL];if([link isKindOfClass:NSURL.class]&&self.onLink)self.onLink(link);}
@end
// The Runtime's input-region transaction needs an actual iOS touch surface.
@interface WOHInputRegionView : UIView
@property(nonatomic,copy) void (^onPointer)(NSInteger phase,CGPoint point);
@end
@implementation WOHInputRegionView
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {if(self.onPointer)self.onPointer(event.allTouches.count==1?0:2,[touches.anyObject locationInView:self]);}
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {if(self.onPointer)self.onPointer(1,[touches.anyObject locationInView:self]);}
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {if(self.onPointer)self.onPointer(2,CGPointZero);}
@end
static NSDictionary *WOHInputModel(NSDictionary *state){id v=state[@"inputRegion"];return [v isKindOfClass:NSDictionary.class]?v:@{};}
static BOOL WOHInputCaptures(NSDictionary *state){NSDictionary *r=WOHInputModel(state);return woh_ios::inputCaptures([r[@"active"] boolValue],[r[@"enabled"] boolValue],[r[@"readyPending"] boolValue]);}
static double WOHProcessCPUSeconds(){struct rusage usage={};if(getrusage(RUSAGE_SELF,&usage)!=0)return -1;return usage.ru_utime.tv_sec+usage.ru_utime.tv_usec/1e6+usage.ru_stime.tv_sec+usage.ru_stime.tv_usec/1e6;}
static double WOHPhysicalMemoryMiB(){task_vm_info_data_t info={};mach_msg_type_number_t count=TASK_VM_INFO_COUNT;if(task_info(mach_task_self(),TASK_VM_INFO,(task_info_t)&info,&count)!=KERN_SUCCESS)return -1;return info.phys_footprint/1048576.;}
@interface LabController : UIViewController <UIDocumentPickerDelegate,UIGestureRecognizerDelegate>
- (BOOL)beginExtraCurtainFrom:(woh_ios::ExtraScreen)from to:(woh_ios::ExtraScreen)to swap:(void (^)(void))swap;
@end
@implementation LabController {
    RuntimeSession *_runtime;
    UITextView *_output;
    UISegmentedControl *_language;
    NSArray<UIButton *> *_controls;
    BOOL _importing;
    BOOL _firstAppearance;
    SceneView *_scene;
    MediaSession *_media;
    UIView *_stage;
    NSDictionary *_state;
    CADisplayLink *_clock;
    CFTimeInterval _nextTick;
    BOOL _suspended;
    UIView *_choiceOverlay;
    WOHGameOverlay *_choicePanel;
    NSArray *_textChoices; NSInteger _textChoicePage;
    PCChoiceView *_pcChoice;
    NSString *_choiceRevision;
    BOOL _choiceSending;
    woh_ios::InactiveCleanup _choiceCleanup,_historyCleanup;
    NSUInteger _uiUpdates,_choiceCleanSkips,_historyCleanSkips;
    double _uiTotalMs,_uiPeakMs;
    woh_ios::FrontendTiming _uiStages[6],_uiDuration;
    NSString *_uiPeakSnapshot;
    UIButton *_saveButton,*_autoButton,*_skipButton;
    UIView *_chrome;
    UIButton *_toolsTranslation,*_toolsBitmap;
    UIView *_toolsOverlay,*_toolsDrawer;
    UILongPressGestureRecognizer *_toolsLongPress;
    UILabel *_perfHUD; BOOL _perfEnabled; double _hudX,_hudY,_drawerX,_drawerY,_perfTime,_perfCPU; double _perfRuntimeSeconds,_perfRuntimeMax; NSUInteger _perfRuntimeCalls; double _perfSessionPeak; NSString *_perfPeakCommand;
    WOHInputRegionView *_inputSurface; UIProgressView *_inputProgress; NSString *_inputHeldIdentity,*_inputAckKey;
    NSString *_lastBlockedAdvance; BOOL _mouseNeedsRefresh,_inputAckGateOpen;
    UIControl *_toolsShield;
    UISegmentedControl *_toolsLanguage,*_toolsResolution; UISlider *_toolsWarmCacheSlider,*_toolsWarmImageSlider; UILabel *_toolsWarmCacheValueLabel,*_toolsWarmImageLabel; NSInteger _renderPreset;
    BOOL _toolsClosing;
    UIView *_mouseSurface; CAShapeLayer *_mouseArrow;
    UITapGestureRecognizer *_mouseTap; UIPanGestureRecognizer *_mousePan;
    __weak UIView *_mouseHovered;
    woh_ios::VirtualMouse _virtualMouse; BOOL _mouseMode;
    WOHHistoryCanvas *_historyView; UIView *_historyGroup;
    NSString *_historyRevision,*_historyReplayPair,*_historyArtLanguage;
    NSMutableDictionary<NSString *,NSString *> *_historyActions;
    BOOL _rewinding;
    NSMutableArray<NSArray<NSString *> *> *_deferredMediaEvents;
    UIButton *_historyButton;
    ExtraPanel *_extraPanel;
    UIButton *_extraButton;
    NSDictionary<NSString *,NSNumber *> *_settings;
    BOOL _settingsOpen;
    WOHGameOverlay *_gameMenu,*_historyBackdrop;
    __weak WOHGameOverlay *_closingGameMenu;
    UIImage *_historyVoiceIcon,*_historyVoiceActiveIcon,*_historyJumpIcon;
    WOHHistoryLayoutManager *_historyLayout;
    NSTextStorage *_historyStorage;
    BOOL _menuPaused,_fontPicking,_translationPicking,_returnExtra;
    UIView *_extraCurtain;
    CADisplayLink *_extraCurtainLink;
    CFTimeInterval _extraCurtainStart;
    NSInteger _extraCurtainPhase;
    woh_ios::ExtraScreen _extraCurtainFrom,_extraCurtainTo;
    void (^_extraCurtainSwap)(void);
    NSString *_fontLanguage;
    NSOperationQueue *_savePreviewQueue;
    UIView *_readingOverlay,*_readingClip,*_readingBar;
    UIImageView *_readingWindow;
    NSArray<UIButton *> *_readingButtons;
    BOOL _readingHold,_readingClosing,_readingReady;
    woh_ios::RewindHold _rewindHold;
    NSUInteger _readingArtToken;
    CFTimeInterval _lastQuickSave;
    NSCache<NSString *,UIImage *> *_historyCaptures;
    NSString *_lastHistoryCapture;
}
- (NSString *)language {auto code=woh_ios::frontendLanguages[woh_ios::normalizedLanguageIndex(_language.selectedSegmentIndex)];return [NSString stringWithUTF8String:code.data()];}
- (UIButton *)button:(NSString *)title action:(SEL)sel {
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];[b setTitle:title forState:UIControlStateNormal];b.titleLabel.font=[UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];[b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];b.backgroundColor=[UIColor colorWithWhite:.12 alpha:.72];b.layer.cornerRadius=6;[b addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];return b;
}
- (void)viewDidLoad {
    [super viewDidLoad];_historyCaptures=[NSCache new];_historyCaptures.countLimit=24;_historyCaptures.totalCostLimit=6*1024*1024;self.view.backgroundColor=UIColor.blackColor;_runtime=[RuntimeSession new];_media=[MediaSession new];[NSNotificationCenter.defaultCenter addObserver:self selector:@selector(systemSoundInput:) name:@"woh.systemSound.input" object:nil];_settings=WOHLoadSettings();WOHRestoreFonts();[_media setVolumeSettings:_settings];
    UILabel *header=[UILabel new];header.text=@"魔法使之夜 · iOS 18";header.font=[UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];header.textColor=UIColor.whiteColor;
    _language=[[UISegmentedControl alloc] initWithItems:@[@"简中",@"繁中",@"日文",@"English"]];_language.selectedSegmentIndex=WOHStoredLanguageIndex();[_language addTarget:self action:@selector(changeLanguage) forControlEvents:UIControlEventValueChanged];
    UIButton *import=[self button:@"导入" action:@selector(pick)];
    UIButton *open=[self button:@"打开" action:@selector(openRuntime)];
    UIButton *start=[self button:@"开始" action:@selector(start)];
    UIButton *advance=[self button:@"下一句" action:@selector(advance)];
    _saveButton=[self button:@"保存" action:@selector(saveSlot)];
    UIButton *load=[self button:@"读档" action:@selector(loadSlot)];
    _autoButton=[self button:@"自动" action:@selector(toggleAuto)];
    _skipButton=[self button:@"快进" action:@selector(toggleSkip)];
    UIButton *hide=[self button:@"隐藏" action:@selector(hideText)];
    _historyButton=[self button:@"历史" action:@selector(toggleHistory)];
    UIButton *title=[self button:@"标题" action:@selector(returnTitle)];
    _extraButton=[self button:@"鉴赏" action:@selector(showExtraMenu)];_extraButton.enabled=NO;
    UIButton *settings=[self button:@"设置" action:@selector(showSettings)];
    _controls=@[settings,import,open,start,advance,_extraButton,_saveButton,load,_autoButton,_skipButton,hide,_historyButton,title];
    UIStackView *row1=[[UIStackView alloc] initWithArrangedSubviews:@[import,open]];row1.axis=UILayoutConstraintAxisHorizontal;row1.distribution=UIStackViewDistributionFillEqually;row1.spacing=5;
    _stage=[UIView new];_stage.translatesAutoresizingMaskIntoConstraints=NO;_stage.backgroundColor=UIColor.blackColor;_stage.hidden=YES;
    _scene=[[SceneView alloc] initWithFrame:CGRectZero];_scene.translatesAutoresizingMaskIntoConstraints=NO;NSUserDefaults *renderPrefs=NSUserDefaults.standardUserDefaults;_renderPreset=[renderPrefs objectForKey:@"woh.renderPreset"]?[renderPrefs integerForKey:@"woh.renderPreset"]:0;[_scene setRenderPreset:_renderPreset];[_scene setAnimationRenderPreset:[renderPrefs objectForKey:@"woh.animationRenderPreset"]?[renderPrefs integerForKey:@"woh.animationRenderPreset"]:2];[_stage addSubview:_scene];
    UIView *movie=_media.movieView;movie.translatesAutoresizingMaskIntoConstraints=NO;[_stage addSubview:movie];
    _choiceOverlay=[UIView new];_choiceOverlay.translatesAutoresizingMaskIntoConstraints=NO;_choiceOverlay.backgroundColor=UIColor.clearColor;_choiceOverlay.hidden=YES;[_stage addSubview:_choiceOverlay];
    _historyGroup=[UIView new];_historyGroup.backgroundColor=UIColor.clearColor;_historyGroup.hidden=YES;_historyGroup.layer.allowsGroupOpacity=YES;[_stage addSubview:_historyGroup];
    _historyBackdrop=[[WOHGameOverlay alloc]initWithFrame:CGRectZero];_historyBackdrop.metalScene=_scene;_historyBackdrop.heading=@"剧情回顾";_historyBackdrop.subtitle=@"BACKLOG · 历史语音／剧情回溯";_historyBackdrop.hidden=YES;_historyBackdrop.userInteractionEnabled=NO;[_historyGroup addSubview:_historyBackdrop];
    _historyStorage=[NSTextStorage new];_historyLayout=[WOHHistoryLayoutManager new];[_historyStorage addLayoutManager:_historyLayout];NSTextContainer *historyContainer=[[NSTextContainer alloc]initWithSize:CGSizeMake(1,CGFLOAT_MAX)];[_historyLayout addTextContainer:historyContainer];_historyView=[[WOHHistoryCanvas alloc]initWithLayout:_historyLayout storage:_historyStorage];_historyView.hidden=YES;[_historyGroup addSubview:_historyView];
    auto historyBack=woh_ios::historyBackRect();_historyBackdrop.items=@[WOHMenuItem(@"back",@"返回",CGRectMake(historyBack.x,historyBack.y,historyBack.w,historyBack.h),YES)];_historyBackdrop.userInteractionEnabled=YES;
    for(UIView *v in @[_scene,movie,_choiceOverlay])[NSLayoutConstraint activateConstraints:@[[v.topAnchor constraintEqualToAnchor:_stage.topAnchor],[v.bottomAnchor constraintEqualToAnchor:_stage.bottomAnchor],[v.leadingAnchor constraintEqualToAnchor:_stage.leadingAnchor],[v.trailingAnchor constraintEqualToAnchor:_stage.trailingAnchor]]];
    _choicePanel=[[WOHGameOverlay alloc]initWithFrame:CGRectZero];_choicePanel.metalScene=_scene;_choicePanel.translatesAutoresizingMaskIntoConstraints=NO;[_choiceOverlay addSubview:_choicePanel];[NSLayoutConstraint activateConstraints:@[[_choicePanel.topAnchor constraintEqualToAnchor:_choiceOverlay.topAnchor],[_choicePanel.bottomAnchor constraintEqualToAnchor:_choiceOverlay.bottomAnchor],[_choicePanel.leadingAnchor constraintEqualToAnchor:_choiceOverlay.leadingAnchor],[_choicePanel.trailingAnchor constraintEqualToAnchor:_choiceOverlay.trailingAnchor]]];
    __weak LabController *weakSelf=self;
    _historyView.onLink=^(NSURL *url){[weakSelf handleHistoryURL:url];};
    // Keep native TextKit ink and scrollbar in the same compositing group as the backdrop.
    _historyBackdrop.onHistoryVisibility=^(double alpha,BOOL ready){LabController *s=weakSelf;if(!s)return;s->_historyGroup.alpha=alpha;s->_historyView.userInteractionEnabled=ready;};
    _historyBackdrop.onHistoryGPU=^(BOOL ready){LabController *s=weakSelf;if(s)[s->_historyView setGPUComposited:ready];};_historyBackdrop.onSelect=^(NSString *key){if([key isEqual:@"back"])[weakSelf toggleHistory];};
    _pcChoice=[[PCChoiceView alloc] initWithFrame:CGRectZero];_pcChoice.translatesAutoresizingMaskIntoConstraints=NO;[_choiceOverlay addSubview:_pcChoice];
    [NSLayoutConstraint activateConstraints:@[[_pcChoice.topAnchor constraintEqualToAnchor:_choiceOverlay.topAnchor],[_pcChoice.bottomAnchor constraintEqualToAnchor:_choiceOverlay.bottomAnchor],[_pcChoice.leadingAnchor constraintEqualToAnchor:_choiceOverlay.leadingAnchor],[_pcChoice.trailingAnchor constraintEqualToAnchor:_choiceOverlay.trailingAnchor]]];
    _pcChoice.onSelect=^(NSInteger ordinal){LabController *s=weakSelf;if(s){[s->_media playSystemSound:0];[s selectChoiceOrdinal:ordinal];}};
    _inputSurface=[[WOHInputRegionView alloc]initWithFrame:CGRectZero];_inputSurface.backgroundColor=UIColor.clearColor;_inputSurface.multipleTouchEnabled=YES;_inputSurface.hidden=YES;_inputSurface.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;[_stage addSubview:_inputSurface];
    _inputSurface.onPointer=^(NSInteger phase,CGPoint point){[weakSelf inputPointerPhase:phase point:point];};
    _inputProgress=[[UIProgressView alloc]initWithProgressViewStyle:UIProgressViewStyleDefault];_inputProgress.userInteractionEnabled=NO;_inputProgress.hidden=YES;_inputProgress.progressTintColor=UIColor.systemBlueColor;[_stage addSubview:_inputProgress];
    _pcChoice.onError=^(NSString *message){LabController *s=weakSelf;if(s){s->_output.text=message;s->_output.hidden=NO;}};
    _media.onEvent=^(NSString *type,NSString *payload){[weakSelf receiveMediaEvent:type payload:payload];};
    _scene.onAction=^(NSString *type,NSString *payload){LabController *s=weakSelf;if(!s||s->_extraCurtain||s->_toolsOverlay||[s->_state[@"scene"] isEqual:@"history"])return;if([type isEqual:@"readingPanel"]){[s showReadingPanel];return;}if(([type isEqual:@"action"]||[type isEqual:@"advance"])&&(s->_suspended||s->_importing||s->_rewinding||s->_readingOverlay||s.presentedViewController||s->_gameMenu||s->_closingGameMenu||s->_settingsOpen))return;if([type isEqual:@"action"]&&[s->_state[@"scene"] isEqual:@"title"])[s->_media playSystemSound:0];if([type isEqual:@"action"]&&[payload isEqual:@"extra"])[weakSelf showExtraMenu];else if([type isEqual:@"action"]&&[payload isEqual:@"settings"])[weakSelf showSettings];else if([type isEqual:@"action"]&&[payload isEqual:@"load"])[weakSelf loadSlot];else if([type isEqual:@"action"]&&[payload isEqual:@"exit"])[weakSelf confirmExitGame];else [weakSelf send:type payload:payload];};
    _scene.onFrame=^(NSDictionary *state,NSString *issue){[weakSelf frame:state issue:issue];};
    _output=[UITextView new];_output.editable=NO;_output.font=[UIFont monospacedSystemFontOfSize:10 weight:UIFontWeightRegular];_output.textColor=UIColor.whiteColor;_output.backgroundColor=[UIColor colorWithWhite:0 alpha:.76];_output.layer.cornerRadius=6;_output.textContainerInset=UIEdgeInsetsMake(4,6,4,6);_output.hidden=YES;_output.translatesAutoresizingMaskIntoConstraints=NO;
    _chrome=[UIView new];_chrome.translatesAutoresizingMaskIntoConstraints=NO;_chrome.backgroundColor=[UIColor colorWithWhite:0 alpha:.58];
    UIStackView *top=[[UIStackView alloc] initWithArrangedSubviews:@[header,_language,row1]];top.axis=UILayoutConstraintAxisVertical;top.spacing=4;top.translatesAutoresizingMaskIntoConstraints=NO;top.layoutMargins=UIEdgeInsetsMake(4,8,6,8);top.layoutMarginsRelativeArrangement=YES;[_chrome addSubview:top];
    [self.view addSubview:_stage];[self.view addSubview:_chrome];
    _extraPanel=[[ExtraPanel alloc]initWithScene:_scene];_extraPanel.translatesAutoresizingMaskIntoConstraints=NO;_extraPanel.onAction=^(NSString *type,NSString *payload){LabController *s=weakSelf;if(!s)return;if([type isEqual:@"archivePlay"]&&[s->_state[@"scene"] isEqual:@"archive"]){if(s->_extraCurtain)return;NSString *epoch=[s->_state[@"runtimeEpoch"] copy];[s beginExtraCurtainFrom:woh_ios::ExtraScreen::Archive to:woh_ios::ExtraScreen::Gameplay swap:^{LabController *t=weakSelf;if(t&&[t->_state[@"scene"] isEqual:@"archive"]&&[t->_state[@"runtimeEpoch"] isEqual:epoch])[t send:type payload:payload];}];return;}[s send:type payload:payload];if([type isEqual:@"modalAction"]&&[payload hasSuffix:@" save"]&&[s->_state[@"scene"] isEqual:@"teatime"]&&[s->_state[@"modal"][@"phase"] isEqual:@"saving"]){if([s->_state[@"canSave"] boolValue])[s saveSlot];if(!s->_gameMenu){NSDictionary *m=s->_state[@"modal"];[s send:@"modalAction" payload:[NSString stringWithFormat:@"%@ %@ save-return",m[@"id"],m[@"revision"]]];}}};_extraPanel.onSave=^{[weakSelf saveSlot];};_extraPanel.onExitToExtra=^BOOL(void (^swap)(void)){LabController *s=weakSelf;if(!s||!s->_returnExtra||s->_extraCurtain)return NO;NSString *scene=s->_state[@"scene"];if(![@[@"archive",@"music",@"gallery"] containsObject:scene?:@""])return NO;return [s beginExtraCurtainFrom:[scene isEqual:@"archive"]?woh_ios::ExtraScreen::Archive:[scene isEqual:@"gallery"]?woh_ios::ExtraScreen::Gallery:woh_ios::ExtraScreen::Music to:woh_ios::ExtraScreen::Title swap:swap];};[self.view addSubview:_extraPanel];[self.view addSubview:_output];
    [NSLayoutConstraint activateConstraints:@[[_extraPanel.topAnchor constraintEqualToAnchor:_stage.topAnchor],[_extraPanel.bottomAnchor constraintEqualToAnchor:_stage.bottomAnchor],[_extraPanel.leadingAnchor constraintEqualToAnchor:_stage.leadingAnchor],[_extraPanel.trailingAnchor constraintEqualToAnchor:_stage.trailingAnchor]]];
    UILayoutGuide *safe=self.view.safeAreaLayoutGuide;[NSLayoutConstraint activateConstraints:@[[ _stage.topAnchor constraintEqualToAnchor:self.view.topAnchor],[ _stage.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],[ _stage.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[ _stage.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],[_chrome.topAnchor constraintEqualToAnchor:safe.topAnchor constant:2],[_chrome.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:4],[_chrome.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-4],[top.topAnchor constraintEqualToAnchor:_chrome.topAnchor],[top.bottomAnchor constraintEqualToAnchor:_chrome.bottomAnchor],[top.leadingAnchor constraintEqualToAnchor:_chrome.leadingAnchor],[top.trailingAnchor constraintEqualToAnchor:_chrome.trailingAnchor],[_output.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:8],[_output.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-8],[_output.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-4],[_output.heightAnchor constraintEqualToConstant:72]]];
    UITapGestureRecognizer *menuTap=[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(menuGesture:)];menuTap.numberOfTouchesRequired=2;menuTap.cancelsTouchesInView=YES;menuTap.delaysTouchesEnded=YES;[self.view addGestureRecognizer:menuTap];[_extraPanel prioritizeBackGesture:menuTap];for(UIView *v in @[_scene,movie])for(UIGestureRecognizer *g in v.gestureRecognizers)if([g isKindOfClass:UITapGestureRecognizer.class])[g requireGestureRecognizerToFail:menuTap];
    // Long press on the game surface only; never intercept native controls or story input regions.
    _toolsLongPress=[[UILongPressGestureRecognizer alloc]initWithTarget:self action:@selector(toolsGesture:)];_toolsLongPress.numberOfTouchesRequired=1;_toolsLongPress.minimumPressDuration=woh_ios::toolsLongPressSeconds;_toolsLongPress.allowableMovement=woh_ios::toolsLongPressMovement;_toolsLongPress.cancelsTouchesInView=YES;_toolsLongPress.delaysTouchesEnded=YES;_toolsLongPress.delegate=self;[self.view addGestureRecognizer:_toolsLongPress];
    for(UIGestureRecognizer *g in _scene.gestureRecognizers)if([g isKindOfClass:UITapGestureRecognizer.class])[g requireGestureRecognizerToFail:_toolsLongPress];
    NSUserDefaults *prefs=NSUserDefaults.standardUserDefaults;_drawerX=[prefs objectForKey:@"woh.toolsDrawerX"]?[prefs doubleForKey:@"woh.toolsDrawerX"]:1.;_drawerY=[prefs objectForKey:@"woh.toolsDrawerY"]?[prefs doubleForKey:@"woh.toolsDrawerY"]:.5;
    _perfEnabled=[prefs boolForKey:@"woh.performanceHUD"];_hudX=[prefs objectForKey:@"woh.performanceX"]?[prefs doubleForKey:@"woh.performanceX"]:0;_hudY=[prefs objectForKey:@"woh.performanceY"]?[prefs doubleForKey:@"woh.performanceY"]:0;
    _perfHUD=[UILabel new];_perfHUD.numberOfLines=8;_perfHUD.font=[UIFont monospacedDigitSystemFontOfSize:11 weight:UIFontWeightMedium];_perfHUD.textColor=UIColor.whiteColor;_perfHUD.textAlignment=NSTextAlignmentCenter;_perfHUD.backgroundColor=[UIColor colorWithWhite:.05 alpha:.76];_perfHUD.layer.cornerRadius=8;_perfHUD.clipsToBounds=YES;_perfHUD.userInteractionEnabled=YES;_perfHUD.hidden=YES;_perfHUD.text=@"性能监控\n采样中…";_perfHUD.accessibilityLabel=@"性能监控，可拖动";[self.view addSubview:_perfHUD];
    UIPanGestureRecognizer *hudDrag=[[UIPanGestureRecognizer alloc]initWithTarget:self action:@selector(dragPerformanceHUD:)];hudDrag.maximumNumberOfTouches=1;[_perfHUD addGestureRecognizer:hudDrag];
    _mouseMode=[NSUserDefaults.standardUserDefaults boolForKey:@"woh.virtualMouse"];
    _mouseSurface=[[UIView alloc]initWithFrame:self.view.bounds];_mouseSurface.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;_mouseSurface.backgroundColor=UIColor.clearColor;_mouseSurface.hidden=YES;_mouseSurface.isAccessibilityElement=NO;
    _mouseArrow=[CAShapeLayer layer];_mouseArrow.bounds=CGRectMake(0,0,woh_ios::mouseArrowExtent,woh_ios::mouseArrowExtent);_mouseArrow.anchorPoint=CGPointZero;UIBezierPath *arrow=[UIBezierPath bezierPath];BOOL first=YES;for(auto p:woh_ios::mouseArrowOutline){if(first){[arrow moveToPoint:CGPointMake(p.x,p.y)];first=NO;}else [arrow addLineToPoint:CGPointMake(p.x,p.y)];}[arrow closePath];_mouseArrow.path=arrow.CGPath;_mouseArrow.fillColor=UIColor.whiteColor.CGColor;_mouseArrow.strokeColor=UIColor.blackColor.CGColor;_mouseArrow.lineWidth=1.5;_mouseArrow.lineJoin=kCALineJoinRound;[_mouseSurface.layer addSublayer:_mouseArrow];
    _mousePan=[[UIPanGestureRecognizer alloc]initWithTarget:self action:@selector(mousePan:)];_mousePan.minimumNumberOfTouches=1;_mousePan.maximumNumberOfTouches=1;[_mouseSurface addGestureRecognizer:_mousePan];
    _mouseTap=[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(mouseTap:)];_mouseTap.numberOfTouchesRequired=1;[_mouseTap requireGestureRecognizerToFail:_mousePan];[_mouseTap requireGestureRecognizerToFail:menuTap];[_mouseTap requireGestureRecognizerToFail:_toolsLongPress];[_mouseSurface addGestureRecognizer:_mouseTap];UISwipeGestureRecognizer *mouseHistory=[[UISwipeGestureRecognizer alloc]initWithTarget:self action:@selector(historySwipe:)];mouseHistory.direction=UISwipeGestureRecognizerDirectionUp;mouseHistory.numberOfTouchesRequired=2;[_mouseSurface addGestureRecognizer:mouseHistory];[self.view addSubview:_mouseSurface];
    UISwipeGestureRecognizer *historySwipe=[[UISwipeGestureRecognizer alloc]initWithTarget:self action:@selector(historySwipe:)];historySwipe.direction=UISwipeGestureRecognizerDirectionUp;historySwipe.cancelsTouchesInView=NO;[_scene addGestureRecognizer:historySwipe];
}
- (void)viewDidLayoutSubviews {[super viewDidLayoutSubviews];auto r=woh_ios::gameCanvas(_stage.bounds.size.width,_stage.bounds.size.height);CGFloat k=r.w/1920.;_historyGroup.frame=_stage.bounds;_historyBackdrop.frame=_historyGroup.bounds;auto h=woh_ios::historyContentRect();_historyView.frame=CGRectMake(r.x+h.x*k,r.y+h.y*k,h.w*k,h.h*k);[self layoutReadingPanel];[self layoutToolsDrawer];[self layoutInputSurface];[self layoutPerformanceHUD];_mouseNeedsRefresh=YES;}
- (BOOL)prefersHomeIndicatorAutoHidden {return YES;}
- (void)systemSoundInput:(NSNotification *)note {UIView *source=[note.object isKindOfClass:UIView.class]?note.object:nil;if(!source.window||source.window!=self.view.window||!_state||_suspended||_importing||_rewinding||_toolsOverlay||_extraCurtain)return;[_media playSystemSound:[note.userInfo[@"id"] integerValue]];}
- (void)menuGesture:(UITapGestureRecognizer *)gesture {if(gesture.state==UIGestureRecognizerStateRecognized&&_rewindHold.active()){[self closeReadingPanel];return;}if(gesture.state!=UIGestureRecognizerStateRecognized||_suspended||_extraCurtain||!_state||_importing||_rewinding||self.presentedViewController)return;if(_toolsOverlay){[self closeToolsDrawer];return;}if(_settingsOpen){for(UIViewController *child in self.childViewControllers)if([child isKindOfClass:WOHSettingsPanel.class]){[(WOHSettingsPanel *)child handleBackGesture];break;}return;}if(_readingOverlay){[self dismissReadingPanelAnimated];return;}if(_closingGameMenu)return;if(_gameMenu){if(![_gameMenu acceptsMenuTouches])return;NSString *style=_gameMenu.originalArtStyle;if([style isEqual:@"save"]||[style isEqual:@"load"]){if(_gameMenu.onSelect)[_gameMenu selectWithSound:@"back"];}else {[_media playSystemSound:1];[self dismissGameMenuAnimated];}return;}if([_extraPanel handleBackGesture])return;if([_state[@"scene"] isEqual:@"history"]){[_media playSystemSound:1];[self toggleHistory];return;}if(!_choiceOverlay.hidden||!_extraPanel.hidden||WOHInputCaptures(_state))return;[self showGameMenu];}
- (void)historySwipe:(UISwipeGestureRecognizer *)gesture {if(gesture.state==UIGestureRecognizerStateRecognized&&!_suspended&&!_importing&&!_extraCurtain&&!_readingOverlay&&!_menuPaused&&!self.presentedViewController&&!_toolsOverlay&&[_settings[@"historySwipe"] boolValue]&&[_state[@"scene"] isEqual:@"play"]&&!_gameMenu&&!_closingGameMenu&&!_settingsOpen&&!_rewinding&&_choiceOverlay.hidden&&_extraPanel.hidden&&![_state[@"movie"] isKindOfClass:NSDictionary.class]&&!WOHInputCaptures(_state))[self toggleHistory];}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)recognizer shouldReceiveTouch:(UITouch *)touch {
 if(recognizer!=_toolsLongPress)return YES;
 UIView *v=touch.view;BOOL gameSurface=v==_scene||v==_mouseSurface;
 return woh_ios::toolsLongPressAllowed([self toolsAvailable],WOHInputCaptures(_state),gameSurface);
}
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)recognizer {
 return recognizer!=_toolsLongPress||woh_ios::toolsLongPressAllowed([self toolsAvailable],WOHInputCaptures(_state),YES);
}
- (void)toolsGesture:(UILongPressGestureRecognizer *)gesture {if(gesture.state==UIGestureRecognizerStateBegan&&woh_ios::toolsLongPressAllowed([self toolsAvailable],WOHInputCaptures(_state),YES))[self showLauncherTools];}
// The original eight-button atlas is used unchanged. iOS opens it by tapping
// the top strip instead of PC mouse hover. Unsupported scene jumps are disabled.
- (BOOL)readingPanelAllowed {
 return [_state[@"scene"] isEqual:@"play"]&&![_state[@"nextSceneActive"] boolValue]&&!_toolsOverlay&&!_extraCurtain&&![_state[@"waiting"] isEqual:@"transitionReady"]&&!_suspended&&!_menuPaused&&!_settingsOpen&&!_rewinding&&!_importing&&!_gameMenu&&!_closingGameMenu&&!self.presentedViewController&&_choiceOverlay.hidden&&_extraPanel.hidden&&![_state[@"movie"] isKindOfClass:NSDictionary.class]&&!WOHInputCaptures(_state)&&[_state[@"error"] length]==0;
}
- (NSDictionary *)quickAttributes {
 NSURL *url=[[[Importer.destination URLByDeletingLastPathComponent] URLByAppendingPathComponent:@"savedata" isDirectory:YES] URLByAppendingPathComponent:@"quick.whs"];
 return [NSFileManager.defaultManager attributesOfItemAtPath:url.path error:nil];
}
- (void)layoutReadingPanel {
 if(!_readingOverlay)return;auto fit=woh_ios::gameCanvas(_stage.bounds.size.width,_stage.bounds.size.height);CGFloat k=fit.w/1920.;_readingOverlay.frame=_stage.bounds;
 _readingClip.frame=CGRectMake(fit.x,fit.y,fit.w,woh_ios::reading_panel::barHeight*k);_readingBar.bounds=_readingClip.bounds;_readingBar.center=CGPointMake(fit.w/2,_readingBar.bounds.size.height/2);_readingWindow.frame=_readingBar.bounds;
 for(UIButton *b in _readingButtons){auto r=woh_ios::reading_panel::button((unsigned)b.tag,1);b.frame=CGRectMake(r.x*k,r.y*k,r.w*k,r.h*k);}
}
- (void)stopRewindHold {
 BOOL restore=_rewindHold.started();_rewindHold.cancel();
 if(restore&&!_rewinding){[_media setSuspended:woh_ios::gamePaused(_suspended,_menuPaused,_settingsOpen,NO)];_nextTick=0;}
}
- (void)refreshReadingPanel {
 if(!_readingOverlay)return;if(![self readingPanelAllowed]){[self closeReadingPanel];return;}if(_readingClosing)return;
 BOOL stable=[_state[@"canSave"] boolValue];BOOL autoOn=[_state[@"automatic"] boolValue];
 NSDictionary *a=stable?[self quickAttributes]:nil;BOOL quickExists=[a[NSFileType] isEqual:NSFileTypeRegular]&&[a[NSFileSize] unsignedLongLongValue]>0;
 if(_readingHold&&![_state[@"skipping"] boolValue])_readingHold=NO;
 BOOL enabled[]={[_state[@"canPreviousScene"] boolValue],[_state[@"canReadingRewind"] boolValue],YES,_readingHold||([_state[@"canReadSkip"] boolValue]&&[_state[@"waiting"] isEqual:@"input"]),[_state[@"canNextScene"] boolValue],stable&&(_lastQuickSave==0||CACurrentMediaTime()-_lastQuickSave>=3.),stable&&quickExists,stable&&[_state[@"canReplayVoice"] boolValue]};
 if(_rewindHold.active()&&!enabled[1])[self stopRewindHold];
 for(UIButton *b in _readingButtons){BOOL nextEnabled=_rewindHold.active()?b.tag==1:(!_rewinding&&enabled[b.tag]),nextSelected=b.tag==2&&autoOn;if(b.enabled!=nextEnabled)b.enabled=nextEnabled;if(b.selected!=nextSelected)b.selected=nextSelected;}
}
- (void)closeReadingPanel {
 [self stopRewindHold];if(_rewinding)_stage.userInteractionEnabled=NO;
 BOOL hold=_readingHold;_readingHold=NO;_readingClosing=NO;_readingReady=NO;++_readingArtToken;[_readingBar.layer removeAllAnimations];[_readingOverlay removeFromSuperview];_readingOverlay=nil;_readingClip=nil;_readingBar=nil;_readingWindow=nil;_readingButtons=nil;
 if(hold&&_state)[self send:@"readSkip" payload:@"0"];
}
// User-initiated close keeps the full-screen touch shield until the last frame.
// Scene changes, suspend, and quick-load still cancel immediately.
- (void)dismissReadingPanelAnimated {
 if(!_readingOverlay||_readingClosing)return;
 [self stopRewindHold];
 if(!_readingBar||_readingBar.hidden||UIAccessibilityIsReduceMotionEnabled()){[self closeReadingPanel];return;}
 _readingClosing=YES;_readingReady=NO;_readingBar.userInteractionEnabled=NO;
 NSUInteger token=++_readingArtToken;
 BOOL hold=_readingHold;_readingHold=NO;if(hold&&_state)[self send:@"readSkip" payload:@"0"];
 if(!_readingOverlay||token!=_readingArtToken)return;
 __weak LabController *weakSelf=self;
 [UIView animateWithDuration:woh_ios::reading_panel::animationSeconds(false) delay:0 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionCurveEaseIn animations:^{self->_readingBar.transform=CGAffineTransformMakeTranslation(0,-self->_readingBar.bounds.size.height);} completion:^(__unused BOOL done){LabController *s=weakSelf;if(s&&token==s->_readingArtToken)[s closeReadingPanel];}];
}
- (void)readingDismiss:(__unused id)sender {[self dismissReadingPanelAnimated];}
- (void)readingHoldDown:(UIButton *)sender {
 if(sender.tag!=3||_rewindHold.active()||!_readingOverlay||!woh_ios::reading_panel::acceptsAction(_readingReady,_readingClosing,[self readingPanelAllowed])||_readingHold)return;
 if([_state[@"skipping"] boolValue])return;_readingHold=YES;[self send:@"readSkip" payload:@"1"];
}
- (void)readingHoldUp:(__unused UIButton *)sender {
 if(!_readingHold)return;_readingHold=NO;if(_state)[self send:@"readSkip" payload:@"0"];
}
- (BOOL)readingRewindEligible {
 return _readingOverlay&&_readingReady&&!_readingClosing&&!_readingHold&&[self readingPanelAllowed]&&[_state[@"canReadingRewind"] boolValue]&&[_state[@"historyRevision"] length]>0;
}
- (void)readingRewindDown:(UIButton *)sender {
 if(sender.tag!=1||!sender.enabled||!_rewindHold.arm(CACurrentMediaTime(),[self readingRewindEligible]))return;
 [self refreshReadingPanel];
}
- (void)readingRewindUp:(UIButton *)sender {
 BOOL started=_rewindHold.started();BOOL tap=_rewindHold.release(true);
 if(started&&!_rewinding){[_media setSuspended:woh_ios::gamePaused(_suspended,_menuPaused,_settingsOpen,NO)];_nextTick=0;}
 if(tap)[self readingButton:sender];else if(!_rewinding)[self refreshReadingPanel];
}
- (void)readingRewindCancel:(__unused UIButton *)sender {
 [self stopRewindHold];if(!_rewinding)[self refreshReadingPanel];
}
- (void)readingButton:(UIButton *)sender {
 if(_rewindHold.active()||!_readingOverlay||!woh_ios::reading_panel::acceptsAction(_readingReady,_readingClosing,[self readingPanelAllowed])||!sender.enabled)return;
 if(sender.tag!=6)[_media playSystemSound:0];
 switch(sender.tag){
 case 0:{NSString *revision=[_state[@"sceneCheckpointRevision"] copy];if(![_state[@"canPreviousScene"] boolValue]||!revision.length)return;[self closeReadingPanel];[self restoreHistory:revision command:@"previousScene"];break;}
 case 1:{NSString *revision=[_state[@"historyRevision"] copy];if(![_state[@"canReadingRewind"] boolValue]||!revision.length)return;[self closeReadingPanel];[self rewindHistory:revision fromReading:YES];break;}
 case 2:[self toggleAuto];break;
 case 4:{NSString *revision=[_state[@"nextSceneRevision"] copy];if(![_state[@"canNextScene"] boolValue]||!revision.length)return;[self closeReadingPanel];[self send:@"nextScene" payload:revision];break;}
 case 5:if([_state[@"canSave"] boolValue]){[self send:@"quickSave" payload:@""];if([_state[@"notice"] isEqual:@"Saved"]){_lastQuickSave=CACurrentMediaTime();[self refreshReadingPanel];}else{_output.text=_state[@"notice"]?:@"Quick save failed";_output.hidden=NO;}}break;
 case 6:{NSDictionary *before=[self quickAttributes];if(![before[NSFileType] isEqual:NSFileTypeRegular]||![before[NSFileSize] unsignedLongLongValue]||![_state[@"canSave"] boolValue])return;
  NSString *epoch=[_state[@"runtimeEpoch"] copy];NSString *lang=self.language;[self closeReadingPanel];_menuPaused=YES;[_media setSuspended:YES];[self send:@"pause" payload:@""];
  __weak LabController *weakSelf=self;WOHPresentGameConfirm(self,[self originalArtLoader],lang,@"SYSMES_COMM_002",WOHConfirmFallback(lang,@[@"快速读取吗？",@"快速讀取嗎？",@"クイックロードしますか？",@"Quick load?"]),YES,^(BOOL yes){LabController *s=weakSelf;if(!s)return;if(yes&&[s->_state[@"runtimeEpoch"] isEqual:epoch]&&[s->_state[@"scene"] isEqual:@"play"]&&WOHSaveIdentityMatches(before,[s quickAttributes]))[s send:@"quickLoad" payload:@""];NSString *notice=[s->_state[@"notice"] copy];[s finishMenuDismissal];if(yes&&notice.length&&![notice isEqual:@"Loaded"]){s->_output.text=notice;s->_output.hidden=NO;}});break;}
 case 7:[self send:@"replayVoice" payload:@""];break;
 default:break;
 }
}
- (void)showReadingPanel {
 if(_readingOverlay||![self readingPanelAllowed])return;_readingClosing=NO;_readingReady=NO;
 UIView *overlay=[[UIView alloc]initWithFrame:_stage.bounds];overlay.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;overlay.backgroundColor=UIColor.clearColor;overlay.clipsToBounds=YES;_readingOverlay=overlay;
 UIControl *dismiss=[[UIControl alloc]initWithFrame:overlay.bounds];dismiss.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;[dismiss addTarget:self action:@selector(readingDismiss:) forControlEvents:UIControlEventTouchUpInside];[overlay addSubview:dismiss];
 _readingClip=[UIView new];_readingClip.clipsToBounds=YES;[overlay addSubview:_readingClip];_readingBar=[UIView new];_readingBar.clipsToBounds=YES;[_readingClip addSubview:_readingBar];_readingWindow=[UIImageView new];[_readingBar addSubview:_readingWindow];
 NSMutableArray *buttons=[NSMutableArray new];NSArray *labels=@[@[@"上一场景",@"回溯（轻点一段，按住连续）",@"自动阅读",@"快进",@"下一场景",@"插入书签（快速保存）",@"打开书签（快速读取）",@"重播语音"],@[@"上一場景",@"回溯（輕點一段，按住連續）",@"自動閱讀",@"快進",@"下一場景",@"插入書籤（快速儲存）",@"開啟書籤（快速讀取）",@"重播語音"],@[@"前のシーン",@"巻き戻し（長押しで連続）",@"オート",@"スキップ",@"次のシーン",@"クイックセーブ",@"クイックロード",@"ボイス再生"],@[@"Previous scene",@"Rewind (tap one group, hold to repeat)",@"Auto",@"Skip",@"Next scene",@"Quick save",@"Quick load",@"Replay voice"]][woh_ios::normalizedLanguageIndex(_language.selectedSegmentIndex)];
 for(NSUInteger i=0;i<8;++i){UIButton *b=[UIButton buttonWithType:UIButtonTypeCustom];b.tag=i;b.accessibilityLabel=labels[i];b.adjustsImageWhenHighlighted=NO;b.adjustsImageWhenDisabled=NO;b.enabled=NO;[_readingBar addSubview:b];[buttons addObject:b];if(i==1){[b addTarget:self action:@selector(readingRewindDown:) forControlEvents:UIControlEventTouchDown];[b addTarget:self action:@selector(readingRewindUp:) forControlEvents:UIControlEventTouchUpInside];[b addTarget:self action:@selector(readingRewindCancel:) forControlEvents:UIControlEventTouchUpOutside|UIControlEventTouchCancel|UIControlEventTouchDragExit];}else if(i==3){[b addTarget:self action:@selector(readingHoldDown:) forControlEvents:UIControlEventTouchDown];[b addTarget:self action:@selector(readingHoldUp:) forControlEvents:UIControlEventTouchUpInside|UIControlEventTouchUpOutside|UIControlEventTouchCancel|UIControlEventTouchDragExit];}else [b addTarget:self action:@selector(readingButton:) forControlEvents:UIControlEventTouchUpInside];}
 _readingButtons=buttons;[_stage addSubview:overlay];[self layoutReadingPanel];_readingBar.hidden=YES;NSUInteger token=++_readingArtToken;__weak LabController *weakSelf=self;WOHOriginalArtLoader loader=[self originalArtLoader];
 loader(@"modepanel_window.cbg",^(UIImage *window){LabController *s=weakSelf;if(!s||token!=s->_readingArtToken)return;if(!window||!woh_ios::atlasSize(window.size.width,window.size.height,1920,104)){[s closeReadingPanel];return;}s->_readingWindow.image=window;
  loader(@"mode_panel_btn_ja.cbg",^(UIImage *atlas){LabController *t=weakSelf;if(!t||token!=t->_readingArtToken)return;if(!atlas.CGImage||!woh_ios::atlasSize(atlas.size.width,atlas.size.height,1872,340)){[t closeReadingPanel];return;}
   for(UIButton *b in t->_readingButtons){for(auto st:{woh_ios::reading_panel::State::Normal,woh_ios::reading_panel::State::Flagged,woh_ios::reading_panel::State::Pressed}){auto r=woh_ios::reading_panel::crop((unsigned)b.tag,st);CGImageRef cg=CGImageCreateWithImageInRect(atlas.CGImage,CGRectMake(r.x,r.y,r.w,r.h));if(!cg)continue;UIImage *im=[UIImage imageWithCGImage:cg scale:1 orientation:UIImageOrientationUp];CGImageRelease(cg);UIControlState state=st==woh_ios::reading_panel::State::Normal?UIControlStateNormal:st==woh_ios::reading_panel::State::Pressed?UIControlStateHighlighted:UIControlStateDisabled;[b setBackgroundImage:im forState:state];if(st==woh_ios::reading_panel::State::Flagged&&b.tag==2)[b setBackgroundImage:im forState:UIControlStateSelected];}}
   [t refreshReadingPanel];if(!t->_readingOverlay)return;t->_readingBar.hidden=NO;t->_readingBar.userInteractionEnabled=NO;t->_readingBar.transform=CGAffineTransformMakeTranslation(0,-t->_readingBar.bounds.size.height);
   [UIView animateWithDuration:woh_ios::reading_panel::animationSeconds(UIAccessibilityIsReduceMotionEnabled()) delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{t->_readingBar.transform=CGAffineTransformIdentity;} completion:^(__unused BOOL done){LabController *u=weakSelf;if(u&&token==u->_readingArtToken&&!u->_readingClosing){u->_readingReady=YES;u->_readingBar.userInteractionEnabled=YES;}}];
  });
 });
}
- (WOHOriginalArtLoader)originalArtLoader {
 __weak LabController *weakSelf=self;NSString *language=[self.language copy];return ^(NSString *name,void (^completion)(UIImage *)){LabController *s=weakSelf;if(!s){completion(nil);return;}[s->_scene loadExtraImage:name language:language crop:CGRectZero maxSize:([name hasPrefix:@"menu_btn_"]?4096:1920) completion:completion];};
}
// Plain Back/close retains the pause and touch shield through the last frame.
// Commands that switch scenes/menu owners dismiss synchronously before dispatch.
- (void)finishMenuDismissal {if(_gameMenu||_closingGameMenu||_toolsOverlay)return;[_scene setTitleMenuSuppressed:NO];[_extraPanel setModalCovered:NO];BOOL paused=_menuPaused;_menuPaused=NO;[_media setSuspended:woh_ios::gamePaused(_suspended,_menuPaused,_settingsOpen,_rewinding)];if(paused&&_state&&!woh_ios::gamePaused(_suspended,_menuPaused,_settingsOpen,_rewinding))[self send:@"resume" payload:@""];if(paused&&[_state[@"scene"] isEqual:@"teatime"]&&[_state[@"modal"][@"phase"] isEqual:@"saving"]){NSDictionary *m=_state[@"modal"];[self send:@"modalAction" payload:[NSString stringWithFormat:@"%@ %@ save-return",m[@"id"],m[@"revision"]]];}_nextTick=0;}
- (void)dismissGameMenu {[_savePreviewQueue cancelAllOperations];WOHGameOverlay *menu=_gameMenu,*closing=_closingGameMenu;_gameMenu=nil;_closingGameMenu=nil;[menu removeFromSuperview];[closing removeFromSuperview];[self finishMenuDismissal];}
- (void)dismissGameMenuAnimated {[_savePreviewQueue cancelAllOperations];if(!_gameMenu||_closingGameMenu)return;WOHGameOverlay *closing=_gameMenu;_gameMenu=nil;_closingGameMenu=closing;__weak LabController *weakSelf=self;__weak WOHGameOverlay *weakClosing=closing;[closing playExitWithCompletion:^{LabController *s=weakSelf;WOHGameOverlay *view=weakClosing;if(!s||!view||s->_closingGameMenu!=view)return;s->_closingGameMenu=nil;[view removeFromSuperview];[s finishMenuDismissal];}];}
- (void)openMenu:(NSString *)heading subtitle:(NSString *)subtitle items:(NSArray *)items action:(void (^)(NSString *))action {
 if(!_state||_suspended||_toolsOverlay||_closingGameMenu||_importing||_rewinding||_settingsOpen||self.presentedViewController)return;
 [self closeReadingPanel];
 if(!_gameMenu){[_closingGameMenu removeFromSuperview];_closingGameMenu=nil;_gameMenu=[[WOHGameOverlay alloc]initWithFrame:self.view.bounds];_gameMenu.metalScene=_scene;_gameMenu.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;[self.view addSubview:_gameMenu];[_gameMenu playEntrance];[_extraPanel setModalCovered:YES];_menuPaused=YES;[_media setSuspended:YES];[self send:@"pause" payload:@""];if(!_gameMenu)return;}
 if(![_gameMenu.heading isEqual:heading]){_gameMenu.onOriginalArtFailure=nil;[_gameMenu configureOriginalArt:nil loader:nil];[_gameMenu playEntrance];}_gameMenu.textLanguage=self.language;_gameMenu.heading=heading;_gameMenu.subtitle=subtitle;_gameMenu.items=items;_gameMenu.onSelect=action;
}
- (void)showGameMenu {
 if(!_state||_closingGameMenu||_settingsOpen||_rewinding||self.presentedViewController)return;
 if(![_state[@"scene"] isEqual:@"play"]||[_state[@"movie"] isKindOfClass:NSDictionary.class])return;
 NSArray *labels=@[@[@"保存进度",@"读取存档",@"系统设置",@"添加书签",@"返回标题",@"关闭"],@[@"儲存進度",@"讀取存檔",@"系統設定",@"加入書籤",@"返回標題",@"關閉"],@[@"セーブ",@"ロード",@"環境設定",@"しおり",@"タイトルへ",@"閉じる"],@[@"Save",@"Load",@"Settings",@"Bookmark",@"Title",@"Close"]];
 NSArray *names=labels[MAX(0,MIN(3,_language.selectedSegmentIndex))];NSMutableArray *items=[NSMutableArray new];NSUInteger index=0;
 for(auto b:woh_ios::pcMenuButtons){NSString *key=[[NSString alloc]initWithBytes:b.key.data() length:b.key.size() encoding:NSUTF8StringEncoding];auto r=woh_ios::pcMenuRect(b);[items addObject:WOHMenuItem(key,names[index++],CGRectMake(r.x,r.y,r.w,r.h),(![@[@"bookmark",@"save"] containsObject:key]||[_state[@"canSave"] boolValue]))];}
 __weak LabController *weakSelf=self;[self openMenu:@"系统菜单" subtitle:@"" items:items action:^(NSString *key){LabController *s=weakSelf;if(!s)return;if([key isEqual:@"save"]||[key isEqual:@"load"]){[s showSlotPicker:[key isEqual:@"save"]];return;}if([key isEqual:@"bookmark"]){[s showBookmarkConfirm];return;}if([key isEqual:@"close"]){[s dismissGameMenuAnimated];return;}if([key isEqual:@"settings"]){[s showSettings];return;}if([key isEqual:@"title"]){[s returnTitle];return;}}];
 [_gameMenu configureOriginalArt:@"pcSystem" loader:[self originalArtLoader]];
}
- (NSDictionary *)bookmarkAttributes {NSURL *url=[[[Importer.destination URLByDeletingLastPathComponent] URLByAppendingPathComponent:@"savedata" isDirectory:YES] URLByAppendingPathComponent:@"bookmark.whs"];return [NSFileManager.defaultManager attributesOfItemAtPath:url.path error:nil];}
- (BOOL)bookmarkExists {NSDictionary *attrs=[self bookmarkAttributes];return [attrs[NSFileType] isEqual:NSFileTypeRegular]&&[attrs[NSFileSize] unsignedLongLongValue]>0;}
- (void)showBookmarkConfirm {
 if(![_state[@"canSave"] boolValue]||self.presentedViewController)return;NSString *lang=self.language;NSString *epoch=[_state[@"runtimeEpoch"] copy];__weak LabController *weakSelf=self;
 WOHPresentGameConfirm(self,[self originalArtLoader],lang,@"SYSMES_COMM_009",WOHConfirmFallback(lang,@[@"添加书签吗？",@"加入書籤嗎？",@"しおりを挟みますか？",@"Add a bookmark?"]),YES,^(BOOL yes){LabController *s=weakSelf;if(!s||!yes||s->_rewinding||![s->_state[@"runtimeEpoch"] isEqual:epoch]||![s->_state[@"canSave"] boolValue])return;[s send:@"bookmarkSave" payload:@""];BOOL ok=[s->_state[@"notice"] isEqual:@"Saved"];if(ok)[s dismissGameMenu];else{s->_output.text=s->_state[@"notice"]?:@"书签保存失败";s->_output.hidden=NO;}});
}
// Virtual mouse is an input adapter, not a new game menu. No synthetic UIKit touches.
- (BOOL)mouseModeAvailable {
 BOOL direct=[_state[@"scene"] isEqual:@"history"]||([_state[@"gallery"] isKindOfClass:NSDictionary.class]&&[_state[@"gallery"][@"group"] intValue]>=0)||_readingOverlay||[_state[@"movie"] isKindOfClass:NSDictionary.class]||WOHInputCaptures(_state);
 BOOL blocked=_suspended||_importing||_rewinding||_toolsOverlay||_extraCurtain||_closingGameMenu||self.presentedViewController||!_chrome.hidden||[_state[@"error"] length]>0||[_state[@"waiting"] isEqual:@"transitionReady"];
 return woh_ios::mouseAvailable(_mouseMode,_state!=nil&&!_stage.hidden,blocked,direct);
}
- (void)clearMouseHover {UIView *v=_mouseHovered;_mouseHovered=nil;if([v isKindOfClass:WOHGameOverlay.class])[(WOHGameOverlay *)v mouseLeave];else if([v isKindOfClass:PCChoiceView.class])[(PCChoiceView *)v mouseLeave];else if(v==_scene)[_scene mouseLeave];}
- (CGPoint)mousePosition {auto r=woh_ios::gameCanvas(self.view.bounds.size.width,self.view.bounds.size.height);return CGPointMake(_virtualMouse.screenX(r),_virtualMouse.screenY(r));}
- (void)positionMouseArrow {CGPoint p=[self mousePosition];[CATransaction begin];[CATransaction setDisableActions:YES];_mouseArrow.position=p;[CATransaction commit];}
- (UIView *)mouseTargetAt:(CGPoint)p {
 // Match UIView's front-to-back traversal, excluding only our input surface.
 // Never toggle userInteractionEnabled while a touchpad pan is active.
 UIView *root=self.view;if(root.hidden||!root.userInteractionEnabled||root.alpha<.01||![root pointInside:p withEvent:nil])return nil;
 for(UIView *child in [root.subviews reverseObjectEnumerator]){if(child==_mouseSurface||child==_perfHUD)continue;UIView *hit=[child hitTest:[child convertPoint:p fromView:root] withEvent:nil];if(hit)return hit;}
 return root;
}
- (woh_ios::MouseTarget)mouseAdapterForView:(UIView *)v {
 return woh_ios::mouseTarget(v==_scene,[v isKindOfClass:WOHGameOverlay.class],[v isKindOfClass:PCChoiceView.class],false);
}
- (void)updateMouseHoverWithSound:(BOOL)playSound {
 CGPoint p=[self mousePosition];UIView *v=[self mouseTargetAt:p];auto target=[self mouseAdapterForView:v];
 if(target==woh_ios::MouseTarget::None||target==woh_ios::MouseTarget::Tools)v=nil;
 if(v!=_mouseHovered)[self clearMouseHover];_mouseHovered=v;if(!v)return;
 CGPoint local=[v convertPoint:p fromView:self.view];
 switch(target){case woh_ios::MouseTarget::Menu:[(WOHGameOverlay *)v mouseHoverAt:local playSound:playSound];break;case woh_ios::MouseTarget::Choice:[(PCChoiceView *)v mouseHoverAt:local playSound:playSound];break;case woh_ios::MouseTarget::Scene:[_scene mouseHoverAt:local playSound:playSound];break;default:break;}
}
- (void)refreshMouseSurface {
 if(!_mouseSurface)return;BOOL show=[self mouseModeAvailable];
 if(!show){if(!_mouseSurface.hidden){_mouseSurface.hidden=YES;_mouseTap.enabled=NO;_mousePan.enabled=NO;[self clearMouseHover];}return;}
 if(_mouseSurface.hidden){_mouseSurface.hidden=NO;_mouseTap.enabled=YES;_mousePan.enabled=YES;_mouseNeedsRefresh=YES;}
 // All game views are below the input surface; the performance HUD stays above it.
 NSArray *views=self.view.subviews;NSUInteger index=[views indexOfObjectIdenticalTo:_mouseSurface];BOOL above=YES;for(NSUInteger i=index+1;i<views.count;i++)if(views[i]!=_perfHUD){above=NO;break;}if(!above){[self.view bringSubviewToFront:_mouseSurface];_mouseNeedsRefresh=YES;}
 if(_mouseNeedsRefresh){_mouseNeedsRefresh=NO;[self positionMouseArrow];[self updateMouseHoverWithSound:NO];}
}
- (void)mousePan:(UIPanGestureRecognizer *)g {
 if(![self mouseModeAvailable])return;if(g.state!=UIGestureRecognizerStateBegan&&g.state!=UIGestureRecognizerStateChanged)return;
 CGPoint delta=[g translationInView:self.view];[g setTranslation:CGPointZero inView:self.view];auto r=woh_ios::gameCanvas(self.view.bounds.size.width,self.view.bounds.size.height);_virtualMouse.move(r,delta.x,delta.y);[self positionMouseArrow];
 [self updateMouseHoverWithSound:YES];
}
- (void)mouseTap:(UITapGestureRecognizer *)g {
 if(g.state!=UIGestureRecognizerStateRecognized||![self mouseModeAvailable])return;CGPoint p=[self mousePosition];UIView *v=[self mouseTargetAt:p];if(!v)return;CGPoint local=[v convertPoint:p fromView:self.view];[self clearMouseHover];_mouseNeedsRefresh=YES;
 switch([self mouseAdapterForView:v]){case woh_ios::MouseTarget::Menu:[(WOHGameOverlay *)v mouseClickAt:local];break;case woh_ios::MouseTarget::Choice:[(PCChoiceView *)v mouseClickAt:local];break;case woh_ios::MouseTarget::Scene:[_scene mouseClickAt:local];break;default:break;}
 [self refreshFloatingUI];
}
- (void)selectMouseMode:(UISegmentedControl *)sender {_mouseMode=sender.selectedSegmentIndex==1;[NSUserDefaults.standardUserDefaults setBool:_mouseMode forKey:@"woh.virtualMouse"];[self clearMouseHover];[self refreshMouseSurface];}
// Runner-only drawer: never routed through WOHGameOverlay or the PC menu renderer.
- (BOOL)toolsAvailable {
 BOOL title=[_state[@"scene"] isEqual:@"title"],play=[_state[@"scene"] isEqual:@"play"];
 BOOL busy=_suspended||_menuPaused||_settingsOpen||_rewinding||_importing||_gameMenu||_closingGameMenu||_extraCurtain||_readingOverlay||self.presentedViewController||!_choiceOverlay.hidden||!_extraPanel.hidden||[_state[@"movie"] isKindOfClass:NSDictionary.class]||_inputHeldIdentity!=nil;
 return woh_ios::toolsMayOpen(title,play,busy,_toolsOverlay!=nil);
}
- (void)refreshFloatingUI {[self refreshMouseSurface];BOOL hud=woh_ios::performanceHUDVisible(_perfEnabled,_state!=nil,!_stage.hidden,_suspended,self.presentedViewController!=nil);BOOL modal=_toolsOverlay||_settingsOpen||_gameMenu||_closingGameMenu||_extraCurtain||!_choiceOverlay.hidden||!_extraPanel.hidden||_readingOverlay;if(_perfHUD.hidden==hud)_perfHUD.hidden=!hud;BOOL interactive=woh_ios::performanceHUDInteractive(hud,modal,WOHInputCaptures(_state));if(_perfHUD.userInteractionEnabled!=interactive)_perfHUD.userInteractionEnabled=interactive;if(hud&&self.view.subviews.lastObject!=_perfHUD)[self.view bringSubviewToFront:_perfHUD];}
- (void)layoutToolsDrawer {
 CGRect safe=UIEdgeInsetsInsetRect(self.view.bounds,self.view.safeAreaInsets);auto g=woh_ios::toolsGeometry(safe.origin.x,safe.origin.y,safe.size.width,safe.size.height);
 if(_toolsDrawer){_toolsDrawer.bounds=CGRectMake(0,0,g.width,g.height);_toolsDrawer.center=CGPointMake(woh_ios::drawerOrigin(safe.origin.x,safe.size.width,g.width,_drawerX)+g.width/2,woh_ios::drawerOrigin(safe.origin.y,safe.size.height,g.height,_drawerY)+g.height/2);}
 [self refreshFloatingUI];
}
- (void)toolsSelectLanguage:(UISegmentedControl *)sender {if(!_toolsOverlay||_toolsClosing||self.presentedViewController)return;_language.selectedSegmentIndex=sender.selectedSegmentIndex;[self changeLanguage];sender.selectedSegmentIndex=_language.selectedSegmentIndex;}
- (NSString *)frontendTimingDiagnostic {
 NSArray *names=@[@"state/input",@"scene/prefetch",@"media",@"choice/history/extra",@"reading/buttons",@"finish/floating"];
 NSMutableArray *parts=[NSMutableArray array];
 for(NSUInteger i=0;i<names.count;++i){const auto &t=_uiStages[i];[parts addObject:[NSString stringWithFormat:@"%@: %.2f/%.2f ms (%llu/%llu)",names[i],t.average(),t.peak,(unsigned long long)t.over16,(unsigned long long)t.over50]];}
 return [NSString stringWithFormat:@"Frontend stages avg/peak (>=16.67/>=50ms counts): %@\nFrontend slow updates: %llu / %llu; peak snapshot: %@",[parts componentsJoinedByString:@" / "],(unsigned long long)_uiDuration.over16,(unsigned long long)_uiDuration.over50,_uiPeakSnapshot?:@"—"];
}
- (NSString *)toolsDiagnosticText {NSUserDefaults *d=NSUserDefaults.standardUserDefaults;NSDictionary *r=WOHInputModel(_state);return [NSString stringWithFormat:@"Build %@\nScene: %@ / wait: %@ / module: %@ / PC: %@ / line: %@ / textLine: %@ / version: %@\nInput: %@\nCurrent error: %@\nLast blocked advance: %@\nRuntime: %@\nRender: %@\nAssets: %@\nImage loading: %@\n%@\n%@\n%@\nFrontend updates: %lu / avg %.2f ms / peak %.2f ms / skipped choice %lu history %lu\n%@\n%@\nImport: %@\nJIT: %s\nRuntime peak since HUD enabled: %@\n%@",[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleVersion"]?:@"441",_state[@"scene"],_state[@"waiting"],_state[@"module"],_state[@"modulePc"],_state[@"sourceLine"],_state[@"textLine"],_state[@"version"],r,_state[@"error"],_lastBlockedAdvance?:@"",[d stringForKey:@"woh.lastRuntimeDiagnostic"]?:@"",[d stringForKey:@"woh.lastRenderDiagnostic"]?:@"",[d stringForKey:@"woh.lastAssetDiagnostic"]?:@"",[_scene imageLoadDiagnostic],[[_scene sessionPerformanceDiagnostic] stringByAppendingFormat:@"\nDisplayLink requested: %ld Hz (screen maximum %ld Hz)\n%@",(long)_clock.preferredFramesPerSecond,(long)UIScreen.mainScreen.maximumFramesPerSecond,[_scene pipelineTimingDiagnostic]],[_scene textPerformanceDiagnostic],[_runtime performanceDiagnostic],(unsigned long)_uiUpdates,_uiTotalMs/(_uiUpdates?double(_uiUpdates):1.),_uiPeakMs,(unsigned long)_choiceCleanSkips,(unsigned long)_historyCleanSkips,[self frontendTimingDiagnostic],[_media performanceDiagnostic], [d stringForKey:@"woh.lastImportDiagnostic"]?:@"",mahoyo::vm::jit::status(),_perfPeakCommand?:@"—",_perfHUD.text?:@""];}
// Write a snapshot before presenting the system share sheet; the temporary URL
// remains valid until the selected activity completes or the user cancels.
- (void)showDiagnosticExportError:(NSString *)message {
 if(self.presentedViewController||!self.view.window)return;
 UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"诊断导出失败" message:message?:@"无法创建诊断文件。" preferredStyle:UIAlertControllerStyleAlert];
 [alert addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleCancel handler:nil]];
 [self presentViewController:alert animated:YES completion:nil];
}
- (void)exportDiagnosticText:(NSString *)text sourceView:(UIView *)sourceView {
 if(self.presentedViewController||!self.view.window||!text.length)return;
 NSDateFormatter *formatter=[NSDateFormatter new];
 formatter.locale=[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
 formatter.calendar=[[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierGregorian];
 formatter.timeZone=[NSTimeZone timeZoneForSecondsFromGMT:0];
 formatter.dateFormat=@"yyyyMMdd-HHmmss-SSS'Z'";
 NSString *stamp=[formatter stringFromDate:[NSDate date]];
 NSString *build=[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleVersion"]?:@"441";
 NSString *name=[NSString stringWithFormat:@"Mahoyo-Build%@-diagnostic-%@.txt",build,stamp];
 NSFileManager *fm=NSFileManager.defaultManager;
 NSURL *directory=[fm.temporaryDirectory URLByAppendingPathComponent:[NSString stringWithFormat:@"woh-diagnostic-%@",[NSUUID UUID].UUIDString] isDirectory:YES];
 NSURL *file=[directory URLByAppendingPathComponent:name isDirectory:NO];
 NSError *error=nil;
 if(![fm createDirectoryAtURL:directory withIntermediateDirectories:YES attributes:nil error:&error]){[self showDiagnosticExportError:error.localizedDescription];return;}
 NSString *contents=[NSString stringWithFormat:@"%@\nExported (UTC): %@\n",text,stamp];
 if(![contents writeToURL:file atomically:YES encoding:NSUTF8StringEncoding error:&error]){
  [fm removeItemAtURL:directory error:nil];[self showDiagnosticExportError:error.localizedDescription];return;
 }
 UIActivityViewController *activity=[[UIActivityViewController alloc] initWithActivityItems:@[file] applicationActivities:nil];
 UIPopoverPresentationController *popover=activity.popoverPresentationController;
 if(popover){UIView *anchor=sourceView.window?sourceView:self.view;popover.sourceView=anchor;popover.sourceRect=anchor==self.view?CGRectMake(CGRectGetMidX(anchor.bounds),CGRectGetMidY(anchor.bounds),1,1):anchor.bounds;popover.permittedArrowDirections=anchor==self.view?(UIPopoverArrowDirection)0:UIPopoverArrowDirectionAny;}
 __weak LabController *weakSelf=self;
 activity.completionWithItemsHandler=^(UIActivityType activityType,BOOL completed,NSArray *returnedItems,NSError *activityError){
  (void)activityType;(void)returnedItems;
  [NSFileManager.defaultManager removeItemAtURL:directory error:nil];
  if(completed&&!activityError)UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification,@"诊断已导出");
  else if(activityError)UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification,@"诊断导出失败，请重试");
  dispatch_async(dispatch_get_main_queue(),^{[weakSelf refreshFloatingUI];});
 };
 [self presentViewController:activity animated:YES completion:^{[weakSelf refreshFloatingUI];}];
}
- (void)exportToolsDiagnostic:(UIButton *)sender {
 if(!_toolsOverlay||_toolsClosing||self.presentedViewController)return;
 [self exportDiagnosticText:[self toolsDiagnosticText] sourceView:sender];
}
// UIAlertController dismisses itself after an action. Wait for that transition
// before presenting the share sheet, rather than stacking two modal controllers.
- (void)exportStartupDiagnostic:(NSString *)detail afterAlert:(UIAlertController *)alert attempts:(NSUInteger)attempts {
 if(!self.view.window)return;
 if(self.presentedViewController==alert&&alert){
  if(!attempts)return;
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(0.1*NSEC_PER_SEC)),dispatch_get_main_queue(),^{[self exportStartupDiagnostic:detail afterAlert:alert attempts:attempts-1];});
  return;
 }
 if(self.presentedViewController)return;
 NSString *build=[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleVersion"]?:@"441";
 [self exportDiagnosticText:[NSString stringWithFormat:@"Build %@\n%@",build,detail] sourceView:self.view];
}

- (void)retryRendering {[_scene retryFailedImages];[self closeToolsDrawer];}
- (void)layoutPerformanceHUD {CGRect safe=UIEdgeInsetsInsetRect(self.view.bounds,self.view.safeAreaInsets);CGFloat w=MIN(224,safe.size.width),h=MIN(140,safe.size.height);_perfHUD.frame=CGRectMake(safe.origin.x+std::clamp(_hudX,0.,1.)*MAX(0,safe.size.width-w),safe.origin.y+std::clamp(_hudY,0.,1.)*MAX(0,safe.size.height-h),w,h);}
- (void)dragPerformanceHUD:(UIPanGestureRecognizer *)g {if(g.state!=UIGestureRecognizerStateBegan&&g.state!=UIGestureRecognizerStateChanged&&g.state!=UIGestureRecognizerStateEnded)return;CGRect safe=UIEdgeInsetsInsetRect(self.view.bounds,self.view.safeAreaInsets);CGPoint d=[g translationInView:self.view];[g setTranslation:CGPointZero inView:self.view];_hudX=std::clamp(_hudX+d.x/MAX(1,safe.size.width-_perfHUD.bounds.size.width),0.,1.);_hudY=std::clamp(_hudY+d.y/MAX(1,safe.size.height-_perfHUD.bounds.size.height),0.,1.);[self layoutPerformanceHUD];if(g.state==UIGestureRecognizerStateEnded){[NSUserDefaults.standardUserDefaults setDouble:_hudX forKey:@"woh.performanceX"];[NSUserDefaults.standardUserDefaults setDouble:_hudY forKey:@"woh.performanceY"];}}
- (void)toggleAnimationOptimization:(UISwitch *)sender {if(sender.accessibilityIdentifier.length)[NSUserDefaults.standardUserDefaults setBool:!sender.on forKey:sender.accessibilityIdentifier];[_scene retryFrame];}
- (void)selectAnimationRenderPreset:(UISegmentedControl *)sender {NSInteger preset=std::clamp<NSInteger>(sender.selectedSegmentIndex,0,3);[NSUserDefaults.standardUserDefaults setInteger:preset forKey:@"woh.animationRenderPreset"];[_scene setAnimationRenderPreset:preset];}
- (void)toggleAnimationRenderLock:(UISwitch *)sender {[_scene setAnimationRenderLock:sender.on];}
- (void)selectRenderPreset:(UISegmentedControl *)sender {_renderPreset=std::clamp<NSInteger>(sender.selectedSegmentIndex,0,3);[NSUserDefaults.standardUserDefaults setInteger:_renderPreset forKey:@"woh.renderPreset"];[_scene setRenderPreset:_renderPreset];}
- (void)dragToolsDrawer:(UIPanGestureRecognizer *)g {
 if(!_toolsDrawer||_toolsClosing)return;
 if(g.state==UIGestureRecognizerStateBegan||g.state==UIGestureRecognizerStateChanged||g.state==UIGestureRecognizerStateEnded){
 CGRect safe=UIEdgeInsetsInsetRect(self.view.bounds,self.view.safeAreaInsets);CGPoint d=[g translationInView:self.view];[g setTranslation:CGPointZero inView:self.view];
 _drawerX=woh_ios::drawerDrag(_drawerX,d.x,safe.size.width-_toolsDrawer.bounds.size.width);_drawerY=woh_ios::drawerDrag(_drawerY,d.y,safe.size.height-_toolsDrawer.bounds.size.height);[self layoutToolsDrawer];}
 if(g.state==UIGestureRecognizerStateEnded||g.state==UIGestureRecognizerStateCancelled){[NSUserDefaults.standardUserDefaults setDouble:_drawerX forKey:@"woh.toolsDrawerX"];[NSUserDefaults.standardUserDefaults setDouble:_drawerY forKey:@"woh.toolsDrawerY"];}
}
- (void)warmImageLimitChanged:(UISlider *)sender {
 NSUInteger limit=woh_ios::clampWarmImageMiB((size_t)std::lround(sender.value));sender.value=(float)limit;_toolsWarmImageLabel.text=[NSString stringWithFormat:@"单张预加载上限：%lu MiB",(unsigned long)limit];sender.accessibilityValue=[NSString stringWithFormat:@"%lu MiB",(unsigned long)limit];[_scene setWarmImageLimitMiB:limit];[NSUserDefaults.standardUserDefaults setInteger:limit forKey:@"woh.warmImageLimitMiB"];
}
- (void)warmCacheBudgetChanged:(UISlider *)sender {
 NSUInteger budget=woh_ios::clampWarmCacheBudgetMiB((size_t)std::lround(sender.value));sender.value=(float)budget;
 _toolsWarmCacheValueLabel.text=[NSString stringWithFormat:@"%lu MiB",(unsigned long)budget];sender.accessibilityValue=_toolsWarmCacheValueLabel.text;
 [_scene setWarmCacheBudgetMiB:budget];[NSUserDefaults.standardUserDefaults setInteger:budget forKey:@"woh.warmCacheBudgetMiB"];
}

- (void)togglePerformance:(UISwitch *)sender {_perfEnabled=sender.on;[NSUserDefaults.standardUserDefaults setBool:_perfEnabled forKey:@"woh.performanceHUD"];_perfTime=0;_perfSessionPeak=0;_perfPeakCommand=nil;_perfRuntimeCalls=0;_perfRuntimeSeconds=_perfRuntimeMax=0;_perfHUD.text=@"性能监控\n采样中…";[self refreshFloatingUI];}
- (void)samplePerformance:(CFTimeInterval)now {
 if(!_perfEnabled||_suspended)return;if(_perfTime&&now-_perfTime<1)return;
 NSDictionary *m=[_scene takePerformanceSample];double cpu=WOHProcessCPUSeconds(),memory=WOHPhysicalMemoryMiB(),dt=now-_perfTime;
 if(_perfTime>0&&dt>0){double fps=woh_ios::performanceRate([m[@"frames"] doubleValue],dt);NSString *cpuLabel=cpu>=0&&_perfCPU>=0?[NSString stringWithFormat:@"%.0f%%",100*woh_ios::performanceRate(cpu-_perfCPU,dt)]:@"—";NSString *memLabel=memory>=0?[NSString stringWithFormat:@"%.0f MB",memory]:@"—";
 NSUInteger gpuFrames=[m[@"gpuFrames"] unsignedIntegerValue],commands=[m[@"commands"] unsignedIntegerValue];NSString *gpu=gpuFrames?[NSString stringWithFormat:@"%.1fms / %.0f%%",1000*[m[@"gpuSeconds"] doubleValue]/gpuFrames,woh_ios::gpuTimeShare([m[@"gpuSeconds"] doubleValue],dt)]:(commands?@"计时不可用":@"无完成命令");
 NSUInteger hits=[m[@"cacheHits"] unsignedIntegerValue],misses=[m[@"cacheMisses"] unsignedIntegerValue];NSString *hitRate=hits+misses?[NSString stringWithFormat:@"%.0f%%",100.*hits/(hits+misses)]:@"—";
 NSString *dynamic=[m[@"dynamicIntervals"] unsignedLongLongValue]?[NSString stringWithFormat:@"%.1f",[m[@"dynamicFPS"] doubleValue]]:@"—";
 NSString *rescue=[m[@"warmRescueDemand"] unsignedLongLongValue]?[NSString stringWithFormat:@"%.0f%%",[m[@"warmRescuePercent"] doubleValue]]:@"—";
 _perfHUD.text=[NSString stringWithFormat:@"Metal FPS %.1f · %lux%lu\n动态 Metal %@ FPS · 预热累计 %@\n内存 %@ · CPU %@\nGPU(本应用) %@\n缓存 %@ · 预热命中 %lu\n预载候选 %lu · 本秒完成 %lu / %.1f MB\n预载中 %@ · 缺图 %@\nRuntime %lu次 %.0fms / 峰值 %.1fms",fps,(unsigned long)[m[@"renderWidth"] unsignedIntegerValue],(unsigned long)[m[@"renderHeight"] unsignedIntegerValue],dynamic,rescue,memLabel,cpuLabel,gpu,hitRate,(unsigned long)[m[@"warmHits"] unsignedIntegerValue],(unsigned long)[m[@"warmCandidates"] unsignedIntegerValue],(unsigned long)[m[@"warmLoads"] unsignedIntegerValue],[m[@"warmBytes"] unsignedLongLongValue]/1048576.,m[@"loadingImages"],m[@"failedImages"],(unsigned long)_perfRuntimeCalls,_perfRuntimeSeconds*1000,_perfRuntimeMax*1000];}
 _perfTime=now;_perfCPU=cpu;_perfRuntimeCalls=0;_perfRuntimeSeconds=_perfRuntimeMax=0;
}
- (void)layoutInputSurface {_inputSurface.frame=_stage.bounds;auto fit=woh_ios::gameCanvas(_stage.bounds.size.width,_stage.bounds.size.height);CGFloat w=MIN(fit.w,MAX(80,fit.w*200/1920.));_inputProgress.frame=CGRectMake(fit.x+MAX(0,fit.w-w-12),fit.y+MAX(0,fit.h-14),w,6);}
- (void)syncInputSurface {NSDictionary *r=WOHInputModel(_state);BOOL captures=WOHInputCaptures(_state)&&[_state[@"scene"] isEqual:@"play"];if(_inputSurface.hidden==captures)_inputSurface.hidden=!captures;BOOL progressHidden=!captures||[r[@"elapsedMs"] intValue]<=0;if(_inputProgress.hidden!=progressHidden)_inputProgress.hidden=progressHidden;float progress=std::clamp(([r[@"progressLeft"] intValue]-4)/192.,0.,1.);if(_inputProgress.progress!=progress)_inputProgress.progress=progress;if(!captures){_inputHeldIdentity=nil;return;}if(!_inputHeldIdentity)return;NSString *identity=[NSString stringWithFormat:@"%@ %@ %@",r[@"generation"],r[@"trigger"],r[@"epoch"]];if(!captures||![_inputHeldIdentity isEqual:identity])_inputHeldIdentity=nil;}
- (BOOL)inputTransientUIClosed {return !_suspended&&!_menuPaused&&!_settingsOpen&&!_gameMenu&&!_closingGameMenu&&!_toolsOverlay&&!_readingOverlay&&!_extraCurtain&&!self.presentedViewController&&_choiceOverlay.hidden&&_extraPanel.hidden;}
- (void)refreshInputAckGate {NSDictionary *r=WOHInputModel(_state);NSString *release=r[@"jumpRelease"];BOOL releasePending=release.length&&![release isEqual:@"0"];BOOL pending=releasePending||[r[@"readyPending"] boolValue];BOOL gate=pending&&[_state[@"scene"] isEqual:@"play"]&&![_state[@"error"] length]&&[self inputTransientUIClosed]&&(!releasePending||_media.movieView.hidden);if(gate&&!_inputAckGateOpen)[_scene retryFrame];_inputAckGateOpen=gate;}
- (void)inputPointerPhase:(NSInteger)phase point:(CGPoint)point {if(!_state||_suspended||_menuPaused||_settingsOpen||_toolsOverlay||_rewinding||_importing)return;NSDictionary *r=WOHInputModel(_state);if(![r[@"enabled"] boolValue]||[r[@"readyPending"] boolValue]||[r[@"trigger"] isEqual:@"0"])return;NSString *identity=[NSString stringWithFormat:@"%@ %@ %@",r[@"generation"],r[@"trigger"],r[@"epoch"]];if(phase==2){if(_inputHeldIdentity){_inputHeldIdentity=nil;[self send:@"inputCancel" payload:identity];}return;}if(phase==0){if(_inputHeldIdentity)return;_inputHeldIdentity=identity;}else{if(![_inputHeldIdentity isEqual:identity])return;_inputHeldIdentity=nil;}auto fit=woh_ios::gameCanvas(_inputSurface.bounds.size.width,_inputSurface.bounds.size.height);[self send:@"inputPointer" payload:[NSString stringWithFormat:@"%@ %d %d",identity,phase==0?1:0,fit.contains(point.x,point.y)?1:0]];}

- (void)toggleStoryUnlock:(UISwitch *)sender {
 if(!_toolsOverlay||_toolsClosing||_importing||_rewinding||self.presentedViewController||![_state[@"scene"] isEqual:@"title"]){sender.on=[_state[@"storyUnlock"] boolValue];return;}
 [self send:@"storyUnlock" payload:sender.on?@"1":@"0"];
 BOOL applied=[_state[@"storyUnlock"] boolValue];sender.on=applied;
 [NSUserDefaults.standardUserDefaults setBool:applied forKey:@"woh.storyUnlock"];
}
- (void)showLauncherTools {
 if(![self toolsAvailable])return;
 [self clearMouseHover];_mouseSurface.hidden=YES;_mouseTap.enabled=NO;_mousePan.enabled=NO;
 BOOL title=[_state[@"scene"] isEqual:@"title"];
 _toolsOverlay=[[UIView alloc]initWithFrame:self.view.bounds];_toolsOverlay.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;_toolsOverlay.accessibilityViewIsModal=YES;
 _toolsShield=[[UIControl alloc]initWithFrame:_toolsOverlay.bounds];_toolsShield.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;_toolsShield.backgroundColor=[UIColor colorWithWhite:0 alpha:.22];[_toolsShield addTarget:self action:@selector(closeToolsDrawer) forControlEvents:UIControlEventTouchUpInside];[_toolsOverlay addSubview:_toolsShield];
 _toolsDrawer=[UIView new];_toolsDrawer.backgroundColor=[UIColor colorWithRed:.105 green:.12 blue:.145 alpha:.98];_toolsDrawer.layer.cornerRadius=14;_toolsDrawer.clipsToBounds=YES;[_toolsOverlay addSubview:_toolsDrawer];
 UILabel *heading=[UILabel new];heading.text=@"运行器工具  ·  拖动";heading.userInteractionEnabled=YES;heading.accessibilityHint=@"按住标题拖动窗口";heading.textColor=UIColor.whiteColor;heading.font=[UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];heading.translatesAutoresizingMaskIntoConstraints=NO;[_toolsDrawer addSubview:heading];
 UIButton *close=[self button:@"×" action:@selector(closeToolsDrawer)];close.titleLabel.font=[UIFont systemFontOfSize:24 weight:UIFontWeightRegular];close.accessibilityLabel=@"关闭运行器工具";close.translatesAutoresizingMaskIntoConstraints=NO;[_toolsDrawer addSubview:close];
 UIScrollView *scroll=[UIScrollView new];scroll.translatesAutoresizingMaskIntoConstraints=NO;scroll.alwaysBounceVertical=NO;[_toolsDrawer addSubview:scroll];
 UIStackView *stack=[UIStackView new];stack.axis=UILayoutConstraintAxisVertical;stack.spacing=8;stack.translatesAutoresizingMaskIntoConstraints=NO;[scroll addSubview:stack];
 [NSLayoutConstraint activateConstraints:@[[heading.leadingAnchor constraintEqualToAnchor:_toolsDrawer.leadingAnchor constant:14],[heading.centerYAnchor constraintEqualToAnchor:close.centerYAnchor],[close.trailingAnchor constraintEqualToAnchor:_toolsDrawer.trailingAnchor constant:-8],[close.topAnchor constraintEqualToAnchor:_toolsDrawer.topAnchor constant:4],[close.widthAnchor constraintEqualToConstant:44],[close.heightAnchor constraintEqualToConstant:44],[heading.trailingAnchor constraintEqualToAnchor:close.leadingAnchor constant:-4],[heading.heightAnchor constraintEqualToConstant:44],[scroll.topAnchor constraintEqualToAnchor:close.bottomAnchor constant:4],[scroll.leadingAnchor constraintEqualToAnchor:_toolsDrawer.leadingAnchor],[scroll.trailingAnchor constraintEqualToAnchor:_toolsDrawer.trailingAnchor],[scroll.bottomAnchor constraintEqualToAnchor:_toolsDrawer.bottomAnchor constant:-10],[stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:4],[stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-4],[stack.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor constant:12],[stack.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor constant:-12],[stack.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-24]]];
 UIPanGestureRecognizer *drawerDrag=[[UIPanGestureRecognizer alloc]initWithTarget:self action:@selector(dragToolsDrawer:)];drawerDrag.maximumNumberOfTouches=1;[heading addGestureRecognizer:drawerDrag];
 UILabel *input=[UILabel new];input.text=@"操作模式";input.textColor=[UIColor colorWithWhite:.73 alpha:1];input.font=[UIFont systemFontOfSize:12 weight:UIFontWeightMedium];[stack addArrangedSubview:input];
 UISegmentedControl *mode=[[UISegmentedControl alloc]initWithItems:@[@"直接触屏",@"鼠标模式"]];mode.selectedSegmentIndex=_mouseMode?1:0;mode.overrideUserInterfaceStyle=UIUserInterfaceStyleDark;[mode addTarget:self action:@selector(selectMouseMode:) forControlEvents:UIControlEventValueChanged];[mode.heightAnchor constraintGreaterThanOrEqualToConstant:36].active=YES;[stack addArrangedSubview:mode];
 UILabel *help=[UILabel new];help.text=@"单指滑动移动光标，轻点左键，双指轻点返回。历史、全屏CG和快捷栏仍可直接触摸。";help.numberOfLines=0;help.font=[UIFont systemFontOfSize:12];help.textColor=[UIColor colorWithWhite:.68 alpha:1];[stack addArrangedSubview:help];
 UILabel *resolutionLabel=[UILabel new];resolutionLabel.text=@"普通场景渲染分辨率";resolutionLabel.textColor=[UIColor colorWithWhite:.73 alpha:1];resolutionLabel.font=[UIFont systemFontOfSize:12 weight:UIFontWeightMedium];[stack addArrangedSubview:resolutionLabel];
 _toolsResolution=[[UISegmentedControl alloc]initWithItems:@[@"1920",@"1440",@"1280",@"960"]];_toolsResolution.selectedSegmentIndex=std::clamp<NSInteger>(_renderPreset,0,3);_toolsResolution.overrideUserInterfaceStyle=UIUserInterfaceStyleDark;[_toolsResolution addTarget:self action:@selector(selectRenderPreset:) forControlEvents:UIControlEventValueChanged];[_toolsResolution.heightAnchor constraintGreaterThanOrEqualToConstant:36].active=YES;[stack addArrangedSubview:_toolsResolution];
 UILabel *resolutionNote=[UILabel new];resolutionNote.numberOfLines=0;resolutionNote.font=[UIFont systemFontOfSize:11];resolutionNote.textColor=[UIColor colorWithWhite:.68 alpha:1];resolutionNote.text=@"1920 原画质 · 1440 均衡 · 1280 性能 · 960 省电。只影响 Metal 内部渲染，逻辑坐标与游戏 UI 不变。";[stack addArrangedSubview:resolutionNote];
 UILabel *animationLabel=[UILabel new];animationLabel.text=@"转场及动画渲染分辨率";animationLabel.textColor=[UIColor colorWithWhite:.73 alpha:1];animationLabel.font=[UIFont systemFontOfSize:12 weight:UIFontWeightMedium];[stack addArrangedSubview:animationLabel];
 UISegmentedControl *animationPreset=[[UISegmentedControl alloc] initWithItems:@[@"原设置",@"900P",@"720P",@"540P"]];NSUserDefaults *ap=NSUserDefaults.standardUserDefaults;animationPreset.selectedSegmentIndex=[ap objectForKey:@"woh.animationRenderPreset"]?std::clamp<NSInteger>([ap integerForKey:@"woh.animationRenderPreset"],0,3):2;animationPreset.overrideUserInterfaceStyle=UIUserInterfaceStyleDark;[animationPreset addTarget:self action:@selector(selectAnimationRenderPreset:) forControlEvents:UIControlEventValueChanged];[animationPreset.heightAnchor constraintGreaterThanOrEqualToConstant:36].active=YES;[stack addArrangedSubview:animationPreset];
 UIStackView *animationLockRow=[UIStackView new];animationLockRow.axis=UILayoutConstraintAxisHorizontal;animationLockRow.alignment=UIStackViewAlignmentCenter;UILabel *animationLockLabel=[UILabel new];animationLockLabel.text=@"手动锁定所选动画分辨率";animationLockLabel.textColor=UIColor.whiteColor;animationLockLabel.font=[UIFont systemFontOfSize:13 weight:UIFontWeightMedium];[animationLockRow addArrangedSubview:animationLockLabel];UIView *animationLockSpacer=[UIView new];[animationLockRow addArrangedSubview:animationLockSpacer];UISwitch *animationLock=[UISwitch new];animationLock.on=[ap objectForKey:@"woh.animationRenderLock"]?[ap boolForKey:@"woh.animationRenderLock"]:YES;animationLock.accessibilityLabel=@"手动锁定所选动画分辨率";[animationLock addTarget:self action:@selector(toggleAnimationRenderLock:) forControlEvents:UIControlEventValueChanged];[animationLockRow addArrangedSubview:animationLock];[stack addArrangedSubview:animationLockRow];
 UILabel *animationNote=[UILabel new];animationNote.numberOfLines=0;animationNote.font=[UIFont systemFontOfSize:11];animationNote.textColor=[UIColor colorWithWhite:.68 alpha:1];animationNote.text=@"开启后，在转场、屏幕波纹、活动粒子及图层波浪/噪点期间保持所选分辨率，结束后恢复普通分辨率。AVPlayer 视频单独渲染，不受此设置控制。";[stack addArrangedSubview:animationNote];

 UILabel *warmCacheHeading=[UILabel new];warmCacheHeading.text=@"预加载缓存容量";warmCacheHeading.textColor=[UIColor colorWithWhite:.73 alpha:1];warmCacheHeading.font=[UIFont systemFontOfSize:12 weight:UIFontWeightMedium];[stack addArrangedSubview:warmCacheHeading];
 UIStackView *warmCacheValueRow=[UIStackView new];warmCacheValueRow.axis=UILayoutConstraintAxisHorizontal;warmCacheValueRow.alignment=UIStackViewAlignmentCenter;UILabel *warmCacheRange=[UILabel new];warmCacheRange.text=@"64–512 MiB";warmCacheRange.textColor=[UIColor colorWithWhite:.68 alpha:1];warmCacheRange.font=[UIFont systemFontOfSize:12];[warmCacheValueRow addArrangedSubview:warmCacheRange];UIView *warmCacheSpacer=[UIView new];[warmCacheValueRow addArrangedSubview:warmCacheSpacer];_toolsWarmCacheValueLabel=[UILabel new];_toolsWarmCacheValueLabel.text=[NSString stringWithFormat:@"%lu MiB",(unsigned long)[_scene warmCacheBudgetMiB]];_toolsWarmCacheValueLabel.textColor=UIColor.whiteColor;_toolsWarmCacheValueLabel.font=[UIFont monospacedDigitSystemFontOfSize:13 weight:UIFontWeightSemibold];_toolsWarmCacheValueLabel.textAlignment=NSTextAlignmentRight;[_toolsWarmCacheValueLabel setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];[warmCacheValueRow addArrangedSubview:_toolsWarmCacheValueLabel];[stack addArrangedSubview:warmCacheValueRow];
 _toolsWarmCacheSlider=[UISlider new];_toolsWarmCacheSlider.minimumValue=(float)woh_ios::warmCacheMinMiB;_toolsWarmCacheSlider.maximumValue=(float)woh_ios::warmCacheMaxMiB;_toolsWarmCacheSlider.value=(float)[_scene warmCacheBudgetMiB];_toolsWarmCacheSlider.minimumTrackTintColor=[UIColor colorWithRed:.38 green:.68 blue:.91 alpha:1];_toolsWarmCacheSlider.accessibilityLabel=@"预加载缓存容量";_toolsWarmCacheSlider.accessibilityHint=@"64 到 512 MiB，每 8 MiB 一档；调整后立即应用。";[_toolsWarmCacheSlider addTarget:self action:@selector(warmCacheBudgetChanged:) forControlEvents:UIControlEventValueChanged];_toolsWarmCacheSlider.accessibilityValue=_toolsWarmCacheValueLabel.text;[_toolsWarmCacheSlider.heightAnchor constraintGreaterThanOrEqualToConstant:30].active=YES;[stack addArrangedSubview:_toolsWarmCacheSlider];
 UILabel *warmCacheNote=[UILabel new];warmCacheNote.numberOfLines=0;warmCacheNote.font=[UIFont systemFontOfSize:11];warmCacheNote.textColor=[UIColor colorWithWhite:.68 alpha:1];warmCacheNote.text=@"只调整预加载缓存目标，不代表应用总内存上限。iOS 可根据内存压力提前回收缓存。每 8 MiB 调整，重启后保留。";[stack addArrangedSubview:warmCacheNote];
 _toolsWarmImageLabel=[UILabel new];_toolsWarmImageLabel.font=[UIFont systemFontOfSize:13 weight:UIFontWeightMedium];_toolsWarmImageLabel.textColor=UIColor.whiteColor;_toolsWarmImageLabel.text=[NSString stringWithFormat:@"单张预加载上限：%lu MiB",(unsigned long)[_scene warmImageLimitMiB]];[stack addArrangedSubview:_toolsWarmImageLabel];
 _toolsWarmImageSlider=[UISlider new];_toolsWarmImageSlider.minimumValue=woh_ios::warmImageMinMiB;_toolsWarmImageSlider.maximumValue=woh_ios::warmImageMaxMiB;_toolsWarmImageSlider.value=[_scene warmImageLimitMiB];_toolsWarmImageSlider.accessibilityLabel=@"单张预加载上限";_toolsWarmImageSlider.accessibilityValue=[NSString stringWithFormat:@"%lu MiB",(unsigned long)[_scene warmImageLimitMiB]];[_toolsWarmImageSlider addTarget:self action:@selector(warmImageLimitChanged:) forControlEvents:UIControlEventValueChanged];[_toolsWarmImageSlider.heightAnchor constraintGreaterThanOrEqualToConstant:30].active=YES;[stack addArrangedSubview:_toolsWarmImageSlider];
 UILabel *singleNote=[UILabel new];singleNote.numberOfLines=0;singleNote.font=[UIFont systemFontOfSize:11];singleNote.textColor=[UIColor colorWithWhite:.68 alpha:1];singleNote.text=@"64–256 MiB，每 8 MiB 一档；实际还受总缓存预算和纹理安全尺寸限制。";[stack addArrangedSubview:singleNote];
 UIStackView *perfRow=[UIStackView new];perfRow.axis=UILayoutConstraintAxisHorizontal;perfRow.alignment=UIStackViewAlignmentCenter;UILabel *perfLabel=[UILabel new];perfLabel.text=@"性能监控（可拖动）";perfLabel.textColor=UIColor.whiteColor;perfLabel.font=[UIFont systemFontOfSize:15];[perfRow addArrangedSubview:perfLabel];UISwitch *perfSwitch=[UISwitch new];perfSwitch.on=_perfEnabled;[perfSwitch setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];[perfSwitch addTarget:self action:@selector(togglePerformance:) forControlEvents:UIControlEventValueChanged];[perfRow addArrangedSubview:perfSwitch];[stack addArrangedSubview:perfRow];
 UILabel *perfNote=[UILabel new];perfNote.numberOfLines=0;perfNote.font=[UIFont systemFontOfSize:12];perfNote.textColor=[UIColor colorWithWhite:.68 alpha:1];perfNote.text=@"FPS按成功提交呈现的完成帧计数，静态画面低FPS正常。动态FPS是同一文字渐显或转场/动画区间的完成帧间隔统计，不含静止等待；预热累计为预热命中/(预热命中+同步路径未命中)。CPU 100%约等于占满一个逻辑核心；GPU为场景命令缓冲耗时和时间占比估算，非全机GPU利用率。Runtime为同步命令墙钟耗时，非CPU时间。菜单中仍显示，避免挡住操作时暂停拖动。";[stack addArrangedSubview:perfNote];
 UIStackView *lookaheadRow=[UIStackView new];lookaheadRow.axis=UILayoutConstraintAxisHorizontal;lookaheadRow.alignment=UIStackViewAlignmentCenter;UILabel *lookaheadLabel=[UILabel new];lookaheadLabel.text=@"脚本图片前瞻（试验）";lookaheadLabel.textColor=UIColor.whiteColor;lookaheadLabel.font=[UIFont systemFontOfSize:15];[lookaheadRow addArrangedSubview:lookaheadLabel];UISwitch *lookaheadSwitch=[UISwitch new];lookaheadSwitch.on=![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableImageLookahead"];[lookaheadSwitch addTarget:self action:@selector(toggleImageLookahead:) forControlEvents:UIControlEventValueChanged];[lookaheadRow addArrangedSubview:lookaheadSwitch];[stack addArrangedSubview:lookaheadRow];
 UILabel *lookaheadNote=[UILabel new];lookaheadNote.numberOfLines=0;lookaheadNote.font=[UIFont systemFontOfSize:11];lookaheadNote.textColor=[UIColor colorWithWhite:.68 alpha:1];lookaheadNote.text=@"只读识别后续直接图片指令，后台预热；不执行脚本、不等待预热结果。";[stack addArrangedSubview:lookaheadNote];
 UIStackView *asyncBGMRow=[UIStackView new];asyncBGMRow.axis=UILayoutConstraintAxisHorizontal;asyncBGMRow.alignment=UIStackViewAlignmentCenter;UILabel *asyncBGMLabel=[UILabel new];asyncBGMLabel.text=@"BGM 异步准备（试验）";asyncBGMLabel.textColor=UIColor.whiteColor;asyncBGMLabel.font=[UIFont systemFontOfSize:15];[asyncBGMRow addArrangedSubview:asyncBGMLabel];UISwitch *asyncBGMSwitch=[UISwitch new];asyncBGMSwitch.on=![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableAsyncBGM"];[asyncBGMSwitch addTarget:self action:@selector(toggleAsyncBGM:) forControlEvents:UIControlEventValueChanged];[asyncBGMRow addArrangedSubview:asyncBGMSwitch];[stack addArrangedSubview:asyncBGMRow];
 UILabel *asyncBGMNote=[UILabel new];asyncBGMNote.numberOfLines=0;asyncBGMNote.font=[UIFont systemFontOfSize:11];asyncBGMNote.textColor=[UIColor colorWithWhite:.68 alpha:1];asyncBGMNote.text=@"仅影响下一次 BGM 请求；关闭后恢复同步准备。";[stack addArrangedSubview:asyncBGMNote];
 UIStackView *bgmRefillRow=[UIStackView new];bgmRefillRow.axis=UILayoutConstraintAxisHorizontal;bgmRefillRow.alignment=UIStackViewAlignmentCenter;UILabel *bgmRefillLabel=[UILabel new];bgmRefillLabel.text=@"BGM 后台缓冲（试验）";bgmRefillLabel.textColor=UIColor.whiteColor;bgmRefillLabel.font=[UIFont systemFontOfSize:15];[bgmRefillRow addArrangedSubview:bgmRefillLabel];UISwitch *bgmRefillSwitch=[UISwitch new];bgmRefillSwitch.on=![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableAsyncBGMRefill"];[bgmRefillSwitch addTarget:self action:@selector(toggleAsyncBGMRefill:) forControlEvents:UIControlEventValueChanged];[bgmRefillRow addArrangedSubview:bgmRefillSwitch];[stack addArrangedSubview:bgmRefillRow];
 UILabel *bgmRefillNote=[UILabel new];bgmRefillNote.numberOfLines=0;bgmRefillNote.font=[UIFont systemFontOfSize:11];bgmRefillNote.textColor=[UIColor colorWithWhite:.68 alpha:1];bgmRefillNote.text=@"仅对下次异步准备的 BGM 生效；关闭恢复主线程补充缓冲。";[stack addArrangedSubview:bgmRefillNote];
 UIStackView *voiceAsyncRow=[UIStackView new];voiceAsyncRow.axis=UILayoutConstraintAxisHorizontal;voiceAsyncRow.alignment=UIStackViewAlignmentCenter;UILabel *voiceAsyncLabel=[UILabel new];voiceAsyncLabel.text=@"人物语音异步解码（试验）";voiceAsyncLabel.textColor=UIColor.whiteColor;voiceAsyncLabel.font=[UIFont systemFontOfSize:15];[voiceAsyncRow addArrangedSubview:voiceAsyncLabel];UISwitch *voiceAsyncSwitch=[UISwitch new];voiceAsyncSwitch.on=![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableAsyncVoice"];[voiceAsyncSwitch addTarget:self action:@selector(toggleAsyncVoice:) forControlEvents:UIControlEventValueChanged];[voiceAsyncRow addArrangedSubview:voiceAsyncSwitch];[stack addArrangedSubview:voiceAsyncRow];
 UILabel *voiceAsyncNote=[UILabel new];voiceAsyncNote.numberOfLines=0;voiceAsyncNote.font=[UIFont systemFontOfSize:11];voiceAsyncNote.textColor=[UIColor colorWithWhite:.68 alpha:1];voiceAsyncNote.text=@"剧情语音首次及后续解码使用后台线程；仅影响下一次语音，历史回放与音效不变。";[stack addArrangedSubview:voiceAsyncNote];
 UIStackView *gpuTextRow=[UIStackView new];gpuTextRow.axis=UILayoutConstraintAxisHorizontal;gpuTextRow.alignment=UIStackViewAlignmentCenter;UILabel *gpuTextLabel=[UILabel new];gpuTextLabel.text=@"GPU 文字渲染（试验）";gpuTextLabel.textColor=UIColor.whiteColor;gpuTextLabel.font=[UIFont systemFontOfSize:15];[gpuTextRow addArrangedSubview:gpuTextLabel];UISwitch *gpuTextSwitch=[UISwitch new];gpuTextSwitch.on=![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableGPUText"];gpuTextSwitch.accessibilityLabel=@"GPU 文字渲染";[gpuTextSwitch setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];[gpuTextSwitch addTarget:self action:@selector(toggleGPUText:) forControlEvents:UIControlEventValueChanged];[gpuTextRow addArrangedSubview:gpuTextSwitch];[stack addArrangedSubview:gpuTextRow];
 UIStackView *gpuGroupRow=[UIStackView new];gpuGroupRow.axis=UILayoutConstraintAxisHorizontal;gpuGroupRow.alignment=UIStackViewAlignmentCenter;UILabel *gpuGroupLabel=[UILabel new];gpuGroupLabel.text=@"GPU 文字分组合成（试验）";gpuGroupLabel.textColor=UIColor.whiteColor;gpuGroupLabel.font=[UIFont systemFontOfSize:15];[gpuGroupRow addArrangedSubview:gpuGroupLabel];UISwitch *gpuGroupSwitch=[UISwitch new];gpuGroupSwitch.on=![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableGPUTextGroups"];gpuGroupSwitch.accessibilityLabel=@"GPU 文字分组合成";[gpuGroupSwitch setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];[gpuGroupSwitch addTarget:self action:@selector(toggleGPUTextGroups:) forControlEvents:UIControlEventValueChanged];[gpuGroupRow addArrangedSubview:gpuGroupSwitch];[stack addArrangedSubview:gpuGroupRow];
 UIStackView *glyphBatchRow=[UIStackView new];glyphBatchRow.axis=UILayoutConstraintAxisHorizontal;glyphBatchRow.alignment=UIStackViewAlignmentCenter;UILabel *glyphBatchLabel=[UILabel new];glyphBatchLabel.text=@"GPU 字形批量绘制（试验）";glyphBatchLabel.textColor=UIColor.whiteColor;glyphBatchLabel.font=[UIFont systemFontOfSize:15];[glyphBatchRow addArrangedSubview:glyphBatchLabel];UISwitch *glyphBatchSwitch=[UISwitch new];glyphBatchSwitch.on=![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableGlyphDrawBatch"];glyphBatchSwitch.accessibilityLabel=@"GPU 字形批量绘制";[glyphBatchSwitch addTarget:self action:@selector(toggleGlyphDrawBatch:) forControlEvents:UIControlEventValueChanged];[glyphBatchRow addArrangedSubview:glyphBatchSwitch];[stack addArrangedSubview:glyphBatchRow];
 UIStackView *glyphPoolRow=[UIStackView new];glyphPoolRow.axis=UILayoutConstraintAxisHorizontal;glyphPoolRow.alignment=UIStackViewAlignmentCenter;UILabel *glyphPoolLabel=[UILabel new];glyphPoolLabel.text=@"GPU 顶点缓冲池（试验）";glyphPoolLabel.textColor=UIColor.whiteColor;glyphPoolLabel.font=[UIFont systemFontOfSize:15];[glyphPoolRow addArrangedSubview:glyphPoolLabel];UISwitch *glyphPoolSwitch=[UISwitch new];glyphPoolSwitch.on=![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableGlyphVertexPool"];[glyphPoolSwitch addTarget:self action:@selector(toggleGlyphVertexPool:) forControlEvents:UIControlEventValueChanged];[glyphPoolRow addArrangedSubview:glyphPoolSwitch];[stack addArrangedSubview:glyphPoolRow];
 UIStackView *transitionTextRow=[UIStackView new];transitionTextRow.axis=UILayoutConstraintAxisHorizontal;transitionTextRow.alignment=UIStackViewAlignmentCenter;UILabel *transitionTextLabel=[UILabel new];transitionTextLabel.text=@"GPU 转场文字（试验）";transitionTextLabel.textColor=UIColor.whiteColor;transitionTextLabel.font=[UIFont systemFontOfSize:15];[transitionTextRow addArrangedSubview:transitionTextLabel];UISwitch *transitionTextSwitch=[UISwitch new];transitionTextSwitch.on=![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableGPUTransitionText"];transitionTextSwitch.accessibilityLabel=@"GPU 转场文字";[transitionTextSwitch addTarget:self action:@selector(toggleGPUTransitionText:) forControlEvents:UIControlEventValueChanged];[transitionTextRow addArrangedSubview:transitionTextSwitch];[stack addArrangedSubview:transitionTextRow];
 for(NSArray<NSString *> *option in @[@[@"转场背景复用（试验）",@"woh.disableTransitionBackgroundReuse"],@[@"安全转场双帧（试验）",@"woh.disableTransitionOverlap"],@[@"场景纹理复用（试验）",@"woh.disableSceneSurfaceReuse"]]){UIStackView *row=[UIStackView new];row.axis=UILayoutConstraintAxisHorizontal;row.alignment=UIStackViewAlignmentCenter;UILabel *label=[UILabel new];label.text=option[0];label.textColor=UIColor.whiteColor;label.font=[UIFont systemFontOfSize:15];[row addArrangedSubview:label];UISwitch *sw=[UISwitch new];sw.on=![NSUserDefaults.standardUserDefaults boolForKey:option[1]];sw.accessibilityIdentifier=option[1];[sw addTarget:self action:@selector(toggleAnimationOptimization:) forControlEvents:UIControlEventValueChanged];[row addArrangedSubview:sw];[stack addArrangedSubview:row];}

 UILabel *gpuTextNote=[UILabel new];gpuTextNote.numberOfLines=0;gpuTextNote.font=[UIFont systemFontOfSize:11];gpuTextNote.textColor=[UIColor colorWithWhite:.68 alpha:1];gpuTextNote.text=@"开启时优先使用 Metal 字形图集；特殊排版自动使用原绘制方式。如文字显示异常，可关闭此项。";[stack addArrangedSubview:gpuTextNote];
 UIStackView *glyphCacheRow=[UIStackView new];glyphCacheRow.axis=UILayoutConstraintAxisHorizontal;glyphCacheRow.alignment=UIStackViewAlignmentCenter;UILabel *glyphCacheLabel=[UILabel new];glyphCacheLabel.text=@"跨页字形缓存（试验）";glyphCacheLabel.textColor=UIColor.whiteColor;glyphCacheLabel.font=[UIFont systemFontOfSize:15];[glyphCacheRow addArrangedSubview:glyphCacheLabel];UISwitch *glyphCacheSwitch=[UISwitch new];glyphCacheSwitch.on=![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableGlyphRasterCache"];[glyphCacheSwitch addTarget:self action:@selector(toggleGlyphRasterCache:) forControlEvents:UIControlEventValueChanged];[glyphCacheRow addArrangedSubview:glyphCacheSwitch];[stack addArrangedSubview:glyphCacheRow];
 UILabel *glyphCacheNote=[UILabel new];glyphCacheNote.numberOfLines=0;glyphCacheNote.font=[UIFont systemFontOfSize:11];glyphCacheNote.textColor=[UIColor colorWithWhite:.68 alpha:1];glyphCacheNote.text=@"复用相同字体、样式和像素位置的字形；关闭后恢复上一版 GPU 图集生成方式。";[stack addArrangedSubview:glyphCacheNote];
 UIStackView *persistentRow=[UIStackView new];persistentRow.axis=UILayoutConstraintAxisHorizontal;persistentRow.alignment=UIStackViewAlignmentCenter;UILabel *persistentLabel=[UILabel new];persistentLabel.text=@"常驻 GPU 字形图集（试验）";persistentLabel.textColor=UIColor.whiteColor;persistentLabel.font=[UIFont systemFontOfSize:15];[persistentRow addArrangedSubview:persistentLabel];UISwitch *persistentSwitch=[UISwitch new];persistentSwitch.on=![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disablePersistentGlyphAtlas"];[persistentSwitch addTarget:self action:@selector(togglePersistentGlyphAtlas:) forControlEvents:UIControlEventValueChanged];[persistentRow addArrangedSubview:persistentSwitch];[stack addArrangedSubview:persistentRow];
 UIStackView *backgroundRow=[UIStackView new];backgroundRow.axis=UILayoutConstraintAxisHorizontal;backgroundRow.alignment=UIStackViewAlignmentCenter;UILabel *backgroundLabel=[UILabel new];backgroundLabel.text=@"静态背景复用（试验）";backgroundLabel.textColor=UIColor.whiteColor;backgroundLabel.font=[UIFont systemFontOfSize:15];[backgroundRow addArrangedSubview:backgroundLabel];UISwitch *backgroundSwitch=[UISwitch new];backgroundSwitch.on=![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableStaticBackground"];[backgroundSwitch addTarget:self action:@selector(toggleStaticBackground:) forControlEvents:UIControlEventValueChanged];[backgroundRow addArrangedSubview:backgroundSwitch];[stack addArrangedSubview:backgroundRow];
 UIStackView *pipelineRow=[UIStackView new];pipelineRow.axis=UILayoutConstraintAxisHorizontal;pipelineRow.alignment=UIStackViewAlignmentCenter;UILabel *pipelineLabel=[UILabel new];pipelineLabel.text=@"Metal 双帧流水线（试验）";pipelineLabel.textColor=UIColor.whiteColor;pipelineLabel.font=[UIFont systemFontOfSize:15];[pipelineRow addArrangedSubview:pipelineLabel];UISwitch *pipelineSwitch=[UISwitch new];pipelineSwitch.on=![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableFramePipeline"];[pipelineSwitch addTarget:self action:@selector(toggleFramePipeline:) forControlEvents:UIControlEventValueChanged];[pipelineRow addArrangedSubview:pipelineSwitch];[stack addArrangedSubview:pipelineRow];
 UILabel *pipelineNote=[UILabel new];pipelineNote.numberOfLines=0;pipelineNote.font=[UIFont systemFontOfSize:11];pipelineNote.textColor=[UIColor colorWithWhite:.68 alpha:1];pipelineNote.text=@"仅普通文字渐显且背景缓存命中时允许两帧并行；转场、特殊输入、存档截图仍等待完成。异常时可关闭。";[stack addArrangedSubview:pipelineNote];
 UILabel *runtimeNote=[UILabel new];runtimeNote.numberOfLines=0;runtimeNote.font=[UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightRegular];runtimeNote.textColor=UIColor.whiteColor;runtimeNote.text=[NSString stringWithFormat:@"%@ / %@\n%@ PC %@\n%@",_state[@"scene"],_state[@"waiting"],_state[@"module"],_state[@"modulePc"],_state[@"error"]?:@""];[stack addArrangedSubview:runtimeNote];
 UIButton *retry=[self button:@"重试当前帧渲染" action:@selector(retryRendering)];[retry.heightAnchor constraintGreaterThanOrEqualToConstant:40].active=YES;[stack addArrangedSubview:retry];
 UILabel *section=[UILabel new];section.text=@"语言与资源";section.textColor=[UIColor colorWithWhite:.73 alpha:1];section.font=[UIFont systemFontOfSize:12 weight:UIFontWeightMedium];[stack addArrangedSubview:section];
 _toolsLanguage=[[UISegmentedControl alloc]initWithItems:@[@"简中",@"繁中",@"日文",@"EN"]];_toolsLanguage.selectedSegmentIndex=_language.selectedSegmentIndex;_toolsLanguage.overrideUserInterfaceStyle=UIUserInterfaceStyleDark;[_toolsLanguage addTarget:self action:@selector(toolsSelectLanguage:) forControlEvents:UIControlEventValueChanged];[_toolsLanguage.heightAnchor constraintGreaterThanOrEqualToConstant:36].active=YES;[stack addArrangedSubview:_toolsLanguage];
 NSArray *titles=@[@"导入字体",@"澄空汉化管理",@"位图字体试验",@"一键导出诊断"];SEL selectors[]={@selector(pickFont),@selector(showTranslationTools),@selector(showBitmapFontTools),@selector(exportToolsDiagnostic:)};
 for(NSUInteger i=0;i<titles.count;i++){UIButton *b=[self button:titles[i] action:selectors[i]];b.titleLabel.font=[UIFont systemFontOfSize:15 weight:UIFontWeightMedium];b.backgroundColor=[UIColor colorWithWhite:1 alpha:.085];b.layer.cornerRadius=8;[b setTitleColor:[UIColor colorWithWhite:.48 alpha:1] forState:UIControlStateDisabled];[b.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;if(i==1||i==2)b.enabled=title;[stack addArrangedSubview:b];if(i==1)_toolsTranslation=b;if(i==2)_toolsBitmap=b;}
 UIStackView *unlockRow=[UIStackView new];unlockRow.axis=UILayoutConstraintAxisHorizontal;unlockRow.alignment=UIStackViewAlignmentCenter;unlockRow.spacing=8;
 UILabel *unlockLabel=[UILabel new];unlockLabel.text=@"全剧情、图录及乐曲解锁";unlockLabel.textColor=[UIColor colorWithWhite:title?1:.48 alpha:1];unlockLabel.font=[UIFont systemFontOfSize:15 weight:UIFontWeightMedium];unlockLabel.numberOfLines=0;[unlockRow addArrangedSubview:unlockLabel];
 UISwitch *unlockSwitch=[UISwitch new];unlockSwitch.on=[_state[@"storyUnlock"] boolValue];unlockSwitch.enabled=title;unlockSwitch.accessibilityLabel=@"全剧情、图录及乐曲解锁";[unlockSwitch setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];[unlockSwitch addTarget:self action:@selector(toggleStoryUnlock:) forControlEvents:UIControlEventValueChanged];[unlockRow addArrangedSubview:unlockSwitch];[unlockRow.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;[stack addArrangedSubview:unlockRow];
 UILabel *unlockHelp=[UILabel new];unlockHelp.text=@"开启后书库全部章节、图录全部差分及乐曲全部曲目可选。关闭恢复正常解锁条件，不伪造通关、已读或收集进度。仅标题可切换。";unlockHelp.numberOfLines=0;unlockHelp.font=[UIFont systemFontOfSize:12];unlockHelp.textColor=[UIColor colorWithWhite:.68 alpha:1];[stack addArrangedSubview:unlockHelp];
 UILabel *note=[UILabel new];note.text=title?@"双指轻点或点击 × 关闭":@"汉化和位图字体试验请返回标题操作。";note.numberOfLines=0;note.font=[UIFont systemFontOfSize:12];note.textColor=[UIColor colorWithWhite:.68 alpha:1];[stack addArrangedSubview:note];
 // No drawer-wide swipe: horizontal slider and header drags must not close the panel.
 [self.view addSubview:_toolsOverlay];[self layoutToolsDrawer];_menuPaused=YES;[_media setSuspended:YES];[self send:@"pause" payload:@""];if(!_toolsOverlay)return;
 _toolsDrawer.transform=CGAffineTransformMakeTranslation(_toolsDrawer.bounds.size.width+32,0);_toolsShield.alpha=0;
 [UIView animateWithDuration:UIAccessibilityIsReduceMotionEnabled()?0:.24 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{self->_toolsDrawer.transform=CGAffineTransformIdentity;self->_toolsShield.alpha=1;} completion:nil];
}
- (void)removeToolsDrawer {[_toolsOverlay removeFromSuperview];_toolsOverlay=nil;_toolsDrawer=nil;_toolsShield=nil;_toolsLanguage=nil;_toolsResolution=nil;_toolsWarmCacheSlider=nil;_toolsWarmCacheValueLabel=nil;_toolsWarmImageSlider=nil;_toolsWarmImageLabel=nil;_toolsTranslation=nil;_toolsBitmap=nil;_toolsClosing=NO;}
- (void)closeToolsDrawer {
 if(!_toolsOverlay||_toolsClosing||self.presentedViewController)return;_toolsClosing=YES;_toolsDrawer.userInteractionEnabled=NO;UIView *owner=_toolsOverlay;
 [UIView animateWithDuration:UIAccessibilityIsReduceMotionEnabled()?0:.20 delay:0 options:UIViewAnimationOptionCurveEaseIn|UIViewAnimationOptionBeginFromCurrentState animations:^{self->_toolsDrawer.transform=CGAffineTransformMakeTranslation(self->_toolsDrawer.bounds.size.width+32,0);self->_toolsShield.alpha=0;} completion:^(__unused BOOL finished){if(self->_toolsOverlay!=owner)return;[self removeToolsDrawer];[self finishMenuDismissal];[self refreshFloatingUI];}];
}
- (void)confirmExitGame {
 if(![_state[@"scene"] isEqual:@"title"]||_toolsOverlay||_gameMenu||self.presentedViewController)return;
 UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"结束游戏" message:@"关闭当前游戏并返回资源导入界面？" preferredStyle:UIAlertControllerStyleAlert];
 [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];__weak LabController *weakSelf=self;
 [alert addAction:[UIAlertAction actionWithTitle:@"结束" style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *action){LabController *s=weakSelf;if(!s||![s->_state[@"scene"] isEqual:@"title"])return;[s display:nil error:nil];s->_output.hidden=YES;}]];[self presentViewController:alert animated:YES completion:nil];
}
- (void)pickFont {if(self.presentedViewController||_importing||_rewinding)return;_fontLanguage=[_state[@"language"] isKindOfClass:NSString.class]?_state[@"language"]:self.language;NSMutableArray *types=[NSMutableArray new];for(NSString *ext in @[@"ttf",@"otf",@"ttc"]){UTType *t=[UTType typeWithFilenameExtension:ext];if(t)[types addObject:t];}if(!types.count)[types addObject:UTTypeData];UIDocumentPickerViewController *p=[[UIDocumentPickerViewController alloc]initForOpeningContentTypes:types asCopy:YES];p.delegate=self;_fontPicking=YES;[self presentViewController:p animated:YES completion:nil];}
// Launcher tools only; this is not a new original-game menu item.
- (void)reportTranslation:(BOOL)ok error:(NSError *)error {
 if(ok){[self removeToolsDrawer];[self dismissGameMenu];[_runtime close];[_media close];_state=nil;[self openRuntime];}
 if(self.presentedViewController)return;
 UIAlertController *a=[UIAlertController alertControllerWithTitle:ok?@"中文文本已更新":@"汉化操作失败" message:ok?@"仅简体中文剧情文本已更新。存档和自定义字体保留。请选择简体中文阅读。":(error.localizedDescription?:@"未知错误") preferredStyle:UIAlertControllerStyleAlert];
 [a addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:nil]];[self presentViewController:a animated:YES completion:nil];
}
- (void)toggleImageLookahead:(UISwitch *)sender {[NSUserDefaults.standardUserDefaults setBool:!sender.on forKey:@"woh.disableImageLookahead"];[_scene refreshImageLookahead];}
- (void)toggleGPUText:(UISwitch *)sender {[NSUserDefaults.standardUserDefaults setBool:!sender.on forKey:@"woh.disableGPUText"];[_scene refreshFont];}
- (void)toggleGlyphVertexPool:(UISwitch *)sender {[NSUserDefaults.standardUserDefaults setBool:!sender.on forKey:@"woh.disableGlyphVertexPool"];[_scene retryFrame];}
- (void)toggleAsyncVoice:(UISwitch *)sender {[NSUserDefaults.standardUserDefaults setBool:!sender.on forKey:@"woh.disableAsyncVoice"];}
- (void)toggleGlyphDrawBatch:(UISwitch *)sender {[NSUserDefaults.standardUserDefaults setBool:!sender.on forKey:@"woh.disableGlyphDrawBatch"];[_scene retryFrame];}
- (void)toggleGPUTransitionText:(UISwitch *)sender {[NSUserDefaults.standardUserDefaults setBool:!sender.on forKey:@"woh.disableGPUTransitionText"];[_scene refreshFont];}
- (void)toggleGPUTextGroups:(UISwitch *)sender {[NSUserDefaults.standardUserDefaults setBool:!sender.on forKey:@"woh.disableGPUTextGroups"];[_scene refreshFont];}
- (void)toggleStaticBackground:(UISwitch *)sender {[NSUserDefaults.standardUserDefaults setBool:!sender.on forKey:@"woh.disableStaticBackground"];[_scene retryFrame];}
- (void)toggleFramePipeline:(UISwitch *)sender {[NSUserDefaults.standardUserDefaults setBool:!sender.on forKey:@"woh.disableFramePipeline"];[_scene retryFrame];}
- (void)toggleAsyncBGMRefill:(UISwitch *)sender {[NSUserDefaults.standardUserDefaults setBool:!sender.on forKey:@"woh.disableAsyncBGMRefill"];}
- (void)toggleAsyncBGM:(UISwitch *)sender {[NSUserDefaults.standardUserDefaults setBool:!sender.on forKey:@"woh.disableAsyncBGM"];}
- (void)togglePersistentGlyphAtlas:(UISwitch *)sender {[NSUserDefaults.standardUserDefaults setBool:!sender.on forKey:@"woh.disablePersistentGlyphAtlas"];[_scene refreshFont];}
- (void)toggleGlyphRasterCache:(UISwitch *)sender {[NSUserDefaults.standardUserDefaults setBool:!sender.on forKey:@"woh.disableGlyphRasterCache"];[_scene refreshFont];}
- (void)showBitmapFontTools {
 if(![_state[@"scene"] isEqual:@"title"]||_importing||_rewinding||self.presentedViewController)return;
 NSUserDefaults *defaults=NSUserDefaults.standardUserDefaults;BOOL on=[defaults boolForKey:@"woh.experimentalBitmapFont"];
 BOOL translated=[Importer chineseTranslationActiveOrUnknown:Importer.destination];
 NSString *message=translated?@"检测到简体中文文本覆盖或备份无法读取。简体中文保持系统／导入字体；其他语言可独立试验。":@"试验原版四种语言的普通、半宽和斜体字形；缺字、注音和导入字体继续使用 CoreText。字距和基线尚未按 PC 验证，默认关闭。";
 UIAlertController *a=[UIAlertController alertControllerWithTitle:@"位图字体 · 运行器试验" message:message preferredStyle:UIAlertControllerStyleAlert];
 __weak LabController *weakSelf=self;
 [a addAction:[UIAlertAction actionWithTitle:on?@"关闭试验":@"开启试验" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action){LabController *s=weakSelf;if(!s)return;[defaults setBool:!on forKey:@"woh.experimentalBitmapFont"];[s->_scene refreshFont];}]];
 [a addAction:[UIAlertAction actionWithTitle:@"返回" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];
}
- (void)showTranslationTools {
 if(![_state[@"scene"] isEqual:@"title"]||_importing||_rewinding||self.presentedViewController)return;
 BOOL backup=[Importer hasChineseBackup];BOOL changed=[Importer chineseTranslationActiveOrUnknown:Importer.destination];
 NSString *status=backup?(changed?@"中文文本已覆盖，或备份状态无法核实。":@"当前中文与导入前备份一致。"): @"尚无导入前备份。";
 NSString *message=[status stringByAppendingString:@"\n导入未重编码的 woh_chs_fixed.txt。仅替换简中剧情，保留原文本备份、字体和存档。不会执行 Windows 补丁。"];
 UIAlertController *a=[UIAlertController alertControllerWithTitle:@"澄空汉化 · 运行器工具" message:message preferredStyle:UIAlertControllerStyleAlert];
 __weak LabController *weakSelf=self;
 [a addAction:[UIAlertAction actionWithTitle:@"导入澄空文本" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action){LabController *s=weakSelf;if(!s||![s->_state[@"scene"] isEqual:@"title"]||s->_importing||s->_rewinding)return;UIDocumentPickerViewController *p=[[UIDocumentPickerViewController alloc]initForOpeningContentTypes:@[UTTypePlainText] asCopy:YES];p.delegate=s;s->_translationPicking=YES;[s presentViewController:p animated:YES completion:nil];}]];
 if([Importer hasChineseBackup])[a addAction:[UIAlertAction actionWithTitle:@"恢复导入前中文" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action){LabController *s=weakSelf;if(!s||![s->_state[@"scene"] isEqual:@"title"]||s->_importing||s->_rewinding)return;NSError *error=nil;BOOL ok=[Importer restoreOfficialChinese:&error];[s reportTranslation:ok error:error];}]];
 [a addAction:[UIAlertAction actionWithTitle:@"返回" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];
}
- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller {_fontPicking=NO;_translationPicking=NO;_fontLanguage=nil;}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if(_firstAppearance)return;_firstAppearance=YES;
    if([NSFileManager.defaultManager fileExistsAtPath:Importer.destination.path]){[self openRuntime];return;}
    _output.text=@"尚未导入游戏资源。点击「导入」选择含 WoH.exe 和 52 个 HFA 的完整 Steam 1.1 游戏目录（也支持旧准备包）。";
    _output.hidden=NO;
}
- (void)showStartupError:(NSString *)title error:(NSError *)error {
    NSString *reason=error.localizedDescription?:@"未知错误";
    NSString *detail=[NSString stringWithFormat:@"%@\n\n诊断：%@ (%ld) · v%@",reason,error.domain?:@"Mahoyo",(long)error.code,[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"]?:@"0.17.0"];
    _output.text=detail;_output.hidden=NO;
    [NSUserDefaults.standardUserDefaults setObject:detail forKey:@"woh.lastImportDiagnostic"];
    if(self.presentedViewController)return; // The status box remains readable if a modal is still dismissing.
    UIAlertController *a=[UIAlertController alertControllerWithTitle:title message:detail preferredStyle:UIAlertControllerStyleAlert];
    __weak UIAlertController *weakAlert=a;
    __weak LabController *weakSelf=self;
    [a addAction:[UIAlertAction actionWithTitle:@"一键导出诊断" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action){
        UIAlertController *closing=weakAlert;
        dispatch_async(dispatch_get_main_queue(),^{[weakSelf exportStartupDiagnostic:detail afterAlert:closing attempts:50];});
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)updateChoice:(NSDictionary *)state {
 NSDictionary *choice=[state[@"choice"] isKindOfClass:NSDictionary.class]?state[@"choice"]:nil;
 if(!choice){if(!_choiceCleanup.shouldClean(false)){++_choiceCleanSkips;return;}[_pcChoice clearChoice];_choicePanel.hidden=YES;_choiceOverlay.hidden=YES;_choiceRevision=nil;_choiceSending=NO;_choicePanel.items=@[];_textChoices=nil;return;}
 _choiceCleanup.shouldClean(true);
 NSString *revision=[choice[@"revision"] isKindOfClass:NSString.class]?choice[@"revision"]:@"";if(!revision.length){[_pcChoice clearChoice];_choicePanel.hidden=YES;_choiceOverlay.hidden=YES;_choiceRevision=nil;_output.text=@"Choice UI: missing revision";return;}if([revision isEqual:_choiceRevision])return;
 _choiceRevision=[revision copy];_choiceSending=NO;_choiceOverlay.hidden=NO;BOOL picture=[choice[@"profile"] isEqual:@"wik164"];_choicePanel.hidden=picture;
 if(picture){[_pcChoice showChoice:choice language:state[@"language"]?:@"ja" scene:_scene];return;}[_pcChoice clearChoice];
 _textChoices=[choice[@"items"] isKindOfClass:NSArray.class]?choice[@"items"]:@[];_choicePanel.textLanguage=self.language;_choicePanel.heading=@"请选择";_choicePanel.subtitle=@"";[_choicePanel configureOriginalArt:@"choice" loader:[self originalArtLoader]];[self showTextChoicePage:0];[_choicePanel playEntrance];
}
- (void)showTextChoicePage:(NSInteger)page {NSInteger pages=MAX(1,(NSInteger)((_textChoices.count+woh_ios::textChoicePageSize-1)/woh_ios::textChoicePageSize));if(page<0||page>=pages)return;_textChoicePage=page;NSMutableArray *items=[NSMutableArray new];for(int i=0;i<woh_ios::textChoicePageSize;++i){NSUInteger index=page*woh_ios::textChoicePageSize+i;if(index>=_textChoices.count)break;NSDictionary *row=_textChoices[index];if(![row isKindOfClass:NSDictionary.class])continue;NSInteger ordinal=[row[@"ordinal"] integerValue];if(ordinal<0)continue;NSString *label=[row[@"label"] isKindOfClass:NSString.class]?row[@"label"]:@"";label=[WOHHistoryText(label,_state[@"language"],NO) string];if(!label.length)label=[NSString stringWithFormat:@"选项 %ld",(long)ordinal+1];auto r=woh_ios::textChoiceRect(i);[items addObject:WOHMenuItem([NSString stringWithFormat:@"choice%ld",(long)ordinal],label,CGRectMake(r.x,r.y,r.w,r.h),[row[@"enabled"] boolValue])];}
 if(pages>1){[items addObject:WOHMenuItem(@"prev",@"‹",CGRectMake(470,940,230,85),page>0)];[items addObject:WOHMenuItem(@"next",@"›",CGRectMake(1220,940,230,85),page+1<pages)];}
 _choicePanel.items=items;NSString *revision=[_choiceRevision copy];__weak LabController *weakSelf=self;_choicePanel.onSelect=^(NSString *key){LabController *s=weakSelf;if(!s||![s->_choiceRevision isEqual:revision])return;if([key isEqual:@"prev"]||[key isEqual:@"next"]){[s showTextChoicePage:page+([key isEqual:@"next"]?1:-1)];return;}if([key hasPrefix:@"choice"])[s selectChoiceOrdinal:[[key substringFromIndex:6] integerValue]];};
}
- (void)selectChoiceOrdinal:(NSInteger)ordinal {if(!_choiceRevision.length||_choiceSending||ordinal<0)return;_choiceSending=YES;NSString *revision=[_choiceRevision copy];NSString *payload=[NSString stringWithFormat:@"%@ %ld",revision,(long)ordinal];[self send:@"choiceSelect" payload:payload];if([_choiceRevision isEqual:revision])_choiceSending=NO;}
- (NSURL *)saveFile:(NSInteger)slot extension:(NSString *)ext {
 if(slot<1||slot>woh_ios::saveSlotCount)return nil;
 NSURL *dir=[[Importer.destination URLByDeletingLastPathComponent] URLByAppendingPathComponent:@"savedata" isDirectory:YES];
 return [dir URLByAppendingPathComponent:[NSString stringWithFormat:@"slot%ld.%@",(long)slot,ext]];
}
- (BOOL)saveSelectedSlot:(NSString *)key {
 NSInteger slot=key.integerValue;if(slot<1||slot>woh_ios::saveSlotCount||![_state[@"canSave"] boolValue])return NO;
 // Capture before the save command can change Runtime state. A failed save never replaces its previous thumbnail.
 UIImage *thumb=[@[@"play",@"teatime"] containsObject:_state[@"scene"]]?[_scene saveThumbnail]:nil;
 [self send:@"save" payload:key];
 if(![_state[@"notice"] isEqual:@"Saved"]){NSString *message=[_state[@"notice"] isKindOfClass:NSString.class]?_state[@"notice"]:@"";if(!message.length)message=@"无法保存当前进度。";UIAlertController *a=[UIAlertController alertControllerWithTitle:@"保存失败" message:message preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:nil]];if(!self.presentedViewController)[self presentViewController:a animated:YES completion:nil];return NO;}
 NSURL *imageURL=[self saveFile:slot extension:@"ios-preview.jpg"];
 [NSFileManager.defaultManager removeItemAtURL:imageURL error:nil];
 NSData *jpg=thumb?UIImageJPEGRepresentation(thumb,.82):nil;
 if(jpg.length&&jpg.length<1024*1024)[jpg writeToURL:imageURL options:NSDataWritingAtomic error:nil];
 return YES;
}
- (void)showSlotPicker:(BOOL)saving {
 // Native Switch reference opens at the newest record. For portable saves use
 // actual filesystem timestamps; keep empty installations at page 1 / slot 1.
 NSDate *newest=nil;int best=1;for(int slot=1;slot<=woh_ios::saveSlotCount;++slot){NSDictionary *a=[NSFileManager.defaultManager attributesOfItemAtPath:[self saveFile:slot extension:@"whs"].path error:nil];NSDate *date=a[NSFileModificationDate];if([a[NSFileType] isEqual:NSFileTypeRegular]&&[a[NSFileSize] unsignedLongLongValue]&&date&&(!newest||[date compare:newest]==NSOrderedDescending)){newest=date;best=slot;}}
 [self showSlotPage:(best-1)/woh_ios::savePageSize saving:saving selectedCell:(best-1)%woh_ios::savePageSize];
}
- (void)showSlotPage:(NSInteger)page saving:(BOOL)saving {[self showSlotPage:page saving:saving selectedCell:0];}
- (void)showSlotPage:(NSInteger)page saving:(BOOL)saving selectedCell:(NSInteger)selectedCell {
 if(!_state||_closingGameMenu||_settingsOpen||_importing||_rewinding||self.presentedViewController||(saving&&![_state[@"canSave"] boolValue])||page<0||page>=woh_ios::savePageCount)return;
 if(selectedCell<0||selectedCell>=woh_ios::savePageSize)return;
 NSMutableArray *items=[NSMutableArray new];NSFileManager *fm=NSFileManager.defaultManager;
 NSDictionary *selectedItem=nil;
 NSDateFormatter *formatter=[NSDateFormatter new];formatter.locale=[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];formatter.calendar=[[NSCalendar alloc]initWithCalendarIdentifier:NSCalendarIdentifierGregorian];formatter.dateFormat=@"yyyy/MM/dd HH:mm:ss";
 for(int i=0;i<woh_ios::savePageSize;++i){int slot=woh_ios::saveSlotAt((int)page,i);auto r=woh_ios::saveCardRect(i);NSURL *url=[self saveFile:slot extension:@"whs"];NSDictionary *attrs=[fm attributesOfItemAtPath:url.path error:nil];BOOL exists=[attrs[NSFileType] isEqual:NSFileTypeRegular]&&[attrs[NSFileSize] unsignedLongLongValue]>0;NSDate *stamp=exists?attrs[NSFileModificationDate]:nil;
 NSMutableDictionary *item=[WOHMenuItem([@(slot) stringValue],[NSString stringWithFormat:@"%02d  ·  %@",slot,WOHConfirmFallback(self.language,exists?@[@"存档",@"存檔",@"セーブ",@"Save"]:@[@"空白",@"空白",@"空き",@"Empty"])],CGRectMake(r.x,r.y,r.w,r.h),YES) mutableCopy];item[@"slot"]=@YES;item[@"selected"]=@(i==selectedCell);item[@"number"]=@(slot);item[@"empty"]=@(!exists);if(stamp)item[@"date"]=[formatter stringFromDate:stamp];
 if(exists&&stamp){NSURL *preview=[self saveFile:slot extension:@"ios-preview.jpg"];NSDictionary *pa=[fm attributesOfItemAtPath:preview.path error:nil];NSDate *pd=pa[NSFileModificationDate];if([pa[NSFileType] isEqual:NSFileTypeRegular]&&[pa[NSFileSize] unsignedLongLongValue]<=1024*1024&&pd&&[pd compare:stamp]!=NSOrderedAscending){UIImage *image=[UIImage imageWithContentsOfFile:preview.path];if(image&&image.size.width==320&&image.size.height==180)item[@"thumbnail"]=image;}}
 if(i==selectedCell)selectedItem=item;[items addObject:item];}
 auto cg=[](woh_ios::CanvasRect r){return CGRectMake(r.x,r.y,r.w,r.h);};
 int selectedSlot=woh_ios::saveSlotAt((int)page,(int)selectedCell);
 NSMutableDictionary *detail=[WOHMenuItem(@"slotDetail",[NSString stringWithFormat:@"No.%03d",selectedSlot],cg(woh_ios::saveDetailRect()),NO) mutableCopy];detail[@"slotDetail"]=@YES;detail[@"date"]=selectedItem[@"date"]?:@"";detail[@"empty"]=selectedItem[@"empty"]?:@YES;if([detail[@"empty"] boolValue])detail[@"status"]=WOHGameMessage(@"SYSMES_SAVE_034",self.language,WOHConfirmFallback(self.language,@[@"无数据",@"沒有資料",@"データ無し",@"No Data"]));[items addObject:detail];
 [items addObject:WOHMenuItem(@"prev",@"‹",cg(woh_ios::saveArrowRect(false)),YES)];
 for(int j=0;j<woh_ios::savePageCount;++j){NSMutableDictionary *item=[WOHMenuItem([NSString stringWithFormat:@"page%d",j],[NSString stringWithFormat:@"%d",j+1],cg(woh_ios::savePageRect(j)),YES) mutableCopy];item[@"page"]=@(j);item[@"current"]=@(j==page);[items addObject:item];}
 [items addObject:WOHMenuItem(@"next",@"›",cg(woh_ios::saveArrowRect(true)),YES)];
 if(!saving)[items addObject:WOHMenuItem(@"bookmarkLoad",WOHConfirmFallback(self.language,@[@"书签",@"書籤",@"しおり",@"Bookmark"]),cg(woh_ios::saveBookmarkRect()),[self bookmarkExists])];
 [items addObject:WOHMenuItem(@"back",WOHConfirmFallback(self.language,@[@"返回",@"返回",@"戻る",@"Back"]),cg(woh_ios::saveBackRect()),YES)];
 __weak LabController *weakSelf=self;
 [self openMenu:saving?@"保存进度":@"读取进度" subtitle:[NSString stringWithFormat:@"%ld / %d",(long)page+1,woh_ios::savePageCount] items:items action:^(NSString *key){LabController *s=weakSelf;if(!s)return;if([key isEqual:@"bookmarkLoad"]){if(![s bookmarkExists])return;NSString *lang=s.language;NSString *epoch=[s->_state[@"runtimeEpoch"] copy];NSString *scene=[s->_state[@"scene"] copy];NSDictionary *before=[s bookmarkAttributes];WOHPresentGameConfirm(s,[s originalArtLoader],lang,@"SYSMES_COMM_002",WOHConfirmFallback(lang,@[@"读取书签吗？",@"載入書籤嗎？",@"しおりを読み込みますか？",@"Load the bookmark?"]),YES,^(BOOL yes){LabController *t=weakSelf;if(!t||!yes||t->_rewinding||![t->_state[@"runtimeEpoch"] isEqual:epoch]||![t->_state[@"scene"] isEqual:scene])return;NSDictionary *now=[t bookmarkAttributes];if(!WOHSaveIdentityMatches(before,now)){[t showSlotPage:page saving:NO selectedCell:selectedCell];return;}[t send:@"bookmarkLoad" payload:@""];if([t->_state[@"notice"] isEqual:@"Loaded"])[t dismissGameMenu];else{t->_output.text=t->_state[@"notice"]?:@"书签读取失败";t->_output.hidden=NO;}});return;}if([key hasPrefix:@"page"]){[s showSlotPage:[[key substringFromIndex:4] integerValue] saving:saving];return;}if([key isEqual:@"prev"]||[key isEqual:@"next"]){[s showSlotPage:woh_ios::saveWrapPage((int)page+([key isEqual:@"next"]?1:-1)) saving:saving];return;}if([key isEqual:@"back"]){if([s->_state[@"scene"] isEqual:@"play"])[s showGameMenu];else [s dismissGameMenuAnimated];return;}NSInteger slot=key.integerValue;auto tap=woh_ios::saveSlotTap((int)page,(int)selectedCell,(int)slot);if(tap==woh_ios::SaveSlotTap::Ignore)return;if(tap==woh_ios::SaveSlotTap::Select){[s showSlotPage:page saving:saving selectedCell:slot-page*woh_ios::savePageSize-1];return;}NSString *slotKey=[@(selectedSlot) stringValue];NSString *lang=s.language;NSString *epoch=[s->_state[@"runtimeEpoch"] copy];NSString *scene=[s->_state[@"scene"] copy];NSURL *slotURL=[s saveFile:selectedSlot extension:@"whs"];NSDictionary *before=[NSFileManager.defaultManager attributesOfItemAtPath:slotURL.path error:nil];BOOL occupied=[before[NSFileType] isEqual:NSFileTypeRegular]&&[before[NSFileSize] unsignedLongLongValue]>0;
 if(saving&&!occupied){if([s->_state[@"canSave"] boolValue]){if([s saveSelectedSlot:slotKey])[s dismissGameMenu];}return;}
 if(!occupied)return;
 NSString *messageKey=saving?@"SYSMES_SAVE_002":@"SYSMES_SAVE_001";NSString *fallback=WOHConfirmFallback(lang,saving?@[@"覆盖这个存档吗？",@"覆蓋這個存檔嗎？",@"上書きしますか？",@"Overwrite this save?"]:@[@"读取这个存档吗？",@"載入這個存檔嗎？",@"ロードしますか？",@"Load this save?"]);
 WOHPresentGameConfirm(s,[s originalArtLoader],lang,messageKey,fallback,saving,^(BOOL yes){LabController *t=weakSelf;if(!t||!yes||t->_rewinding||![t->_state[@"runtimeEpoch"] isEqual:epoch]||![t->_state[@"scene"] isEqual:scene])return;NSDictionary *now=[NSFileManager.defaultManager attributesOfItemAtPath:slotURL.path error:nil];if(!WOHSaveIdentityMatches(before,now)){[t showSlotPage:page saving:saving selectedCell:selectedCell];return;}if(saving){if(![t->_state[@"canSave"] boolValue])return;if([t saveSelectedSlot:slotKey])[t dismissGameMenu];}else{[t send:@"load" payload:slotKey];if([t->_state[@"notice"] isEqual:@"Loaded"])[t dismissGameMenu];else if(t->_state){t->_output.text=t->_state[@"notice"]?:@"读档失败";t->_output.hidden=NO;}}}); }];
 [_gameMenu configureOriginalArt:saving?@"save":@"load" loader:[self originalArtLoader]];
 [_savePreviewQueue cancelAllOperations];
 if(!_gameMenu||[detail[@"empty"] boolValue])return;
 if(!_savePreviewQueue){_savePreviewQueue=[NSOperationQueue new];_savePreviewQueue.maxConcurrentOperationCount=1;_savePreviewQueue.qualityOfService=NSQualityOfServiceUtility;}
 NSURL *detailURL=[self saveFile:selectedSlot extension:@"whs"];NSDictionary *identity=[fm attributesOfItemAtPath:detailURL.path error:nil];
 __weak WOHGameOverlay *weakMenu=_gameMenu;NSArray *expectedItems=_gameMenu.items;NSString *language=[self.language copy];
 [_savePreviewQueue addOperationWithBlock:^{@autoreleasepool{
  const char *path=detailURL.fileSystemRepresentation;auto text=path?woh_ios::readSavePreview(std::filesystem::path(path)):std::nullopt;
  NSString *raw=text?[[NSString alloc]initWithBytes:text->data() length:text->size() encoding:NSUTF8StringEncoding]:nil;
  BOOL valid=raw!=nil; if(raw.length>4000){NSRange span=[raw rangeOfComposedCharacterSequencesForRange:NSMakeRange(0,4000)];raw=[raw substringWithRange:span];}
  dispatch_async(dispatch_get_main_queue(),^{LabController *owner=weakSelf;WOHGameOverlay *menu=weakMenu;if(!owner||!menu||owner->_gameMenu!=menu||menu.items!=expectedItems)return;
   NSDictionary *now=[NSFileManager.defaultManager attributesOfItemAtPath:detailURL.path error:nil];if(!WOHSaveIdentityMatches(identity,now))return;
   NSMutableArray *updated=[expectedItems mutableCopy];for(NSUInteger i=0;i<updated.count;++i){if(![updated[i][@"slotDetail"] boolValue])continue;NSMutableDictionary *entry=[updated[i] mutableCopy];
    if(valid){NSString *plain=[WOHHistoryText(raw,language,NO) string];plain=[[plain componentsSeparatedByCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] componentsJoinedByString:@" "];entry[@"preview"]=plain?:@"";}
    else entry[@"status"]=WOHGameMessage(@"SYSMES_SAVE_030",language,WOHConfirmFallback(language,@[@"文件已损坏",@"檔案已損壞",@"ファイルが壊れています",@"The file is corrupted."]));
    updated[i]=entry;break;}menu.items=updated;
  });
 }}];
}
- (void)toggleHistory {
    if([_state[@"scene"] isEqual:@"history"]){if(_historyRevision.length&&[_historyBackdrop acceptsMenuTouches]&&_historyView.userInteractionEnabled){_historyView.userInteractionEnabled=NO;__weak LabController *weakSelf=self;[_historyBackdrop playExitWithCompletion:^{LabController *s=weakSelf;if(!s)return;if([s->_state[@"scene"] isEqual:@"history"]&&s->_historyRevision.length)[s send:@"historyClose" payload:s->_historyRevision];}];}}
    else if([_state[@"scene"] isEqual:@"play"])[self send:@"history" payload:@""];
}
- (void)updateHistory:(NSDictionary *)state {
    BOOL active=[state[@"scene"] isEqual:@"history"];
    BOOL enabled=active||[state[@"scene"] isEqual:@"play"];
    if(_historyButton.enabled!=enabled)_historyButton.enabled=enabled;
    NSString *title=active?@"关闭历史":@"历史";
    if(![[_historyButton titleForState:UIControlStateNormal] isEqual:title])[_historyButton setTitle:title forState:UIControlStateNormal];
    if(_historyGroup.hidden==active)_historyGroup.hidden=!active;
    if(_historyBackdrop.hidden==active)_historyBackdrop.hidden=!active;
    if(_historyView.hidden==active)_historyView.hidden=!active;
    BOOL clean=_historyCleanup.shouldClean(active);
    if(!active&&!clean){++_historyCleanSkips;return;}
    if(!active){_historyGroup.alpha=1;_historyView.userInteractionEnabled=YES;_historyBackdrop.historyViewport=nil;[_historyView setGPUComposited:NO];if(_historyArtLanguage){[_historyBackdrop configureOriginalArt:nil loader:nil];_historyArtLanguage=nil;}_historyRevision=nil;_historyReplayPair=nil;_historyActions=nil;_historyLayout.groupRanges=nil;_historyLayout.groupFrame=nil;_historyJumpIcon=nil;[_historyView setScrollbarAtlas:nil];return;}
    if(![_historyArtLanguage isEqual:self.language]){_historyArtLanguage=[self.language copy];_historyBackdrop.textLanguage=self.language;_historyRevision=nil;[_historyBackdrop configureOriginalArt:@"history" loader:[self originalArtLoader]];[_historyBackdrop playEntrance];_historyVoiceIcon=nil;_historyVoiceActiveIcon=nil;_historyJumpIcon=nil;[_historyView setScrollbarAtlas:nil];_historyLayout.groupFrame=nil;
      NSString *lang=[self.language copy];__weak LabController *weakSelf=self;WOHOriginalArtLoader artLoader=[self originalArtLoader];
      artLoader(@"scroll_bar.cbg",^(UIImage *image){LabController *s=weakSelf;if(!s||![s->_historyArtLanguage isEqual:lang])return;[s->_historyView setScrollbarAtlas:image];});
      artLoader(@"back_cursor.cbg",^(UIImage *image){LabController *s=weakSelf;if(!s||![s->_historyArtLanguage isEqual:lang]||!image||!woh_ios::atlasSize(image.size.width,image.size.height,64,64))return;s->_historyJumpIcon=image;s->_historyRevision=nil;[s updateHistory:s->_state];});
      artLoader(@"voice_icon.cbg",^(UIImage *image){LabController *s=weakSelf;if(!s||![s->_historyArtLanguage isEqual:lang]||!image||!woh_ios::atlasSize(image.size.width,image.size.height,200,128))return;
        for(bool active:{false,true}){auto crop=woh_ios::historyVoiceCrop(active);CGImageRef cg=CGImageCreateWithImageInRect(image.CGImage,CGRectMake(crop.x,crop.y,crop.w,crop.h));if(cg){UIImage *icon=[UIImage imageWithCGImage:cg scale:1 orientation:UIImageOrientationUp];CGImageRelease(cg);if(active)s->_historyVoiceActiveIcon=icon;else s->_historyVoiceIcon=icon;}}
        s->_historyRevision=nil;[s updateHistory:s->_state];});
      artLoader(@"back_win.cbg",^(UIImage *image){LabController *s=weakSelf;if(!s||![s->_historyArtLanguage isEqual:lang]||!image||!woh_ios::atlasSize(image.size.width,image.size.height,1796,840))return;auto crop=woh_ios::historyFrameCrop(false);CGImageRef cg=CGImageCreateWithImageInRect(image.CGImage,CGRectMake(crop.x,crop.y,crop.w,crop.h));if(!cg)return;s->_historyLayout.groupFrame=[UIImage imageWithCGImage:cg scale:1 orientation:UIImageOrientationUp];CGImageRelease(cg);[s->_historyLayout invalidateDisplayForCharacterRange:NSMakeRange(0,s->_historyView.textStorage.length)];[s->_historyView refreshInk];});
    }
    NSString *revision=[state[@"historyRevision"] isKindOfClass:NSString.class]?state[@"historyRevision"]:@"";
    NSDictionary *replay=[state[@"historyReplay"] isKindOfClass:NSDictionary.class]?state[@"historyReplay"]:nil;
    NSString *pair=[replay[@"status"] isEqual:@"playing"]?[NSString stringWithFormat:@"%@ %@",replay[@"generation"],replay[@"id"]]:@"";
    BOOL newRevision=![revision isEqual:_historyRevision];if(!newRevision&&[pair isEqual:_historyReplayPair])return;
    CGPoint oldOffset=_historyView.contentOffset;_historyRevision=[revision copy];_historyReplayPair=[pair copy];_historyActions=[NSMutableDictionary new];
    NSArray *history=[state[@"history"] isKindOfClass:NSArray.class]?state[@"history"]:@[];
    std::vector<woh_ios::HistoryRow> metadata;metadata.reserve(history.count);
    for(NSUInteger i=0;i<history.count;++i){id value=history[i];NSDictionary *row=[value isKindOfClass:NSDictionary.class]?value:nil;woh_ios::HistoryRow r;
      r.index=[row[@"index"] isKindOfClass:NSNumber.class]?[row[@"index"] intValue]:(int)i;r.known=[row[@"metadataKnown"] boolValue];r.starts=[row[@"startsGroup"] boolValue];r.ends=[row[@"endsGroup"] boolValue];r.rewindable=[row[@"rewindAvailable"] boolValue];
      for(id v in ([row[@"voices"] isKindOfClass:NSArray.class]?row[@"voices"]:@[])){if(![v isKindOfClass:NSDictionary.class]||![v[@"active"] boolValue]||![v[@"name"] isKindOfClass:NSString.class]||![v[@"name"] length])continue;r.anyVoice=true;if([v[@"backend"] intValue]!=0)r.unsupportedVoice=true;else ++r.eligible;if(![v[@"available"] boolValue])r.unavailableVoice=true;}
      metadata.push_back(r);
    }
    auto groups=woh_ios::historyGroups(metadata,woh_ios::historyToken(revision.UTF8String));NSMutableAttributedString *text=[NSMutableAttributedString new];NSMutableArray<NSValue *> *groupRanges=[NSMutableArray new];
    NSDictionary *normal=@{NSFontAttributeName:WOHTextFont(self.language,17,NO),NSForegroundColorAttributeName:UIColor.whiteColor};

    for(const auto& group:groups){
      NSUInteger groupStart=text.length;
      for(size_t i=group.offset;i<group.offset+group.count;++i){id raw=history[i];NSString *t=[raw isKindOfClass:NSDictionary.class]?raw[@"text"]:raw;if(![t isKindOfClass:NSString.class])continue;
        BOOL italic=[raw isKindOfClass:NSDictionary.class]&&[raw[@"initialItalic"] boolValue];
        [text appendAttributedString:WOHHistoryText(t,state[@"language"],italic)];[text appendAttributedString:[[NSAttributedString alloc]initWithString:@"\n" attributes:normal]];
      }
      auto native=woh_ios::historyPayload(revision.UTF8String,group);NSString *payload=[NSString stringWithUTF8String:native.c_str()];
      BOOL playing=NO;for(id clip in ([replay[@"clips"] isKindOfClass:NSArray.class]?replay[@"clips"]:@[])){if(![clip isKindOfClass:NSDictionary.class])continue;NSInteger row=[clip[@"row"] integerValue];if(row>=group.start&&row<group.start+(NSInteger)group.count)playing=YES;}
      if(playing&&pair.length){NSString *key=@"woh-history://stop";_historyActions[key]=pair;if(_historyVoiceActiveIcon){NSTextAttachment *attachment=[NSTextAttachment new];attachment.image=_historyVoiceActiveIcon;attachment.bounds=CGRectMake(0,-5,30,30.*63/71);NSMutableAttributedString *icon=[[NSAttributedString attributedStringWithAttachment:attachment] mutableCopy];[icon addAttribute:NSLinkAttributeName value:[NSURL URLWithString:key] range:NSMakeRange(0,icon.length)];[text appendAttributedString:icon];}if(!_historyVoiceActiveIcon)[text appendAttributedString:[[NSAttributedString alloc]initWithString:@"■ 停止语音   " attributes:@{NSLinkAttributeName:[NSURL URLWithString:key],NSFontAttributeName:[UIFont boldSystemFontOfSize:15]}]];}
      else if(group.playable&&payload.length){NSString *key=[NSString stringWithFormat:@"woh-history://replay/%d",group.start];_historyActions[key]=payload;if(_historyVoiceIcon){NSTextAttachment *attachment=[NSTextAttachment new];attachment.image=_historyVoiceIcon;attachment.bounds=CGRectMake(0,-5,30,30.*63/71);NSMutableAttributedString *icon=[[NSAttributedString attributedStringWithAttachment:attachment] mutableCopy];[icon addAttribute:NSLinkAttributeName value:[NSURL URLWithString:key] range:NSMakeRange(0,icon.length)];[text appendAttributedString:icon];}if(!_historyVoiceIcon)[text appendAttributedString:[[NSAttributedString alloc]initWithString:@"▶ 重播语音   " attributes:@{NSLinkAttributeName:[NSURL URLWithString:key],NSFontAttributeName:[UIFont boldSystemFontOfSize:15]}]];}
      if(group.rewindable&&payload.length){NSString *key=[NSString stringWithFormat:@"woh-history://rewind/%d",group.start];_historyActions[key]=payload;if(_historyJumpIcon){NSTextAttachment *attachment=[NSTextAttachment new];attachment.image=_historyJumpIcon;attachment.bounds=CGRectMake(0,-5,30,30);NSMutableAttributedString *icon=[[NSAttributedString attributedStringWithAttachment:attachment] mutableCopy];[icon addAttribute:NSLinkAttributeName value:[NSURL URLWithString:key] range:NSMakeRange(0,icon.length)];[text appendAttributedString:[[NSAttributedString alloc]initWithString:@"  " attributes:normal]];[text appendAttributedString:icon];}else [text appendAttributedString:[[NSAttributedString alloc]initWithString:@"回到此处" attributes:@{NSLinkAttributeName:[NSURL URLWithString:key],NSFontAttributeName:[UIFont boldSystemFontOfSize:15]}]];}
      [text appendAttributedString:[[NSAttributedString alloc]initWithString:@"\n\n" attributes:normal]];
      [groupRanges addObject:[NSValue valueWithRange:NSMakeRange(groupStart,text.length-groupStart-1)]];
    }
    if(!text.length)[text appendAttributedString:[[NSAttributedString alloc]initWithString:@"暂无历史记录" attributes:normal]];
    _historyLayout.groupRanges=nil;_historyView.attributedText=text;_historyLayout.groupRanges=groupRanges;[_historyLayout invalidateDisplayForCharacterRange:NSMakeRange(0,text.length)];[_historyView refreshInk];[_historyView layoutIfNeeded];if(newRevision&&text.length)[_historyView scrollRangeToVisible:NSMakeRange(text.length-1,1)];else [_historyView setContentOffset:oldOffset animated:NO];
}
- (void)handleHistoryURL:(NSURL *)URL {
    if(_rewinding||self.presentedViewController||![_state[@"scene"] isEqual:@"history"]||![_historyBackdrop acceptsMenuTouches])return;
    NSString *payload=_historyActions[URL.absoluteString];if(!payload.length||![URL.scheme isEqual:@"woh-history"])return;
    if([URL.host isEqual:@"replay"])[self send:@"historyReplay" payload:payload];
    else if([URL.host isEqual:@"stop"])[self send:@"historyReplayStop" payload:payload];
    else if([URL.host isEqual:@"rewind"]){
        NSString *revision=[_historyRevision copy];__weak LabController *weakSelf=self;NSString *lang=self.language;
        UIImage *thumbnail=nil;NSArray *parts=[payload componentsSeparatedByString:@" "];NSArray *rows=[_state[@"history"] isKindOfClass:NSArray.class]?_state[@"history"]:@[];if(parts.count==3){NSInteger start=[parts[1] integerValue],count=[parts[2] integerValue];if(start>=0&&count>0&&start<rows.count&&count<=rows.count-start){NSDictionary *row=rows[start+count-1];NSString *key=WOHHistoryCaptureKey(_state,row[@"captureId"]);if(key)thumbnail=[_historyCaptures objectForKey:key];}}
        WOHPresentGameConfirmWithThumbnail(self,[self originalArtLoader],lang,@"SYSMES_COMM_003",WOHConfirmFallback(lang,@[@"要回到这段剧情吗？",@"要回到這段劇情嗎？",@"この場面に戻りますか？",@"Return to this part of the story?"]),YES,thumbnail,^(BOOL yes){LabController *s=weakSelf;if(!s||!yes||s->_rewinding||![s->_state[@"scene"] isEqual:@"history"]||![revision isEqual:s->_historyRevision]||![s->_historyActions[URL.absoluteString] isEqual:payload])return;[s rewindHistory:payload fromReading:NO];});
    }
}
- (void)rewindHistory:(NSString *)payload fromReading:(BOOL)fromReading {
    [self restoreHistory:payload command:fromReading?@"readingRewind":@"historyRewind"];
}
- (void)restoreHistory:(NSString *)payload command:(NSString *)command {
    BOOL previous=[command isEqual:@"previousScene"];BOOL fromReading=[command isEqual:@"readingRewind"];BOOL play=previous||fromReading;
    if(_rewinding||![_state[@"scene"] isEqual:(play?@"play":@"history")]||(fromReading&&![_state[@"canReadingRewind"] boolValue])||(previous&&![_state[@"canPreviousScene"] boolValue]))return;
    if(_historyReplayPair.length)[self send:@"historyReplayStop" payload:_historyReplayPair];
    _rewinding=YES;_deferredMediaEvents=[NSMutableArray new];_stage.userInteractionEnabled=fromReading&&_rewindHold.pending()&&_readingOverlay!=nil;_chrome.userInteractionEnabled=NO;[_media setSuspended:YES];
    _output.text=previous?@"正在恢复场景检查点…":@"正在重建剧情…";_output.hidden=NO;NSString *oldEpoch=_state[@"runtimeEpoch"];
    __weak LabController *weakSelf=self;[_runtime restoreHistory:payload command:command completion:^(NSDictionary *state,NSError *error){LabController *s=weakSelf;if(!s)return;
        NSArray *pending=[s->_deferredMediaEvents copy];s->_deferredMediaEvents=nil;s->_rewinding=NO;s->_stage.userInteractionEnabled=YES;s->_chrome.userInteractionEnabled=YES;s->_nextTick=0;
        BOOL changed=state&&![oldEpoch isEqual:state[@"runtimeEpoch"]];
        if(s->_rewindHold.pending())s->_rewindHold.complete(CACurrentMediaTime(),changed&&!error&&![state[@"historyRewindError"] length]&&[state[@"canReadingRewind"] boolValue]);
        if(state&&![oldEpoch isEqual:state[@"runtimeEpoch"]]){NSError *mediaError=nil;if(![s->_media openRoot:Importer.destination error:&mediaError]){[s display:nil error:mediaError];return;}}
        [s->_media setSuspended:s->_suspended||s->_rewindHold.active()];[s display:state error:error];
        if(state&&![oldEpoch isEqual:state[@"runtimeEpoch"]]){[s send:s->_suspended?@"pause":@"resume" payload:@""];}
        else if(state){if(s->_suspended)[s send:@"pause" payload:@""];for(NSArray<NSString *> *event in pending)if(s->_state)[s send:event[0] payload:event[1]];}
        if(state&&[state[@"historyRewindError"] isKindOfClass:NSString.class]){s->_output.text=[@"无法回到该段剧情：" stringByAppendingString:state[@"historyRewindError"]];s->_output.hidden=NO;}
    }];
}
// A scene-level black curtain, independent from the title row timeline.
// The runtime scene changes exactly once at full black. Asset loading and the
// old overlay's entrance occur underneath, so no title/fallback layer leaks.
- (void)finishExtraCurtain {
 [_extraCurtainLink invalidate];_extraCurtainLink=nil;[_extraCurtain removeFromSuperview];_extraCurtain=nil;_extraCurtainSwap=nil;_extraCurtainPhase=0;
 _extraPanel.userInteractionEnabled=YES;[_extraPanel finishSceneFade];if(_gameMenu)_gameMenu.userInteractionEnabled=YES;
}
- (BOOL)beginExtraCurtainFrom:(woh_ios::ExtraScreen)from to:(woh_ios::ExtraScreen)to swap:(void (^)(void))swap {
 if(_extraCurtain||!swap||!_state)return NO;
 if(UIAccessibilityIsReduceMotionEnabled()){swap();return YES;}
 _extraCurtainFrom=from;_extraCurtainTo=to;_extraCurtainSwap=[swap copy];_extraCurtainPhase=0;_extraCurtainStart=CACurrentMediaTime();
 _extraCurtain=[[UIView alloc]initWithFrame:self.view.bounds];_extraCurtain.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;_extraCurtain.backgroundColor=UIColor.blackColor;_extraCurtain.alpha=.01;[self.view addSubview:_extraCurtain];
 _gameMenu.userInteractionEnabled=NO;_extraPanel.userInteractionEnabled=NO;if(from==woh_ios::ExtraScreen::Gallery)[_extraPanel playGallerySceneExit];
 _extraCurtainLink=[CADisplayLink displayLinkWithTarget:self selector:@selector(stepExtraCurtain:)];[_extraCurtainLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];return YES;
}
- (void)stepExtraCurtain:(CADisplayLink *)link {
 if(!_extraCurtain)return;if(_suspended)return;double ms=MAX(0.,(link.timestamp-_extraCurtainStart)*1000.);
 if(_extraCurtainPhase==0){_extraCurtain.alpha=_extraCurtainFrom==woh_ios::ExtraScreen::Gallery?0.:woh_ios::extraScreenBlack(_extraCurtainFrom,false,ms);if(ms<woh_ios::extraScreenFadeMs(_extraCurtainFrom,false))return;
  _extraCurtain.alpha=1;_extraCurtainPhase=1;_extraCurtainStart=CACurrentMediaTime();void (^swap)(void)=_extraCurtainSwap;_extraCurtainSwap=nil;if(swap)swap();if(!_extraCurtain)return;[self.view bringSubviewToFront:_extraCurtain];return;
 }
 if(_extraCurtainPhase==1){BOOL ready=NO;NSString *scene=_state[@"scene"];
  if(_extraCurtainTo==woh_ios::ExtraScreen::Title)ready=[scene isEqual:@"title"]&&_gameMenu&&[_gameMenu acceptsMenuTouches];
  else if(_extraCurtainTo==woh_ios::ExtraScreen::Gameplay)ready=[scene isEqual:@"play"]&&_extraPanel.hidden;
  else ready=[scene isEqual:(_extraCurtainTo==woh_ios::ExtraScreen::Archive?@"archive":_extraCurtainTo==woh_ios::ExtraScreen::Gallery?@"gallery":@"music")]&&[_extraPanel sceneArtReady];
  if(!woh_ios::extraBlackCanReveal(ms,ready))return;if(_extraCurtainTo==woh_ios::ExtraScreen::Gallery){[_extraPanel playGallerySceneEntrance];[self finishExtraCurtain];return;}_extraCurtainPhase=2;_extraCurtainStart=CACurrentMediaTime();return;
 }
 _extraCurtain.alpha=woh_ios::extraScreenBlack(_extraCurtainTo,true,ms);if(ms>=woh_ios::extraScreenFadeMs(_extraCurtainTo,true))[self finishExtraCurtain];
}
- (void)showExtraMenu {[self showExtraMenuFromTitle:_gameMenu==nil];}
- (void)showExtraMenuFromTitle:(BOOL)fromTitle {if(![_state[@"scene"] isEqual:@"title"]||_rewinding||_closingGameMenu||_importing||_settingsOpen||self.presentedViewController)return;NSArray *labels=@[@[@"书库 · 剧情章节",@"CG 鉴赏",@"音乐鉴赏",@"返回"],@[@"書庫 · 劇情章節",@"CG 鑑賞",@"音樂鑑賞",@"返回"],@[@"書庫",@"CG鑑賞",@"音楽鑑賞",@"戻る"],@[@"Archive",@"CG Gallery",@"Music",@"Back"]][woh_ios::normalizedLanguageIndex(_language.selectedSegmentIndex)],*keys=@[@"archiveOpen",@"galleryOpen",@"musicOpen",@"back"];NSMutableArray *items=[NSMutableArray new];for(NSUInteger i=0;i<keys.count;i++){auto r=woh_ios::extraMenuDisplayRect((int)i),hit=woh_ios::extraMenuHitRect((int)i);NSMutableDictionary *item=[WOHMenuItem(keys[i],labels[i],CGRectMake(r.x,r.y,r.w,r.h),YES) mutableCopy];item[@"hitRect"]=[NSValue valueWithCGRect:CGRectMake(hit.x,hit.y,hit.w,hit.h)];item[@"extraRow"]=@(i);[items addObject:item];}__weak LabController *weakSelf=self;[self openMenu:@"鉴赏" subtitle:@"EXTRA" items:items action:^(NSString *key){LabController *s=weakSelf;if(!s||s->_extraCurtain)return;if([key isEqual:@"back"]){[s dismissGameMenuAnimated];return;}void (^swap)(void)=^{LabController *t=weakSelf;if(!t)return;[t dismissGameMenu];t->_returnExtra=YES;[t send:key payload:@""];if([t->_state[@"scene"] isEqual:@"title"]){t->_returnExtra=NO;[t showExtraMenuFromTitle:NO];}};if([key isEqual:@"archiveOpen"]||[key isEqual:@"musicOpen"]||[key isEqual:@"galleryOpen"]){[s beginExtraCurtainFrom:woh_ios::ExtraScreen::Title to:([key isEqual:@"archiveOpen"]?woh_ios::ExtraScreen::Archive:[key isEqual:@"galleryOpen"]?woh_ios::ExtraScreen::Gallery:woh_ios::ExtraScreen::Music) swap:swap];}else swap();}];if(_gameMenu){__weak WOHGameOverlay *expected=_gameMenu;_gameMenu.onOriginalArtFailure=^(NSString *reason){LabController *owner=weakSelf;WOHGameOverlay *menu=expected;if(!owner||!menu||owner->_gameMenu!=menu)return;[owner finishExtraCurtain];[owner dismissGameMenu];if(!owner.presentedViewController){UIAlertController *a=[UIAlertController alertControllerWithTitle:@"阅览资源未就绪" message:reason preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"返回标题" style:UIAlertActionStyleDefault handler:nil]];[owner presentViewController:a animated:YES completion:nil];}};_gameMenu.extraTitleActions=[_state[@"actions"] isKindOfClass:NSArray.class]?_state[@"actions"]:nil;_gameMenu.extraFromTitle=fromTitle;[_gameMenu configureOriginalArt:@"extra" loader:[self originalArtLoader]];if(_extraCurtain){_gameMenu.userInteractionEnabled=NO;[self.view bringSubviewToFront:_extraCurtain];}}else [_scene setTitleMenuSuppressed:NO];}
- (void)applySettings {
 [_media setVolumeSettings:_settings];[_scene setTextPreferences:_settings];if(_state){[self send:@"textSpeed" payload:[_settings[@"textSpeed"] stringValue]];if(_state)[self send:@"autoDelay" payload:[_settings[@"autoDelay"] stringValue]];}
}
- (void)showSettings {
 [self closeReadingPanel];
 if(_toolsOverlay||_settingsOpen||_closingGameMenu||_rewinding||_importing||self.presentedViewController)return;
 if([_state[@"waiting"] isEqual:@"transitionReady"]||[_state[@"movie"] isKindOfClass:NSDictionary.class])return;
 _settingsOpen=YES;BOOL alreadyPaused=_menuPaused;_gameMenu.hidden=YES;[_media setSuspended:YES];if(_state&&!alreadyPaused)[self send:@"pause" payload:@""];
 WOHSettingsPanel *panel=[[WOHSettingsPanel alloc]initWithValues:_settings];panel.languageIndex=_language.selectedSegmentIndex;__weak LabController *weakSelf=self;
 panel.originalArtLoader=[self originalArtLoader];
 __weak WOHSettingsPanel *weakPanel=panel;
 panel.onConfirmReset=^(NSInteger tab,void (^answer)(BOOL)){LabController *s=weakSelf;WOHSettingsPanel *p=weakPanel;if(!s||!p||tab<0||tab>3){answer(NO);return;}NSString *lang=s.language;NSString *key=[NSString stringWithFormat:@"SYSMES_CONF_%ld01",(long)tab];UIViewController *owner=p.parentViewController?s:p;if(owner.presentedViewController||!owner.view.window){answer(NO);return;}WOHPresentGameConfirm(owner,[s originalArtLoader],lang,key,WOHConfirmFallback(lang,@[@"恢复当前页初始设置？",@"恢復目前頁面的初始設定？",@"このページの初期設定に戻しますか？",@"Restore defaults for this page?"]),YES,answer);};
 panel.onChange=^(NSDictionary *values){LabController *s=weakSelf;if(!s)return;NSMutableDictionary *next=[values mutableCopy];[next removeObjectForKey:@"languageIndex"];NSDictionary *old=s->_settings;if(![old isEqual:next]){s->_settings=[next copy];WOHSaveSettings(next);[s->_media setVolumeSettings:next];[s->_scene setTextPreferences:next];if(s->_state&&![old[@"textSpeed"] isEqual:next[@"textSpeed"]])[s send:@"textSpeed" payload:[next[@"textSpeed"] stringValue]];if(s->_state&&![old[@"autoDelay"] isEqual:next[@"autoDelay"]])[s send:@"autoDelay" payload:[next[@"autoDelay"] stringValue]];}NSInteger selected=[values[@"languageIndex"] integerValue];if(selected>=0&&selected<4&&selected!=s->_language.selectedSegmentIndex){s->_language.selectedSegmentIndex=selected;[s changeLanguage];weakPanel.languageIndex=s->_language.selectedSegmentIndex;weakPanel.originalArtLoader=[s originalArtLoader];if(s->_gameMenu){s->_gameMenu.textLanguage=s.language;[s->_gameMenu reloadOriginalArtWithLoader:[s originalArtLoader]];}}};
 NSInteger initialLanguage=panel.languageIndex;panel.onFinish=^{LabController *s=weakSelf;if(!s)return;s->_settingsOpen=NO;if(s->_gameMenu){s->_gameMenu.hidden=NO;if(initialLanguage!=s->_language.selectedSegmentIndex&&[s->_gameMenu.originalArtStyle isEqual:@"pcSystem"])[s showGameMenu];[s->_gameMenu setNeedsDisplay];}[s->_media setSuspended:woh_ios::gamePaused(s->_suspended,s->_menuPaused,s->_settingsOpen,s->_rewinding)];if(s->_state&&!woh_ios::gamePaused(s->_suspended,s->_menuPaused,s->_settingsOpen,s->_rewinding))[s send:@"resume" payload:@""];s->_nextTick=0;};
 if(_state){[_closingGameMenu removeFromSuperview];_closingGameMenu=nil;panel.metalScene=_scene;[self addChildViewController:panel];panel.view.frame=self.view.bounds;panel.view.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;[self.view addSubview:panel.view];[panel didMoveToParentViewController:self];}
 else [self presentViewController:panel animated:YES completion:nil];
}
- (void)changeLanguage {
 NSInteger desired=woh_ios::normalizedLanguageIndex(_language.selectedSegmentIndex),prior=WOHStoredLanguageIndex();
 NSString *active=[_state[@"language"] isKindOfClass:NSString.class]?_state[@"language"]:nil;
 if(active.length){int index=woh_ios::frontendLanguageIndex(active.UTF8String?:"");if(index>=0)prior=index;}
 _language.selectedSegmentIndex=desired;NSString *requested=self.language;
 if(_state&&![active isEqual:requested]){
   if(_rewinding||_importing){_language.selectedSegmentIndex=prior;return;}
   NSError *e=nil;NSDictionary *next=[_runtime command:@"language" payload:requested error:&e];
   if(!next||![next[@"language"] isEqual:requested]||[next[@"error"] length]){
     // A deferred or rejected request must not leave the menus in a different language.
     _language.selectedSegmentIndex=prior;
     if(next&&active.length){NSError *cancelError=nil;NSDictionary *cancel=[_runtime command:@"language" payload:active error:&cancelError];[self display:cancel?:next error:cancelError];}
     else if(next)[self display:next error:e];
     NSString *reason=next[@"notice"];if(!reason.length)reason=e.localizedDescription?:@"Language switch not ready";
     NSLog(@"Mahoyo language: %@",reason);UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification,WOHConfirmFallback(self.language,@[@"暂时无法切换语言，请稍后重试。",@"暫時無法切換語言，請稍後重試。",@"現在は言語を変更できません。",@"Language cannot be changed right now."]));return;
   }
   [self display:next error:e];
 }
 [NSUserDefaults.standardUserDefaults setInteger:desired forKey:@"woh.uiLanguage"];
 _gameMenu.textLanguage=self.language;_choicePanel.textLanguage=self.language;
}
- (void)saveSlot {if([_state[@"canSave"] boolValue])[self showSlotPicker:YES];}
- (void)loadSlot {[self showSlotPicker:NO];}
- (void)toggleAuto {[self send:@"auto" payload:@""];}
- (void)toggleSkip {[self send:@"skip" payload:([_state[@"skipping"] boolValue]?@"0":@"1")];}
- (void)hideText {[self send:@"hide" payload:@""];}
- (void)returnTitle {
 if(!_state||self.presentedViewController||_rewinding||_settingsOpen||_closingGameMenu||[_state[@"scene"] isEqual:@"title"])return;
 if(!_gameMenu)[self showGameMenu];if(!_gameMenu)return;NSString *epoch=[_state[@"runtimeEpoch"] copy];NSString *lang=self.language;__weak LabController *weakSelf=self;
 WOHPresentGameConfirm(self,[self originalArtLoader],lang,@"SYSMES_COMM_001",WOHConfirmFallback(lang,@[@"返回标题界面吗？",@"返回標題畫面嗎？",@"タイトルに戻りますか？",@"Return to the title screen?"]),NO,^(BOOL yes){LabController *s=weakSelf;if(!s||!yes||![s->_state[@"runtimeEpoch"] isEqual:epoch])return;[s dismissGameMenu];[s send:@"title" payload:@""];});
}
- (void)pick {
    if(_importing||_rewinding||_settingsOpen||self.presentedViewController)return;
    if([NSFileManager.defaultManager fileExistsAtPath:Importer.destination.path]){
        UIAlertController *a=[UIAlertController alertControllerWithTitle:@"游戏资源已安装" message:@"为保护存档，本版本不覆盖已有安装。" preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"打开游戏" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action){[self openRuntime];}]];
        [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];return;
    }
    UIDocumentPickerViewController *p=[[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeFolder] asCopy:NO];p.delegate=self;[self presentViewController:p animated:YES completion:nil];
}
- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSURL *source=urls.firstObject;if(_translationPicking){_translationPicking=NO;if(!source||![_state[@"scene"] isEqual:@"title"]||_importing||_rewinding)return;NSError *error=nil;BOOL ok=[Importer installChengkong:source error:&error];void (^report)(void)=^{[self reportTranslation:ok error:error];};if(self.presentedViewController==controller&&!controller.isBeingDismissed)[controller dismissViewControllerAnimated:YES completion:report];else if(controller.transitionCoordinator){if(![controller.transitionCoordinator animateAlongsideTransition:nil completion:^(__unused id<UIViewControllerTransitionCoordinatorContext> context){report();}])report();}else report();return;}if(_fontPicking){_fontPicking=NO;NSString *language=_fontLanguage?:self.language;_fontLanguage=nil;if(!source)return;NSError *error=nil;BOOL ok=WOHImportFont(source,language,&error);if(ok){[_scene refreshFont];[_gameMenu setNeedsDisplay];[_choicePanel setNeedsDisplay];_historyRevision=nil;if(_state)[self updateHistory:_state];}void (^report)(void)=^{UIAlertController *a=[UIAlertController alertControllerWithTitle:ok?@"字体已应用":@"字体导入失败" message:ok?@"此字体将用于当前语言，重启后保留。":error.localizedDescription preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:nil]];if(!self.presentedViewController)[self presentViewController:a animated:YES completion:nil];};if(self.presentedViewController==controller&&!controller.isBeingDismissed)[controller dismissViewControllerAnimated:YES completion:report];else if(controller.transitionCoordinator){if(![controller.transitionCoordinator animateAlongsideTransition:nil completion:^(__unused id<UIViewControllerTransitionCoordinatorContext> context){report();}])report();}else report();return;}if(!source||_importing)return;_importing=YES;NSString *lang=self.language;
    for(UIButton *b in _controls)b.enabled=NO;_language.enabled=NO;
    _output.text=@"正在读取资源… 请保持应用在前台。";_output.hidden=NO;
    BOOL oldIdleTimer=UIApplication.sharedApplication.idleTimerDisabled;UIApplication.sharedApplication.idleTimerDisabled=YES;
    void (^beginImport)(void)=^{
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{@autoreleasepool{
            NSError *e=nil;
            BOOL ok=[Importer importFolder:source language:lang progress:^(NSString *message,double fraction){
                dispatch_async(dispatch_get_main_queue(),^{if(self->_importing){self->_output.text=[NSString stringWithFormat:@"%@\n安装进度：%.0f%%（请保持前台）",message,100*fraction];self->_output.hidden=NO;}});
            } error:&e];
            dispatch_async(dispatch_get_main_queue(),^{
                UIApplication.sharedApplication.idleTimerDisabled=oldIdleTimer;
                self->_importing=NO;for(UIButton *b in self->_controls)b.enabled=YES;self->_language.enabled=YES;
                if(ok){self->_output.text=@"导入完成，正在打开游戏…";self->_output.hidden=NO;[self openRuntime];}
                else [self showStartupError:@"资源导入未完成" error:e];
            });
        }});
    };
    // Ensure the folder picker is gone before presenting a possible import alert.
    if(self.presentedViewController==controller&&!controller.isBeingDismissed)[controller dismissViewControllerAnimated:YES completion:beginImport];
    else if(controller.transitionCoordinator){if(![controller.transitionCoordinator animateAlongsideTransition:nil completion:^(__unused id<UIViewControllerTransitionCoordinatorContext> context){beginImport();}])beginImport();}
    else beginImport();
}
- (void)display:(NSDictionary *)state error:(NSError *)error {
    CFTimeInterval uiStart=CACurrentMediaTime(),stageStart=uiStart;
    double stageMs[6]={};
    auto markStage=[&](unsigned index){CFTimeInterval now=CACurrentMediaTime();stageMs[index]=(now-stageStart)*1000.;_uiStages[index].add(stageMs[index]);stageStart=now;};
    if(!state){_choiceCleanup.reset();_historyCleanup.reset();_inputHeldIdentity=nil;_inputAckKey=nil;_inputAckGateOpen=NO;_inputSurface.hidden=YES;_inputProgress.hidden=YES;_perfHUD.hidden=YES;_mouseSurface.hidden=YES;_mouseTap.enabled=NO;_mousePan.enabled=NO;[self clearMouseHover];[self removeToolsDrawer];[self finishExtraCurtain];[_scene setTitleMenuSuppressed:NO];[_historyCaptures removeAllObjects];_lastHistoryCapture=nil;[self closeReadingPanel];_returnExtra=NO;[_pcChoice clearChoice];_choicePanel.hidden=YES;_state=nil;[_gameMenu removeFromSuperview];[_closingGameMenu removeFromSuperview];_closingGameMenu=nil;_gameMenu=nil;_menuPaused=NO;_chrome.hidden=NO;[_extraPanel setModalCovered:NO];[_extraPanel update:nil];_extraButton.enabled=NO;[self updateHistory:nil];_choiceOverlay.hidden=YES;_choiceRevision=nil;[_runtime close];[_media close];_stage.hidden=YES;_output.text=error.localizedDescription?:@"No runtime snapshot";_output.hidden=NO;return;}
    if(_state&&(![_state[@"scene"] isEqual:state[@"scene"]]||![_state[@"runtimeEpoch"] isEqual:state[@"runtimeEpoch"]])){[self clearMouseHover];_mouseTap.enabled=NO;_mousePan.enabled=NO;_mouseSurface.hidden=YES;}
    BOOL lostTools=_toolsOverlay&&(![_state[@"scene"] isEqual:state[@"scene"]]||![_state[@"runtimeEpoch"] isEqual:state[@"runtimeEpoch"]]);if(lostTools)[self removeToolsDrawer];
    if(_state&& ![_state[@"scene"] isEqual:state[@"scene"]]){[_extraPanel setModalCovered:_gameMenu!=nil||_closingGameMenu!=nil];}if(![state[@"scene"] isEqual:@"title"])[_scene setTitleMenuSuppressed:NO];
    BOOL returnExtra=_returnExtra&&[@[@"gallery",@"music",@"archive"] containsObject:_state[@"scene"]?:@""]&&[state[@"scene"] isEqual:@"title"]&&[_state[@"runtimeEpoch"] isEqual:state[@"runtimeEpoch"]];if(returnExtra)[_scene setTitleMenuSuppressed:YES];if(returnExtra||[state[@"scene"] isEqual:@"play"]||![_state[@"runtimeEpoch"] isEqual:state[@"runtimeEpoch"]])_returnExtra=NO;
    if(![_state[@"scene"] isEqual:state[@"scene"]]||![_state[@"actions"] isEqual:state[@"actions"]]||![_state[@"choice"] isEqual:state[@"choice"]])_mouseNeedsRefresh=YES;_state=state;[self syncInputSurface];if(!_chrome.hidden)_chrome.hidden=YES;markStage(0);[_scene showState:state];markStage(1);[_media update:state];markStage(2);[self updateChoice:state];[self updateHistory:state];[_extraPanel update:state];markStage(3);[self refreshReadingPanel];BOOL extraEnabled=[state[@"scene"] isEqual:@"title"],saveEnabled=[state[@"canSave"] boolValue];if(_extraButton.enabled!=extraEnabled)_extraButton.enabled=extraEnabled;if(_saveButton.enabled!=saveEnabled)_saveButton.enabled=saveEnabled;NSString *autoTitle=[state[@"automatic"] boolValue]?@"自动✓":@"自动",*skipTitle=[state[@"skipping"] boolValue]?@"快进✓":@"快进";if(![[_autoButton titleForState:UIControlStateNormal] isEqual:autoTitle])[_autoButton setTitle:autoTitle forState:UIControlStateNormal];if(![[_skipButton titleForState:UIControlStateNormal] isEqual:skipTitle])[_skipButton setTitle:skipTitle forState:UIControlStateNormal];markStage(4);
    NSString *message=[state[@"error"] isKindOfClass:NSString.class]?state[@"error"]:@"";if(!message.length)message=[state[@"notice"] isKindOfClass:NSString.class]?state[@"notice"]:@"";
    if(message.length){NSUserDefaults *d=NSUserDefaults.standardUserDefaults;if(![[d stringForKey:@"woh.lastRuntimeDiagnostic"] isEqual:message]){NSLog(@"Mahoyo: %@",message);[d setObject:message forKey:@"woh.lastRuntimeDiagnostic"];}} _output.hidden=YES;if(lostTools){[self finishMenuDismissal];}if(returnExtra){if(!_gameMenu&&!_closingGameMenu&&!_settingsOpen&&!_importing&&!_rewinding&&!self.presentedViewController)[self showExtraMenuFromTitle:NO];else [_scene setTitleMenuSuppressed:NO];}[self refreshFloatingUI];markStage(5);double uiMs=(CACurrentMediaTime()-uiStart)*1000.;++_uiUpdates;_uiTotalMs+=uiMs;_uiPeakMs=std::max(_uiPeakMs,uiMs);if(_uiDuration.add(uiMs))_uiPeakSnapshot=[NSString stringWithFormat:@"%@ / %@ / %@ PC %@ version %@; stages %.2f/%.2f/%.2f/%.2f/%.2f/%.2f ms",state[@"scene"],state[@"waiting"],state[@"module"],state[@"modulePc"],state[@"version"],stageMs[0],stageMs[1],stageMs[2],stageMs[3],stageMs[4],stageMs[5]];
}
- (void)openRuntime {if(_rewinding||_importing)return;NSError *e=nil;NSURL *root=Importer.destination;
    if(![Importer validate:root language:self.language error:&e]){[self display:nil error:e];[self showStartupError:@"资源未就绪" error:e];return;}
    if(![_media openRoot:root error:&e]||![_scene openRoot:root error:&e]){[self display:nil error:e];[self showStartupError:@"音频或 Metal 初始化失败" error:e];return;}
    _choiceCleanup.reset();_historyCleanup.reset();_uiUpdates=_choiceCleanSkips=_historyCleanSkips=0;_uiTotalMs=_uiPeakMs=0;for(auto &t:_uiStages)t={};_uiDuration={};_uiPeakSnapshot=nil;_choiceRevision=nil;_historyRevision=nil;NSDictionary *s=[_runtime openRoot:root language:self.language error:&e];_stage.hidden=(s==nil);_nextTick=0;[_media setSystemSoundSuspended:_suspended];[_media setSuspended:_suspended];[self display:s error:e];if(!s){[self showStartupError:@"游戏核心初始化失败" error:e];return;}
    NSString *startupIssue=[s[@"error"] isKindOfClass:NSString.class]?s[@"error"]:nil;
    if(startupIssue.length){NSError *issue=[NSError errorWithDomain:@"MahoyoRuntime" code:3 userInfo:@{NSLocalizedDescriptionKey:startupIssue}];[self showStartupError:@"游戏核心报告错误" error:issue];return;}
    if([NSUserDefaults.standardUserDefaults boolForKey:@"woh.storyUnlock"])[self send:@"storyUnlock" payload:@"1"];
    [self applySettings];
    if(!_clock){_clock=[CADisplayLink displayLinkWithTarget:self selector:@selector(tick:)];_clock.preferredFramesPerSecond=woh_ios::render_timing::preferredHz((int)UIScreen.mainScreen.maximumFramesPerSecond);[_clock addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(suspend) name:UIApplicationWillResignActiveNotification object:nil];[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(resumeGame) name:UIApplicationDidBecomeActiveNotification object:nil];}}
- (void)receiveMediaEvent:(NSString *)type payload:(NSString *)payload {
    if(_rewinding){if([type isEqual:@"audioEnded"]||[type isEqual:@"audioError"])[_deferredMediaEvents addObject:@[type,payload]];return;}
    [self send:type payload:payload];
}
- (void)send:(NSString *)type payload:(NSString *)payload {if(_rewinding||_importing||!_state)return;NSDictionary *before=_state;NSError *e=nil;CFTimeInterval perfStart=_perfEnabled?CACurrentMediaTime():0;NSDictionary *s=[_runtime command:type payload:payload error:&e];if(perfStart>0){double elapsed=CACurrentMediaTime()-perfStart;++_perfRuntimeCalls;_perfRuntimeSeconds+=elapsed;_perfRuntimeMax=std::max(_perfRuntimeMax,elapsed);if(elapsed>_perfSessionPeak){_perfSessionPeak=elapsed;_perfPeakCommand=[NSString stringWithFormat:@"%@ %.1f ms / %@ PC %@ wait %@",type,elapsed*1000,before[@"module"],before[@"modulePc"],before[@"waiting"]];}}if([type isEqual:@"advance"]&&s&&[before[@"modulePc"] isEqual:s[@"modulePc"]]&&[before[@"textLine"] isEqual:s[@"textLine"]]&&[before[@"waiting"] isEqual:s[@"waiting"]]&&[before[@"revealing"] isEqual:s[@"revealing"]])_lastBlockedAdvance=[NSString stringWithFormat:@"%@ PC %@ line %@ wait %@ error %@",s[@"module"],s[@"modulePc"],s[@"sourceLine"],s[@"waiting"],s[@"error"]];[self display:s error:e];}
- (void)tick:(CADisplayLink *)link {[self refreshFloatingUI];[self refreshInputAckGate];[self samplePerformance:link.timestamp];if(_rewindHold.active()&&!_rewinding){
 BOOL eligible=[self readingRewindEligible];if(!eligible){[self stopRewindHold];[self refreshReadingPanel];}
 else {BOOL first=!_rewindHold.started();if(_rewindHold.take(CACurrentMediaTime(),true)){if(first)[_media playSystemSound:0];NSString *revision=[_state[@"historyRevision"] copy];[self rewindHistory:revision fromReading:YES];}[_scene suspendTextCursor];return;}}
 if(woh_ios::gamePaused(_suspended,_menuPaused,_settingsOpen,_rewinding)||!_state){_nextTick=0;[_scene suspendTextCursor];return;}[_scene recordDisplayCallbackAt:CACurrentMediaTime()];[_media poll:link.timestamp];[_scene refreshTextCursorAtTime:link.timestamp];if(_readingOverlay&&_lastQuickSave>0&&link.timestamp-_lastQuickSave>=3.){_lastQuickSave=0;[self refreshReadingPanel];}NSNumber *delay=_state[@"nextTickMs"];if(![delay isKindOfClass:NSNumber.class]||delay.doubleValue<=0){_nextTick=0;return;}if(!woh_ios::render_timing::tickDue(link.timestamp,_nextTick,delay.doubleValue)){[_scene recordRuntimeClockSkip];return;}CFTimeInterval now=CACurrentMediaTime();[_scene recordRuntimeTickAt:now];uint64_t ms=(uint64_t)(now*1000.);[_runtime waveClock:ms];[self send:@"tick" payload:[NSString stringWithFormat:@"%llu",(unsigned long long)ms]];_nextTick=woh_ios::render_timing::nextDeadline(link.timestamp,delay.doubleValue);}
- (void)frame:(NSDictionary *)s issue:(NSString *)issue {
 if(_state!=s||_suspended||_rewinding)return;
 if(issue.length){NSString *detail=[NSString stringWithFormat:@"Render preview: %@ (module %@ PC %@ wait %@)",issue,s[@"module"],s[@"modulePc"],s[@"waiting"]];NSUserDefaults *d=NSUserDefaults.standardUserDefaults;if(![[d stringForKey:@"woh.lastRenderDiagnostic"] isEqual:detail]){NSLog(@"%@",detail);[d setObject:detail forKey:@"woh.lastRenderDiagnostic"];}return;}
 NSString *previous=[NSUserDefaults.standardUserDefaults stringForKey:@"woh.lastRenderDiagnostic"];if([previous hasPrefix:@"Render preview:"])[NSUserDefaults.standardUserDefaults setObject:@"" forKey:@"woh.lastRenderDiagnostic"];
 NSDictionary *r=WOHInputModel(s);NSString *release=r[@"jumpRelease"],*type=nil,*request=nil;
 BOOL uiClosed=[self inputTransientUIClosed];
 if([s[@"scene"] isEqual:@"play"]){
  int w=(int)lround(_scene.drawableSize.width),h=(int)lround(_scene.drawableSize.height);
  auto ack=woh_ios::inputAck(_state==s,uiClosed,_suspended||_menuPaused||_settingsOpen,[s[@"error"] length]>0,release.length&&![release isEqual:@"0"],_media.movieView.hidden,[r[@"readyPending"] boolValue],w,h);
  if(ack==woh_ios::InputAck::Released){type=@"inputJumpReleased";request=release;}else if(ack==woh_ios::InputAck::Ready){type=@"inputUiReady";request=r[@"request"];}
  if(type&&request.length&&w>0&&h>0&&w<=32768&&h<=32768){NSString *key=[NSString stringWithFormat:@"%@ %@ %@ %@/%@",type,s[@"runtimeEpoch"],r[@"generation"],request,s[@"version"]];if(![_inputAckKey isEqual:key]){_inputAckKey=key;[self send:type payload:[NSString stringWithFormat:@"%@ %@ %@ %d %d",r[@"generation"],request,s[@"version"],w,h]];return;}}
 }
 if([s[@"waiting"] isEqual:@"transitionReady"]&&[s[@"transition"] isKindOfClass:NSDictionary.class]&&!_menuPaused&&!_settingsOpen){id ack=s[@"alphaRulePrepareAck"];id token=s[@"transition"][@"id"];if([ack isKindOfClass:NSString.class]&&[ack length])[self send:@"transitionReady" payload:ack];else if([token isKindOfClass:NSNumber.class])[self send:@"transitionReady" payload:[token stringValue]];return;}
 if([s[@"scene"] isEqual:@"play"]&&[s[@"canSave"] boolValue]&&![s[@"revealing"] boolValue]&&![s[@"skipping"] boolValue]&&[s[@"text"] isKindOfClass:NSArray.class]&&[s[@"text"] count]){NSString *key=WOHHistoryCaptureKey(s,s[@"historyCaptureId"]);if(key&&![key isEqual:_lastHistoryCapture]){NSString *epoch=s[@"runtimeEpoch"],*language=s[@"language"];__weak LabController *weakSelf=self;[_scene captureHistoryThumbnail:^(UIImage *shot){LabController *owner=weakSelf;if(owner&&shot&&[owner->_state[@"runtimeEpoch"] isEqual:epoch]&&[owner->_state[@"language"] isEqual:language]){owner->_lastHistoryCapture=[key copy];[owner->_historyCaptures setObject:shot forKey:key cost:320*180*4];}}];}}
}
- (void)suspend {if(!_state)return;if(_inputHeldIdentity){[self inputPointerPhase:2 point:CGPointZero];}_inputHeldIdentity=nil;_perfTime=0;_suspended=YES;_perfHUD.hidden=YES;[self closeReadingPanel];[_media setSystemSoundSuspended:YES];if(_toolsOverlay){[self removeToolsDrawer];[self finishMenuDismissal];}[_scene suspendTextCursor];[_media setSuspended:YES];[self send:@"pause" payload:@""];}
- (void)resumeGame {if(!_state)return;_suspended=NO;[_media setSystemSoundSuspended:NO];[_media setSuspended:woh_ios::gamePaused(_suspended,_menuPaused,_settingsOpen,_rewinding)];if(!woh_ios::gamePaused(_suspended,_menuPaused,_settingsOpen,_rewinding))[self send:@"resume" payload:@""];}
- (void)start {[self send:@"action" payload:@"start"];}
- (void)advance {[self send:@"advance" payload:@""];}
- (void)snapshot {if(_rewinding)return;NSError *e=nil;NSDictionary *s=[_runtime snapshot:&e];[self display:s error:e];}
@end
@interface AppDelegate : UIResponder <UIApplicationDelegate>
@property(nonatomic,strong) UIWindow *window;
@end
@implementation AppDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window=[[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];self.window.rootViewController=[LabController new];[self.window makeKeyAndVisible];return YES;
}
@end
int main(int argc,char **argv){@autoreleasepool{
    // Only an explicitly authorized development launch may opt in.
    for(int i=1;i<argc;++i)if(std::strcmp(argv[i],"--woh-jit")==0)mahoyo::vm::jit::enable();
    return UIApplicationMain(argc,argv,nil,NSStringFromClass(AppDelegate.class));}}
