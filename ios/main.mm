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
#import <QuartzCore/QuartzCore.h>
@interface LabController : UIViewController <UIDocumentPickerDelegate,UITextViewDelegate>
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
    UIView *_choiceOverlay,*_choicePanel;
    NSString *_choiceRevision;
    NSLayoutConstraint *_choiceNarrow,*_choiceWide;
    BOOL _choiceSending;
    UIButton *_saveButton,*_autoButton,*_skipButton;
    UIView *_chrome;
    UITextView *_historyView;
    NSString *_historyRevision,*_historyReplayPair;
    NSMutableDictionary<NSString *,NSString *> *_historyActions;
    BOOL _rewinding;
    NSMutableArray<NSArray<NSString *> *> *_deferredMediaEvents;
    UIButton *_historyButton;
    ExtraPanel *_extraPanel;
    UIButton *_extraButton;
    NSDictionary<NSString *,NSNumber *> *_settings;
    BOOL _settingsOpen;
}
- (NSString *)language {return @[@"zh-Hans",@"zh-Hant",@"ja",@"en"][_language.selectedSegmentIndex];}
- (UIButton *)button:(NSString *)title action:(SEL)sel {
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];[b setTitle:title forState:UIControlStateNormal];b.titleLabel.font=[UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];[b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];b.backgroundColor=[UIColor colorWithWhite:.12 alpha:.72];b.layer.cornerRadius=6;[b addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];return b;
}
- (void)viewDidLoad {
    [super viewDidLoad];self.view.backgroundColor=UIColor.blackColor;_runtime=[RuntimeSession new];_media=[MediaSession new];_settings=WOHLoadSettings();[_media setVolumeSettings:_settings];
    UILabel *header=[UILabel new];header.text=@"魔法使之夜 · iOS 18";header.font=[UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];header.textColor=UIColor.whiteColor;
    _language=[[UISegmentedControl alloc] initWithItems:@[@"简中",@"繁中",@"日文",@"English"]];_language.selectedSegmentIndex=0;[_language addTarget:self action:@selector(changeLanguage) forControlEvents:UIControlEventValueChanged];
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
    UIStackView *row1=[[UIStackView alloc] initWithArrangedSubviews:@[import,open,start,advance,_extraButton,settings]];row1.axis=UILayoutConstraintAxisHorizontal;row1.distribution=UIStackViewDistributionFillEqually;row1.spacing=5;
    UIStackView *row2=[[UIStackView alloc] initWithArrangedSubviews:@[_saveButton,load,_autoButton,_skipButton,hide,_historyButton,title]];row2.axis=UILayoutConstraintAxisHorizontal;row2.distribution=UIStackViewDistributionFillEqually;row2.spacing=4;
    _stage=[UIView new];_stage.translatesAutoresizingMaskIntoConstraints=NO;_stage.backgroundColor=UIColor.blackColor;_stage.hidden=YES;
    _scene=[[SceneView alloc] initWithFrame:CGRectZero];_scene.translatesAutoresizingMaskIntoConstraints=NO;[_stage addSubview:_scene];
    UIView *movie=_media.movieView;movie.translatesAutoresizingMaskIntoConstraints=NO;[_stage addSubview:movie];
    _choiceOverlay=[UIView new];_choiceOverlay.translatesAutoresizingMaskIntoConstraints=NO;_choiceOverlay.backgroundColor=UIColor.clearColor;_choiceOverlay.hidden=YES;[_stage addSubview:_choiceOverlay];
    _historyView=[UITextView new];_historyView.translatesAutoresizingMaskIntoConstraints=NO;_historyView.editable=NO;_historyView.selectable=YES;_historyView.delegate=self;_historyView.linkTextAttributes=@{NSForegroundColorAttributeName:[UIColor colorWithRed:.43 green:.79 blue:1 alpha:1],NSUnderlineStyleAttributeName:@(NSUnderlineStyleSingle)};_historyView.backgroundColor=[UIColor colorWithWhite:.03 alpha:.96];_historyView.textColor=UIColor.whiteColor;_historyView.font=[UIFont systemFontOfSize:18];_historyView.textContainerInset=UIEdgeInsetsMake(16,24,16,24);_historyView.hidden=YES;[_stage addSubview:_historyView];
    for(UIView *v in @[_scene,movie,_choiceOverlay])[NSLayoutConstraint activateConstraints:@[[v.topAnchor constraintEqualToAnchor:_stage.topAnchor],[v.bottomAnchor constraintEqualToAnchor:_stage.bottomAnchor],[v.leadingAnchor constraintEqualToAnchor:_stage.leadingAnchor],[v.trailingAnchor constraintEqualToAnchor:_stage.trailingAnchor]]];
    _choicePanel=[UIView new];_choicePanel.translatesAutoresizingMaskIntoConstraints=NO;_choicePanel.backgroundColor=[UIColor colorWithWhite:.035 alpha:.94];_choicePanel.layer.cornerRadius=14;_choicePanel.layer.borderWidth=1;_choicePanel.layer.borderColor=[UIColor colorWithWhite:.8 alpha:.25].CGColor;[_choiceOverlay addSubview:_choicePanel];
    __weak LabController *weakSelf=self;
    _media.onEvent=^(NSString *type,NSString *payload){[weakSelf receiveMediaEvent:type payload:payload];};
    _scene.onAction=^(NSString *type,NSString *payload){if([type isEqual:@"action"]&&[payload isEqual:@"extra"])[weakSelf showExtraMenu];else if([type isEqual:@"action"]&&[payload isEqual:@"settings"])[weakSelf showSettings];else if([type isEqual:@"action"]&&[payload isEqual:@"load"])[weakSelf loadSlot];else [weakSelf send:type payload:payload];};
    _scene.onFrame=^(NSDictionary *state,NSString *issue){[weakSelf frame:state issue:issue];};
    _output=[UITextView new];_output.editable=NO;_output.font=[UIFont monospacedSystemFontOfSize:10 weight:UIFontWeightRegular];_output.textColor=UIColor.whiteColor;_output.backgroundColor=[UIColor colorWithWhite:0 alpha:.76];_output.layer.cornerRadius=6;_output.textContainerInset=UIEdgeInsetsMake(4,6,4,6);_output.hidden=YES;_output.translatesAutoresizingMaskIntoConstraints=NO;
    _chrome=[UIView new];_chrome.translatesAutoresizingMaskIntoConstraints=NO;_chrome.backgroundColor=[UIColor colorWithWhite:0 alpha:.58];
    UIStackView *top=[[UIStackView alloc] initWithArrangedSubviews:@[header,_language,row1,row2]];top.axis=UILayoutConstraintAxisVertical;top.spacing=4;top.translatesAutoresizingMaskIntoConstraints=NO;top.layoutMargins=UIEdgeInsetsMake(4,8,6,8);top.layoutMarginsRelativeArrangement=YES;[_chrome addSubview:top];
    [self.view addSubview:_stage];[self.view addSubview:_chrome];
    _extraPanel=[[ExtraPanel alloc]initWithScene:_scene];_extraPanel.translatesAutoresizingMaskIntoConstraints=NO;_extraPanel.onAction=^(NSString *type,NSString *payload){[weakSelf send:type payload:payload];};_extraPanel.onSave=^{[weakSelf saveSlot];};[self.view addSubview:_extraPanel];[self.view addSubview:_output];
    [NSLayoutConstraint activateConstraints:@[[_extraPanel.topAnchor constraintEqualToAnchor:_stage.topAnchor],[_extraPanel.bottomAnchor constraintEqualToAnchor:_stage.bottomAnchor],[_extraPanel.leadingAnchor constraintEqualToAnchor:_stage.leadingAnchor],[_extraPanel.trailingAnchor constraintEqualToAnchor:_stage.trailingAnchor]]];
    _choiceNarrow=[_choicePanel.widthAnchor constraintEqualToAnchor:_choiceOverlay.widthAnchor multiplier:.58];_choiceWide=[_choicePanel.widthAnchor constraintEqualToAnchor:_choiceOverlay.widthAnchor multiplier:.92];_choiceNarrow.active=YES;
    UILayoutGuide *safe=self.view.safeAreaLayoutGuide;[NSLayoutConstraint activateConstraints:@[[ _stage.topAnchor constraintEqualToAnchor:safe.topAnchor],[ _stage.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],[ _stage.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],[ _stage.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],[_chrome.topAnchor constraintEqualToAnchor:safe.topAnchor constant:2],[_chrome.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:4],[_chrome.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-4],[top.topAnchor constraintEqualToAnchor:_chrome.topAnchor],[top.bottomAnchor constraintEqualToAnchor:_chrome.bottomAnchor],[top.leadingAnchor constraintEqualToAnchor:_chrome.leadingAnchor],[top.trailingAnchor constraintEqualToAnchor:_chrome.trailingAnchor],[_output.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:8],[_output.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-8],[_output.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-4],[_output.heightAnchor constraintEqualToConstant:72],[_choicePanel.centerXAnchor constraintEqualToAnchor:_choiceOverlay.centerXAnchor],[_choicePanel.centerYAnchor constraintEqualToAnchor:_choiceOverlay.centerYAnchor],[_choicePanel.heightAnchor constraintEqualToAnchor:_choiceOverlay.heightAnchor multiplier:.83],[_historyView.topAnchor constraintEqualToAnchor:_chrome.bottomAnchor constant:4],[_historyView.bottomAnchor constraintEqualToAnchor:_stage.bottomAnchor],[_historyView.leadingAnchor constraintEqualToAnchor:_stage.leadingAnchor],[_historyView.trailingAnchor constraintEqualToAnchor:_stage.trailingAnchor]]];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if(_firstAppearance)return;_firstAppearance=YES;
    if([NSFileManager.defaultManager fileExistsAtPath:Importer.destination.path]){[self openRuntime];return;}
    _output.text=@"尚未导入游戏资源。点击「导入」选择含 WoH.exe 和 52 个 HFA 的完整 Steam 1.1 游戏目录（也支持旧准备包）。";
    _output.hidden=NO;
}
- (void)showStartupError:(NSString *)title error:(NSError *)error {
    NSString *reason=error.localizedDescription?:@"未知错误";
    NSString *detail=[NSString stringWithFormat:@"%@\n\n诊断：%@ (%ld) · v%@",reason,error.domain?:@"Mahoyo",(long)error.code,[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"]?:@"0.14.1"];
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
    if(!choice){_choiceOverlay.hidden=YES;_choiceRevision=nil;_choiceSending=NO;for(UIView *v in _choicePanel.subviews)[v removeFromSuperview];return;}
    NSString *revision=[choice[@"revision"] isKindOfClass:NSString.class]?choice[@"revision"]:@"";if(!revision.length){_output.text=@"Choice UI: missing revision";return;}
    if([revision isEqualToString:_choiceRevision])return;_choiceRevision=[revision copy];_choiceSending=NO;_choiceOverlay.hidden=NO;
    BOOL picture=[choice[@"profile"] isEqual:@"wik164"];_choiceNarrow.active=NO;_choiceWide.active=NO;if(picture)_choiceWide.active=YES;else _choiceNarrow.active=YES;
    for(UIView *v in _choicePanel.subviews)[v removeFromSuperview];
    UILabel *heading=[UILabel new];heading.translatesAutoresizingMaskIntoConstraints=NO;heading.text=@"请选择";heading.textColor=UIColor.whiteColor;heading.font=[UIFont boldSystemFontOfSize:18];heading.textAlignment=NSTextAlignmentCenter;
    UIScrollView *scroll=[UIScrollView new];scroll.translatesAutoresizingMaskIntoConstraints=NO;scroll.showsVerticalScrollIndicator=YES;
    UIStackView *rows=[UIStackView new];rows.axis=UILayoutConstraintAxisVertical;rows.spacing=7;rows.translatesAutoresizingMaskIntoConstraints=NO;
    NSArray *items=[choice[@"items"] isKindOfClass:NSArray.class]?choice[@"items"]:@[];
    if(picture&&items.count==14){
      // Android mobile frontend uses a responsive image grid (not the original PC coordinates).
      NSInteger columns=woh_ios::wikColumns(UI_USER_INTERFACE_IDIOM()==UIUserInterfaceIdiomPad);
      UIStackView *row=nil;NSString *expected=[revision copy];NSString *language=[state[@"language"] isKindOfClass:NSString.class]?state[@"language"]:@"ja";
      __weak LabController *weakSelf=self;
      for(NSUInteger i=0;i<items.count;++i){NSDictionary *item=items[i];
        if(i%columns==0){row=[UIStackView new];row.axis=UILayoutConstraintAxisHorizontal;row.spacing=7;row.distribution=UIStackViewDistributionFillEqually;[rows addArrangedSubview:row];[row.heightAnchor constraintEqualToConstant:(UI_USER_INTERFACE_IDIOM()==UIUserInterfaceIdiomPad?230:155)].active=YES;}
        UIButton *b=[UIButton buttonWithType:UIButtonTypeCustom];b.tag=[item[@"ordinal"] integerValue];BOOL allowed=[item[@"enabled"] boolValue];b.enabled=NO;b.accessibilityLabel=[NSString stringWithFormat:@"选项 %ld",(long)b.tag+1];b.backgroundColor=[UIColor colorWithRed:.12 green:.18 blue:.29 alpha:1];b.layer.cornerRadius=7;b.clipsToBounds=YES;b.imageView.contentMode=UIViewContentModeScaleAspectFit;b.adjustsImageWhenHighlighted=NO;b.contentHorizontalAlignment=UIControlContentHorizontalAlignmentFill;b.contentVerticalAlignment=UIControlContentVerticalAlignmentFill;
        [b setTitle:@"加载中…" forState:UIControlStateNormal];[b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];b.titleLabel.font=[UIFont systemFontOfSize:12];[b addTarget:self action:@selector(selectChoice:) forControlEvents:UIControlEventTouchUpInside];[row addArrangedSubview:b];
        NSString *mono=[item[@"image"] isKindOfClass:NSString.class]?item[@"image"]:@"";NSString *color=[item[@"colorImage"] isKindOfClass:NSString.class]?item[@"colorImage"]:@"";
        [_scene loadChoiceImage:mono language:language completion:^(UIImage *image){LabController *s=weakSelf;if(!s||![s->_choiceRevision isEqual:expected])return;
          if(image){[b setTitle:nil forState:UIControlStateNormal];[b setImage:image forState:UIControlStateNormal];b.enabled=allowed;
            [s->_scene loadChoiceImage:color language:language completion:^(UIImage *colored){LabController *owner=weakSelf;if(owner&&[owner->_choiceRevision isEqual:expected]&&colored)[b setImage:colored forState:UIControlStateHighlighted];}];
          }else{[b setTitle:@"图片缺失" forState:UIControlStateNormal];b.enabled=NO; s->_output.text=@"WIK 选项图片缺失，请检查 HFA 游戏资源";s->_output.hidden=NO;}
        }];
      }
      for(int i=0;i<woh_ios::wikPadding((int)items.count,(int)columns);++i)[row addArrangedSubview:[UIView new]];
    }else for(NSDictionary *item in items){if(![item isKindOfClass:NSDictionary.class])continue;NSInteger ordinal=[item[@"ordinal"] integerValue];NSString *label=[item[@"label"] isKindOfClass:NSString.class]?item[@"label"]:@"";label=[label stringByReplacingOccurrencesOfString:@"<([^<>|]+)\\|[^<>]+>" withString:@"$1" options:NSRegularExpressionSearch range:NSMakeRange(0,label.length)];label=[label stringByReplacingOccurrencesOfString:@"@(?:o|i|r|z|a[12]|c[0-9])" withString:@"" options:NSRegularExpressionSearch range:NSMakeRange(0,label.length)];if(!label.length)label=[NSString stringWithFormat:@"选项 %ld",(long)ordinal+1];
        UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];b.tag=(NSInteger)ordinal;b.enabled=[item[@"enabled"] boolValue];b.titleLabel.numberOfLines=2;b.titleLabel.font=[UIFont systemFontOfSize:16 weight:UIFontWeightMedium];[b setTitle:label forState:UIControlStateNormal];[b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];[b setTitleColor:UIColor.grayColor forState:UIControlStateDisabled];b.backgroundColor=[UIColor colorWithRed:.13 green:.22 blue:.34 alpha:.98];b.layer.cornerRadius=8;b.contentEdgeInsets=UIEdgeInsetsMake(9,12,9,12);[b.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;[b addTarget:self action:@selector(selectChoice:) forControlEvents:UIControlEventTouchUpInside];[rows addArrangedSubview:b];
    }
    [_choicePanel addSubview:heading];[_choicePanel addSubview:scroll];[scroll addSubview:rows];
    [NSLayoutConstraint activateConstraints:@[[heading.topAnchor constraintEqualToAnchor:_choicePanel.topAnchor constant:12],[heading.leadingAnchor constraintEqualToAnchor:_choicePanel.leadingAnchor constant:12],[heading.trailingAnchor constraintEqualToAnchor:_choicePanel.trailingAnchor constant:-12],[scroll.topAnchor constraintEqualToAnchor:heading.bottomAnchor constant:10],[scroll.leadingAnchor constraintEqualToAnchor:_choicePanel.leadingAnchor constant:12],[scroll.trailingAnchor constraintEqualToAnchor:_choicePanel.trailingAnchor constant:-12],[scroll.bottomAnchor constraintEqualToAnchor:_choicePanel.bottomAnchor constant:-12],[rows.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor],[rows.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor],[rows.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor],[rows.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor],[rows.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor]]];
    if(items.count==0)_output.text=@"Choice UI: empty options";
}
- (void)selectChoice:(UIButton *)sender {if(!_choiceRevision.length||!sender.enabled||_choiceSending)return;_choiceSending=YES;NSString *revision=[_choiceRevision copy];NSString *payload=[NSString stringWithFormat:@"%@ %ld",revision,(long)sender.tag];[self send:@"choiceSelect" payload:payload];if([_choiceRevision isEqual:revision])_choiceSending=NO;}
- (void)showSlotPicker:(BOOL)saving {
    if(!_state)return;UIAlertController *alert=[UIAlertController alertControllerWithTitle:(saving?@"保存进度":@"读取存档") message:@"选择 1–12 号存档槽位" preferredStyle:UIAlertControllerStyleActionSheet];
    for(NSInteger slot=1;slot<=12;++slot){NSString *title=[NSString stringWithFormat:@"Slot %ld",(long)slot];[alert addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a){[self send:(saving?@"save":@"load") payload:[NSString stringWithFormat:@"%ld",(long)slot]];}]];}
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];if(alert.popoverPresentationController){alert.popoverPresentationController.sourceView=self.view;alert.popoverPresentationController.sourceRect=CGRectMake(CGRectGetMidX(self.view.bounds),CGRectGetMidY(self.view.bounds),1,1);}[self presentViewController:alert animated:YES completion:nil];
}
- (void)toggleHistory {
    if([_state[@"scene"] isEqual:@"history"]){if(_historyRevision.length)[self send:@"historyClose" payload:_historyRevision];}
    else if([_state[@"scene"] isEqual:@"play"])[self send:@"history" payload:@""];
}
- (void)updateHistory:(NSDictionary *)state {
    BOOL active=[state[@"scene"] isEqual:@"history"];
    _historyButton.enabled=active||[state[@"scene"] isEqual:@"play"];
    [_historyButton setTitle:(active?@"关闭历史":@"历史") forState:UIControlStateNormal];_historyView.hidden=!active;
    if(!active){_historyRevision=nil;_historyReplayPair=nil;_historyActions=nil;return;}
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
    auto groups=woh_ios::historyGroups(metadata,woh_ios::historyToken(revision.UTF8String));NSMutableAttributedString *text=[NSMutableAttributedString new];
    NSDictionary *normal=@{NSFontAttributeName:[UIFont systemFontOfSize:17],NSForegroundColorAttributeName:UIColor.whiteColor};
    if(pair.length){NSString *key=@"woh-history://stop";_historyActions[key]=pair;[text appendAttributedString:[[NSAttributedString alloc]initWithString:@"■ 停止语音重播\n\n" attributes:@{NSLinkAttributeName:[NSURL URLWithString:key],NSFontAttributeName:[UIFont boldSystemFontOfSize:16]}]];}
    for(const auto& group:groups){
      for(size_t i=group.offset;i<group.offset+group.count;++i){id raw=history[i];NSString *t=[raw isKindOfClass:NSDictionary.class]?raw[@"text"]:raw;if(![t isKindOfClass:NSString.class])continue;
        BOOL italic=[raw isKindOfClass:NSDictionary.class]&&[raw[@"initialItalic"] boolValue];
        [text appendAttributedString:WOHHistoryText(t,state[@"language"],italic)];[text appendAttributedString:[[NSAttributedString alloc]initWithString:@"\n" attributes:normal]];
      }
      auto native=woh_ios::historyPayload(revision.UTF8String,group);NSString *payload=[NSString stringWithUTF8String:native.c_str()];
      BOOL playing=NO;for(id clip in ([replay[@"clips"] isKindOfClass:NSArray.class]?replay[@"clips"]:@[])){if(![clip isKindOfClass:NSDictionary.class])continue;NSInteger row=[clip[@"row"] integerValue];if(row>=group.start&&row<group.start+(NSInteger)group.count)playing=YES;}
      if(playing&&pair.length){NSString *key=@"woh-history://stop";_historyActions[key]=pair;[text appendAttributedString:[[NSAttributedString alloc]initWithString:@"■ 停止语音   " attributes:@{NSLinkAttributeName:[NSURL URLWithString:key],NSFontAttributeName:[UIFont boldSystemFontOfSize:15]}]];}
      else if(group.playable&&payload.length){NSString *key=[NSString stringWithFormat:@"woh-history://replay/%d",group.start];_historyActions[key]=payload;[text appendAttributedString:[[NSAttributedString alloc]initWithString:@"▶ 重播语音   " attributes:@{NSLinkAttributeName:[NSURL URLWithString:key],NSFontAttributeName:[UIFont boldSystemFontOfSize:15]}]];}
      if(group.rewindable&&payload.length){NSString *key=[NSString stringWithFormat:@"woh-history://rewind/%d",group.start];_historyActions[key]=payload;[text appendAttributedString:[[NSAttributedString alloc]initWithString:@"回到此处" attributes:@{NSLinkAttributeName:[NSURL URLWithString:key],NSFontAttributeName:[UIFont boldSystemFontOfSize:15]}]];}
      [text appendAttributedString:[[NSAttributedString alloc]initWithString:@"\n\n" attributes:normal]];
    }
    if(!text.length)[text appendAttributedString:[[NSAttributedString alloc]initWithString:@"暂无历史记录" attributes:normal]];
    _historyView.attributedText=text;[_historyView layoutIfNeeded];if(newRevision&&text.length)[_historyView scrollRangeToVisible:NSMakeRange(text.length-1,1)];else [_historyView setContentOffset:oldOffset animated:NO];
}
- (BOOL)textView:(UITextView *)textView shouldInteractWithURL:(NSURL *)URL inRange:(NSRange)characterRange interaction:(UITextItemInteraction)interaction {
    if(textView!=_historyView||_rewinding||![_state[@"scene"] isEqual:@"history"])return NO;
    NSString *payload=_historyActions[URL.absoluteString];if(!payload.length||![URL.scheme isEqual:@"woh-history"])return NO;
    if([URL.host isEqual:@"replay"])[self send:@"historyReplay" payload:payload];
    else if([URL.host isEqual:@"stop"])[self send:@"historyReplayStop" payload:payload];
    else if([URL.host isEqual:@"rewind"]){
        UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"回到这段剧情？" message:@"将尝试从原始剧情重建状态；无法重建时会保留当前进度。建议先存档。" preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        [alert addAction:[UIAlertAction actionWithTitle:@"回到此处" style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *a){if([self->_historyActions[URL.absoluteString] isEqual:payload])[self rewindHistory:payload];}]];[self presentViewController:alert animated:YES completion:nil];
    }return NO;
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
- (void)showExtraMenu {
 if(![_state[@"scene"] isEqual:@"title"]||_rewinding||self.presentedViewController)return;
 UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"鉴赏" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
 NSArray *labels=@[@"书库 · 剧情章节",@"CG 鉴赏",@"音乐鉴赏"],*commands=@[@"archiveOpen",@"galleryOpen",@"musicOpen"];
 for(NSUInteger i=0;i<labels.count;++i){NSString *command=commands[i];[alert addAction:[UIAlertAction actionWithTitle:labels[i] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a){[self send:command payload:@""];}]];}
 [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];if(alert.popoverPresentationController){alert.popoverPresentationController.sourceView=_extraButton;alert.popoverPresentationController.sourceRect=_extraButton.bounds;}[self presentViewController:alert animated:YES completion:nil];
}
- (void)applySettings {
 [_media setVolumeSettings:_settings];if(_state){[self send:@"textSpeed" payload:[_settings[@"textSpeed"] stringValue]];if(_state)[self send:@"autoDelay" payload:[_settings[@"autoDelay"] stringValue]];}
}
- (void)showSettings {
 if(_settingsOpen||_rewinding||_importing||self.presentedViewController)return;
 if([_state[@"waiting"] isEqual:@"transitionReady"]||[_state[@"movie"] isKindOfClass:NSDictionary.class])return;
 _settingsOpen=YES;[_media setSuspended:YES];if(_state)[self send:@"pause" payload:@""];
 WOHSettingsPanel *panel=[[WOHSettingsPanel alloc]initWithValues:_settings];__weak LabController *weakSelf=self;
 panel.onFinish=^(NSDictionary *values){LabController *s=weakSelf;if(!s)return;if(values){s->_settings=[values copy];WOHSaveSettings(values);[s applySettings];}s->_settingsOpen=NO;[s->_media setSuspended:s->_suspended||s->_rewinding];if(s->_state&&!s->_suspended)[s send:@"resume" payload:@""];s->_nextTick=0;};
 [self presentViewController:panel animated:YES completion:nil];
}
- (void)changeLanguage {if(_state)[self send:@"language" payload:self.language];}
- (void)saveSlot {if([_state[@"canSave"] boolValue])[self showSlotPicker:YES];}
- (void)loadSlot {[self showSlotPicker:NO];}
- (void)toggleAuto {[self send:@"auto" payload:@""];}
- (void)toggleSkip {[self send:@"skip" payload:([_state[@"skipping"] boolValue]?@"0":@"1")];}
- (void)hideText {[self send:@"hide" payload:@""];}
- (void)returnTitle {UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"返回标题画面？" message:@"尚未保存的进度可能丢失。" preferredStyle:UIAlertControllerStyleAlert];[alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];[alert addAction:[UIAlertAction actionWithTitle:@"返回标题" style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *a){[self send:@"title" payload:@""];}]];[self presentViewController:alert animated:YES completion:nil];}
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
    NSURL *source=urls.firstObject;if(!source||_importing)return;_importing=YES;NSString *lang=self.language;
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
    if(!state){_state=nil;[_extraPanel update:nil];_extraButton.enabled=NO;[self updateHistory:nil];_choiceOverlay.hidden=YES;_choiceRevision=nil;[_runtime close];[_media close];_stage.hidden=YES;_output.text=error.localizedDescription?:@"No runtime snapshot";_output.hidden=NO;return;}
    _state=state;[_scene showState:state];[_media update:state];[self updateChoice:state];[self updateHistory:state];[_extraPanel update:state];_extraButton.enabled=[state[@"scene"] isEqual:@"title"];_saveButton.enabled=[state[@"canSave"] boolValue];[_autoButton setTitle:([state[@"automatic"] boolValue]?@"自动✓":@"自动") forState:UIControlStateNormal];[_skipButton setTitle:([state[@"skipping"] boolValue]?@"快进✓":@"快进") forState:UIControlStateNormal];
    NSString *message=[state[@"error"] isKindOfClass:NSString.class]?state[@"error"]:@"";if(!message.length)message=[state[@"notice"] isKindOfClass:NSString.class]?state[@"notice"]:@"";
    if(message.length){_output.text=message;_output.hidden=NO;}else _output.hidden=YES;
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
- (void)tick:(CADisplayLink *)link {if(_suspended||_settingsOpen||_rewinding||!_state)return;[_media poll:link.timestamp];[_scene refreshTextCursorAtTime:link.timestamp];NSNumber *delay=_state[@"nextTickMs"];if(![delay isKindOfClass:NSNumber.class]||delay.doubleValue<=0){_nextTick=0;return;}if(link.timestamp<_nextTick)return;uint64_t ms=(uint64_t)(CACurrentMediaTime()*1000.);[_runtime waveClock:ms];[self send:@"tick" payload:[NSString stringWithFormat:@"%llu",(unsigned long long)ms]];_nextTick=link.timestamp+MAX(0.016,delay.doubleValue/1000.);}
- (void)frame:(NSDictionary *)s issue:(NSString *)issue {if(_state!=s||_suspended||_rewinding)return;if(issue.length){_output.text=[@"Render preview: " stringByAppendingString:issue];_output.hidden=NO;return;}if([s[@"waiting"] isEqual:@"transitionReady"]&&[s[@"transition"] isKindOfClass:NSDictionary.class]){id ack=s[@"alphaRulePrepareAck"];id token=s[@"transition"][@"id"];if([ack isKindOfClass:NSString.class]&&[ack length])[self send:@"transitionReady" payload:ack];else if([token isKindOfClass:NSNumber.class])[self send:@"transitionReady" payload:[token stringValue]];}}
- (void)suspend {if(!_state)return;_suspended=YES;[_media setSuspended:YES];[self send:@"pause" payload:@""];}
- (void)resumeGame {if(!_state)return;_suspended=NO;[_media setSuspended:_rewinding||_settingsOpen];if(!_settingsOpen)[self send:@"resume" payload:@""];}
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
