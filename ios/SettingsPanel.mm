#import "SettingsPanel.h"
#include "SettingsMath.h"
#include "PCFrontendLayout.h"
static CGRect DesignRect(woh_ios::CanvasRect r){return CGRectMake(r.x,r.y,r.w,r.h);}
#import "GameOverlay.h"
#include <cmath>
static NSDictionary *Defaults(){return @{@"textSpeed":@40,@"autoDelay":@2400,@"master":@100,@"bgm":@100,@"voice":@100,@"se":@100,@"movie":@100,@"historySwipe":@1};}
static NSDictionary<NSString *,NSNumber *> *Normalize(NSDictionary *v){NSMutableDictionary *out=[Defaults() mutableCopy];for(NSString *key in Defaults()){id n=v[key];if(![n isKindOfClass:NSNumber.class]||!std::isfinite([n doubleValue])||fabs([n doubleValue])>1000000)continue;int value=[n intValue];out[key]=@([key isEqual:@"textSpeed"]?woh_ios::textSpeedSetting(value):[key isEqual:@"autoDelay"]?woh_ios::autoDelaySetting(value):[key isEqual:@"historySwipe"]?(value!=0):woh_ios::volumeSetting(value));}return [out copy];}
NSDictionary<NSString *,NSNumber *> *WOHLoadSettings(void){return Normalize([NSUserDefaults.standardUserDefaults dictionaryForKey:@"woh.frontend.settings.v1"]);}
void WOHSaveSettings(NSDictionary<NSString *,NSNumber *> *values){[NSUserDefaults.standardUserDefaults setObject:Normalize(values) forKey:@"woh.frontend.settings.v1"];}
@implementation WOHSettingsPanel {
 NSMutableDictionary<NSString *,NSNumber *> *_values; NSInteger _tab;
}
- (instancetype)initWithValues:(NSDictionary<NSString *,NSNumber *> *)values {if((self=[super initWithNibName:nil bundle:nil])){_values=[Normalize(values) mutableCopy];self.modalPresentationStyle=UIModalPresentationFullScreen;self.modalInPresentation=YES;}return self;}
- (void)viewDidLoad {[super viewDidLoad];self.view.opaque=self.metalScene==nil;self.view.backgroundColor=self.metalScene?UIColor.clearColor:UIColor.blackColor;WOHGameOverlay *menu=[[WOHGameOverlay alloc]initWithFrame:self.view.bounds];menu.metalScene=self.metalScene;menu.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;menu.heading=@"系统设置";menu.subtitle=@"CONFIGURATION";[self.view addSubview:menu];__weak WOHSettingsPanel *weakSelf=self;__weak WOHGameOverlay *weakMenu=menu;
 [menu configureOriginalArt:@"settings" loader:self.originalArtLoader];
 menu.onAdjust=^(NSString *key,double value){WOHSettingsPanel *s=weakSelf;WOHGameOverlay *m=weakMenu;if(!s||!m)return;int v=(int)lround(value);if([key isEqual:@"textSpeed"])v=v<5?0:MAX(10,v);else if([key isEqual:@"autoDelay"])v=(int)lround(v/100.)*100;s->_values[key]=@(v);[s populate:m];};
 menu.onSelect=^(NSString *key){WOHSettingsPanel *s=weakSelf;WOHGameOverlay *m=weakMenu;if(!s)return;if([key hasPrefix:@"tab"]){s->_tab=[[key substringFromIndex:3] integerValue];[s populate:m];return;}if([key isEqual:@"instant"]){s->_values[@"textSpeed"]=[s->_values[@"textSpeed"] intValue]?@0:@40;[s populate:m];return;}if([key isEqual:@"historySwipe"]){s->_values[key]=@(![s->_values[key] boolValue]);[s populate:m];return;}if([key isEqual:@"reset"]){s->_values=[Defaults() mutableCopy];[s populate:m];return;}void (^done)(NSDictionary *)=s.onFinish;s.onFinish=nil;NSDictionary *result=[key isEqual:@"apply"]?Normalize(s->_values):nil;if(s.parentViewController){[m playExitWithCompletion:^{[s willMoveToParentViewController:nil];[s.view removeFromSuperview];[s removeFromParentViewController];if(done)done(result);}];}else [s dismissViewControllerAnimated:YES completion:^{if(done)done(result);}];};[self populate:menu];[menu playEntrance];}
- (BOOL)prefersHomeIndicatorAutoHidden {return YES;}
- (void)populate:(WOHGameOverlay *)menu {
 NSMutableArray *items=[NSMutableArray new];NSArray *tabs=@[@"声音设置",@"语音设置",@"文本设置",@"操作设置",@"操作说明"];
 for(NSInteger i=0;i<5;i++){NSMutableDictionary *item=[WOHMenuItem([NSString stringWithFormat:@"tab%ld",(long)i],tabs[i],DesignRect(woh_ios::configTabRect((int)i)),YES) mutableCopy];item[@"tab"]=@(i);item[@"selected"]=@(i==_tab);[items addObject:item];}
 NSArray *keys=_tab==0?@[@"master",@"bgm",@"se",@"movie"]:_tab==1?@[@"voice"]:_tab==2?@[@"textSpeed",@"autoDelay"]:@[];
 NSDictionary *names=@{@"textSpeed":@"文字速度（0 为立即显示）",@"autoDelay":@"自动播放等待",@"master":@"总音量",@"bgm":@"背景音乐",@"voice":@"角色及历史语音",@"se":@"音效",@"movie":@"视频音量"};
 for(NSUInteger i=0;i<keys.count;++i){NSString *k=keys[i];int v=[_values[k] intValue];BOOL delay=[k isEqual:@"autoDelay"],speed=[k isEqual:@"textSpeed"];NSString *caption=speed?(v?[NSString stringWithFormat:@"%d 字/秒",v]:@"立即"):delay?[NSString stringWithFormat:@"%.1f 秒",v/1000.]:[NSString stringWithFormat:@"%d%%",v];CGRect r=DesignRect(woh_ios::configSliderRect((int)i));[items addObject:WOHSliderItem(k,names[k],r,v,delay?500:0,delay?10000:100,caption)];}
 if(_tab==2||_tab==3){NSString *key=_tab==2?@"instant":@"historySwipe";BOOL on=_tab==2?[_values[@"textSpeed"] intValue]==0:[_values[key] boolValue];CGFloat y=_tab==2?620:330;NSMutableDictionary *label=[WOHMenuItem(@"info",_tab==2?@"立即显示全部文字":@"上滑打开历史记录",CGRectMake(280,y+20,700,80),NO) mutableCopy];label[@"info"]=@YES;[items addObject:label];NSMutableDictionary *toggle=[WOHMenuItem(key,on?@"ON":@"OFF",CGRectMake(1120,y,235,91),YES) mutableCopy];toggle[@"toggle"]=@YES;toggle[@"value"]=@(on);[items addObject:toggle];}
 if(_tab==4){NSArray *help=@[@"轻点游戏画面：推进剧情",@"双指轻点：打开或关闭系统菜单",@"向上滑动：历史记录（可在操作设置中关闭）",@"双指长按：运行器工具／字体导入"];for(NSUInteger i=0;i<help.count;++i){NSMutableDictionary *info=[WOHMenuItem([NSString stringWithFormat:@"help%lu",(unsigned long)i],help[i],CGRectMake(280,310+i*120,1360,95),NO) mutableCopy];info[@"info"]=@YES;[items addObject:info];}}
 [items addObject:WOHMenuItem(@"apply",@"应用并返回",CGRectMake(190,898,480,90),YES)];[items addObject:WOHMenuItem(@"cancel",@"取消",CGRectMake(720,898,480,90),YES)];[items addObject:WOHMenuItem(@"reset",@"恢复默认",CGRectMake(1230,898,480,90),YES)];menu.items=items;}

@end
