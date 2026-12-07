#import <UIKit/UIKit.h>
#include "vm/arithmetic_jit.h"
#include <cstring>
#include "HistoryFrontend.h"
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
#import <QuartzCore/QuartzCore.h>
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
@end
@implementation WOHHistoryCanvas {WOHHistoryInk *_ink;NSLayoutManager *_layout;NSTextStorage *_storage;NSTextContainer *_container;CGFloat _lastWidth;CGRect _lastViewport;BOOL _viewportDirty;}
- (instancetype)initWithLayout:(NSLayoutManager *)layout storage:(NSTextStorage *)storage {if((self=[super initWithFrame:CGRectZero])){_layout=layout;_storage=storage;_container=layout.textContainers.firstObject;_ink=[WOHHistoryInk new];_ink.layout=layout;_ink.opaque=NO;_ink.backgroundColor=UIColor.clearColor;[_ink addGestureRecognizer:[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(linkTap:)]];[self addSubview:_ink];self.backgroundColor=UIColor.clearColor;self.showsVerticalScrollIndicator=NO;self.alwaysBounceVertical=YES;self.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;}return self;}
- (NSTextStorage *)textStorage{return _storage;}
- (NSAttributedString *)attributedText{return [_storage copy];}
- (void)setAttributedText:(NSAttributedString *)value {NSMutableAttributedString *copy=[value mutableCopy];[copy enumerateAttribute:NSLinkAttributeName inRange:NSMakeRange(0,copy.length) options:0 usingBlock:^(id link,NSRange range,BOOL *stop){if(link){[copy addAttribute:NSForegroundColorAttributeName value:[UIColor colorWithRed:.60 green:.90 blue:1 alpha:1] range:range];}}];[_storage setAttributedString:copy];[self refreshInk];}
- (void)layoutSubviews {[super layoutSubviews];if(fabs(_lastWidth-self.bounds.size.width)>.1){_lastWidth=self.bounds.size.width;[self refreshInk];}else [self updateViewport];}
- (void)refreshInk {_viewportDirty=YES;CGFloat width=MAX(1,self.bounds.size.width);_container.size=CGSizeMake(MAX(1,width-48),CGFLOAT_MAX);[_layout ensureLayoutForTextContainer:_container];CGFloat height=MAX(self.bounds.size.height,CGRectGetMaxY([_layout usedRectForTextContainer:_container])+32);self.contentSize=CGSizeMake(width,height);[self updateViewport];}
- (void)setGPUComposited:(BOOL)composited {_ink.gpuComposited=composited;}
- (void)setHidden:(BOOL)hidden {BOOL changed=hidden!=self.hidden;[super setHidden:hidden];if(changed&&!hidden){_viewportDirty=YES;[self setNeedsLayout];}}
- (void)updateViewport {CGRect frame=CGRectMake(0,self.contentOffset.y,self.bounds.size.width,self.bounds.size.height);if(!CGRectEqualToRect(_ink.frame,frame))_ink.frame=frame;_ink.scrollY=self.contentOffset.y;[_ink setNeedsDisplay];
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
    UIImage *_historyVoiceIcon,*_historyVoiceActiveIcon;
    WOHHistoryLayoutManager *_historyLayout;
    NSTextStorage *_historyStorage;
    BOOL _menuPaused,_fontPicking;
    NSString *_fontLanguage;
}
- (NSString *)language {return @[@"zh-Hans",@"zh-Hant",@"ja",@"en"][_language.selectedSegmentIndex];}
- (UIButton *)button:(NSString *)title action:(SEL)sel {
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];[b setTitle:title forState:UIControlStateNormal];b.titleLabel.font=[UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];[b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];b.backgroundColor=[UIColor colorWithWhite:.12 alpha:.72];b.layer.cornerRadius=6;[b addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];return b;
}
- (void)viewDidLoad {
    [super viewDidLoad];self.view.backgroundColor=UIColor.blackColor;_runtime=[RuntimeSession new];_media=[MediaSession new];_settings=WOHLoadSettings();WOHRestoreFonts();[_media setVolumeSettings:_settings];
    UILabel *header=[UILabel new];header.text=@"魔法使之夜 · iOS 18";header.font=[UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];header.textColor=UIColor.whiteColor;
    _language=[[UISegmentedControl alloc] initWithItems:@[@"简中",@"繁中",@"日文",@"English"]];_language.selectedSegmentIndex=MAX(0,MIN(3,[NSUserDefaults.standardUserDefaults integerForKey:@"woh.uiLanguage"]));[_language addTarget:self action:@selector(changeLanguage) forControlEvents:UIControlEventValueChanged];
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
    _historyBackdrop.items=@[WOHMenuItem(@"back",@"Back",CGRectMake(1430,956,390,86),YES)];_historyBackdrop.userInteractionEnabled=YES;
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
    _scene.onAction=^(NSString *type,NSString *payload){LabController *s=weakSelf;if(!s)return;if(([type isEqual:@"action"]||[type isEqual:@"advance"])&&(s->_gameMenu||s->_closingGameMenu||s->_settingsOpen))return;if([type isEqual:@"action"]&&[payload isEqual:@"extra"])[weakSelf showExtraMenu];else if([type isEqual:@"action"]&&[payload isEqual:@"settings"])[weakSelf showSettings];else if([type isEqual:@"action"]&&[payload isEqual:@"load"])[weakSelf loadSlot];else if([type isEqual:@"action"]&&[payload isEqual:@"exit"])[weakSelf showGameMenu];else [weakSelf send:type payload:payload];};
    _scene.onFrame=^(NSDictionary *state,NSString *issue){[weakSelf frame:state issue:issue];};
    _output=[UITextView new];_output.editable=NO;_output.font=[UIFont monospacedSystemFontOfSize:10 weight:UIFontWeightRegular];_output.textColor=UIColor.whiteColor;_output.backgroundColor=[UIColor colorWithWhite:0 alpha:.76];_output.layer.cornerRadius=6;_output.textContainerInset=UIEdgeInsetsMake(4,6,4,6);_output.hidden=YES;_output.translatesAutoresizingMaskIntoConstraints=NO;
    _chrome=[UIView new];_chrome.translatesAutoresizingMaskIntoConstraints=NO;_chrome.backgroundColor=[UIColor colorWithWhite:0 alpha:.58];
    UIStackView *top=[[UIStackView alloc] initWithArrangedSubviews:@[header,_language,row1]];top.axis=UILayoutConstraintAxisVertical;top.spacing=4;top.translatesAutoresizingMaskIntoConstraints=NO;top.layoutMargins=UIEdgeInsetsMake(4,8,6,8);top.layoutMarginsRelativeArrangement=YES;[_chrome addSubview:top];
    [self.view addSubview:_stage];[self.view addSubview:_chrome];
    _extraPanel=[[ExtraPanel alloc]initWithScene:_scene];_extraPanel.translatesAutoresizingMaskIntoConstraints=NO;_extraPanel.onAction=^(NSString *type,NSString *payload){[weakSelf send:type payload:payload];};_extraPanel.onSave=^{[weakSelf saveSlot];};[self.view addSubview:_extraPanel];[self.view addSubview:_output];
    [NSLayoutConstraint activateConstraints:@[[_extraPanel.topAnchor constraintEqualToAnchor:_stage.topAnchor],[_extraPanel.bottomAnchor constraintEqualToAnchor:_stage.bottomAnchor],[_extraPanel.leadingAnchor constraintEqualToAnchor:_stage.leadingAnchor],[_extraPanel.trailingAnchor constraintEqualToAnchor:_stage.trailingAnchor]]];
    UILayoutGuide *safe=self.view.safeAreaLayoutGuide;[NSLayoutConstraint activateConstraints:@[[ _stage.topAnchor constraintEqualToAnchor:self.view.topAnchor],[ _stage.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],[ _stage.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[ _stage.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],[_chrome.topAnchor constraintEqualToAnchor:safe.topAnchor constant:2],[_chrome.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:4],[_chrome.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-4],[top.topAnchor constraintEqualToAnchor:_chrome.topAnchor],[top.bottomAnchor constraintEqualToAnchor:_chrome.bottomAnchor],[top.leadingAnchor constraintEqualToAnchor:_chrome.leadingAnchor],[top.trailingAnchor constraintEqualToAnchor:_chrome.trailingAnchor],[_output.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:8],[_output.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-8],[_output.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-4],[_output.heightAnchor constraintEqualToConstant:72]]];
    UITapGestureRecognizer *menuTap=[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(menuGesture:)];menuTap.numberOfTouchesRequired=2;menuTap.cancelsTouchesInView=YES;[self.view addGestureRecognizer:menuTap];for(UIView *v in @[_scene,movie])for(UIGestureRecognizer *g in v.gestureRecognizers)if([g isKindOfClass:UITapGestureRecognizer.class])[g requireGestureRecognizerToFail:menuTap];
    UILongPressGestureRecognizer *tools=[[UILongPressGestureRecognizer alloc]initWithTarget:self action:@selector(toolsGesture:)];tools.numberOfTouchesRequired=2;tools.minimumPressDuration=.55;tools.cancelsTouchesInView=YES;[self.view addGestureRecognizer:tools];[menuTap requireGestureRecognizerToFail:tools];
    UISwipeGestureRecognizer *historySwipe=[[UISwipeGestureRecognizer alloc]initWithTarget:self action:@selector(historySwipe:)];historySwipe.direction=UISwipeGestureRecognizerDirectionUp;historySwipe.cancelsTouchesInView=NO;[_scene addGestureRecognizer:historySwipe];
}
- (void)viewDidLayoutSubviews {[super viewDidLayoutSubviews];auto r=woh_ios::gameCanvas(_stage.bounds.size.width,_stage.bounds.size.height);CGFloat k=r.w/1920.;_historyBackdrop.frame=_stage.bounds;auto h=woh_ios::historyContentRect();_historyView.frame=CGRectMake(r.x+h.x*k,r.y+h.y*k,h.w*k,h.h*k);}
- (BOOL)prefersHomeIndicatorAutoHidden {return YES;}
- (void)menuGesture:(UITapGestureRecognizer *)gesture {if(gesture.state!=UIGestureRecognizerStateRecognized||!_state||_importing||_rewinding||_settingsOpen||self.presentedViewController)return;if(_closingGameMenu)return;if(_gameMenu){[self dismissGameMenuAnimated];return;}if([_extraPanel closeFullCG])return;if([_state[@"scene"] isEqual:@"history"]){[self toggleHistory];return;}if(!_choiceOverlay.hidden||!_extraPanel.hidden||[_state[@"inputRegion"] isKindOfClass:NSDictionary.class]&&[_state[@"inputRegion"][@"active"] boolValue])return;[self showGameMenu];}
- (void)historySwipe:(UISwipeGestureRecognizer *)gesture {if(gesture.state==UIGestureRecognizerStateRecognized&&[_settings[@"historySwipe"] boolValue]&&[_state[@"scene"] isEqual:@"play"]&&!_gameMenu&&!_closingGameMenu&&!_settingsOpen&&!_rewinding&&_choiceOverlay.hidden&&_extraPanel.hidden&&![_state[@"movie"] isKindOfClass:NSDictionary.class]&&(![_state[@"inputRegion"] isKindOfClass:NSDictionary.class]||![_state[@"inputRegion"][@"active"] boolValue]))[self toggleHistory];}
- (void)toolsGesture:(UILongPressGestureRecognizer *)gesture {if(gesture.state!=UIGestureRecognizerStateBegan||!_state||_closingGameMenu||_importing||_rewinding||_settingsOpen||self.presentedViewController||!_choiceOverlay.hidden||!_extraPanel.hidden||![@[@"title",@"play"] containsObject:(_state[@"scene"]?:@"")]||([_state[@"inputRegion"] isKindOfClass:NSDictionary.class]&&[_state[@"inputRegion"][@"active"] boolValue]))return;if(_gameMenu)[self dismissGameMenu];[self showLauncherTools];}
- (WOHOriginalArtLoader)originalArtLoader {
 __weak LabController *weakSelf=self;NSString *language=[self.language copy];return ^(NSString *name,void (^completion)(UIImage *)){LabController *s=weakSelf;if(!s){completion(nil);return;}[s->_scene loadExtraImage:name language:language crop:CGRectZero maxSize:([name hasPrefix:@"menu_btn_"]?4096:1920) completion:completion];};
}
// Plain Back/close retains the pause and touch shield through the last frame.
// Commands that switch scenes/menu owners dismiss synchronously before dispatch.
- (void)finishMenuDismissal {if(_gameMenu||_closingGameMenu)return;[_extraPanel setModalCovered:NO];BOOL paused=_menuPaused;_menuPaused=NO;[_media setSuspended:woh_ios::gamePaused(_suspended,_menuPaused,_settingsOpen,_rewinding)];if(paused&&_state&&!woh_ios::gamePaused(_suspended,_menuPaused,_settingsOpen,_rewinding))[self send:@"resume" payload:@""];_nextTick=0;}
- (void)dismissGameMenu {WOHGameOverlay *menu=_gameMenu,*closing=_closingGameMenu;_gameMenu=nil;_closingGameMenu=nil;[menu removeFromSuperview];[closing removeFromSuperview];[self finishMenuDismissal];}
- (void)dismissGameMenuAnimated {if(!_gameMenu||_closingGameMenu)return;WOHGameOverlay *closing=_gameMenu;_gameMenu=nil;_closingGameMenu=closing;__weak LabController *weakSelf=self;__weak WOHGameOverlay *weakClosing=closing;[closing playExitWithCompletion:^{LabController *s=weakSelf;WOHGameOverlay *view=weakClosing;if(!s||!view||s->_closingGameMenu!=view)return;s->_closingGameMenu=nil;[view removeFromSuperview];[s finishMenuDismissal];}];}
- (void)openMenu:(NSString *)heading subtitle:(NSString *)subtitle items:(NSArray *)items action:(void (^)(NSString *))action {
 if(!_state||_closingGameMenu||_importing||_rewinding||_settingsOpen||self.presentedViewController)return;
 if(!_gameMenu){[_closingGameMenu removeFromSuperview];_closingGameMenu=nil;_gameMenu=[[WOHGameOverlay alloc]initWithFrame:self.view.bounds];_gameMenu.metalScene=_scene;_gameMenu.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;[self.view addSubview:_gameMenu];[_gameMenu playEntrance];[_extraPanel setModalCovered:YES];_menuPaused=YES;[_media setSuspended:YES];[self send:@"pause" payload:@""];if(!_gameMenu)return;}
 if(![_gameMenu.heading isEqual:heading]){[_gameMenu configureOriginalArt:nil loader:nil];[_gameMenu playEntrance];}_gameMenu.heading=heading;_gameMenu.subtitle=subtitle;_gameMenu.items=items;_gameMenu.onSelect=action;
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
- (BOOL)bookmarkExists {NSURL *url=[[[Importer.destination URLByDeletingLastPathComponent] URLByAppendingPathComponent:@"savedata" isDirectory:YES] URLByAppendingPathComponent:@"bookmark.whs"];NSDictionary *attrs=[NSFileManager.defaultManager attributesOfItemAtPath:url.path error:nil];return [attrs[NSFileType] isEqual:NSFileTypeRegular]&&[attrs[NSFileSize] unsignedLongLongValue]>0;}
- (void)showBookmarkConfirm {if(![_state[@"canSave"] boolValue])return;__weak LabController *weakSelf=self;[self openMenu:@"添加书签" subtitle:[self bookmarkExists]?@"替换独立书签，不影响普通存档":@"保存当前剧情位置，不占用普通存档槽" items:@[WOHMenuItem(@"yes",@"添加书签",CGRectMake(510,390,900,120),YES),WOHMenuItem(@"no",@"取消",CGRectMake(510,560,900,120),YES)] action:^(NSString *key){LabController *s=weakSelf;if(!s)return;if([key isEqual:@"yes"]){[s send:@"bookmarkSave" payload:@""];BOOL ok=[s->_state[@"notice"] isEqual:@"Saved"];[s dismissGameMenu];if(!ok){s->_output.text=s->_state[@"notice"]?:@"书签保存失败";s->_output.hidden=NO;}}else if([s->_state[@"scene"] isEqual:@"play"])[s showGameMenu];else [s dismissGameMenu];}];}
- (void)showLauncherTools {
 if(!_state||_gameMenu||_settingsOpen||_rewinding||self.presentedViewController)return;
 BOOL title=[_state[@"scene"] isEqual:@"title"],play=[_state[@"scene"] isEqual:@"play"],movie=[_state[@"movie"] isKindOfClass:NSDictionary.class];
 NSArray *keys=title?@[@"start",@"load",@"extra",@"settings",@"language",@"font",@"diagnostic",@"close"]:@[@"save",@"load",@"history",@"auto",@"skip",@"hide",@"settings",@"font",@"title",@"diagnostic",@"close"];
 NSDictionary *names=@{@"diagnostic":@"复制诊断",@"start":@"开始游戏",@"load":@"读取存档",@"extra":@"鉴赏",@"settings":@"系统设置",@"language":@"游戏语言",@"font":@"导入字体",@"close":@"返回",@"save":@"保存进度",@"history":@"剧情回顾",@"auto":[_state[@"automatic"] boolValue]?@"自动播放 · 开":@"自动播放 · 关",@"skip":movie?@"跳过视频":([_state[@"skipping"] boolValue]?@"快进 · 开":@"快进 · 关"),@"hide":@"隐藏／显示文字",@"title":@"返回标题"};
 NSMutableArray *items=[NSMutableArray new];for(NSUInteger i=0;i<keys.count;++i){NSString *k=keys[i];BOOL enabled=![k isEqual:@"save"]||[_state[@"canSave"] boolValue];if([@[@"history",@"auto",@"hide"] containsObject:k])enabled=play&&!movie;if(movie&&[k isEqual:@"settings"])enabled=NO;[items addObject:WOHMenuItem(k,names[k],CGRectMake(270+(i%2)*720,238+(i/2)*125,660,98),enabled)];}
 __weak LabController *weakSelf=self;[self openMenu:@"魔法使之夜" subtitle:@"运行器工具 · 双指轻点返回" items:items action:^(NSString *key){LabController *s=weakSelf;if(!s)return;if([key isEqual:@"language"]){[s showLanguageMenu];return;}if([key isEqual:@"load"]||[key isEqual:@"save"]){[s showSlotPicker:[key isEqual:@"save"]];return;}if([key isEqual:@"extra"]){[s showExtraMenu];return;}if([key isEqual:@"font"]){[s pickFont];return;}if([key isEqual:@"close"]){[s dismissGameMenuAnimated];return;}[s dismissGameMenu];if([key isEqual:@"diagnostic"]){NSUserDefaults *d=NSUserDefaults.standardUserDefaults;UIPasteboard.generalPasteboard.string=[NSString stringWithFormat:@"Runtime: %@\nRender: %@\nImport: %@",[d stringForKey:@"woh.lastRuntimeDiagnostic"]?:@"",[d stringForKey:@"woh.lastRenderDiagnostic"]?:@"",[d stringForKey:@"woh.lastImportDiagnostic"]?:@""];return;}if([key isEqual:@"start"])[s start];else if([key isEqual:@"history"])[s toggleHistory];else if([key isEqual:@"auto"])[s toggleAuto];else if([key isEqual:@"skip"]){if(movie)[s send:@"movieSkip" payload:[s->_state[@"movie"][@"id"] description]?:@""];else [s toggleSkip];}else if([key isEqual:@"hide"])[s hideText];else if([key isEqual:@"settings"])[s showSettings];else if([key isEqual:@"title"])[s returnTitle];}];
}
- (void)showLanguageMenu {NSArray *names=@[@"简体中文",@"繁體中文",@"日本語",@"English"];NSMutableArray *items=[NSMutableArray new];for(NSUInteger i=0;i<names.count;i++)[items addObject:WOHMenuItem([@(i) stringValue],names[i],CGRectMake(340,250+i*143,1240,105),YES)];[items addObject:WOHMenuItem(@"back",@"返回",CGRectMake(760,870,400,95),YES)];__weak LabController *weakSelf=self;[self openMenu:@"游戏语言" subtitle:@"LANGUAGE" items:items action:^(NSString *key){LabController *s=weakSelf;if(!s)return;[s dismissGameMenu];if([key isEqual:@"back"])return;s->_language.selectedSegmentIndex=key.integerValue;[s changeLanguage];}];}
- (void)pickFont {if(self.presentedViewController||_importing||_rewinding)return;_fontLanguage=[_state[@"language"] isKindOfClass:NSString.class]?_state[@"language"]:self.language;NSMutableArray *types=[NSMutableArray new];for(NSString *ext in @[@"ttf",@"otf",@"ttc"]){UTType *t=[UTType typeWithFilenameExtension:ext];if(t)[types addObject:t];}if(!types.count)[types addObject:UTTypeData];UIDocumentPickerViewController *p=[[UIDocumentPickerViewController alloc]initForOpeningContentTypes:types asCopy:YES];p.delegate=self;_fontPicking=YES;[self presentViewController:p animated:YES completion:nil];}
- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller {_fontPicking=NO;_fontLanguage=nil;}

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
 _textChoices=[choice[@"items"] isKindOfClass:NSArray.class]?choice[@"items"]:@[];_choicePanel.heading=@"请选择";_choicePanel.subtitle=@"";[_choicePanel configureOriginalArt:@"choice" loader:[self originalArtLoader]];[self showTextChoicePage:0];[_choicePanel playEntrance];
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
- (void)saveSelectedSlot:(NSString *)key {
 NSInteger slot=key.integerValue;if(slot<1||slot>woh_ios::saveSlotCount||![_state[@"canSave"] boolValue])return;
 // Capture before the save command can change Runtime state. A failed save never replaces its previous thumbnail.
 UIImage *thumb=[_state[@"scene"] isEqual:@"play"]?[_scene saveThumbnail]:nil;
 [self send:@"save" payload:key];
 if(![_state[@"notice"] isEqual:@"Saved"]){NSString *message=[_state[@"notice"] isKindOfClass:NSString.class]?_state[@"notice"]:@"";if(!message.length)message=@"无法保存当前进度。";UIAlertController *a=[UIAlertController alertControllerWithTitle:@"保存失败" message:message preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:nil]];if(!self.presentedViewController)[self presentViewController:a animated:YES completion:nil];return;}
 NSURL *imageURL=[self saveFile:slot extension:@"ios-preview.jpg"];
 [NSFileManager.defaultManager removeItemAtURL:imageURL error:nil];
 NSData *jpg=thumb?UIImageJPEGRepresentation(thumb,.82):nil;
 if(jpg.length&&jpg.length<1024*1024)[jpg writeToURL:imageURL options:NSDataWritingAtomic error:nil];
}
- (void)showSlotPicker:(BOOL)saving {[self showSlotPage:0 saving:saving];}
- (void)showSlotPage:(NSInteger)page saving:(BOOL)saving {
 if(!_state||(saving&&![_state[@"canSave"] boolValue])||page<0||page>=woh_ios::savePageCount)return;
 NSMutableArray *items=[NSMutableArray new];NSFileManager *fm=NSFileManager.defaultManager;
 NSDateFormatter *formatter=[NSDateFormatter new];formatter.dateStyle=NSDateFormatterMediumStyle;formatter.timeStyle=NSDateFormatterShortStyle;
 for(int i=0;i<woh_ios::savePageSize;++i){int slot=woh_ios::saveSlotAt((int)page,i);auto r=woh_ios::saveCardRect(i);NSURL *url=[self saveFile:slot extension:@"whs"];NSDictionary *attrs=[fm attributesOfItemAtPath:url.path error:nil];BOOL exists=[attrs[NSFileType] isEqual:NSFileTypeRegular]&&[attrs[NSFileSize] unsignedLongLongValue]>0;NSDate *stamp=exists?attrs[NSFileModificationDate]:nil;
 NSMutableDictionary *item=[WOHMenuItem([@(slot) stringValue],[NSString stringWithFormat:@"%02d  ·  %@",slot,exists?@"存档":@"空白"],CGRectMake(r.x,r.y,r.w,r.h),saving||exists) mutableCopy];item[@"slot"]=@YES;item[@"empty"]=@(!exists);if(stamp)item[@"date"]=[formatter stringFromDate:stamp];
 if(exists&&stamp){NSURL *preview=[self saveFile:slot extension:@"ios-preview.jpg"];NSDictionary *pa=[fm attributesOfItemAtPath:preview.path error:nil];NSDate *pd=pa[NSFileModificationDate];if([pa[NSFileType] isEqual:NSFileTypeRegular]&&[pa[NSFileSize] unsignedLongLongValue]<=1024*1024&&pd&&[pd compare:stamp]!=NSOrderedAscending){UIImage *image=[UIImage imageWithContentsOfFile:preview.path];if(image&&image.size.width==320&&image.size.height==180)item[@"thumbnail"]=image;}}
 [items addObject:item];}
 [items addObject:WOHMenuItem(@"prev",@"‹",CGRectMake(300,900,84,84),page>0)];
 for(int j=0;j<woh_ios::savePageCount;++j){NSMutableDictionary *item=[WOHMenuItem([NSString stringWithFormat:@"page%d",j],[NSString stringWithFormat:@"%d",j+1],CGRectMake(440+j*128,906,80,72),YES) mutableCopy];item[@"page"]=@(j);item[@"current"]=@(j==page);[items addObject:item];}
 [items addObject:WOHMenuItem(@"next",@"›",CGRectMake(1010,900,84,84),page+1<woh_ios::savePageCount)];
 if(!saving)[items addObject:WOHMenuItem(@"bookmarkLoad",@"书签",CGRectMake(1120,900,245,84),[self bookmarkExists])];
 [items addObject:WOHMenuItem(@"back",@"返回",CGRectMake(1400,900,280,84),YES)];
 __weak LabController *weakSelf=self;
 [self openMenu:saving?@"保存进度":@"读取进度" subtitle:[NSString stringWithFormat:@"%ld / %d",(long)page+1,woh_ios::savePageCount] items:items action:^(NSString *key){LabController *s=weakSelf;if(!s)return;if([key isEqual:@"bookmarkLoad"]){[s dismissGameMenu];[s send:@"bookmarkLoad" payload:@""];return;}if([key hasPrefix:@"page"]){[s showSlotPage:[[key substringFromIndex:4] integerValue] saving:saving];return;}if([key isEqual:@"prev"]||[key isEqual:@"next"]){[s showSlotPage:page+([key isEqual:@"next"]?1:-1) saving:saving];return;}if([key isEqual:@"back"]){if([s->_state[@"scene"] isEqual:@"play"])[s showGameMenu];else [s dismissGameMenuAnimated];return;}if(saving){[s openMenu:@"保存确认" subtitle:[NSString stringWithFormat:@"存档槽 %@",key] items:@[WOHMenuItem(@"yes",@"确认保存／覆盖",CGRectMake(350,420,1220,130),YES),WOHMenuItem(@"no",@"取消",CGRectMake(350,610,1220,130),YES)] action:^(NSString *answer){LabController *t=weakSelf;if(!t)return;if([answer isEqual:@"yes"]){[t saveSelectedSlot:key];[t dismissGameMenu];}else [t showSlotPage:page saving:YES];}];}else{[s dismissGameMenu];[s send:@"load" payload:key];}}];
 [_gameMenu configureOriginalArt:saving?@"save":@"load" loader:[self originalArtLoader]];
}
- (void)toggleHistory {
    if([_state[@"scene"] isEqual:@"history"]){if(_historyRevision.length&&_historyView.userInteractionEnabled){_historyView.userInteractionEnabled=NO;__weak LabController *weakSelf=self;[_historyBackdrop playExitWithCompletion:^{LabController *s=weakSelf;if(!s)return;s->_historyView.userInteractionEnabled=YES;if([s->_state[@"scene"] isEqual:@"history"]&&s->_historyRevision.length)[s send:@"historyClose" payload:s->_historyRevision];}];}}
    else if([_state[@"scene"] isEqual:@"play"])[self send:@"history" payload:@""];
}
- (void)updateHistory:(NSDictionary *)state {
    BOOL active=[state[@"scene"] isEqual:@"history"];
    _historyButton.enabled=active||[state[@"scene"] isEqual:@"play"];
    [_historyButton setTitle:(active?@"关闭历史":@"历史") forState:UIControlStateNormal];_historyBackdrop.hidden=!active;_historyView.hidden=!active;
    if(!active){_historyView.userInteractionEnabled=YES;_historyBackdrop.historyViewport=nil;[_historyView setGPUComposited:NO];if(_historyArtLanguage){[_historyBackdrop configureOriginalArt:nil loader:nil];_historyArtLanguage=nil;}_historyRevision=nil;_historyReplayPair=nil;_historyActions=nil;_historyLayout.groupRanges=nil;_historyLayout.groupFrame=nil;return;}
    if(![_historyArtLanguage isEqual:self.language]){_historyArtLanguage=[self.language copy];[_historyBackdrop configureOriginalArt:@"history" loader:[self originalArtLoader]];[_historyBackdrop playEntrance];_historyVoiceIcon=nil;_historyVoiceActiveIcon=nil;_historyLayout.groupFrame=nil;
      NSString *lang=[self.language copy];__weak LabController *weakSelf=self;WOHOriginalArtLoader artLoader=[self originalArtLoader];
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
    NSDictionary *normal=@{NSFontAttributeName:[UIFont systemFontOfSize:17],NSForegroundColorAttributeName:UIColor.whiteColor};
    if(pair.length){NSString *key=@"woh-history://stop";_historyActions[key]=pair;[text appendAttributedString:[[NSAttributedString alloc]initWithString:@"■ 停止语音重播\n\n" attributes:@{NSLinkAttributeName:[NSURL URLWithString:key],NSFontAttributeName:[UIFont boldSystemFontOfSize:16]}]];}
    for(const auto& group:groups){
      NSUInteger groupStart=text.length;
      for(size_t i=group.offset;i<group.offset+group.count;++i){id raw=history[i];NSString *t=[raw isKindOfClass:NSDictionary.class]?raw[@"text"]:raw;if(![t isKindOfClass:NSString.class])continue;
        BOOL italic=[raw isKindOfClass:NSDictionary.class]&&[raw[@"initialItalic"] boolValue];
        [text appendAttributedString:WOHHistoryText(t,state[@"language"],italic)];[text appendAttributedString:[[NSAttributedString alloc]initWithString:@"\n" attributes:normal]];
      }
      auto native=woh_ios::historyPayload(revision.UTF8String,group);NSString *payload=[NSString stringWithUTF8String:native.c_str()];
      BOOL playing=NO;for(id clip in ([replay[@"clips"] isKindOfClass:NSArray.class]?replay[@"clips"]:@[])){if(![clip isKindOfClass:NSDictionary.class])continue;NSInteger row=[clip[@"row"] integerValue];if(row>=group.start&&row<group.start+(NSInteger)group.count)playing=YES;}
      if(playing&&pair.length){NSString *key=@"woh-history://stop";_historyActions[key]=pair;if(_historyVoiceActiveIcon){NSTextAttachment *attachment=[NSTextAttachment new];attachment.image=_historyVoiceActiveIcon;attachment.bounds=CGRectMake(0,-7,25,32);NSMutableAttributedString *icon=[[NSAttributedString attributedStringWithAttachment:attachment] mutableCopy];[icon addAttribute:NSLinkAttributeName value:[NSURL URLWithString:key] range:NSMakeRange(0,icon.length)];[text appendAttributedString:icon];}[text appendAttributedString:[[NSAttributedString alloc]initWithString:@"■ 停止语音   " attributes:@{NSLinkAttributeName:[NSURL URLWithString:key],NSFontAttributeName:[UIFont boldSystemFontOfSize:15]}]];}
      else if(group.playable&&payload.length){NSString *key=[NSString stringWithFormat:@"woh-history://replay/%d",group.start];_historyActions[key]=payload;if(_historyVoiceIcon){NSTextAttachment *attachment=[NSTextAttachment new];attachment.image=_historyVoiceIcon;attachment.bounds=CGRectMake(0,-7,25,32);NSMutableAttributedString *icon=[[NSAttributedString attributedStringWithAttachment:attachment] mutableCopy];[icon addAttribute:NSLinkAttributeName value:[NSURL URLWithString:key] range:NSMakeRange(0,icon.length)];[text appendAttributedString:icon];}[text appendAttributedString:[[NSAttributedString alloc]initWithString:_historyVoiceIcon?@" 重播语音   ":@"▶ 重播语音   " attributes:@{NSLinkAttributeName:[NSURL URLWithString:key],NSFontAttributeName:[UIFont boldSystemFontOfSize:15]}]];}
      if(group.rewindable&&payload.length){NSString *key=[NSString stringWithFormat:@"woh-history://rewind/%d",group.start];_historyActions[key]=payload;[text appendAttributedString:[[NSAttributedString alloc]initWithString:@"回到此处" attributes:@{NSLinkAttributeName:[NSURL URLWithString:key],NSFontAttributeName:[UIFont boldSystemFontOfSize:15]}]];}
      [text appendAttributedString:[[NSAttributedString alloc]initWithString:@"\n\n" attributes:normal]];
      [groupRanges addObject:[NSValue valueWithRange:NSMakeRange(groupStart,text.length-groupStart-1)]];
    }
    if(!text.length)[text appendAttributedString:[[NSAttributedString alloc]initWithString:@"暂无历史记录" attributes:normal]];
    _historyLayout.groupRanges=nil;_historyView.attributedText=text;_historyLayout.groupRanges=groupRanges;[_historyLayout invalidateDisplayForCharacterRange:NSMakeRange(0,text.length)];[_historyView refreshInk];[_historyView layoutIfNeeded];if(newRevision&&text.length)[_historyView scrollRangeToVisible:NSMakeRange(text.length-1,1)];else [_historyView setContentOffset:oldOffset animated:NO];
}
- (void)handleHistoryURL:(NSURL *)URL {
    if(_rewinding||![_state[@"scene"] isEqual:@"history"])return;
    NSString *payload=_historyActions[URL.absoluteString];if(!payload.length||![URL.scheme isEqual:@"woh-history"])return;
    if([URL.host isEqual:@"replay"])[self send:@"historyReplay" payload:payload];
    else if([URL.host isEqual:@"stop"])[self send:@"historyReplayStop" payload:payload];
    else if([URL.host isEqual:@"rewind"]){
        UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"回到这段剧情？" message:@"将尝试从原始剧情重建状态；无法重建时会保留当前进度。建议先存档。" preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        [alert addAction:[UIAlertAction actionWithTitle:@"回到此处" style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *a){if([self->_historyActions[URL.absoluteString] isEqual:payload])[self rewindHistory:payload];}]];[self presentViewController:alert animated:YES completion:nil];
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
- (void)showExtraMenu {if(![_state[@"scene"] isEqual:@"title"]||_rewinding||self.presentedViewController)return;NSArray *labels=@[@"书库 · 剧情章节",@"CG 鉴赏",@"音乐鉴赏",@"返回"],*keys=@[@"archiveOpen",@"galleryOpen",@"musicOpen",@"back"];NSMutableArray *items=[NSMutableArray new];for(NSUInteger i=0;i<keys.count;i++){NSMutableDictionary *item=[WOHMenuItem(keys[i],labels[i],CGRectMake(1200,235+i*115,612,106),YES) mutableCopy];item[@"extraRow"]=@(i);[items addObject:item];}__weak LabController *weakSelf=self;[self openMenu:@"鉴赏" subtitle:@"EXTRA" items:items action:^(NSString *key){LabController *s=weakSelf;if(!s)return;[s dismissGameMenu];if(![key isEqual:@"back"])[s send:key payload:@""];}];[_gameMenu configureOriginalArt:@"extra" loader:[self originalArtLoader]];}
- (void)applySettings {
 [_media setVolumeSettings:_settings];if(_state){[self send:@"textSpeed" payload:[_settings[@"textSpeed"] stringValue]];if(_state)[self send:@"autoDelay" payload:[_settings[@"autoDelay"] stringValue]];}
}
- (void)showSettings {
 if(_settingsOpen||_closingGameMenu||_rewinding||_importing||self.presentedViewController)return;
 if([_state[@"waiting"] isEqual:@"transitionReady"]||[_state[@"movie"] isKindOfClass:NSDictionary.class])return;
 _settingsOpen=YES;BOOL alreadyPaused=_menuPaused;_gameMenu.hidden=YES;[_media setSuspended:YES];if(_state&&!alreadyPaused)[self send:@"pause" payload:@""];
 WOHSettingsPanel *panel=[[WOHSettingsPanel alloc]initWithValues:_settings];__weak LabController *weakSelf=self;
 panel.originalArtLoader=[self originalArtLoader];
 panel.onFinish=^(NSDictionary *values){LabController *s=weakSelf;if(!s)return;if(values){s->_settings=[values copy];WOHSaveSettings(values);[s applySettings];}s->_settingsOpen=NO;if(s->_gameMenu){s->_gameMenu.hidden=NO;[s->_gameMenu setNeedsDisplay];}[s->_media setSuspended:woh_ios::gamePaused(s->_suspended,s->_menuPaused,s->_settingsOpen,s->_rewinding)];if(s->_state&&!woh_ios::gamePaused(s->_suspended,s->_menuPaused,s->_settingsOpen,s->_rewinding))[s send:@"resume" payload:@""];s->_nextTick=0;};
 if(_state){[_closingGameMenu removeFromSuperview];_closingGameMenu=nil;panel.metalScene=_scene;[self addChildViewController:panel];panel.view.frame=self.view.bounds;panel.view.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;[self.view addSubview:panel.view];[panel didMoveToParentViewController:self];}
 else [self presentViewController:panel animated:YES completion:nil];
}
- (void)changeLanguage {[NSUserDefaults.standardUserDefaults setInteger:_language.selectedSegmentIndex forKey:@"woh.uiLanguage"];if(_state)[self send:@"language" payload:self.language];}
- (void)saveSlot {if([_state[@"canSave"] boolValue])[self showSlotPicker:YES];}
- (void)loadSlot {[self showSlotPicker:NO];}
- (void)toggleAuto {[self send:@"auto" payload:@""];}
- (void)toggleSkip {[self send:@"skip" payload:([_state[@"skipping"] boolValue]?@"0":@"1")];}
- (void)hideText {[self send:@"hide" payload:@""];}
- (void)returnTitle {__weak LabController *weakSelf=self;[self openMenu:@"返回标题画面？" subtitle:@"尚未保存的进度可能丢失。" items:@[WOHMenuItem(@"yes",@"返回标题",CGRectMake(350,420,1220,130),YES),WOHMenuItem(@"no",@"继续游戏",CGRectMake(350,610,1220,130),YES)] action:^(NSString *key){LabController *s=weakSelf;if(!s)return;if([key isEqual:@"yes"]){[s dismissGameMenu];[s send:@"title" payload:@""];}else if([s->_state[@"scene"] isEqual:@"play"])[s showGameMenu];else [s dismissGameMenuAnimated];}];}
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
    NSURL *source=urls.firstObject;if(_fontPicking){_fontPicking=NO;NSString *language=_fontLanguage?:self.language;_fontLanguage=nil;if(!source)return;NSError *error=nil;BOOL ok=WOHImportFont(source,language,&error);if(ok){[_scene refreshFont];_historyRevision=nil;if(_state)[self updateHistory:_state];}void (^report)(void)=^{UIAlertController *a=[UIAlertController alertControllerWithTitle:ok?@"字体已应用":@"字体导入失败" message:ok?@"此字体将用于当前语言，重启后保留。":error.localizedDescription preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:nil]];if(!self.presentedViewController)[self presentViewController:a animated:YES completion:nil];};if(self.presentedViewController==controller&&!controller.isBeingDismissed)[controller dismissViewControllerAnimated:YES completion:report];else if(controller.transitionCoordinator){if(![controller.transitionCoordinator animateAlongsideTransition:nil completion:^(__unused id<UIViewControllerTransitionCoordinatorContext> context){report();}])report();}else report();return;}if(!source||_importing)return;_importing=YES;NSString *lang=self.language;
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
    if(!state){[_pcChoice clearChoice];_choicePanel.hidden=YES;_state=nil;[_gameMenu removeFromSuperview];[_closingGameMenu removeFromSuperview];_closingGameMenu=nil;_gameMenu=nil;_menuPaused=NO;_chrome.hidden=NO;[_extraPanel setModalCovered:NO];[_extraPanel update:nil];_extraButton.enabled=NO;[self updateHistory:nil];_choiceOverlay.hidden=YES;_choiceRevision=nil;[_runtime close];[_media close];_stage.hidden=YES;_output.text=error.localizedDescription?:@"No runtime snapshot";_output.hidden=NO;return;}
    if(_state&& ![_state[@"scene"] isEqual:state[@"scene"]]){[_extraPanel setModalCovered:_gameMenu!=nil||_closingGameMenu!=nil];}
    _state=state;_chrome.hidden=YES;[_scene showState:state];[_media update:state];[self updateChoice:state];[self updateHistory:state];[_extraPanel update:state];_extraButton.enabled=[state[@"scene"] isEqual:@"title"];_saveButton.enabled=[state[@"canSave"] boolValue];[_autoButton setTitle:([state[@"automatic"] boolValue]?@"自动✓":@"自动") forState:UIControlStateNormal];[_skipButton setTitle:([state[@"skipping"] boolValue]?@"快进✓":@"快进") forState:UIControlStateNormal];
    NSString *message=[state[@"error"] isKindOfClass:NSString.class]?state[@"error"]:@"";if(!message.length)message=[state[@"notice"] isKindOfClass:NSString.class]?state[@"notice"]:@"";
    if(message.length){NSLog(@"Mahoyo: %@",message);[NSUserDefaults.standardUserDefaults setObject:message forKey:@"woh.lastRuntimeDiagnostic"];} _output.hidden=YES;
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
- (void)tick:(CADisplayLink *)link {if(woh_ios::gamePaused(_suspended,_menuPaused,_settingsOpen,_rewinding)||!_state)return;[_media poll:link.timestamp];[_scene refreshTextCursorAtTime:link.timestamp];NSNumber *delay=_state[@"nextTickMs"];if(![delay isKindOfClass:NSNumber.class]||delay.doubleValue<=0){_nextTick=0;return;}if(link.timestamp<_nextTick)return;uint64_t ms=(uint64_t)(CACurrentMediaTime()*1000.);[_runtime waveClock:ms];[self send:@"tick" payload:[NSString stringWithFormat:@"%llu",(unsigned long long)ms]];_nextTick=link.timestamp+MAX(0.016,delay.doubleValue/1000.);}
- (void)frame:(NSDictionary *)s issue:(NSString *)issue {if(_state!=s||_suspended||_rewinding)return;if(issue.length){NSString *detail=[@"Render preview: " stringByAppendingString:issue];NSLog(@"%@",detail);[NSUserDefaults.standardUserDefaults setObject:detail forKey:@"woh.lastRenderDiagnostic"];return;}if([s[@"waiting"] isEqual:@"transitionReady"]&&[s[@"transition"] isKindOfClass:NSDictionary.class]){id ack=s[@"alphaRulePrepareAck"];id token=s[@"transition"][@"id"];if([ack isKindOfClass:NSString.class]&&[ack length])[self send:@"transitionReady" payload:ack];else if([token isKindOfClass:NSNumber.class])[self send:@"transitionReady" payload:[token stringValue]];}}
- (void)suspend {if(!_state)return;_suspended=YES;[_media setSuspended:YES];[self send:@"pause" payload:@""];}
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
