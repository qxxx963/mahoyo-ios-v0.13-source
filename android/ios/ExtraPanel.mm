#import "ExtraPanel.h"
#import "SceneView.h"
#import "GameOverlay.h"
#import "SystemSoundEvent.h"
#include "ExtraFrontend.h"
#include "CGViewer.h"
#include "GameCanvas.h"
#include "PCFrontendLayout.h"
#include "PCFrontendDraw.h"
#include "ArchiveShelf.h"
static NSDictionary *Dict(id x){return [x isKindOfClass:NSDictionary.class]?x:nil;}
static NSArray *Rows(id x){return [x isKindOfClass:NSArray.class]?x:@[];}
static NSString *Str(id x){return [x isKindOfClass:NSString.class]?x:@"";}
static BOOL Num(id x){return [x isKindOfClass:NSNumber.class];}
@interface ExtraPanel ()
- (void)showArchiveShelf;
@end
@implementation ExtraPanel {
 __weak SceneView *_scene;
 NSDictionary *_model;
 NSString *_kind,*_language,*_epoch;
 NSArray *_rows;
 UIImageView *_preview;
 UIImageView *_cgCurrent,*_cgOld; UIView *_cgOldBackdrop; UIImage *_cgImage,*_cgPrevious;
 woh_ios::CGView _cgView,_cgOldView; NSTimer *_cgTimer; double _cgStart,_cgDuration,_cgAlpha; NSUInteger _cgRequest; BOOL _cgLoading,_cgPanning;
 UIView *_canvas;
 WOHGameOverlay *_listView; NSInteger _listPage; NSInteger _archiveGroup,_archivePage; int _archiveStory; NSUInteger _listGeneration; NSString *_listToken;
 NSString *_artToken;
 BOOL _fullCG,_modalCovered,_backGesturePending;
 NSString *_previewToken;
 WOHGameOverlay *_galleryGrid; NSInteger _galleryPage; NSUInteger _galleryGeneration; NSString *_galleryArtToken;
 NSCache<NSString *,UIImage *> *_images;
}
- (instancetype)initWithScene:(SceneView *)scene {
 if(!(self=[super initWithFrame:CGRectZero]))return nil;
 _scene=scene;self.opaque=NO;self.backgroundColor=[UIColor colorWithRed:.035 green:.055 blue:.09 alpha:.98];self.hidden=YES;
 _canvas=[UIView new];_canvas.clipsToBounds=YES;[self addSubview:_canvas];
 _images=[NSCache new];_images.totalCostLimit=20*1024*1024;_images.countLimit=100;
 _listView=[[WOHGameOverlay alloc]initWithFrame:CGRectZero];_listView.metalScene=scene;[_canvas addSubview:_listView];
 _preview=[UIImageView new];_preview.contentMode=UIViewContentModeScaleAspectFit;_preview.backgroundColor=UIColor.blackColor;_preview.hidden=YES;[_canvas addSubview:_preview];
 _galleryGrid=[[WOHGameOverlay alloc]initWithFrame:CGRectZero];_galleryGrid.metalScene=scene;_galleryGrid.hidden=YES;_galleryGrid.heading=@"CG 鉴赏";[_canvas addSubview:_galleryGrid];
 _cgCurrent=[UIImageView new];_cgOld=[UIImageView new];_preview.clipsToBounds=YES;[_preview addSubview:_cgCurrent];_cgOldBackdrop=[UIView new];_cgOldBackdrop.backgroundColor=UIColor.blackColor;[_preview addSubview:_cgOldBackdrop];[_cgOldBackdrop addSubview:_cgOld];
 _preview.userInteractionEnabled=YES;UITapGestureRecognizer *tap=[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(cgTap:)];[_preview addGestureRecognizer:tap];UITapGestureRecognizer *reset=[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(cgReset:)];reset.numberOfTapsRequired=2;[_preview addGestureRecognizer:reset];[tap requireGestureRecognizerToFail:reset];UIPinchGestureRecognizer *pinch=[[UIPinchGestureRecognizer alloc]initWithTarget:self action:@selector(cgPinch:)];[_preview addGestureRecognizer:pinch];UIPanGestureRecognizer *pan=[[UIPanGestureRecognizer alloc]initWithTarget:self action:@selector(cgPan:)];pan.maximumNumberOfTouches=1;[_preview addGestureRecognizer:pan];return self;
}
- (void)layoutSubviews {[super layoutSubviews];auto r=woh_ios::gameCanvas(self.bounds.size.width,self.bounds.size.height);_canvas.frame=CGRectMake(r.x,r.y,r.w,r.h);_listView.frame=_canvas.bounds;_preview.frame=_canvas.bounds;_galleryGrid.frame=_canvas.bounds;if(_fullCG&&_cgImage)[self drawCG];}
- (void)clearCG {++_cgRequest;[_cgTimer invalidate];_cgTimer=nil;_cgLoading=NO;_cgPanning=NO;_cgImage=nil;_cgPrevious=nil;_cgCurrent.image=nil;_cgOld.image=nil;_cgView=woh_ios::CGView{};_cgOldView=woh_ios::CGView{};_cgAlpha=1;[_scene clearPCMenuForOwner:_preview];}
- (void)drawCG {
 if(!_fullCG||!_cgImage)return;
 // Keep the entire CG and its letterbox on the same UIKit layer; never
 // expose a stale asynchronous Metal drawable during a fade or variant change.
 [_scene clearPCMenuForOwner:_preview];self.backgroundColor=UIColor.blackColor;_preview.backgroundColor=UIColor.blackColor;
 BOOL hasOld=_cgPrevious!=nil;_cgCurrent.hidden=NO;_cgOldBackdrop.hidden=!hasOld;
 auto place=[&](UIImageView *iv,UIImage *im,const woh_ios::CGView &v,CGFloat a){auto r=v.rect();CGFloat sx=_preview.bounds.size.width/1920.,sy=_preview.bounds.size.height/1080.;iv.frame=CGRectMake(r.x*sx,r.y*sy,r.w*sx,r.h*sy);iv.image=im;iv.alpha=a;};
 place(_cgCurrent,_cgImage,_cgView,hasOld?1:_cgAlpha);_cgOldBackdrop.frame=_preview.bounds;_cgOldBackdrop.alpha=1-_cgAlpha;place(_cgOld,_cgPrevious,_cgOldView,1);
}
- (void)animateCG {[_cgTimer invalidate];_cgStart=CACurrentMediaTime();_cgDuration=_cgPrevious?woh_ios::cgCrossSeconds:woh_ios::cgEnterSeconds;_cgAlpha=UIAccessibilityIsReduceMotionEnabled()?1:0;[self drawCG];if(_cgAlpha>=1){_cgPrevious=nil;_cgOld.image=nil;_cgTimer=nil;[self drawCG];return;}__weak ExtraPanel *weakSelf=self;_cgTimer=[NSTimer scheduledTimerWithTimeInterval:1./60. repeats:YES block:^(NSTimer *timer){ExtraPanel *s=weakSelf;if(!s||!s->_fullCG){[timer invalidate];return;}s->_cgAlpha=woh_ios::cgFade(CACurrentMediaTime()-s->_cgStart,s->_cgDuration);if(s->_cgAlpha>=1){[timer invalidate];s->_cgTimer=nil;s->_cgPrevious=nil;s->_cgOld.image=nil;}[s drawCG];}];}
- (BOOL)cgReady {return _fullCG&&!_backGesturePending&&!_cgLoading&&_cgImage&&_cgAlpha>=1;}
- (void)cgTap:(UITapGestureRecognizer *)gesture {if([self cgReady]&&gesture.state==UIGestureRecognizerStateRecognized)[self action:@"next"];}
- (BOOL)closeFullCG {
 if(!_fullCG||self.hidden)return NO;if(_backGesturePending)return YES;
 // While decoding, permit cancellation. During a visible crossfade, wait
 // for its end to avoid abruptly replacing a partially blended image.
 if(!_cgLoading&&_cgImage&&![self cgReady])return YES;
 WOHPostSystemSound(self,woh_ios::SystemSound::Cancel);_backGesturePending=YES;++_cgRequest;[_cgTimer invalidate];_cgTimer=nil;
 if(_cgLoading||!_cgImage||UIAccessibilityIsReduceMotionEnabled()){[self action:@"back"];return YES;}
 _cgStart=CACurrentMediaTime();__weak ExtraPanel *weakSelf=self;
 _cgTimer=[NSTimer scheduledTimerWithTimeInterval:1./60. repeats:YES block:^(NSTimer *timer){ExtraPanel *s=weakSelf;if(!s||!s->_fullCG||!s->_backGesturePending){[timer invalidate];return;}s->_cgAlpha=woh_ios::cgExitAlpha(CACurrentMediaTime()-s->_cgStart);[s drawCG];if(s->_cgAlpha<=0){[timer invalidate];s->_cgTimer=nil;[s action:@"back"];}}];return YES;
}
- (void)prioritizeBackGesture:(UIGestureRecognizer *)gesture {
 for(UIGestureRecognizer *g in _preview.gestureRecognizers)if([g isKindOfClass:UITapGestureRecognizer.class])[g requireGestureRecognizerToFail:gesture];
}
- (BOOL)sceneArtReady {return !self.hidden&&(_fullCG?[self cgReady]:[_kind isEqual:@"gallery"]?[_galleryGrid originalArtReady]:[_listView acceptsMenuTouches]);}
- (void)playGallerySceneEntrance {if([_kind isEqual:@"gallery"]&&!_fullCG)[_galleryGrid playEntrance];}
- (void)playGallerySceneExit {if([_kind isEqual:@"gallery"]&&!_fullCG)[_galleryGrid playExitWithCompletion:nil];}
- (void)finishSceneFade {_backGesturePending=NO;}
- (BOOL)handleBackGesture {
 if(self.hidden||!_kind.length||_modalCovered)return NO;
 if(_backGesturePending)return YES;
 if([_kind isEqual:@"gallery"]&&!_fullCG&&![_galleryGrid acceptsMenuTouches])return YES;
 if(([_kind isEqual:@"archive"]||[_kind isEqual:@"musicRoom"])&&![_listView acceptsMenuTouches])return YES;
 if(_fullCG)return [self closeFullCG];
 if([@[@"archive",@"musicRoom",@"gallery"] containsObject:_kind])WOHPostSystemSound(self,woh_ios::SystemSound::Cancel);
 BOOL rootArchive=[_kind isEqual:@"archive"]&&!woh_ios::archiveGroupValid((int)_archiveGroup);
 if((rootArchive||[_kind isEqual:@"musicRoom"]||[_kind isEqual:@"gallery"])&&self.onExitToExtra){
  _backGesturePending=YES;NSString *token=[_artToken copy];__weak ExtraPanel *weakSelf=self;
  if(self.onExitToExtra(^{ExtraPanel *s=weakSelf;if(s&&[s->_artToken isEqual:token])[s action:@"back"];}))return YES;
  _backGesturePending=NO;
 }
 if([_kind isEqual:@"archive"]){
  if(woh_ios::archiveGroupValid((int)_archiveGroup)){_archiveGroup=-1;_archivePage=0;_archiveStory=0;[self showArchiveShelf];return YES;}
  _backGesturePending=YES;NSString *token=[_artToken copy];__weak ExtraPanel *weakSelf=self;
  [_listView playExitWithCompletion:^{ExtraPanel *s=weakSelf;if(!s||![s->_artToken isEqual:token])return;[s action:@"back"];}];return YES;
 }
 if([_kind isEqual:@"gallery"]){
  if(_galleryGrid.hidden){_backGesturePending=YES;[self action:@"back"];return YES;}
  _backGesturePending=YES;NSString *token=[_artToken copy];__weak ExtraPanel *weakSelf=self;
  [_galleryGrid playExitWithCompletion:^{ExtraPanel *s=weakSelf;if(!s||![s->_artToken isEqual:token])return;[s action:@"back"];}];return YES;
 }
 if([_kind isEqual:@"musicRoom"]){
  _backGesturePending=YES;NSString *token=[_artToken copy];__weak ExtraPanel *weakSelf=self;
  [_listView playExitWithCompletion:^{ExtraPanel *s=weakSelf;if(!s||![s->_artToken isEqual:token])return;[s action:@"back"];}];return YES;
 }
 return NO;
}
- (void)cgReset:(UITapGestureRecognizer *)g {if([self cgReady]){_cgView.reset(_cgView.w,_cgView.h);[self drawCG];}}
- (void)cgPinch:(UIPinchGestureRecognizer *)g {if(![self cgReady])return;CGPoint p=[g locationInView:_preview];auto b=_preview.bounds;if(b.size.width<=0||b.size.height<=0)return;_cgView.pinch(g.scale,p.x*1920/b.size.width,p.y*1080/b.size.height);g.scale=1;[self drawCG];}
- (void)cgPan:(UIPanGestureRecognizer *)g {if(![self cgReady])return;auto b=_preview.bounds;if(b.size.width<=0||b.size.height<=0)return;if(g.state==UIGestureRecognizerStateBegan)_cgPanning=_cgView.zoomed();CGPoint p=[g translationInView:_preview];double x=p.x*1920/b.size.width,y=p.y*1080/b.size.height;if(_cgPanning){_cgView.drag(x,y);[g setTranslation:CGPointZero inView:_preview];[self drawCG];}else if(g.state==UIGestureRecognizerStateEnded){auto a=woh_ios::cgDragAction(x,y);if(a==woh_ios::CGDragAction::Back)[self closeFullCG];else if(a!=woh_ios::CGDragAction::None)[self action:a==woh_ios::CGDragAction::Previous?@"previous":@"next"];} }

- (void)send:(NSString *)type payload:(NSString *)payload {if(payload.length&&self.onAction)self.onAction(type,payload);}
- (void)action:(NSString *)name {
 uint64_t idValue=[_model[@"id"] unsignedLongLongValue];if(!idValue)return;
 if([_kind isEqual:@"gallery"]){auto p=woh_ios::extraPayload(idValue,name.UTF8String,[_model[@"group"] intValue]);if(!p.empty())[self send:@"galleryAction" payload:[NSString stringWithUTF8String:p.c_str()]];}
 else if([_kind isEqual:@"musicRoom"]){if([name isEqual:@"next"]||[name isEqual:@"previous"])[self send:@"musicAction" payload:[NSString stringWithFormat:@"%llu %@",(unsigned long long)idValue,name]];else{auto p=woh_ios::extraPayload(idValue,name.UTF8String,[_model[@"selected"] intValue]);if(!p.empty())[self send:@"musicAction" payload:[NSString stringWithUTF8String:p.c_str()]];}}
 else if([_kind isEqual:@"archive"]&&[name isEqual:@"back"])[self send:@"archiveBack" payload:[NSString stringWithFormat:@"%llu",(unsigned long long)idValue]];
 else if([_kind isEqual:@"modal"]&&Num(_model[@"revision"]))[self send:@"modalAction" payload:[NSString stringWithFormat:@"%llu %@ %@",(unsigned long long)idValue,_model[@"revision"],name]];
}
- (void)showGalleryPage:(NSInteger)page {
 if(![_kind isEqual:@"gallery"]||_fullCG||page<0||page>=woh_ios::galleryPageCount)return;
 _galleryPage=page;int focus=woh_ios::galleryFocusOnPage((int)page,[_model[@"focus"] intValue]);NSUInteger generation=++_galleryGeneration;_galleryGrid.hidden=NO;_listView.hidden=YES;
 __weak ExtraPanel *weakSelf=self;NSString *lang=[_language copy],*token=[_artToken copy];
 if(![_galleryArtToken isEqual:token]){_galleryArtToken=token;[_galleryGrid configureOriginalArt:@"gallery" loader:^(NSString *name,void (^completion)(UIImage *)){ExtraPanel *s=weakSelf;if(!s){completion(nil);return;}[s->_scene loadExtraImage:name language:lang crop:CGRectZero maxSize:1920 completion:completion];}];[_galleryGrid playEntrance];}
 NSMutableDictionary *byID=[NSMutableDictionary new];for(id obj in _rows){NSDictionary *row=Dict(obj);if(Num(row[@"id"]))byID[row[@"id"]]=row;}
 NSMutableArray<NSMutableDictionary *> *items=[NSMutableArray new];NSMutableArray<NSArray *> *requests=[NSMutableArray new];
 for(int i=0;i<woh_ios::galleryCellsOnPage((int)page);++i){int gid=woh_ios::galleryIdAt((int)page,i);NSDictionary *row=byID[@(gid)];if(!row)continue;BOOL unlocked=[row[@"count"] intValue]>0;auto r=woh_ios::galleryCardRect(i);NSMutableDictionary *item=[WOHMenuItem([NSString stringWithFormat:@"g%d",gid],unlocked?@"读取中":@"未解锁",CGRectMake(r.x,r.y,r.w,r.h),YES) mutableCopy];item[@"cg"]=@YES;item[@"galleryCell"]=@(i);item[@"locked"]=@(!unlocked);item[@"focus"]=@(focus==gid);NSUInteger position=items.count;[items addObject:item];
  if(unlocked){NSString *name=Str(row[@"preview"]);if(!woh_ios::extraResource(name.UTF8String))continue;NSString *cacheKey=[NSString stringWithFormat:@"%@/%@/gallery/%@",_epoch,_language,name];UIImage *cached=[_images objectForKey:cacheKey];if(cached)item[@"thumbnail"]=cached;else [requests addObject:@[@(position),name,cacheKey]];}
 }
 auto pageRect=[](woh_ios::CanvasRect r){return CGRectMake(r.x,r.y,r.w,r.h);};
 [items addObject:[WOHMenuItem(@"prev",@"‹",pageRect(woh_ios::galleryPageArrowRect(false)),YES) mutableCopy]];
 for(int i=0;i<woh_ios::galleryPageCount;++i){NSMutableDictionary *item=[WOHMenuItem([NSString stringWithFormat:@"p%d",i],[NSString stringWithFormat:@"%d",i+1],pageRect(woh_ios::galleryPageRect(i)),YES) mutableCopy];item[@"cgPage"]=@(i);item[@"current"]=@(i==page);[items addObject:item];}
 [items addObject:[WOHMenuItem(@"next",@"›",pageRect(woh_ios::galleryPageArrowRect(true)),YES) mutableCopy]];[items addObject:[WOHMenuItem(@"back",@"返回",pageRect(woh_ios::galleryBackRect()),YES) mutableCopy]];
 _galleryGrid.items=items;
 _galleryGrid.onSelect=^(NSString *key){ExtraPanel *s=weakSelf;if(!s||s->_galleryGeneration!=generation||s->_galleryGrid.hidden)return;if([key isEqual:@"back"]){[s handleBackGesture];return;}if([key isEqual:@"prev"]||[key isEqual:@"next"]){[s showGalleryPage:woh_ios::galleryWrapPage((int)page+([key isEqual:@"next"]?1:-1))];return;}if([key hasPrefix:@"p"]){[s showGalleryPage:[[key substringFromIndex:1] integerValue]];return;}if([key hasPrefix:@"g"]){int gid=[[key substringFromIndex:1] intValue];NSDictionary *row=byID[@(gid)];if(!row)return;BOOL unlocked=[row[@"count"] intValue]>0;if(gid==focus&&!unlocked)return;auto payload=woh_ios::extraPayload([s->_model[@"id"] unsignedLongLongValue],woh_ios::galleryCanOpen((int)page,focus,gid,unlocked)?"select":"focus",gid);if(!payload.empty())[s send:@"galleryAction" payload:[NSString stringWithUTF8String:payload.c_str()]];}};
 for(NSArray *request in requests){NSUInteger cell=[request[0] unsignedIntegerValue];NSString *name=request[1],*cacheKey=request[2];
  void (^received)(UIImage *)=^(UIImage *image){ExtraPanel *s=weakSelf;if(!s||!image||s->_galleryGeneration!=generation||s->_galleryGrid.hidden||![s->_artToken isEqual:token])return;[s->_images setObject:image forKey:cacheKey cost:(NSUInteger)(image.size.width*image.size.height*4)];items[cell][@"thumbnail"]=image;s->_galleryGrid.items=items;};
  [self->_scene loadExtraImage:[@"th_" stringByAppendingString:name] language:lang crop:CGRectZero maxSize:360 completion:^(UIImage *image){ExtraPanel *s=weakSelf;if(!s||s->_galleryGeneration!=generation||s->_galleryGrid.hidden)return;if(image)received(image);else [s->_scene loadExtraImage:name language:lang crop:CGRectZero maxSize:360 completion:received];}];
 }
}
- (void)showArchiveShelf {
 if(![_kind isEqual:@"archive"])return;
 _listView.hidden=NO;NSUInteger generation=++_listGeneration;
 NSString *token=[_artToken copy],*lang=[_language copy];__weak ExtraPanel *weakSelf=self;
 if(![_listToken isEqual:token]){_listToken=token;_listView.heading=@"书库";_listView.subtitle=@"";[_listView configureOriginalArt:@"archive" loader:^(NSString *name,void (^done)(UIImage *)){ExtraPanel *s=weakSelf;if(!s){done(nil);return;}[s->_scene loadExtraImage:name language:lang crop:CGRectZero maxSize:1920 completion:done];}];[_listView playEntrance];}
 NSMutableArray<NSMutableDictionary *> *items=[NSMutableArray new];NSMutableArray<NSDictionary *> *groupRows=[NSMutableArray new];
 auto cg=[](woh_ios::CanvasRect r){return CGRectMake(r.x,r.y,r.w,r.h);};
 BOOL groupOpen=woh_ios::archiveGroupValid((int)_archiveGroup);int openCount=0;
 std::array<bool,20> unlockedBooks{};for(NSDictionary *row in _rows){int g=[row[@"group"] intValue];if(!woh_ios::archiveGroupValid(g))continue;if([row[@"unlocked"] boolValue])unlockedBooks[g]=true;if(groupOpen&&g==_archiveGroup)[groupRows addObject:row];}
 auto addGap=[&](woh_ios::ArchiveGap gap){NSMutableDictionary *i=[WOHMenuItem([NSString stringWithFormat:@"gap%d",gap.number],@"",CGRectMake(gap.x,gap.y,gap.w,gap.h),NO) mutableCopy];i[@"archiveGap"]=@YES;[items addObject:i];};
 for(auto gap:woh_ios::archiveGaps)if(unlockedBooks[gap.group]&&!unlockedBooks[gap.group+1])addGap(gap);
 if(unlockedBooks[19])addGap(woh_ios::archiveEndGap);
 for(int g:woh_ios::archiveDrawOrder){if(!unlockedBooks[g])continue;NSMutableDictionary *i=[WOHMenuItem([NSString stringWithFormat:@"book%d",g],@"",cg(woh_ios::archiveBookRect(g)),!groupOpen) mutableCopy];i[@"archiveBook"]=@(g);i[@"unlocked"]=@YES;i[@"selected"]=@(groupOpen&&g==_archiveGroup);i[@"hitRect"]=[NSValue valueWithCGRect:cg(woh_ios::archiveBookHit(g,g<19&&unlockedBooks[g+1]))];[items addObject:i];}
 NSMutableDictionary *frame=[WOHMenuItem(@"shelfFrame",@"",CGRectMake(0,0,1920,1080),NO) mutableCopy];frame[@"archiveShelfFrame"]=@YES;[items addObject:frame];
 if(!groupOpen){NSMutableDictionary *back=[WOHMenuItem(@"back",@"返回",cg(woh_ios::archiveBackRect()),YES) mutableCopy];back[@"archiveBack"]=@YES;[items addObject:back];}
 NSMutableArray<NSArray *> *requests=[NSMutableArray new];
 if(groupOpen){NSMutableDictionary *paper=[WOHMenuItem(@"paper",@"",cg(woh_ios::archiveWindowRect((int)_archiveGroup)),NO) mutableCopy];paper[@"archiveWindow"]=@YES;[items addObject:paper];
  NSDictionary *first=groupRows.firstObject;NSMutableDictionary *head=[WOHMenuItem(@"head",@"章节",cg(woh_ios::archiveHeaderRect((int)_archiveGroup)),NO) mutableCopy];head[@"archiveHeader"]=@YES;NSUInteger headIndex=items.count;[items addObject:head];if(Str(first[@"header"]).length)[requests addObject:@[@(headIndex),first[@"header"],@244]];
  for(NSUInteger ix=0;ix<groupRows.count;++ix)openCount=woh_ios::archiveVisibleExtent(openCount,(int)ix,[groupRows[ix][@"unlocked"] boolValue]);
  NSInteger pages=woh_ios::archivePages(openCount);_archivePage=woh_ios::archiveClampPage(openCount,(int)_archivePage);
  NSDictionary *previewRow=nil;for(NSInteger j=_archivePage;j<(NSInteger)groupRows.count&&j<(_archivePage+woh_ios::archiveGroupPageSize);++j){NSDictionary *row=groupRows[j];if([row[@"unlocked"] boolValue]){if(!previewRow)previewRow=row;if([row[@"id"] intValue]==_archiveStory){previewRow=row;break;}}}if(_archiveStory>0){previewRow=nil;for(NSDictionary *row in groupRows)if([row[@"id"] intValue]==_archiveStory&&[row[@"unlocked"] boolValue]){previewRow=row;break;}}else previewRow=nil;_archiveStory=[previewRow[@"id"] intValue];
  for(int j=0;j<woh_ios::archiveGroupPageSize;++j){NSInteger idx=_archivePage+j;if(idx>=(NSInteger)groupRows.count)break;NSDictionary *row=groupRows[idx];BOOL unlocked=[row[@"unlocked"] boolValue];int story=[row[@"id"] intValue];NSMutableDictionary *entry=[WOHMenuItem([NSString stringWithFormat:@"row%d",story],unlocked?Str(row[@"label"]):@"",cg(woh_ios::archiveChapterRect(j,(int)_archiveGroup)),unlocked) mutableCopy];entry[@"archiveChapter"]=@YES;entry[@"selected"]=@(unlocked&&story==_archiveStory);entry[@"unread"]=@(unlocked&&![row[@"read"] boolValue]);[items addObject:entry];}
  if(previewRow&&Str(previewRow[@"preview"]).length){NSMutableDictionary *prev=[WOHMenuItem(@"preview",@"",cg(woh_ios::archiveWindowPreview((int)_archiveGroup)),NO) mutableCopy];prev[@"archivePreview"]=@YES;NSUInteger pos=items.count;[items addObject:prev];[requests addObject:@[@(pos),previewRow[@"preview"],@350]];}
  NSMutableDictionary *rim=[WOHMenuItem(@"archiveRim",@"",CGRectMake(602,669+woh_ios::archivePanelOffset((int)_archiveGroup),800,272),NO) mutableCopy];rim[@"archiveRim"]=@YES;[items addObject:rim];
  NSMutableDictionary *thumb=[WOHMenuItem(@"archiveScroll",@"",cg(woh_ios::archiveSliderRect((int)_archivePage,openCount,(int)_archiveGroup)),pages>1) mutableCopy];thumb[@"archiveScroll"]=@YES;thumb[@"scrollEnabled"]=@(pages>1);thumb[@"slider"]=@YES;thumb[@"archiveCount"]=@(openCount);thumb[@"archiveGroup"]=@(_archiveGroup);thumb[@"hitRect"]=[NSValue valueWithCGRect:cg(woh_ios::archiveScrollTrack((int)_archiveGroup))];[items addObject:thumb];

  NSMutableDictionary *read=[WOHMenuItem(@"readGroup",@"阅读",cg(woh_ios::archiveReadRect((int)_archiveGroup,false)),_archiveStory>0) mutableCopy];read[@"archiveAction"]=@"archiveRead";[items addObject:read];NSMutableDictionary *close=[WOHMenuItem(@"closeGroup",@"返回书架",cg(woh_ios::archiveReadRect((int)_archiveGroup,true)),YES) mutableCopy];close[@"archiveAction"]=@"archiveReturn";[items addObject:close];
 }
 // Only decode the selected scene preview and chapter title, not a thumbnail per row.
 NSMutableDictionary<NSString *,NSMutableArray<NSNumber *> *> *pending=[NSMutableDictionary new];
 for(NSArray *req in requests){NSUInteger pos=[req[0] unsignedIntegerValue];NSString *name=req[1];if(!woh_ios::extraResource(name.UTF8String))continue;NSString *cacheKey=[NSString stringWithFormat:@"%@/archive/%@/%@",token,req[2],name];UIImage *cached=[_images objectForKey:cacheKey];if(cached){items[pos][@"thumbnail"]=cached;continue;}if(!pending[cacheKey])pending[cacheKey]=[NSMutableArray new];[pending[cacheKey] addObject:@(pos)];}
 _listView.items=items;_listView.onAdjust=^(NSString *key,double value){ExtraPanel *s=weakSelf;if(!s||s->_listGeneration!=generation||s->_listView.hidden||![key isEqual:@"archiveScroll"])return;NSInteger page=woh_ios::archiveClampPage(openCount,(int)value);if(page!=s->_archivePage){s->_archivePage=page;[s showArchiveShelf];}};_listView.onSelect=^(NSString *key){ExtraPanel *s=weakSelf;if(!s||s->_listGeneration!=generation||s->_listView.hidden||![s->_artToken isEqual:token])return;if([key isEqual:@"back"]){[s handleBackGesture];return;}
  if([key hasPrefix:@"book"]){int g=[[key substringFromIndex:4] intValue];if(!woh_ios::archiveGroupValid(g))return;s->_archiveGroup=g;s->_archivePage=0;s->_archiveStory=0;[s showArchiveShelf];return;}
  if([key isEqual:@"closeGroup"]){s->_archiveGroup=-1;s->_archivePage=0;s->_archiveStory=0;[s showArchiveShelf];return;}
  if([key isEqual:@"prevGroupPage"]||[key isEqual:@"nextGroupPage"]){s->_archivePage+=([key isEqual:@"nextGroupPage"]?1:-1);[s showArchiveShelf];return;}
  if([key hasPrefix:@"row"]){s->_archiveStory=[[key substringFromIndex:3] intValue];[s showArchiveShelf];return;}
  if([key isEqual:@"readGroup"]){int r=s->_archiveStory;for(NSDictionary *row in s->_rows)if([row[@"id"] intValue]==r&&[row[@"group"] intValue]==s->_archiveGroup&&[row[@"unlocked"] boolValue]){[s send:@"archivePlay" payload:[NSString stringWithFormat:@"%llu %d",(unsigned long long)[s->_model[@"id"] unsignedLongLongValue],r]];break;} }
 };
 NSMutableSet<NSString *> *started=[NSMutableSet new];for(NSArray *req in requests){NSString *name=req[1];NSString *cacheKey=[NSString stringWithFormat:@"%@/archive/%@/%@",token,req[2],name];NSArray<NSNumber *> *positions=[pending[cacheKey] copy];if(!positions.count||[started containsObject:cacheKey])continue;[started addObject:cacheKey];[_scene loadExtraImage:name language:lang crop:CGRectZero maxSize:[req[2] doubleValue] completion:^(UIImage *image){ExtraPanel *s=weakSelf;if(!s||!image||![s->_artToken isEqual:token])return;[s->_images setObject:image forKey:cacheKey cost:(NSUInteger)(image.size.width*image.size.height*4)];if(s->_listGeneration!=generation||s->_listView.hidden)return;for(NSNumber *pos in positions)items[pos.unsignedIntegerValue][@"thumbnail"]=image;s->_listView.items=items;}];}
}
- (void)showListPage:(NSInteger)page {
 if([_kind isEqual:@"archive"]){[self showArchiveShelf];return;}
 BOOL music=[_kind isEqual:@"musicRoom"],archive=[_kind isEqual:@"archive"],modal=[_kind isEqual:@"modal"];
 int limit=music?woh_ios::musicPageSize:woh_ios::archivePageSize;NSInteger pages=music?woh_ios::musicPageCount:MAX(1,(NSInteger)((_rows.count+limit-1)/limit));
 if(page<0||page>=pages)return;_listPage=page;NSUInteger generation=++_listGeneration;_listView.hidden=modal&&_modalCovered;
 NSString *token=[_artToken copy],*lang=[_language copy];__weak ExtraPanel *weakSelf=self;
 if(![_listToken isEqual:token]){_listToken=token;_listView.heading=music?@"音乐鉴赏":archive?@"书库":@"茶会";_listView.subtitle=@"";[_listView configureOriginalArt:music?@"music":archive?@"archive":([_model[@"theme"] isEqual:@"white"]?@"teatimeWhite":@"teatime") loader:^(NSString *name,void (^done)(UIImage *)){ExtraPanel *s=weakSelf;if(!s){done(nil);return;}[s->_scene loadExtraImage:name language:lang crop:CGRectZero maxSize:1920 completion:done];}];if(!modal)[_listView playEntrance];}
 NSMutableArray<NSMutableDictionary *> *items=[NSMutableArray new];NSMutableArray *requests=[NSMutableArray new];BOOL ready=![_model[@"phase"] isEqual:@"closing"];
 if(modal){NSString *phase=Str(_model[@"phase"]);BOOL saving=[phase isEqual:@"saving"],readyPhase=[phase isEqual:@"ready"];_listView.runtimeOpacity=saving?1:woh_ios::frontendOpacity([_model[@"alpha"] doubleValue]);
  if(saving){/* The host opens the native slot picker directly. No intermediate buttons. */}
  else {for(NSDictionary *a in Rows(_model[@"actions"])){NSString *k=Str(a[@"id"]);int n=-1;for(int i=0;i<4;++i)if(woh_ios::teatimeKeys[i]==(k.UTF8String?:""))n=i;if(n<0)continue;NSString *label=@{@"archive":@"书库",@"save":@"贴上浮签",@"title":@"返回封面",@"next":@"下一章"}[k];auto r=woh_ios::teatimeButtonRect(n);BOOL enabled=readyPhase&&[a[@"enabled"] boolValue];NSMutableDictionary *item=[WOHMenuItem(k,label,CGRectMake(r.x,r.y,r.w,r.h),enabled) mutableCopy];item[@"teaArt"]=@YES;item[@"teaFocus"]=@(readyPhase&&n==1);item[@"hitRect"]=[NSValue valueWithCGRect:CGRectIntersection(CGRectMake(r.x,r.y,r.w,r.h),CGRectMake(0,0,1920,1080))];item[@"opacity"]=@(woh_ios::frontendOpacity([a[@"alpha"] doubleValue]));item[@"appearanceEnabled"]=@(!readyPhase||enabled);[items addObject:item];}}
 }

 else{
 NSMutableDictionary *byRow=[NSMutableDictionary new];if(music)for(NSDictionary *row in _rows)if(Num(row[@"row"])){NSInteger idValue=[row[@"row"] integerValue];if(idValue>=0&&idValue<woh_ios::musicTrackCount&&idValue/woh_ios::musicPageSize==page)byRow[@(idValue%woh_ios::musicPageSize)]=row;}
 for(int i=0;i<limit;i++){NSInteger ix=page*limit+i;NSDictionary *row=music?byRow[@(i)]:ix<(NSInteger)_rows.count?Dict(_rows[ix]):nil;if(!row)continue;BOOL unlocked=[row[@"unlocked"] boolValue];int idValue=[row[music?@"row":@"id"] intValue];auto r=music?woh_ios::musicTrackRect(i):woh_ios::archiveEntryRect(i);NSString *label=unlocked?(music?[NSString stringWithFormat:@"Track %02d",idValue+1]:Str(row[@"label"])):@"未解锁";
 NSMutableDictionary *item=[WOHMenuItem([NSString stringWithFormat:@"row%d",idValue],label,CGRectMake(r.x,r.y,r.w,r.h),unlocked&&ready) mutableCopy];item[music?@"musicTrack":@"archiveEntry"]=@YES;if(music){item[@"animationCell"]=@(i);item[@"locked"]=@(!unlocked);}if(music){item[@"nativeMusicRow"]=@(idValue);item[@"currentTrack"]=@(unlocked&&[_model[@"row"] intValue]==idValue&&[_model[@"phase"] isEqual:@"playing"]);}NSUInteger position=items.count;[items addObject:item];if(music||!unlocked)continue;
 NSString *name=Str(row[music?@"atlas":@"preview"]);if(music&&[item[@"currentTrack"] boolValue]&&[_model[@"phase"] isEqual:@"playing"])name=[name stringByReplacingOccurrencesOfString:@"_select_" withString:@"_b_select_"];if(!woh_ios::extraResource(name.UTF8String))continue;CGRect crop=CGRectZero;if(music){NSArray *a=Rows(row[@"crop"]);if(a.count!=4||!Num(a[0])||!Num(a[1])||!Num(a[2])||!Num(a[3]))continue;int x=[a[0] intValue],y=[a[1] intValue],w=[a[2] intValue],h=[a[3] intValue];if(!woh_ios::musicCrop(x,y,w,h))continue;crop=CGRectMake(x,y,w,h);}
 NSString *cache=[NSString stringWithFormat:@"%@/%@/%@",token,name,NSStringFromCGRect(crop)];UIImage *image=[_images objectForKey:cache];if(image)item[@"thumbnail"]=image;else [requests addObject:@[@(position),name,[NSValue valueWithCGRect:crop],cache]];
 }
 if(music){BOOL playing=[_model[@"phase"] isEqual:@"playing"]||[_model[@"phase"] isEqual:@"switching"];BOOL repeat=[_model[@"repeat"] boolValue];NSArray *keys=@[@"previous",@"play",@"stop",@"next",@"repeat"],*names=@[@"上一首",@"播放",@"停止",@"下一首",@"循环"];for(int i=0;i<5;++i){auto r=woh_ios::musicControlRect(i);NSMutableDictionary *button=[WOHMenuItem(keys[i],names[i],CGRectMake(r.x,r.y,r.w,r.h),ready&&(i!=1||[_model[@"selected"] intValue]>=0)) mutableCopy];button[@"musicColumn"]=@(i);button[@"selected"]=@(woh_ios::musicControlActive(i,playing,repeat));[items addObject:button];}
 for(int i=0;i<woh_ios::musicPageCount;++i){auto r=woh_ios::musicPageRect(i);NSMutableDictionary *button=[WOHMenuItem([NSString stringWithFormat:@"musicPage%d",i],[NSString stringWithFormat:@"%d",i+1],CGRectMake(r.x,r.y,r.w,r.h),ready) mutableCopy];button[@"musicPage"]=@(i);button[@"viewPage"]=@(i);button[@"current"]=@(i==page);[items addObject:button];}
 for(bool next:{false,true}){auto r=woh_ios::musicPageArrowRect(next);NSMutableDictionary *button=[WOHMenuItem(next?@"nextPage":@"prevPage",next?@"›":@"‹",CGRectMake(r.x,r.y,r.w,r.h),ready) mutableCopy];button[@"musicArrow"]=@(next);[items addObject:button];}
 int playingRow=[_model[@"row"] intValue];if([_model[@"phase"] isEqual:@"playing"]&&woh_ios::musicNativeValid(playingRow)){for(NSDictionary *track in _rows)if([track[@"row"] intValue]==playingRow&&[track[@"unlocked"] boolValue]){NSMutableDictionary *info=[WOHMenuItem(@"musicInfo",@"",CGRectZero,NO) mutableCopy];info[@"musicPlayingRow"]=@(playingRow);[items addObject:info];break;}}
 auto back=woh_ios::musicBackRect();[items addObject:[WOHMenuItem(@"back",@"返回",CGRectMake(back.x,back.y,back.w,back.h),ready) mutableCopy]];
 }else{
 [items addObject:[WOHMenuItem(@"prevPage",@"‹",CGRectMake(90,975,170,80),page>0&&ready) mutableCopy]];NSMutableDictionary *index=[WOHMenuItem(@"pageInfo",[NSString stringWithFormat:@"%ld / %ld",(long)page+1,(long)pages],CGRectMake(280,975,220,80),NO) mutableCopy];index[@"viewPage"]=@(page);index[@"current"]=@YES;[items addObject:index];[items addObject:[WOHMenuItem(@"nextPage",@"›",CGRectMake(520,975,170,80),page+1<pages&&ready) mutableCopy]];[items addObject:[WOHMenuItem(@"back",@"Back",CGRectMake(1590,975,260,80),ready) mutableCopy]];
 }
 }
 _listView.items=items;_listView.onSelect=^(NSString *key){ExtraPanel *s=weakSelf;if(!s||s->_listGeneration!=generation||s->_listView.hidden)return;if(music&&[key hasPrefix:@"musicPage"]){NSInteger target=[[key substringFromIndex:9] integerValue];if(target>=0&&target<woh_ios::musicPageCount&&target!=page)[s showListPage:target];return;}if([key isEqual:@"prevPage"]||[key isEqual:@"nextPage"]){NSInteger target=page+([key isEqual:@"nextPage"]?1:-1);[s showListPage:music?woh_ios::musicWrapPage((int)target):target];return;}if([key isEqual:@"back"]&&!modal){[s handleBackGesture];return;}if([key isEqual:@"slot"]){if(s.onSave)s.onSave();return;}if([key hasPrefix:@"row"]){int r=[[key substringFromIndex:3] intValue];uint64_t idValue=[s->_model[@"id"] unsignedLongLongValue];if(music){auto p=woh_ios::extraPayload(idValue,"play",r);if(!p.empty())[s send:@"musicAction" payload:[NSString stringWithUTF8String:p.c_str()]];}else if(archive&&r>=1&&r<=73)[s send:@"archivePlay" payload:[NSString stringWithFormat:@"%llu %d",(unsigned long long)idValue,r]];return;}[s action:key];};
 for(NSArray *request in requests){NSUInteger pos=[request[0] unsignedIntegerValue];NSString *name=request[1],*cache=request[3];[_scene loadExtraImage:name language:lang crop:[request[2] CGRectValue] maxSize:music?528:240 completion:^(UIImage *image){ExtraPanel *s=weakSelf;if(!s||!image||![s->_artToken isEqual:token])return;[s->_images setObject:image forKey:cache cost:(NSUInteger)(image.size.width*image.size.height*4)];if(s->_listGeneration!=generation||s->_listView.hidden)return;items[pos][@"thumbnail"]=image;s->_listView.items=items;}];}
}
- (void)setModalCovered:(BOOL)covered {_modalCovered=covered;if([_kind isEqual:@"modal"]){_listView.hidden=covered;if(!covered)[_listView setNeedsDisplay];}}
- (void)update:(NSDictionary *)state {
 NSString *kind=nil;NSDictionary *model=nil;for(NSString *key in @[@"gallery",@"musicRoom",@"archive",@"modal"]){NSDictionary *candidate=Dict(state[key]);if(candidate&&Num(candidate[@"id"])&&[candidate[@"id"] unsignedLongLongValue]>0){kind=key;model=candidate;break;}}
 NSString *language=Str(state[@"language"]),*epoch=Str(state[@"runtimeEpoch"]);
 if(!model){_backGesturePending=NO;if(self.hidden&&!_model)return;[self clearCG];++_galleryGeneration;++_listGeneration;_galleryGrid.hidden=YES;_galleryGrid.items=@[];_galleryArtToken=nil;[_galleryGrid configureOriginalArt:nil loader:nil];_listView.hidden=YES;_listView.items=@[];_listToken=nil;[_listView configureOriginalArt:nil loader:nil];self.hidden=YES;_fullCG=NO;_artToken=nil;_model=nil;_kind=nil;_rows=@[];_previewToken=nil;_preview.image=nil;[_images removeAllObjects];return;}
 NSInteger priorMusicRow=[_model[@"row"] integerValue];BOOL wasFullCG=_fullCG;BOOL changed=![_kind isEqual:kind]||![_model[@"id"] isEqual:model[@"id"]]||![_epoch isEqual:epoch]||![_language isEqual:language];BOOL modelChanged=![_model isEqual:model];if(changed||(wasFullCG&&[model[@"group"] intValue]<0))_backGesturePending=NO;if(!changed&&!modelChanged)return;
 if(changed){[self clearCG];[_images removeAllObjects];_previewToken=nil;_preview.image=nil;_galleryPage=0;_galleryArtToken=nil;_listPage=0;_listToken=nil;_archiveGroup=-1;_archivePage=0;_archiveStory=0;}
 _kind=[kind copy];_model=model;_language=[language copy];_listView.textLanguage=_galleryGrid.textLanguage=language;_epoch=[epoch copy];_artToken=[NSString stringWithFormat:@"%@/%@/%@/%@",epoch,language,kind,model[@"id"]];self.hidden=NO;_fullCG=[kind isEqual:@"gallery"]&&[model[@"group"] intValue]>=0;BOOL list=![_kind isEqual:@"gallery"];_listView.hidden=!list||(_modalCovered&&[kind isEqual:@"modal"]);_galleryGrid.hidden=list||_fullCG;_preview.hidden=!_fullCG;++_galleryGeneration;++_listGeneration;
 if(!_fullCG){[self clearCG];self.backgroundColor=UIColor.clearColor;}
 else if(!_previewToken.length){self.backgroundColor=UIColor.blackColor;_preview.backgroundColor=UIColor.blackColor;}
 if([kind isEqual:@"gallery"]){if(changed){int f=[model[@"focus"] intValue];if(f>=0&&f<woh_ios::galleryGroupCount)_galleryPage=f/woh_ios::galleryPageSize;}_rows=Rows(model[@"groups"]);if(!_fullCG){_previewToken=nil;_preview.image=nil;[self showGalleryPage:_galleryPage];if(wasFullCG)[_galleryGrid playEntrance];return;}_preview.hidden=NO;__weak ExtraPanel *weakSelf=self;for(NSDictionary *v in Rows(model[@"variants"])){if(![v[@"index"] isEqual:model[@"variant"]])continue;NSString *name=Str(v[@"name"]),*token=[NSString stringWithFormat:@"%@/%@/%@/%@",_artToken,model[@"group"],model[@"variant"],name];if(![_previewToken isEqual:token]){_previewToken=token;NSUInteger request=++_cgRequest;_cgLoading=YES;[_cgTimer invalidate];_cgTimer=nil;_cgPrevious=nil;_cgOld.image=nil;_cgAlpha=1;if(_cgImage)[self drawCG];[_scene loadExtraImage:name language:language crop:CGRectZero maxSize:4096 completion:^(UIImage *image){ExtraPanel *s=weakSelf;if(!s||!s->_fullCG||s->_cgRequest!=request||![s->_previewToken isEqual:token])return;s->_cgLoading=NO;if(!image.CGImage){s->_previewToken=nil;[s action:@"back"];return;}s->_cgPrevious=s->_cgImage;s->_cgOldView=s->_cgView;s->_cgImage=image;double w=CGImageGetWidth(image.CGImage),h=CGImageGetHeight(image.CGImage);if(s->_cgPrevious)s->_cgView.replace(w,h);else s->_cgView.reset(w,h);[s animateCG];}];}break;}return;}
 _rows=Rows(model[[kind isEqual:@"musicRoom"]?@"tracks":@"entries"]);if([kind isEqual:@"musicRoom"]){NSInteger row=[model[@"row"] integerValue];if(row>=0&&row<woh_ios::musicTrackCount&&(changed||row!=priorMusicRow))_listPage=row/woh_ios::musicPageSize;}if(changed&&[kind isEqual:@"archive"]&&[model[@"selected"] intValue]>0){int story=[model[@"selected"] intValue];for(NSDictionary *row in _rows)if([row[@"id"] intValue]==story&&[row[@"unlocked"] boolValue]){_archiveGroup=[row[@"group"] intValue];_archiveStory=story;int idx=0;for(NSDictionary *e in _rows){if([e[@"group"] intValue]!=_archiveGroup)continue;if([e[@"id"] intValue]==story)break;++idx;}_archivePage=MAX(0,idx-3);break;}}[self showListPage:_listPage];
}
@end
