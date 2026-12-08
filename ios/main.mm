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
#include "WikFrontend.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import "RuntimeSession.h"
#import "Importer.h"
#import "SceneView.h"
#import "ExtraPanel.h"
#import "NativeTextRenderer.h"
#import "MediaSession.h"
#import "SettingsPanel.h"
#import "GameOverlay.h"
#import "PCChoiceView.h"
#include "GameCanvas.h"
#include "PCMenuLayout.h"
#include "MenuPause.h"
#include "PCFrontendLayout.h"
#include "FrontendLanguage.h"
#import <QuartzCore/QuartzCore.h>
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
 BOOL _answered,_ready,_entered;
 BOOL _selectedNo;
}
- (void)viewDidLoad {
 [super viewDidLoad];self.view.backgroundColor=UIColor.clearColor;self.view.accessibilityViewIsModal=YES;_selectedNo=self.defaultNo;_content=[[UIView alloc]initWithFrame:self.view.bounds];_content.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;_content.alpha=0;[self.view addSubview:_content];
 _panel=[UIImageView new];_panel.backgroundColor=[UIColor colorWithRed:.03 green:.13 blue:.18 alpha:.97];_panel.contentMode=UIViewContentModeScaleToFill;[_content addSubview:_panel];
 _messageLabel=[UILabel new];_messageLabel.text=self.message;_messageLabel.numberOfLines=0;_messageLabel.textColor=UIColor.whiteColor;_messageLabel.textAlignment=NSTextAlignmentCenter;_messageLabel.adjustsFontSizeToFitWidth=YES;_messageLabel.minimumScaleFactor=.7;[_content addSubview:_messageLabel];
 _yesButton=[self answerButton:YES];_noButton=[self answerButton:NO];
 if(self.historyThumbnail){_historyPreviewFrame=[UIImageView new];_historyPreviewFrame.hidden=YES;[_content addSubview:_historyPreviewFrame];_historyPreviewImage=[[UIImageView alloc]initWithImage:self.historyThumbnail];_historyPreviewImage.contentMode=UIViewContentModeScaleAspectFit;[_historyPreviewFrame addSubview:_historyPreviewImage];}
 __weak WOHGameConfirmController *weakSelf=self;
 if(self.artLoader){
   if(self.historyThumbnail)self.artLoader(@"qload_frame_ja.cbg",^(UIImage *image){WOHGameConfirmController *s=weakSelf;if(!s||!image||!woh_ios::atlasSize(image.size.width,image.size.height,320,216))return;s->_historyPreviewFrame.image=image;s->_historyPreviewFrame.hidden=NO;});
   self.artLoader(@"dialog_win.cbg",^(UIImage *image){WOHGameConfirmController *s=weakSelf;if(!s||!image||!woh_ios::atlasSize(image.size.width,image.size.height,928,336))return;s->_panel.image=image;s->_panel.backgroundColor=UIColor.clearColor;});
   self.artLoader(@"dialog_btn_ja.cbg",^(UIImage *image){WOHGameConfirmController *s=weakSelf;if(!s||!image.CGImage||!woh_ios::atlasSize(image.size.width,image.size.height,516,128))return;
     for(bool yes:{false,true}){UIButton *b=yes?s->_yesButton:s->_noButton;UIImage *cells[3]={nil,nil,nil};for(int state=0;state<3;++state){auto crop=woh_ios::historyDialogButtonCrop(yes,state);CGImageRef cg=CGImageCreateWithImageInRect(image.CGImage,CGRectMake(crop.x,crop.y,crop.w,crop.h));if(cg){cells[state]=[UIImage imageWithCGImage:cg scale:1 orientation:UIImageOrientationUp];CGImageRelease(cg);}}
       if(!cells[0]||!cells[1]||!cells[2])continue;[b setTitle:nil forState:UIControlStateNormal];b.backgroundColor=UIColor.clearColor;b.layer.borderWidth=0;[b setBackgroundImage:(yes!=s->_selectedNo)?cells[1]:cells[0] forState:UIControlStateNormal];[b setBackgroundImage:cells[1] forState:UIControlStateHighlighted];[b setBackgroundImage:cells[2] forState:UIControlStateFocused];
     }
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
 [super viewDidAppear:animated];if(_entered)return;_entered=YES;
 [UIView animateWithDuration:woh_ios::gameDialogFadeSeconds() delay:0 options:UIViewAnimationOptionCurveLinear animations:^{self->_content.alpha=1;} completion:^(__unused BOOL done){if(!self->_answered)self->_ready=YES;}];
}
- (void)answer:(UIButton *)sender {
 if(_answered||!_ready)return;_answered=YES;_ready=NO;_yesButton.enabled=_noButton.enabled=NO;BOOL yes=sender.tag==1;void (^completion)(BOOL)=[self.onAnswer copy];self.onAnswer=nil;
 [UIView animateWithDuration:woh_ios::gameDialogFadeSeconds() delay:0 options:UIViewAnimationOptionCurveLinear animations:^{self->_content.alpha=0;} completion:^(__unused BOOL done){[self dismissViewControllerAnimated:NO completion:^{if(completion)completion(yes);}];}];
}
- (BOOL)accessibilityPerformEscape {if(!_ready||_answered)return NO;[self answer:_noButton];return YES;}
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
@interface LabController : UIViewController <UIDocumentPickerDelegate>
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
    UIButton *_saveButton,*_autoButton,*_skipButton;
    UIView *_chrome;
    WOHHistoryCanvas *_historyView;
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
    NSString *_fontLanguage;
    NSOperationQueue *_savePreviewQueue;
    UIView *_readingOverlay,*_readingBar;
    UIImageView *_readingWindow;
    NSArray<UIButton *> *_readingButtons;
    BOOL _readingHold;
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
    [super viewDidLoad];_historyCaptures=[NSCache new];_historyCaptures.countLimit=24;_historyCaptures.totalCostLimit=6*1024*1024;self.view.backgroundColor=UIColor.blackColor;_runtime=[RuntimeSession new];_media=[MediaSession new];_settings=WOHLoadSettings();WOHRestoreFonts();[_media setVolumeSettings:_settings];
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
    _scene=[[SceneView alloc] initWithFrame:CGRectZero];_scene.translatesAutoresizingMaskIntoConstraints=NO;[_stage addSubview:_scene];
    UIView *movie=_media.movieView;movie.translatesAutoresizingMaskIntoConstraints=NO;[_stage addSubview:movie];
    _choiceOverlay=[UIView new];_choiceOverlay.translatesAutoresizingMaskIntoConstraints=NO;_choiceOverlay.backgroundColor=UIColor.clearColor;_choiceOverlay.hidden=YES;[_stage addSubview:_choiceOverlay];
    _historyBackdrop=[[WOHGameOverlay alloc]initWithFrame:CGRectZero];_historyBackdrop.metalScene=_scene;_historyBackdrop.heading=@"剧情回顾";_historyBackdrop.subtitle=@"BACKLOG · 历史语音／剧情回溯";_historyBackdrop.hidden=YES;_historyBackdrop.userInteractionEnabled=NO;[_stage addSubview:_historyBackdrop];
    _historyStorage=[NSTextStorage new];_historyLayout=[WOHHistoryLayoutManager new];[_historyStorage addLayoutManager:_historyLayout];NSTextContainer *historyContainer=[[NSTextContainer alloc]initWithSize:CGSizeMake(1,CGFLOAT_MAX)];[_historyLayout addTextContainer:historyContainer];_historyView=[[WOHHistoryCanvas alloc]initWithLayout:_historyLayout storage:_historyStorage];_historyView.hidden=YES;[_stage addSubview:_historyView];
    auto historyBack=woh_ios::historyBackRect();_historyBackdrop.items=@[WOHMenuItem(@"back",@"返回",CGRectMake(historyBack.x,historyBack.y,historyBack.w,historyBack.h),YES)];_historyBackdrop.userInteractionEnabled=YES;
    for(UIView *v in @[_scene,movie,_choiceOverlay])[NSLayoutConstraint activateConstraints:@[[v.topAnchor constraintEqualToAnchor:_stage.topAnchor],[v.bottomAnchor constraintEqualToAnchor:_stage.bottomAnchor],[v.leadingAnchor constraintEqualToAnchor:_stage.leadingAnchor],[v.trailingAnchor constraintEqualToAnchor:_stage.trailingAnchor]]];
    _choicePanel=[[WOHGameOverlay alloc]initWithFrame:CGRectZero];_choicePanel.metalScene=_scene;_choicePanel.translatesAutoresizingMaskIntoConstraints=NO;[_choiceOverlay addSubview:_choicePanel];[NSLayoutConstraint activateConstraints:@[[_choicePanel.topAnchor constraintEqualToAnchor:_choiceOverlay.topAnchor],[_choicePanel.bottomAnchor constraintEqualToAnchor:_choiceOverlay.bottomAnchor],[_choicePanel.leadingAnchor constraintEqualToAnchor:_choiceOverlay.leadingAnchor],[_choicePanel.trailingAnchor constraintEqualToAnchor:_choiceOverlay.trailingAnchor]]];
    __weak LabController *weakSelf=self;
    _historyView.onLink=^(NSURL *url){[weakSelf handleHistoryURL:url];};
    _historyView.onViewport=^(UIImage *image){LabController *s=weakSelf;if(s&&[s->_state[@"scene"] isEqual:@"history"])s->_historyBackdrop.historyViewport=image;};
    _historyBackdrop.onHistoryGPU=^(BOOL ready){LabController *s=weakSelf;if(s)[s->_historyView setGPUComposited:ready];};_historyBackdrop.onSelect=^(NSString *key){if([key isEqual:@"back"])[weakSelf toggleHistory];};
    _pcChoice=[[PCChoiceView alloc] initWithFrame:CGRectZero];_pcChoice.translatesAutoresizingMaskIntoConstraints=NO;[_choiceOverlay addSubview:_pcChoice];
    [NSLayoutConstraint activateConstraints:@[[_pcChoice.topAnchor constraintEqualToAnchor:_choiceOverlay.topAnchor],[_pcChoice.bottomAnchor constraintEqualToAnchor:_choiceOverlay.bottomAnchor],[_pcChoice.leadingAnchor constraintEqualToAnchor:_choiceOverlay.leadingAnchor],[_pcChoice.trailingAnchor constraintEqualToAnchor:_choiceOverlay.trailingAnchor]]];
    _pcChoice.onSelect=^(NSInteger ordinal){LabController *s=weakSelf;if(s)[s selectChoiceOrdinal:ordinal];};
    _pcChoice.onError=^(NSString *message){LabController *s=weakSelf;if(s){s->_output.text=message;s->_output.hidden=NO;}};
    _media.onEvent=^(NSString *type,NSString *payload){[weakSelf receiveMediaEvent:type payload:payload];};
    _scene.onAction=^(NSString *type,NSString *payload){LabController *s=weakSelf;if(!s)return;if([type isEqual:@"readingPanel"]){[s showReadingPanel];return;}if(([type isEqual:@"action"]||[type isEqual:@"advance"])&&(s->_gameMenu||s->_closingGameMenu||s->_settingsOpen))return;if([type isEqual:@"action"]&&[payload isEqual:@"extra"])[weakSelf showExtraMenu];else if([type isEqual:@"action"]&&[payload isEqual:@"settings"])[weakSelf showSettings];else if([type isEqual:@"action"]&&[payload isEqual:@"load"])[weakSelf loadSlot];else if([type isEqual:@"action"]&&[payload isEqual:@"exit"])[weakSelf showGameMenu];else [weakSelf send:type payload:payload];};
    _scene.onFrame=^(NSDictionary *state,NSString *issue){[weakSelf frame:state issue:issue];};
    _output=[UITextView new];_output.editable=NO;_output.font=[UIFont monospacedSystemFontOfSize:10 weight:UIFontWeightRegular];_output.textColor=UIColor.whiteColor;_output.backgroundColor=[UIColor colorWithWhite:0 alpha:.76];_output.layer.cornerRadius=6;_output.textContainerInset=UIEdgeInsetsMake(4,6,4,6);_output.hidden=YES;_output.translatesAutoresizingMaskIntoConstraints=NO;
    _chrome=[UIView new];_chrome.translatesAutoresizingMaskIntoConstraints=NO;_chrome.backgroundColor=[UIColor colorWithWhite:0 alpha:.58];
    UIStackView *top=[[UIStackView alloc] initWithArrangedSubviews:@[header,_language,row1]];top.axis=UILayoutConstraintAxisVertical;top.spacing=4;top.translatesAutoresizingMaskIntoConstraints=NO;top.layoutMargins=UIEdgeInsetsMake(4,8,6,8);top.layoutMarginsRelativeArrangement=YES;[_chrome addSubview:top];
    [self.view addSubview:_stage];[self.view addSubview:_chrome];
    _extraPanel=[[ExtraPanel alloc]initWithScene:_scene];_extraPanel.translatesAutoresizingMaskIntoConstraints=NO;_extraPanel.onAction=^(NSString *type,NSString *payload){LabController *s=weakSelf;if(!s)return;[s send:type payload:payload];if([type isEqual:@"modalAction"]&&[payload hasSuffix:@" save"]&&[s->_state[@"scene"] isEqual:@"teatime"]&&[s->_state[@"modal"][@"phase"] isEqual:@"saving"]){if([s->_state[@"canSave"] boolValue])[s saveSlot];if(!s->_gameMenu){NSDictionary *m=s->_state[@"modal"];[s send:@"modalAction" payload:[NSString stringWithFormat:@"%@ %@ save-return",m[@"id"],m[@"revision"]]];}}};_extraPanel.onSave=^{[weakSelf saveSlot];};[self.view addSubview:_extraPanel];[self.view addSubview:_output];
    [NSLayoutConstraint activateConstraints:@[[_extraPanel.topAnchor constraintEqualToAnchor:_stage.topAnchor],[_extraPanel.bottomAnchor constraintEqualToAnchor:_stage.bottomAnchor],[_extraPanel.leadingAnchor constraintEqualToAnchor:_stage.leadingAnchor],[_extraPanel.trailingAnchor constraintEqualToAnchor:_stage.trailingAnchor]]];
    UILayoutGuide *safe=self.view.safeAreaLayoutGuide;[NSLayoutConstraint activateConstraints:@[[ _stage.topAnchor constraintEqualToAnchor:self.view.topAnchor],[ _stage.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],[ _stage.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[ _stage.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],[_chrome.topAnchor constraintEqualToAnchor:safe.topAnchor constant:2],[_chrome.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:4],[_chrome.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-4],[top.topAnchor constraintEqualToAnchor:_chrome.topAnchor],[top.bottomAnchor constraintEqualToAnchor:_chrome.bottomAnchor],[top.leadingAnchor constraintEqualToAnchor:_chrome.leadingAnchor],[top.trailingAnchor constraintEqualToAnchor:_chrome.trailingAnchor],[_output.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:8],[_output.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-8],[_output.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-4],[_output.heightAnchor constraintEqualToConstant:72]]];
    UITapGestureRecognizer *menuTap=[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(menuGesture:)];menuTap.numberOfTouchesRequired=2;menuTap.cancelsTouchesInView=YES;[self.view addGestureRecognizer:menuTap];for(UIView *v in @[_scene,movie])for(UIGestureRecognizer *g in v.gestureRecognizers)if([g isKindOfClass:UITapGestureRecognizer.class])[g requireGestureRecognizerToFail:menuTap];
    UILongPressGestureRecognizer *tools=[[UILongPressGestureRecognizer alloc]initWithTarget:self action:@selector(toolsGesture:)];tools.numberOfTouchesRequired=2;tools.minimumPressDuration=.55;tools.cancelsTouchesInView=YES;[self.view addGestureRecognizer:tools];[menuTap requireGestureRecognizerToFail:tools];
    UISwipeGestureRecognizer *historySwipe=[[UISwipeGestureRecognizer alloc]initWithTarget:self action:@selector(historySwipe:)];historySwipe.direction=UISwipeGestureRecognizerDirectionUp;historySwipe.cancelsTouchesInView=NO;[_scene addGestureRecognizer:historySwipe];
}
- (void)viewDidLayoutSubviews {[super viewDidLayoutSubviews];auto r=woh_ios::gameCanvas(_stage.bounds.size.width,_stage.bounds.size.height);CGFloat k=r.w/1920.;_historyBackdrop.frame=_stage.bounds;auto h=woh_ios::historyContentRect();_historyView.frame=CGRectMake(r.x+h.x*k,r.y+h.y*k,h.w*k,h.h*k);[self layoutReadingPanel];}
- (BOOL)prefersHomeIndicatorAutoHidden {return YES;}
- (void)menuGesture:(UITapGestureRecognizer *)gesture {if(gesture.state!=UIGestureRecognizerStateRecognized||!_state||_importing||_rewinding||_settingsOpen||self.presentedViewController)return;if(_readingOverlay){[self closeReadingPanel];return;}if(_closingGameMenu)return;if(_gameMenu){[self dismissGameMenuAnimated];return;}if([_extraPanel closeFullCG])return;if([_state[@"scene"] isEqual:@"history"]){[self toggleHistory];return;}if(!_choiceOverlay.hidden||!_extraPanel.hidden||[_state[@"inputRegion"] isKindOfClass:NSDictionary.class]&&[_state[@"inputRegion"][@"active"] boolValue])return;[self showGameMenu];}
- (void)historySwipe:(UISwipeGestureRecognizer *)gesture {if(gesture.state==UIGestureRecognizerStateRecognized&&[_settings[@"historySwipe"] boolValue]&&[_state[@"scene"] isEqual:@"play"]&&!_gameMenu&&!_closingGameMenu&&!_settingsOpen&&!_rewinding&&_choiceOverlay.hidden&&_extraPanel.hidden&&![_state[@"movie"] isKindOfClass:NSDictionary.class]&&(![_state[@"inputRegion"] isKindOfClass:NSDictionary.class]||![_state[@"inputRegion"][@"active"] boolValue]))[self toggleHistory];}
- (void)toolsGesture:(UILongPressGestureRecognizer *)gesture {if(gesture.state!=UIGestureRecognizerStateBegan||!_state||_closingGameMenu||_importing||_rewinding||_settingsOpen||self.presentedViewController||!_choiceOverlay.hidden||!_extraPanel.hidden||![@[@"title",@"play"] containsObject:(_state[@"scene"]?:@"")]||([_state[@"inputRegion"] isKindOfClass:NSDictionary.class]&&[_state[@"inputRegion"][@"active"] boolValue]))return;[self closeReadingPanel];if(_gameMenu)[self dismissGameMenu];[self showLauncherTools];}
// The original eight-button atlas is used unchanged. iOS opens it by tapping
// the top strip instead of PC mouse hover. Unsupported scene jumps are disabled.
- (BOOL)readingPanelAllowed {
 return [_state[@"scene"] isEqual:@"play"]&&!_suspended&&!_menuPaused&&!_settingsOpen&&!_rewinding&&!_importing&&!_gameMenu&&!_closingGameMenu&&!self.presentedViewController&&_choiceOverlay.hidden&&_extraPanel.hidden&&![_state[@"movie"] isKindOfClass:NSDictionary.class]&&(![_state[@"inputRegion"] isKindOfClass:NSDictionary.class]||![_state[@"inputRegion"][@"active"] boolValue])&&[_state[@"error"] length]==0;
}
- (NSDictionary *)quickAttributes {
 NSURL *url=[[[Importer.destination URLByDeletingLastPathComponent] URLByAppendingPathComponent:@"savedata" isDirectory:YES] URLByAppendingPathComponent:@"quick.whs"];
 return [NSFileManager.defaultManager attributesOfItemAtPath:url.path error:nil];
}
- (void)layoutReadingPanel {
 if(!_readingOverlay)return;auto fit=woh_ios::gameCanvas(_stage.bounds.size.width,_stage.bounds.size.height);CGFloat k=fit.w/1920.;_readingOverlay.frame=_stage.bounds;
 _readingBar.frame=CGRectMake(fit.x,fit.y,fit.w,104*k);_readingWindow.frame=_readingBar.bounds;
 for(UIButton *b in _readingButtons){auto r=woh_ios::reading_panel::button((unsigned)b.tag,1);b.frame=CGRectMake(r.x*k,r.y*k,r.w*k,r.h*k);}
}
- (void)refreshReadingPanel {
 if(!_readingOverlay)return;if(![self readingPanelAllowed]){[self closeReadingPanel];return;}
 BOOL stable=[_state[@"canSave"] boolValue];BOOL autoOn=[_state[@"automatic"] boolValue];
 NSDictionary *a=[self quickAttributes];BOOL quickExists=[a[NSFileType] isEqual:NSFileTypeRegular]&&[a[NSFileSize] unsignedLongLongValue]>0;
 if(_readingHold&&![_state[@"skipping"] boolValue])_readingHold=NO;
 BOOL enabled[]={NO,NO,YES,_readingHold||([_state[@"canReadSkip"] boolValue]&&[_state[@"waiting"] isEqual:@"input"]),NO,stable&&(_lastQuickSave==0||CACurrentMediaTime()-_lastQuickSave>=3.),stable&&quickExists,stable&&[_state[@"canReplayVoice"] boolValue]};
 for(UIButton *b in _readingButtons){b.enabled=enabled[b.tag];b.selected=b.tag==2&&autoOn;}
}
- (void)closeReadingPanel {
 BOOL hold=_readingHold;_readingHold=NO;++_readingArtToken;[_readingOverlay removeFromSuperview];_readingOverlay=nil;_readingBar=nil;_readingWindow=nil;_readingButtons=nil;
 if(hold&&_state)[self send:@"readSkip" payload:@"0"];
}
- (void)readingDismiss:(__unused id)sender {[self closeReadingPanel];}
- (void)readingHoldDown:(UIButton *)sender {
 if(sender.tag!=3||!_readingOverlay||![self readingPanelAllowed]||_readingHold)return;
 if([_state[@"skipping"] boolValue])return;_readingHold=YES;[self send:@"readSkip" payload:@"1"];
}
- (void)readingHoldUp:(__unused UIButton *)sender {
 if(!_readingHold)return;_readingHold=NO;if(_state)[self send:@"readSkip" payload:@"0"];
}
- (void)readingButton:(UIButton *)sender {
 if(!_readingOverlay||![self readingPanelAllowed]||!sender.enabled)return;
 switch(sender.tag){
 case 2:[self toggleAuto];break;
 case 5:if([_state[@"canSave"] boolValue]){[self send:@"quickSave" payload:@""];if([_state[@"notice"] isEqual:@"Saved"]){_lastQuickSave=CACurrentMediaTime();[self refreshReadingPanel];}else{_output.text=_state[@"notice"]?:@"Quick save failed";_output.hidden=NO;}}break;
 case 6:{NSDictionary *before=[self quickAttributes];if(![before[NSFileType] isEqual:NSFileTypeRegular]||![before[NSFileSize] unsignedLongLongValue]||![_state[@"canSave"] boolValue])return;
  NSString *epoch=[_state[@"runtimeEpoch"] copy];NSString *lang=self.language;[self closeReadingPanel];_menuPaused=YES;[_media setSuspended:YES];[self send:@"pause" payload:@""];
  __weak LabController *weakSelf=self;WOHPresentGameConfirm(self,[self originalArtLoader],lang,@"SYSMES_COMM_002",WOHConfirmFallback(lang,@[@"快速读取吗？",@"快速讀取嗎？",@"クイックロードしますか？",@"Quick load?"]),YES,^(BOOL yes){LabController *s=weakSelf;if(!s)return;if(yes&&[s->_state[@"runtimeEpoch"] isEqual:epoch]&&[s->_state[@"scene"] isEqual:@"play"]&&WOHSaveIdentityMatches(before,[s quickAttributes]))[s send:@"quickLoad" payload:@""];NSString *notice=[s->_state[@"notice"] copy];[s finishMenuDismissal];if(yes&&notice.length&&![notice isEqual:@"Loaded"]){s->_output.text=notice;s->_output.hidden=NO;}});break;}
 case 7:[self send:@"replayVoice" payload:@""];break;
 default:break;
 }
}
- (void)showReadingPanel {
 if(_readingOverlay||![self readingPanelAllowed])return;
 UIView *overlay=[[UIView alloc]initWithFrame:_stage.bounds];overlay.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;overlay.backgroundColor=UIColor.clearColor;_readingOverlay=overlay;
 UIControl *dismiss=[[UIControl alloc]initWithFrame:overlay.bounds];dismiss.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;[dismiss addTarget:self action:@selector(readingDismiss:) forControlEvents:UIControlEventTouchUpInside];[overlay addSubview:dismiss];
 _readingBar=[UIView new];_readingBar.clipsToBounds=YES;[overlay addSubview:_readingBar];_readingWindow=[UIImageView new];[_readingBar addSubview:_readingWindow];
 NSMutableArray *buttons=[NSMutableArray new];NSArray *labels=@[@[@"上一场景",@"回溯",@"自动阅读",@"快进",@"下一场景",@"插入书签（快速保存）",@"打开书签（快速读取）",@"重播语音"],@[@"上一場景",@"回溯",@"自動閱讀",@"快進",@"下一場景",@"插入書籤（快速儲存）",@"開啟書籤（快速讀取）",@"重播語音"],@[@"前のシーン",@"巻き戻し",@"オート",@"スキップ",@"次のシーン",@"クイックセーブ",@"クイックロード",@"ボイス再生"],@[@"Previous scene",@"Rewind",@"Auto",@"Skip",@"Next scene",@"Quick save",@"Quick load",@"Replay voice"]][woh_ios::normalizedLanguageIndex(_language.selectedSegmentIndex)];
 for(NSUInteger i=0;i<8;++i){UIButton *b=[UIButton buttonWithType:UIButtonTypeCustom];b.tag=i;b.accessibilityLabel=labels[i];b.adjustsImageWhenHighlighted=NO;b.adjustsImageWhenDisabled=NO;b.enabled=NO;[_readingBar addSubview:b];[buttons addObject:b];if(i==3){[b addTarget:self action:@selector(readingHoldDown:) forControlEvents:UIControlEventTouchDown];[b addTarget:self action:@selector(readingHoldUp:) forControlEvents:UIControlEventTouchUpInside|UIControlEventTouchUpOutside|UIControlEventTouchCancel|UIControlEventTouchDragExit];}else [b addTarget:self action:@selector(readingButton:) forControlEvents:UIControlEventTouchUpInside];}
 _readingButtons=buttons;[_stage addSubview:overlay];[self layoutReadingPanel];_readingBar.hidden=YES;NSUInteger token=++_readingArtToken;__weak LabController *weakSelf=self;WOHOriginalArtLoader loader=[self originalArtLoader];
 loader(@"modepanel_window.cbg",^(UIImage *window){LabController *s=weakSelf;if(!s||token!=s->_readingArtToken)return;if(!window||!woh_ios::atlasSize(window.size.width,window.size.height,1920,104)){[s closeReadingPanel];return;}s->_readingWindow.image=window;
  loader(@"mode_panel_btn_ja.cbg",^(UIImage *atlas){LabController *t=weakSelf;if(!t||token!=t->_readingArtToken)return;if(!atlas.CGImage||!woh_ios::atlasSize(atlas.size.width,atlas.size.height,1872,340)){[t closeReadingPanel];return;}
   for(UIButton *b in t->_readingButtons){for(auto st:{woh_ios::reading_panel::State::Normal,woh_ios::reading_panel::State::Flagged,woh_ios::reading_panel::State::Pressed}){auto r=woh_ios::reading_panel::crop((unsigned)b.tag,st);CGImageRef cg=CGImageCreateWithImageInRect(atlas.CGImage,CGRectMake(r.x,r.y,r.w,r.h));if(!cg)continue;UIImage *im=[UIImage imageWithCGImage:cg scale:1 orientation:UIImageOrientationUp];CGImageRelease(cg);UIControlState state=st==woh_ios::reading_panel::State::Normal?UIControlStateNormal:st==woh_ios::reading_panel::State::Pressed?UIControlStateHighlighted:UIControlStateDisabled;[b setBackgroundImage:im forState:state];if(st==woh_ios::reading_panel::State::Flagged&&b.tag==2)[b setBackgroundImage:im forState:UIControlStateSelected];}}
   [t refreshReadingPanel];if(!t->_readingOverlay)return;t->_readingBar.hidden=NO;t->_readingBar.userInteractionEnabled=NO;t->_readingBar.transform=CGAffineTransformMakeTranslation(0,-t->_readingBar.bounds.size.height);
   [UIView animateWithDuration:.2 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{t->_readingBar.transform=CGAffineTransformIdentity;} completion:^(__unused BOOL done){LabController *u=weakSelf;if(u&&token==u->_readingArtToken)u->_readingBar.userInteractionEnabled=YES;}];
  });
 });
}
- (WOHOriginalArtLoader)originalArtLoader {
 __weak LabController *weakSelf=self;NSString *language=[self.language copy];return ^(NSString *name,void (^completion)(UIImage *)){LabController *s=weakSelf;if(!s){completion(nil);return;}[s->_scene loadExtraImage:name language:language crop:CGRectZero maxSize:([name hasPrefix:@"menu_btn_"]?4096:1920) completion:completion];};
}
// Plain Back/close retains the pause and touch shield through the last frame.
// Commands that switch scenes/menu owners dismiss synchronously before dispatch.
- (void)finishMenuDismissal {if(_gameMenu||_closingGameMenu)return;[_extraPanel setModalCovered:NO];BOOL paused=_menuPaused;_menuPaused=NO;[_media setSuspended:woh_ios::gamePaused(_suspended,_menuPaused,_settingsOpen,_rewinding)];if(paused&&_state&&!woh_ios::gamePaused(_suspended,_menuPaused,_settingsOpen,_rewinding))[self send:@"resume" payload:@""];if(paused&&[_state[@"scene"] isEqual:@"teatime"]&&[_state[@"modal"][@"phase"] isEqual:@"saving"]){NSDictionary *m=_state[@"modal"];[self send:@"modalAction" payload:[NSString stringWithFormat:@"%@ %@ save-return",m[@"id"],m[@"revision"]]];}_nextTick=0;}
- (void)dismissGameMenu {[_savePreviewQueue cancelAllOperations];WOHGameOverlay *menu=_gameMenu,*closing=_closingGameMenu;_gameMenu=nil;_closingGameMenu=nil;[menu removeFromSuperview];[closing removeFromSuperview];[self finishMenuDismissal];}
- (void)dismissGameMenuAnimated {[_savePreviewQueue cancelAllOperations];if(!_gameMenu||_closingGameMenu)return;WOHGameOverlay *closing=_gameMenu;_gameMenu=nil;_closingGameMenu=closing;__weak LabController *weakSelf=self;__weak WOHGameOverlay *weakClosing=closing;[closing playExitWithCompletion:^{LabController *s=weakSelf;WOHGameOverlay *view=weakClosing;if(!s||!view||s->_closingGameMenu!=view)return;s->_closingGameMenu=nil;[view removeFromSuperview];[s finishMenuDismissal];}];}
- (void)openMenu:(NSString *)heading subtitle:(NSString *)subtitle items:(NSArray *)items action:(void (^)(NSString *))action {
 if(!_state||_closingGameMenu||_importing||_rewinding||_settingsOpen||self.presentedViewController)return;
 [self closeReadingPanel];
 if(!_gameMenu){[_closingGameMenu removeFromSuperview];_closingGameMenu=nil;_gameMenu=[[WOHGameOverlay alloc]initWithFrame:self.view.bounds];_gameMenu.metalScene=_scene;_gameMenu.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;[self.view addSubview:_gameMenu];[_gameMenu playEntrance];[_extraPanel setModalCovered:YES];_menuPaused=YES;[_media setSuspended:YES];[self send:@"pause" payload:@""];if(!_gameMenu)return;}
 if(![_gameMenu.heading isEqual:heading]){[_gameMenu configureOriginalArt:nil loader:nil];[_gameMenu playEntrance];}_gameMenu.textLanguage=self.language;_gameMenu.heading=heading;_gameMenu.subtitle=subtitle;_gameMenu.items=items;_gameMenu.onSelect=action;
}
- (void)showGameMenu {
 if(!_state||_closingGameMenu||_settingsOpen||_rewinding||self.presentedViewController)return;
 if(![_state[@"scene"] isEqual:@"play"]||[_state[@"movie"] isKindOfClass:NSDictionary.class]){[self showLauncherTools];return;}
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
- (void)showLauncherTools {
 if(!_state||_gameMenu||_settingsOpen||_rewinding||self.presentedViewController)return;
 BOOL title=[_state[@"scene"] isEqual:@"title"],play=[_state[@"scene"] isEqual:@"play"],movie=[_state[@"movie"] isKindOfClass:NSDictionary.class];
 NSArray *keys=title?@[@"start",@"load",@"extra",@"settings",@"language",@"font",@"translation",@"bitmapFont",@"diagnostic",@"close"]:@[@"save",@"load",@"history",@"auto",@"skip",@"hide",@"settings",@"font",@"title",@"diagnostic",@"close"];
 NSDictionary *names=@{@"diagnostic":@"复制诊断",@"start":@"开始游戏",@"load":@"读取存档",@"extra":@"鉴赏",@"settings":@"系统设置",@"language":@"游戏语言",@"font":@"导入字体",@"translation":@"澄空汉化",@"bitmapFont":@"位图字体试验",@"close":@"返回",@"save":@"保存进度",@"history":@"剧情回顾",@"auto":[_state[@"automatic"] boolValue]?@"自动播放 · 开":@"自动播放 · 关",@"skip":movie?@"跳过视频":([_state[@"skipping"] boolValue]?@"快进 · 开":@"快进 · 关"),@"hide":@"隐藏／显示文字",@"title":@"返回标题"};
 NSMutableArray *items=[NSMutableArray new];for(NSUInteger i=0;i<keys.count;++i){NSString *k=keys[i];BOOL enabled=![k isEqual:@"save"]||[_state[@"canSave"] boolValue];if([@[@"history",@"auto",@"hide"] containsObject:k])enabled=play&&!movie;if(movie&&[k isEqual:@"settings"])enabled=NO;[items addObject:WOHMenuItem(k,names[k],CGRectMake(270+(i%2)*720,238+(i/2)*125,660,98),enabled)];}
 __weak LabController *weakSelf=self;[self openMenu:@"魔法使之夜" subtitle:@"运行器工具 · 双指轻点返回" items:items action:^(NSString *key){LabController *s=weakSelf;if(!s)return;if([key isEqual:@"language"]){[s showLanguageMenu];return;}if([key isEqual:@"load"]||[key isEqual:@"save"]){[s showSlotPicker:[key isEqual:@"save"]];return;}if([key isEqual:@"extra"]){[s showExtraMenu];return;}if([key isEqual:@"font"]){[s pickFont];return;}if([key isEqual:@"translation"]){[s showTranslationTools];return;}if([key isEqual:@"bitmapFont"]){[s showBitmapFontTools];return;}if([key isEqual:@"close"]){[s dismissGameMenuAnimated];return;}[s dismissGameMenu];if([key isEqual:@"diagnostic"]){NSUserDefaults *d=NSUserDefaults.standardUserDefaults;UIPasteboard.generalPasteboard.string=[NSString stringWithFormat:@"Runtime: %@\nRender: %@\nImport: %@",[d stringForKey:@"woh.lastRuntimeDiagnostic"]?:@"",[d stringForKey:@"woh.lastRenderDiagnostic"]?:@"",[d stringForKey:@"woh.lastImportDiagnostic"]?:@""];return;}if([key isEqual:@"start"])[s start];else if([key isEqual:@"history"])[s toggleHistory];else if([key isEqual:@"auto"])[s toggleAuto];else if([key isEqual:@"skip"]){if(movie)[s send:@"movieSkip" payload:[s->_state[@"movie"][@"id"] description]?:@""];else [s toggleSkip];}else if([key isEqual:@"hide"])[s hideText];else if([key isEqual:@"settings"])[s showSettings];else if([key isEqual:@"title"])[s returnTitle];}];
}
- (void)showLanguageMenu {NSArray *names=@[@"简体中文",@"繁體中文",@"日本語",@"English"];NSMutableArray *items=[NSMutableArray new];for(NSUInteger i=0;i<names.count;i++)[items addObject:WOHMenuItem([@(i) stringValue],names[i],CGRectMake(340,250+i*143,1240,105),YES)];[items addObject:WOHMenuItem(@"back",@"返回",CGRectMake(760,870,400,95),YES)];__weak LabController *weakSelf=self;[self openMenu:@"游戏语言" subtitle:@"LANGUAGE" items:items action:^(NSString *key){LabController *s=weakSelf;if(!s)return;[s dismissGameMenu];if([key isEqual:@"back"])return;s->_language.selectedSegmentIndex=key.integerValue;[s changeLanguage];}];}
- (void)pickFont {if(self.presentedViewController||_importing||_rewinding)return;_fontLanguage=[_state[@"language"] isKindOfClass:NSString.class]?_state[@"language"]:self.language;NSMutableArray *types=[NSMutableArray new];for(NSString *ext in @[@"ttf",@"otf",@"ttc"]){UTType *t=[UTType typeWithFilenameExtension:ext];if(t)[types addObject:t];}if(!types.count)[types addObject:UTTypeData];UIDocumentPickerViewController *p=[[UIDocumentPickerViewController alloc]initForOpeningContentTypes:types asCopy:YES];p.delegate=self;_fontPicking=YES;[self presentViewController:p animated:YES completion:nil];}
// Launcher tools only; this is not a new original-game menu item.
- (void)reportTranslation:(BOOL)ok error:(NSError *)error {
 if(ok){[self dismissGameMenu];[_runtime close];[_media close];_state=nil;[self openRuntime];}
 if(self.presentedViewController)return;
 UIAlertController *a=[UIAlertController alertControllerWithTitle:ok?@"中文文本已更新":@"汉化操作失败" message:ok?@"仅简体中文剧情文本已更新。存档和自定义字体保留。请选择简体中文阅读。":(error.localizedDescription?:@"未知错误") preferredStyle:UIAlertControllerStyleAlert];
 [a addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:nil]];[self presentViewController:a animated:YES completion:nil];
}
- (void)showBitmapFontTools {
 if(![_state[@"scene"] isEqual:@"title"]||_importing||_rewinding||self.presentedViewController)return;
 NSUserDefaults *defaults=NSUserDefaults.standardUserDefaults;BOOL on=[defaults boolForKey:@"woh.experimentalBitmapFont"];
 BOOL translated=[Importer chineseTranslationActiveOrUnknown:Importer.destination];
 NSString *message=translated?@"检测到中文文本覆盖或备份无法读取。澄空阅读保持系统／导入字体；位图试验不会生效。":@"仅试验原版简体中文普通汉字的字形；缺字、注音、斜体、其他语言和导入字体继续使用 CoreText。字距和基线尚未按 PC 验证，默认关闭。";
 UIAlertController *a=[UIAlertController alertControllerWithTitle:@"位图字体 · 运行器试验" message:message preferredStyle:UIAlertControllerStyleAlert];
 __weak LabController *weakSelf=self;
 if(on||!translated)[a addAction:[UIAlertAction actionWithTitle:on?@"关闭试验":@"开启试验" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action){LabController *s=weakSelf;if(!s)return;[defaults setBool:!on forKey:@"woh.experimentalBitmapFont"];[s->_scene refreshFont];}]];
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
    [a addAction:[UIAlertAction actionWithTitle:@"复制诊断" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action){UIPasteboard.generalPasteboard.string=detail;}]];
    [a addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)updateChoice:(NSDictionary *)state {
 NSDictionary *choice=[state[@"choice"] isKindOfClass:NSDictionary.class]?state[@"choice"]:nil;
 if(!choice){[_pcChoice clearChoice];_choicePanel.hidden=YES;_choiceOverlay.hidden=YES;_choiceRevision=nil;_choiceSending=NO;_choicePanel.items=@[];_textChoices=nil;return;}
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
    if([_state[@"scene"] isEqual:@"history"]){if(_historyRevision.length&&_historyView.userInteractionEnabled){_historyView.userInteractionEnabled=NO;__weak LabController *weakSelf=self;[_historyBackdrop playExitWithCompletion:^{LabController *s=weakSelf;if(!s)return;s->_historyView.userInteractionEnabled=YES;if([s->_state[@"scene"] isEqual:@"history"]&&s->_historyRevision.length)[s send:@"historyClose" payload:s->_historyRevision];}];}}
    else if([_state[@"scene"] isEqual:@"play"])[self send:@"history" payload:@""];
}
- (void)updateHistory:(NSDictionary *)state {
    BOOL active=[state[@"scene"] isEqual:@"history"];
    _historyButton.enabled=active||[state[@"scene"] isEqual:@"play"];
    [_historyButton setTitle:(active?@"关闭历史":@"历史") forState:UIControlStateNormal];_historyBackdrop.hidden=!active;_historyView.hidden=!active;
    if(!active){_historyView.userInteractionEnabled=YES;_historyBackdrop.historyViewport=nil;[_historyView setGPUComposited:NO];if(_historyArtLanguage){[_historyBackdrop configureOriginalArt:nil loader:nil];_historyArtLanguage=nil;}_historyRevision=nil;_historyReplayPair=nil;_historyActions=nil;_historyLayout.groupRanges=nil;_historyLayout.groupFrame=nil;_historyJumpIcon=nil;[_historyView setScrollbarAtlas:nil];return;}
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
        WOHPresentGameConfirmWithThumbnail(self,[self originalArtLoader],lang,@"SYSMES_COMM_003",WOHConfirmFallback(lang,@[@"要回到这段剧情吗？",@"要回到這段劇情嗎？",@"この場面に戻りますか？",@"Return to this part of the story?"]),YES,thumbnail,^(BOOL yes){LabController *s=weakSelf;if(!s||!yes||s->_rewinding||![s->_state[@"scene"] isEqual:@"history"]||![revision isEqual:s->_historyRevision]||![s->_historyActions[URL.absoluteString] isEqual:payload])return;[s rewindHistory:payload];});
    }
}
- (void)rewindHistory:(NSString *)payload {
    if(_rewinding||![_state[@"scene"] isEqual:@"history"])return;
    if(_historyReplayPair.length)[self send:@"historyReplayStop" payload:_historyReplayPair];
    _rewinding=YES;_deferredMediaEvents=[NSMutableArray new];_stage.userInteractionEnabled=NO;_chrome.userInteractionEnabled=NO;[_media setSuspended:YES];
    _output.text=@"正在重建剧情…";_output.hidden=NO;NSString *oldEpoch=_state[@"runtimeEpoch"];
    __weak LabController *weakSelf=self;[_runtime rewindHistory:payload completion:^(NSDictionary *state,NSError *error){LabController *s=weakSelf;if(!s)return;
        NSArray *pending=[s->_deferredMediaEvents copy];s->_deferredMediaEvents=nil;s->_rewinding=NO;s->_stage.userInteractionEnabled=YES;s->_chrome.userInteractionEnabled=YES;s->_nextTick=0;
        if(state&&![oldEpoch isEqual:state[@"runtimeEpoch"]]){NSError *mediaError=nil;if(![s->_media openRoot:Importer.destination error:&mediaError]){[s display:nil error:mediaError];return;}}
        [s->_media setSuspended:s->_suspended];[s display:state error:error];
        if(state&&![oldEpoch isEqual:state[@"runtimeEpoch"]]){[s send:s->_suspended?@"pause":@"resume" payload:@""];}
        else if(state){if(s->_suspended)[s send:@"pause" payload:@""];for(NSArray<NSString *> *event in pending)if(s->_state)[s send:event[0] payload:event[1]];}
        if(state&&[state[@"historyRewindError"] isKindOfClass:NSString.class]){s->_output.text=[@"无法回到该段剧情：" stringByAppendingString:state[@"historyRewindError"]];s->_output.hidden=NO;}
    }];
}
- (void)showExtraMenu {if(![_state[@"scene"] isEqual:@"title"]||_rewinding||self.presentedViewController)return;NSArray *labels=@[@[@"书库 · 剧情章节",@"CG 鉴赏",@"音乐鉴赏",@"返回"],@[@"書庫 · 劇情章節",@"CG 鑑賞",@"音樂鑑賞",@"返回"],@[@"書庫",@"CG鑑賞",@"音楽鑑賞",@"戻る"],@[@"Archive",@"CG Gallery",@"Music",@"Back"]][woh_ios::normalizedLanguageIndex(_language.selectedSegmentIndex)],*keys=@[@"archiveOpen",@"galleryOpen",@"musicOpen",@"back"];NSMutableArray *items=[NSMutableArray new];for(NSUInteger i=0;i<keys.count;i++){NSMutableDictionary *item=[WOHMenuItem(keys[i],labels[i],CGRectMake(mahoyo::title_frontend::extra((int)i).x,mahoyo::title_frontend::extra((int)i).y,612,106),YES) mutableCopy];item[@"extraRow"]=@(i);[items addObject:item];}__weak LabController *weakSelf=self;[self openMenu:@"鉴赏" subtitle:@"EXTRA" items:items action:^(NSString *key){LabController *s=weakSelf;if(!s)return;[s dismissGameMenu];if(![key isEqual:@"back"]){s->_returnExtra=YES;[s send:key payload:@""];if([s->_state[@"scene"] isEqual:@"title"])s->_returnExtra=NO;}}];[_gameMenu configureOriginalArt:@"extra" loader:[self originalArtLoader]];}
- (void)applySettings {
 [_media setVolumeSettings:_settings];[_scene setTextPreferences:_settings];if(_state){[self send:@"textSpeed" payload:[_settings[@"textSpeed"] stringValue]];if(_state)[self send:@"autoDelay" payload:[_settings[@"autoDelay"] stringValue]];}
}
- (void)showSettings {
 [self closeReadingPanel];
 if(_settingsOpen||_closingGameMenu||_rewinding||_importing||self.presentedViewController)return;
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
    if(!state){[_historyCaptures removeAllObjects];_lastHistoryCapture=nil;[self closeReadingPanel];_returnExtra=NO;[_pcChoice clearChoice];_choicePanel.hidden=YES;_state=nil;[_gameMenu removeFromSuperview];[_closingGameMenu removeFromSuperview];_closingGameMenu=nil;_gameMenu=nil;_menuPaused=NO;_chrome.hidden=NO;[_extraPanel setModalCovered:NO];[_extraPanel update:nil];_extraButton.enabled=NO;[self updateHistory:nil];_choiceOverlay.hidden=YES;_choiceRevision=nil;[_runtime close];[_media close];_stage.hidden=YES;_output.text=error.localizedDescription?:@"No runtime snapshot";_output.hidden=NO;return;}
    if(_state&& ![_state[@"scene"] isEqual:state[@"scene"]]){[_extraPanel setModalCovered:_gameMenu!=nil||_closingGameMenu!=nil];}
    BOOL returnExtra=_returnExtra&&[@[@"gallery",@"music",@"archive"] containsObject:_state[@"scene"]?:@""]&&[state[@"scene"] isEqual:@"title"]&&[_state[@"runtimeEpoch"] isEqual:state[@"runtimeEpoch"]];if(returnExtra||[state[@"scene"] isEqual:@"play"]||![_state[@"runtimeEpoch"] isEqual:state[@"runtimeEpoch"]])_returnExtra=NO;
    _state=state;_chrome.hidden=YES;[_scene showState:state];[_media update:state];[self updateChoice:state];[self updateHistory:state];[_extraPanel update:state];[self refreshReadingPanel];_extraButton.enabled=[state[@"scene"] isEqual:@"title"];_saveButton.enabled=[state[@"canSave"] boolValue];[_autoButton setTitle:([state[@"automatic"] boolValue]?@"自动✓":@"自动") forState:UIControlStateNormal];[_skipButton setTitle:([state[@"skipping"] boolValue]?@"快进✓":@"快进") forState:UIControlStateNormal];
    NSString *message=[state[@"error"] isKindOfClass:NSString.class]?state[@"error"]:@"";if(!message.length)message=[state[@"notice"] isKindOfClass:NSString.class]?state[@"notice"]:@"";
    if(message.length){NSLog(@"Mahoyo: %@",message);[NSUserDefaults.standardUserDefaults setObject:message forKey:@"woh.lastRuntimeDiagnostic"];} _output.hidden=YES;if(returnExtra){NSString *epoch=[state[@"runtimeEpoch"] copy];__weak LabController *weakSelf=self;dispatch_async(dispatch_get_main_queue(),^{LabController *s=weakSelf;if(s&&[s->_state[@"scene"] isEqual:@"title"]&&[s->_state[@"runtimeEpoch"] isEqual:epoch]&&!s->_gameMenu&&!s->_closingGameMenu&&!s->_settingsOpen&&!s->_importing&&!s->_rewinding)[s showExtraMenu];});}
}
- (void)openRuntime {if(_rewinding||_importing)return;NSError *e=nil;NSURL *root=Importer.destination;
    if(![Importer validate:root language:self.language error:&e]){[self display:nil error:e];[self showStartupError:@"资源未就绪" error:e];return;}
    if(![_media openRoot:root error:&e]||![_scene openRoot:root error:&e]){[self display:nil error:e];[self showStartupError:@"音频或 Metal 初始化失败" error:e];return;}
    _choiceRevision=nil;_historyRevision=nil;NSDictionary *s=[_runtime openRoot:root language:self.language error:&e];_stage.hidden=(s==nil);_nextTick=0;[_media setSuspended:_suspended];[self display:s error:e];if(!s){[self showStartupError:@"游戏核心初始化失败" error:e];return;}
    NSString *startupIssue=[s[@"error"] isKindOfClass:NSString.class]?s[@"error"]:nil;
    if(startupIssue.length){NSError *issue=[NSError errorWithDomain:@"MahoyoRuntime" code:3 userInfo:@{NSLocalizedDescriptionKey:startupIssue}];[self showStartupError:@"游戏核心报告错误" error:issue];return;}
    [self applySettings];
    if(!_clock){_clock=[CADisplayLink displayLinkWithTarget:self selector:@selector(tick:)];[_clock addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(suspend) name:UIApplicationWillResignActiveNotification object:nil];[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(resumeGame) name:UIApplicationDidBecomeActiveNotification object:nil];}}
- (void)receiveMediaEvent:(NSString *)type payload:(NSString *)payload {
    if(_rewinding){if([type isEqual:@"audioEnded"]||[type isEqual:@"audioError"])[_deferredMediaEvents addObject:@[type,payload]];return;}
    [self send:type payload:payload];
}
- (void)send:(NSString *)type payload:(NSString *)payload {if(_rewinding||_importing||!_state)return;NSError *e=nil;NSDictionary *s=[_runtime command:type payload:payload error:&e];[self display:s error:e];}
- (void)tick:(CADisplayLink *)link {if(woh_ios::gamePaused(_suspended,_menuPaused,_settingsOpen,_rewinding)||!_state){[_scene suspendTextCursor];return;}[_media poll:link.timestamp];[_scene refreshTextCursorAtTime:link.timestamp];if(_readingOverlay&&_lastQuickSave>0&&link.timestamp-_lastQuickSave>=3.){_lastQuickSave=0;[self refreshReadingPanel];}NSNumber *delay=_state[@"nextTickMs"];if(![delay isKindOfClass:NSNumber.class]||delay.doubleValue<=0){_nextTick=0;return;}if(link.timestamp<_nextTick)return;uint64_t ms=(uint64_t)(CACurrentMediaTime()*1000.);[_runtime waveClock:ms];[self send:@"tick" payload:[NSString stringWithFormat:@"%llu",(unsigned long long)ms]];_nextTick=link.timestamp+MAX(0.016,delay.doubleValue/1000.);}
- (void)frame:(NSDictionary *)s issue:(NSString *)issue {if(_state!=s||_suspended||_rewinding)return;if(issue.length){NSString *detail=[@"Render preview: " stringByAppendingString:issue];NSLog(@"%@",detail);[NSUserDefaults.standardUserDefaults setObject:detail forKey:@"woh.lastRenderDiagnostic"];return;}if([s[@"scene"] isEqual:@"play"]&&[s[@"canSave"] boolValue]&&![s[@"revealing"] boolValue]&&![s[@"skipping"] boolValue]&&[s[@"text"] isKindOfClass:NSArray.class]&&[s[@"text"] count]){NSString *key=WOHHistoryCaptureKey(s,s[@"historyCaptureId"]);if(key&&![key isEqual:_lastHistoryCapture]){UIImage *shot=[_scene saveThumbnail];if(shot){_lastHistoryCapture=[key copy];[_historyCaptures setObject:shot forKey:key cost:320*180*4];}}}if([s[@"waiting"] isEqual:@"transitionReady"]&&[s[@"transition"] isKindOfClass:NSDictionary.class]){id ack=s[@"alphaRulePrepareAck"];id token=s[@"transition"][@"id"];if([ack isKindOfClass:NSString.class]&&[ack length])[self send:@"transitionReady" payload:ack];else if([token isKindOfClass:NSNumber.class])[self send:@"transitionReady" payload:[token stringValue]];}}
- (void)suspend {if(!_state)return;[self closeReadingPanel];_suspended=YES;[_scene suspendTextCursor];[_media setSuspended:YES];[self send:@"pause" payload:@""];}
- (void)resumeGame {if(!_state)return;_suspended=NO;[_media setSuspended:woh_ios::gamePaused(_suspended,_menuPaused,_settingsOpen,_rewinding)];if(!woh_ios::gamePaused(_suspended,_menuPaused,_settingsOpen,_rewinding))[self send:@"resume" payload:@""];}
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
