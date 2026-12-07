#import "ExtraPanel.h"
#import "SceneView.h"
#import "GameOverlay.h"
#include "ExtraFrontend.h"
#include "GameCanvas.h"
#include "PCFrontendLayout.h"
#include "PCFrontendDraw.h"
#include "ArchiveShelf.h"
static NSDictionary *Dict(id x){return [x isKindOfClass:NSDictionary.class]?x:nil;}
static NSArray *Rows(id x){return [x isKindOfClass:NSArray.class]?x:@[];}
static NSString *Str(id x){return [x isKindOfClass:NSString.class]?x:@"";}
static BOOL Num(id x){return [x isKindOfClass:NSNumber.class];}
@implementation ExtraPanel {
 __weak SceneView *_scene;
 NSDictionary *_model;
 NSString *_kind,*_language,*_epoch;
 NSArray *_rows;
 UIImageView *_preview;
 UIView *_canvas;
 WOHGameOverlay *_listView; NSInteger _listPage; NSInteger _archiveGroup,_archivePage; int _archiveStory; NSUInteger _listGeneration; NSString *_listToken;
 NSString *_artToken;
 BOOL _fullCG,_modalCovered;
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
 _preview.userInteractionEnabled=YES;UITapGestureRecognizer *tap=[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(cgTap:)];[_preview addGestureRecognizer:tap];for(NSNumber *dir in @[@(UISwipeGestureRecognizerDirectionLeft),@(UISwipeGestureRecognizerDirectionRight),@(UISwipeGestureRecognizerDirectionDown)]){UISwipeGestureRecognizer *swipe=[[UISwipeGestureRecognizer alloc]initWithTarget:self action:@selector(cgSwipe:)];swipe.direction=(UISwipeGestureRecognizerDirection)dir.unsignedIntegerValue;[_preview addGestureRecognizer:swipe];[tap requireGestureRecognizerToFail:swipe];}return self;
}
- (void)layoutSubviews {[super layoutSubviews];auto r=woh_ios::gameCanvas(self.bounds.size.width,self.bounds.size.height);_canvas.frame=CGRectMake(r.x,r.y,r.w,r.h);_listView.frame=_canvas.bounds;_preview.frame=_canvas.bounds;_galleryGrid.frame=_canvas.bounds;}
- (void)cgTap:(UITapGestureRecognizer *)gesture {if(_fullCG&&gesture.state==UIGestureRecognizerStateRecognized)[self action:@"next"];}
- (BOOL)closeFullCG {if(!_fullCG||self.hidden)return NO;[self action:@"back"];return YES;}
- (void)cgSwipe:(UISwipeGestureRecognizer *)gesture {if(!_fullCG||gesture.state!=UIGestureRecognizerStateRecognized)return;[self action:gesture.direction==UISwipeGestureRecognizerDirectionDown?@"back":gesture.direction==UISwipeGestureRecognizerDirectionRight?@"previous":@"next"];}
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
 _galleryPage=page;NSUInteger generation=++_galleryGeneration;_galleryGrid.hidden=NO;_listView.hidden=YES;
 __weak ExtraPanel *weakSelf=self;NSString *lang=[_language copy],*token=[_artToken copy];
 if(![_galleryArtToken isEqual:token]){_galleryArtToken=token;[_galleryGrid configureOriginalArt:@"gallery" loader:^(NSString *name,void (^completion)(UIImage *)){ExtraPanel *s=weakSelf;if(!s){completion(nil);return;}[s->_scene loadExtraImage:name language:lang crop:CGRectZero maxSize:1920 completion:completion];}];[_galleryGrid playEntrance];}
 NSMutableDictionary *byID=[NSMutableDictionary new];for(id obj in _rows){NSDictionary *row=Dict(obj);if(Num(row[@"id"]))byID[row[@"id"]]=row;}
 NSMutableArray<NSMutableDictionary *> *items=[NSMutableArray new];NSMutableArray<NSArray *> *requests=[NSMutableArray new];
 for(int i=0;i<woh_ios::galleryPageSize;++i){int gid=woh_ios::galleryIdAt((int)page,i);NSDictionary *row=byID[@(gid)];BOOL unlocked=[row[@"count"] intValue]>0;auto r=woh_ios::galleryCardRect(i);NSMutableDictionary *item=[WOHMenuItem([NSString stringWithFormat:@"g%d",gid],unlocked?@"读取中":@"未解锁",CGRectMake(r.x,r.y,r.w,r.h),unlocked) mutableCopy];item[@"cg"]=@YES;item[@"locked"]=@(!unlocked);item[@"focus"]=@([_model[@"focus"] intValue]==gid);[items addObject:item];
  if(unlocked){NSString *name=Str(row[@"preview"]);if(!woh_ios::extraResource(name.UTF8String))continue;NSString *cacheKey=[NSString stringWithFormat:@"%@/%@/gallery/%@",_epoch,_language,name];UIImage *cached=[_images objectForKey:cacheKey];if(cached)item[@"thumbnail"]=cached;else [requests addObject:@[@(i),name,cacheKey]];}
 }
 [items addObject:[WOHMenuItem(@"prev",@"‹",CGRectMake(8,968,80,76),page>0) mutableCopy]];
 for(int i=0;i<woh_ios::galleryPageCount;++i){NSMutableDictionary *item=[WOHMenuItem([NSString stringWithFormat:@"p%d",i],[NSString stringWithFormat:@"%d",i+1],CGRectMake(90+i*76,968,76,78),YES) mutableCopy];item[@"cgPage"]=@(i);item[@"current"]=@(i==page);[items addObject:item];}
 [items addObject:[WOHMenuItem(@"next",@"›",CGRectMake(1690,968,80,76),page+1<woh_ios::galleryPageCount) mutableCopy]];[items addObject:[WOHMenuItem(@"back",@"返回",CGRectMake(1780,974,132,64),YES) mutableCopy]];
 _galleryGrid.items=items;
 _galleryGrid.onSelect=^(NSString *key){ExtraPanel *s=weakSelf;if(!s||s->_galleryGeneration!=generation||s->_galleryGrid.hidden)return;if([key isEqual:@"back"]){[s->_galleryGrid playExitWithCompletion:^{if([s->_artToken isEqual:token]&&!s->_fullCG)[s action:@"back"];}];return;}if([key isEqual:@"prev"]||[key isEqual:@"next"]){[s showGalleryPage:page+([key isEqual:@"next"]?1:-1)];return;}if([key hasPrefix:@"p"]){[s showGalleryPage:[[key substringFromIndex:1] integerValue]];return;}if([key hasPrefix:@"g"]){int gid=[[key substringFromIndex:1] intValue];auto payload=woh_ios::extraPayload([s->_model[@"id"] unsignedLongLongValue],"select",gid);if(!payload.empty())[s send:@"galleryAction" payload:[NSString stringWithUTF8String:payload.c_str()]];}};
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
 BOOL groupOpen=woh_ios::archiveGroupValid((int)_archiveGroup);
 for(int g:woh_ios::archiveDrawOrder){BOOL unlocked=NO;for(NSDictionary *row in _rows)if([row[@"group"] intValue]==g){if([row[@"unlocked"] boolValue])unlocked=YES;if(groupOpen&&g==_archiveGroup)[groupRows addObject:row];}
  NSMutableDictionary *i=[WOHMenuItem([NSString stringWithFormat:@"book%d",g],@"",cg(woh_ios::archiveBookRect(g)),unlocked&&!groupOpen) mutableCopy];i[@"archiveBook"]=@(g);i[@"unlocked"]=@(unlocked);i[@"selected"]=@(groupOpen&&g==_archiveGroup);i[@"hitRect"]=[NSValue valueWithCGRect:cg(woh_ios::archiveBookHit(g))];[items addObject:i];}
 if(!groupOpen){NSMutableDictionary *back=[WOHMenuItem(@"back",@"返回",cg(woh_ios::archiveBackRect()),YES) mutableCopy];back[@"archiveBack"]=@YES;[items addObject:back];}
 NSMutableArray<NSArray *> *requests=[NSMutableArray new];
 if(groupOpen){NSMutableDictionary *paper=[WOHMenuItem(@"paper",@"",cg(woh_ios::archiveWindowRect()),NO) mutableCopy];paper[@"archiveWindow"]=@YES;[items addObject:paper];
  NSDictionary *first=groupRows.firstObject;NSMutableDictionary *head=[WOHMenuItem(@"head",@"章节",CGRectMake(335,309,244,60),NO) mutableCopy];head[@"archiveHeader"]=@YES;NSUInteger headIndex=items.count;[items addObject:head];if(Str(first[@"header"]).length)[requests addObject:@[@(headIndex),first[@"header"],@244]];
  NSInteger pages=MAX(1,(NSInteger)((groupRows.count+woh_ios::archiveGroupPageSize-1)/woh_ios::archiveGroupPageSize));_archivePage=MAX(0,MIN(_archivePage,pages-1));
  NSDictionary *previewRow=nil;for(NSInteger j=_archivePage*woh_ios::archiveGroupPageSize;j<(NSInteger)groupRows.count&&j<(_archivePage+1)*woh_ios::archiveGroupPageSize;++j){NSDictionary *row=groupRows[j];if([row[@"unlocked"] boolValue]){if(!previewRow)previewRow=row;if([row[@"id"] intValue]==_archiveStory){previewRow=row;break;}}}_archiveStory=[previewRow[@"id"] intValue];
  for(int j=0;j<woh_ios::archiveGroupPageSize;++j){NSInteger idx=_archivePage*woh_ios::archiveGroupPageSize+j;if(idx>=(NSInteger)groupRows.count)break;NSDictionary *row=groupRows[idx];BOOL unlocked=[row[@"unlocked"] boolValue];int story=[row[@"id"] intValue];NSMutableDictionary *entry=[WOHMenuItem([NSString stringWithFormat:@"row%d",story],unlocked?Str(row[@"label"]):@"未解锁",cg(woh_ios::archiveChapterRect(j)),unlocked) mutableCopy];entry[@"archiveChapter"]=@YES;entry[@"selected"]=@(unlocked&&story==_archiveStory);[items addObject:entry];}
  if(previewRow&&Str(previewRow[@"preview"]).length){NSMutableDictionary *prev=[WOHMenuItem(@"preview",@"",cg(woh_ios::archiveWindowPreview()),NO) mutableCopy];prev[@"archivePreview"]=@YES;NSUInteger pos=items.count;[items addObject:prev];[requests addObject:@[@(pos),previewRow[@"preview"],@350]];}
  if(pages>1){[items addObject:WOHMenuItem(@"prevGroupPage",@"‹",CGRectMake(780,712,70,52),_archivePage>0)];[items addObject:WOHMenuItem(@"nextGroupPage",@"›",CGRectMake(880,712,70,52),_archivePage+1<pages)];}
  NSMutableDictionary *read=[WOHMenuItem(@"readGroup",@"阅读",CGRectMake(1170,650,172,88),_archiveStory>0) mutableCopy];read[@"archiveAction"]=@"archiveRead";[items addObject:read];NSMutableDictionary *close=[WOHMenuItem(@"closeGroup",@"返回书架",CGRectMake(1380,650,172,88),YES) mutableCopy];close[@"archiveAction"]=@"archiveReturn";[items addObject:close];
 }
 _listView.items=items;_listView.onSelect=^(NSString *key){ExtraPanel *s=weakSelf;if(!s||s->_listGeneration!=generation||s->_listView.hidden||![s->_artToken isEqual:token])return;if([key isEqual:@"back"]){[s->_listView playExitWithCompletion:^{if([s->_artToken isEqual:token])[s action:@"back"];}];return;}
  if([key hasPrefix:@"book"]){int g=[[key substringFromIndex:4] intValue];if(!woh_ios::archiveGroupValid(g))return;s->_archiveGroup=g;s->_archivePage=0;s->_archiveStory=0;[s showArchiveShelf];return;}
  if([key isEqual:@"closeGroup"]){s->_archiveGroup=-1;s->_archivePage=0;s->_archiveStory=0;[s showArchiveShelf];return;}
  if([key isEqual:@"prevGroupPage"]||[key isEqual:@"nextGroupPage"]){s->_archivePage+=([key isEqual:@"nextGroupPage"]?1:-1);[s showArchiveShelf];return;}
  if([key hasPrefix:@"row"]){s->_archiveStory=[[key substringFromIndex:3] intValue];[s showArchiveShelf];return;}
  if([key isEqual:@"readGroup"]){int r=s->_archiveStory;for(NSDictionary *row in s->_rows)if([row[@"id"] intValue]==r&&[row[@"group"] intValue]==s->_archiveGroup&&[row[@"unlocked"] boolValue]){[s send:@"archivePlay" payload:[NSString stringWithFormat:@"%llu %d",(unsigned long long)[s->_model[@"id"] unsignedLongLongValue],r]];break;} }
 };
 for(NSArray *req in requests){NSUInteger pos=[req[0] unsignedIntegerValue];NSString *name=req[1];if(!woh_ios::extraResource(name.UTF8String))continue;[_scene loadExtraImage:name language:lang crop:CGRectZero maxSize:[req[2] doubleValue] completion:^(UIImage *image){ExtraPanel *s=weakSelf;if(!s||!image||s->_listGeneration!=generation||![s->_artToken isEqual:token]||s->_listView.hidden)return;items[pos][@"thumbnail"]=image;s->_listView.items=items;}];}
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
  if(saving){[items addObject:[WOHMenuItem(@"slot",@"选择存档槽",CGRectMake(620,370,680,116),YES) mutableCopy]];[items addObject:[WOHMenuItem(@"save-return",@"返回茶会",CGRectMake(620,520,680,116),YES) mutableCopy]];}
  else {for(NSDictionary *a in Rows(_model[@"actions"])){NSString *k=Str(a[@"id"]);int n=-1;for(int i=0;i<4;++i)if(woh_ios::teatimeKeys[i]==(k.UTF8String?:""))n=i;if(n<0)continue;NSString *label=@{@"archive":@"书库",@"save":@"贴上浮签",@"title":@"返回封面",@"next":@"下一章"}[k];auto r=woh_ios::teatimeButtonRect(n);BOOL enabled=readyPhase&&[a[@"enabled"] boolValue];NSMutableDictionary *item=[WOHMenuItem(k,label,CGRectMake(r.x,r.y,r.w,r.h),enabled) mutableCopy];item[@"teaArt"]=@YES;item[@"opacity"]=@(woh_ios::frontendOpacity([a[@"alpha"] doubleValue]));item[@"appearanceEnabled"]=@(!readyPhase||enabled);[items addObject:item];}}
 }

 else{
 NSMutableDictionary *byRow=[NSMutableDictionary new];if(music)for(NSDictionary *row in _rows)if(Num(row[@"row"]))byRow[row[@"row"]]=row;
 for(int i=0;i<limit;i++){NSInteger ix=page*limit+i;NSDictionary *row=music?byRow[@(ix)]:ix<(NSInteger)_rows.count?Dict(_rows[ix]):nil;if(!row)continue;BOOL unlocked=[row[@"unlocked"] boolValue];int idValue=[row[music?@"row":@"id"] intValue];auto r=music?woh_ios::musicTrackRect(i):woh_ios::archiveEntryRect(i);NSString *label=unlocked?(music?[NSString stringWithFormat:@"Track %02d",idValue+1]:Str(row[@"label"])):@"未解锁";
 NSMutableDictionary *item=[WOHMenuItem([NSString stringWithFormat:@"row%d",idValue],label,CGRectMake(r.x,r.y,r.w,r.h),unlocked&&ready) mutableCopy];item[music?@"musicTrack":@"archiveEntry"]=@YES;if(music)item[@"currentTrack"]=@([_model[@"row"] intValue]==idValue);NSUInteger position=items.count;[items addObject:item];if(!unlocked)continue;
 NSString *name=Str(row[music?@"atlas":@"preview"]);if(!woh_ios::extraResource(name.UTF8String))continue;CGRect crop=CGRectZero;if(music){NSArray *a=Rows(row[@"crop"]);if(a.count!=4||!Num(a[0])||!Num(a[1])||!Num(a[2])||!Num(a[3]))continue;int x=[a[0] intValue],y=[a[1] intValue],w=[a[2] intValue],h=[a[3] intValue];if(!woh_ios::musicCrop(x,y,w,h))continue;crop=CGRectMake(x,y,w,h);}
 NSString *cache=[NSString stringWithFormat:@"%@/%@/%@",token,name,NSStringFromCGRect(crop)];UIImage *image=[_images objectForKey:cache];if(image)item[@"thumbnail"]=image;else [requests addObject:@[@(position),name,[NSValue valueWithCGRect:crop],cache]];
 }
 if(music){NSArray *keys=@[@"previous",@"play",@"stop",@"next",@"repeat"],*names=@[@"上一首",@"播放",@"停止",@"下一首",@"循环"];for(NSUInteger i=0;i<keys.count;i++){NSMutableDictionary *button=[WOHMenuItem(keys[i],names[i],CGRectMake(605+i*143,895,137,76),ready&&(i!=1||[_model[@"selected"] intValue]>=0)) mutableCopy];button[@"musicColumn"]=@(i);if(i==4)button[@"selected"]=_model[@"repeat"]?:@NO;[items addObject:button];}}
 [items addObject:[WOHMenuItem(@"prevPage",@"‹",CGRectMake(90,975,170,80),page>0&&ready) mutableCopy]];NSMutableDictionary *index=[WOHMenuItem(@"pageInfo",[NSString stringWithFormat:@"%ld / %ld",(long)page+1,(long)pages],CGRectMake(280,975,220,80),NO) mutableCopy];index[@"viewPage"]=@(page);index[@"current"]=@YES;[items addObject:index];[items addObject:[WOHMenuItem(@"nextPage",@"›",CGRectMake(520,975,170,80),page+1<pages&&ready) mutableCopy]];[items addObject:[WOHMenuItem(@"back",@"Back",CGRectMake(1590,975,260,80),ready) mutableCopy]];
 }
 _listView.items=items;_listView.onSelect=^(NSString *key){ExtraPanel *s=weakSelf;if(!s||s->_listGeneration!=generation||s->_listView.hidden)return;if([key isEqual:@"prevPage"]||[key isEqual:@"nextPage"]){[s showListPage:page+([key isEqual:@"nextPage"]?1:-1)];return;}if([key isEqual:@"back"]&&!modal){[s->_listView playExitWithCompletion:^{if([s->_artToken isEqual:token])[s action:@"back"];}];return;}if([key isEqual:@"slot"]){if(s.onSave)s.onSave();return;}if([key hasPrefix:@"row"]){int r=[[key substringFromIndex:3] intValue];uint64_t idValue=[s->_model[@"id"] unsignedLongLongValue];if(music){auto p=woh_ios::extraPayload(idValue,"play",r);if(!p.empty())[s send:@"musicAction" payload:[NSString stringWithUTF8String:p.c_str()]];}else if(archive&&r>=1&&r<=73)[s send:@"archivePlay" payload:[NSString stringWithFormat:@"%llu %d",(unsigned long long)idValue,r]];return;}[s action:key];};
 for(NSArray *request in requests){NSUInteger pos=[request[0] unsignedIntegerValue];NSString *name=request[1],*cache=request[3];[_scene loadExtraImage:name language:lang crop:[request[2] CGRectValue] maxSize:music?528:240 completion:^(UIImage *image){ExtraPanel *s=weakSelf;if(!s||!image||![s->_artToken isEqual:token])return;[s->_images setObject:image forKey:cache cost:(NSUInteger)(image.size.width*image.size.height*4)];if(s->_listGeneration!=generation||s->_listView.hidden)return;items[pos][@"thumbnail"]=image;s->_listView.items=items;}];}
}
- (void)setModalCovered:(BOOL)covered {_modalCovered=covered;if([_kind isEqual:@"modal"]){_listView.hidden=covered;if(!covered)[_listView setNeedsDisplay];}}
- (void)update:(NSDictionary *)state {
 NSString *kind=nil;NSDictionary *model=nil;for(NSString *key in @[@"gallery",@"musicRoom",@"archive",@"modal"]){NSDictionary *candidate=Dict(state[key]);if(candidate&&Num(candidate[@"id"])&&[candidate[@"id"] unsignedLongLongValue]>0){kind=key;model=candidate;break;}}
 NSString *language=Str(state[@"language"]),*epoch=Str(state[@"runtimeEpoch"]);
 if(!model){if(self.hidden&&!_model)return;[_scene clearPCMenuForOwner:_preview];++_galleryGeneration;++_listGeneration;_galleryGrid.hidden=YES;_galleryGrid.items=@[];_galleryArtToken=nil;[_galleryGrid configureOriginalArt:nil loader:nil];_listView.hidden=YES;_listView.items=@[];_listToken=nil;[_listView configureOriginalArt:nil loader:nil];self.hidden=YES;_fullCG=NO;_artToken=nil;_model=nil;_kind=nil;_rows=@[];_previewToken=nil;_preview.image=nil;[_images removeAllObjects];return;}
 BOOL wasFullCG=_fullCG;BOOL changed=![_kind isEqual:kind]||![_model[@"id"] isEqual:model[@"id"]]||![_epoch isEqual:epoch]||![_language isEqual:language];if(!changed&&[_model isEqual:model])return;
 if(changed){[_images removeAllObjects];_previewToken=nil;_preview.image=nil;_galleryPage=0;_galleryArtToken=nil;_listPage=0;_listToken=nil;_archiveGroup=-1;_archivePage=0;_archiveStory=0;}
 _kind=[kind copy];_model=model;_language=[language copy];_epoch=[epoch copy];_artToken=[NSString stringWithFormat:@"%@/%@/%@/%@",epoch,language,kind,model[@"id"]];self.hidden=NO;_fullCG=[kind isEqual:@"gallery"]&&[model[@"group"] intValue]>=0;BOOL list=![_kind isEqual:@"gallery"];_listView.hidden=!list||(_modalCovered&&[kind isEqual:@"modal"]);_galleryGrid.hidden=list||_fullCG;_preview.hidden=!_fullCG;++_galleryGeneration;++_listGeneration;
 if(!_fullCG){[_scene clearPCMenuForOwner:_preview];self.backgroundColor=UIColor.clearColor;}
 else if(!_previewToken.length){self.backgroundColor=UIColor.blackColor;_preview.backgroundColor=UIColor.blackColor;}
 if([kind isEqual:@"gallery"]){_rows=Rows(model[@"groups"]);if(!_fullCG){_previewToken=nil;_preview.image=nil;[self showGalleryPage:_galleryPage];if(wasFullCG)[_galleryGrid playEntrance];return;}_preview.hidden=NO;__weak ExtraPanel *weakSelf=self;for(NSDictionary *v in Rows(model[@"variants"])){if(![v[@"index"] isEqual:model[@"variant"]])continue;NSString *name=Str(v[@"name"]),*token=[NSString stringWithFormat:@"%@/%@",_artToken,name];if(![_previewToken isEqual:token]){_previewToken=token;_preview.image=nil;[_scene clearPCMenuForOwner:_preview];self.backgroundColor=UIColor.blackColor;_preview.backgroundColor=UIColor.blackColor;[_scene loadExtraImage:name language:language crop:CGRectZero maxSize:1920 completion:^(UIImage *image){ExtraPanel *s=weakSelf;if(!s||!s->_fullCG||![s->_previewToken isEqual:token])return;
 WOHFrontendDraw d;d.solid({0,0,1920,1080},0,0,0);bool gpu=d.full(image,{0,0,1920,1080},true)&&[s->_scene showFrontendSprites:d.sprites images:d.images style:@"fullCG" owner:s->_preview];
 s.backgroundColor=gpu?UIColor.clearColor:UIColor.blackColor;s->_preview.backgroundColor=gpu?UIColor.clearColor:UIColor.blackColor;s->_preview.image=gpu?nil:image;}];}break;}return;}
 _rows=Rows(model[[kind isEqual:@"musicRoom"]?@"tracks":@"entries"]);[self showListPage:_listPage];
}
@end
