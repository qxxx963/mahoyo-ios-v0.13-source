#import "ExtraPanel.h"
#import "SceneView.h"
#import "GameOverlay.h"
#include "ExtraFrontend.h"
#include "GameCanvas.h"
#include "PCFrontendLayout.h"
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
 WOHGameOverlay *_listView; NSInteger _listPage; NSUInteger _listGeneration; NSString *_listToken;
 NSString *_artToken;
 BOOL _fullCG;
 NSString *_previewToken;
 WOHGameOverlay *_galleryGrid; NSInteger _galleryPage; NSUInteger _galleryGeneration; NSString *_galleryArtToken;
 NSCache<NSString *,UIImage *> *_images;
}
- (instancetype)initWithScene:(SceneView *)scene {
 if(!(self=[super initWithFrame:CGRectZero]))return nil;
 _scene=scene;self.backgroundColor=[UIColor colorWithRed:.035 green:.055 blue:.09 alpha:.98];self.hidden=YES;
 _canvas=[UIView new];_canvas.clipsToBounds=YES;[self addSubview:_canvas];
 _images=[NSCache new];_images.totalCostLimit=20*1024*1024;_images.countLimit=100;
 _listView=[[WOHGameOverlay alloc]initWithFrame:CGRectZero];[_canvas addSubview:_listView];
 _preview=[UIImageView new];_preview.contentMode=UIViewContentModeScaleAspectFit;_preview.backgroundColor=UIColor.blackColor;_preview.hidden=YES;[_canvas addSubview:_preview];
 _galleryGrid=[[WOHGameOverlay alloc]initWithFrame:CGRectZero];_galleryGrid.hidden=YES;_galleryGrid.heading=@"CG 鉴赏";[_canvas addSubview:_galleryGrid];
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
 if(![_galleryArtToken isEqual:token]){_galleryArtToken=token;[_galleryGrid configureOriginalArt:@"gallery" loader:^(NSString *name,void (^completion)(UIImage *)){ExtraPanel *s=weakSelf;if(!s){completion(nil);return;}[s->_scene loadExtraImage:name language:lang crop:CGRectZero maxSize:1920 completion:completion];}];}
 NSMutableDictionary *byID=[NSMutableDictionary new];for(id obj in _rows){NSDictionary *row=Dict(obj);if(Num(row[@"id"]))byID[row[@"id"]]=row;}
 NSMutableArray<NSMutableDictionary *> *items=[NSMutableArray new];NSMutableArray<NSArray *> *requests=[NSMutableArray new];
 for(int i=0;i<woh_ios::galleryPageSize;++i){int gid=woh_ios::galleryIdAt((int)page,i);NSDictionary *row=byID[@(gid)];BOOL unlocked=[row[@"count"] intValue]>0;auto r=woh_ios::galleryCardRect(i);NSMutableDictionary *item=[WOHMenuItem([NSString stringWithFormat:@"g%d",gid],unlocked?@"读取中":@"未解锁",CGRectMake(r.x,r.y,r.w,r.h),unlocked) mutableCopy];item[@"cg"]=@YES;item[@"locked"]=@(!unlocked);item[@"focus"]=@([_model[@"focus"] intValue]==gid);[items addObject:item];
  if(unlocked){NSString *name=Str(row[@"preview"]);if(!woh_ios::extraResource(name.UTF8String))continue;NSString *cacheKey=[NSString stringWithFormat:@"%@/%@/gallery/%@",_epoch,_language,name];UIImage *cached=[_images objectForKey:cacheKey];if(cached)item[@"thumbnail"]=cached;else [requests addObject:@[@(i),name,cacheKey]];}
 }
 [items addObject:[WOHMenuItem(@"prev",@"‹",CGRectMake(8,968,80,76),page>0) mutableCopy]];
 for(int i=0;i<woh_ios::galleryPageCount;++i){NSMutableDictionary *item=[WOHMenuItem([NSString stringWithFormat:@"p%d",i],[NSString stringWithFormat:@"%d",i+1],CGRectMake(90+i*76,968,76,78),YES) mutableCopy];item[@"cgPage"]=@(i);item[@"current"]=@(i==page);[items addObject:item];}
 [items addObject:[WOHMenuItem(@"next",@"›",CGRectMake(1690,968,80,76),page+1<woh_ios::galleryPageCount) mutableCopy]];[items addObject:[WOHMenuItem(@"back",@"返回",CGRectMake(1780,974,132,64),YES) mutableCopy]];
 _galleryGrid.items=items;
 _galleryGrid.onSelect=^(NSString *key){ExtraPanel *s=weakSelf;if(!s||s->_galleryGeneration!=generation||s->_galleryGrid.hidden)return;if([key isEqual:@"back"]){[s action:@"back"];return;}if([key isEqual:@"prev"]||[key isEqual:@"next"]){[s showGalleryPage:page+([key isEqual:@"next"]?1:-1)];return;}if([key hasPrefix:@"p"]){[s showGalleryPage:[[key substringFromIndex:1] integerValue]];return;}if([key hasPrefix:@"g"]){int gid=[[key substringFromIndex:1] intValue];auto payload=woh_ios::extraPayload([s->_model[@"id"] unsignedLongLongValue],"select",gid);if(!payload.empty())[s send:@"galleryAction" payload:[NSString stringWithUTF8String:payload.c_str()]];}};
 for(NSArray *request in requests){NSUInteger cell=[request[0] unsignedIntegerValue];NSString *name=request[1],*cacheKey=request[2];
  void (^received)(UIImage *)=^(UIImage *image){ExtraPanel *s=weakSelf;if(!s||!image||s->_galleryGeneration!=generation||s->_galleryGrid.hidden||![s->_artToken isEqual:token])return;[s->_images setObject:image forKey:cacheKey cost:(NSUInteger)(image.size.width*image.size.height*4)];items[cell][@"thumbnail"]=image;s->_galleryGrid.items=items;};
  [self->_scene loadExtraImage:[@"th_" stringByAppendingString:name] language:lang crop:CGRectZero maxSize:360 completion:^(UIImage *image){ExtraPanel *s=weakSelf;if(!s||s->_galleryGeneration!=generation||s->_galleryGrid.hidden)return;if(image)received(image);else [s->_scene loadExtraImage:name language:lang crop:CGRectZero maxSize:360 completion:received];}];
 }
}
- (void)showListPage:(NSInteger)page {
 BOOL music=[_kind isEqual:@"musicRoom"],archive=[_kind isEqual:@"archive"],modal=[_kind isEqual:@"modal"];
 int limit=music?woh_ios::musicPageSize:woh_ios::archivePageSize;NSInteger pages=music?woh_ios::musicPageCount:MAX(1,(NSInteger)((_rows.count+limit-1)/limit));
 if(page<0||page>=pages)return;_listPage=page;NSUInteger generation=++_listGeneration;_listView.hidden=NO;
 NSString *token=[_artToken copy],*lang=[_language copy];__weak ExtraPanel *weakSelf=self;
 if(![_listToken isEqual:token]){_listToken=token;_listView.heading=music?@"音乐鉴赏":archive?@"书库":@"茶会";_listView.subtitle=@"";[_listView configureOriginalArt:music?@"music":archive?@"archive":@"choice" loader:^(NSString *name,void (^done)(UIImage *)){ExtraPanel *s=weakSelf;if(!s){done(nil);return;}[s->_scene loadExtraImage:name language:lang crop:CGRectZero maxSize:1920 completion:done];}];[_listView playEntrance];}
 NSMutableArray<NSMutableDictionary *> *items=[NSMutableArray new];NSMutableArray *requests=[NSMutableArray new];BOOL ready=![_model[@"phase"] isEqual:@"closing"];
 if(modal){NSString *phase=Str(_model[@"phase"]);if([phase isEqual:@"saving"]){[items addObject:[WOHMenuItem(@"slot",@"选择存档槽",CGRectMake(620,370,680,116),YES) mutableCopy]];[items addObject:[WOHMenuItem(@"save-return",@"返回茶会",CGRectMake(620,520,680,116),YES) mutableCopy]];}else {int n=0;for(NSDictionary *a in Rows(_model[@"actions"])){NSString *k=Str(a[@"id"]),*label=@{@"archive":@"书库",@"save":@"贴上浮签",@"title":@"返回封面",@"next":@"下一章"}[k];if(!label)continue;[items addObject:[WOHMenuItem(k,label,CGRectMake(620,260+n++*145,680,116),[a[@"enabled"] boolValue]) mutableCopy]];}}}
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
 _listView.items=items;_listView.onSelect=^(NSString *key){ExtraPanel *s=weakSelf;if(!s||s->_listGeneration!=generation||s->_listView.hidden)return;if([key isEqual:@"prevPage"]||[key isEqual:@"nextPage"]){[s showListPage:page+([key isEqual:@"nextPage"]?1:-1)];return;}if([key isEqual:@"slot"]){if(s.onSave)s.onSave();return;}if([key hasPrefix:@"row"]){int r=[[key substringFromIndex:3] intValue];uint64_t idValue=[s->_model[@"id"] unsignedLongLongValue];if(music){auto p=woh_ios::extraPayload(idValue,"play",r);if(!p.empty())[s send:@"musicAction" payload:[NSString stringWithUTF8String:p.c_str()]];}else if(archive&&r>=1&&r<=73)[s send:@"archivePlay" payload:[NSString stringWithFormat:@"%llu %d",(unsigned long long)idValue,r]];return;}[s action:key];};
 for(NSArray *request in requests){NSUInteger pos=[request[0] unsignedIntegerValue];NSString *name=request[1],*cache=request[3];[_scene loadExtraImage:name language:lang crop:[request[2] CGRectValue] maxSize:music?528:240 completion:^(UIImage *image){ExtraPanel *s=weakSelf;if(!s||!image||![s->_artToken isEqual:token])return;[s->_images setObject:image forKey:cache cost:(NSUInteger)(image.size.width*image.size.height*4)];if(s->_listGeneration!=generation||s->_listView.hidden)return;items[pos][@"thumbnail"]=image;s->_listView.items=items;}];}
}
- (void)update:(NSDictionary *)state {
 NSString *kind=nil;NSDictionary *model=nil;for(NSString *key in @[@"gallery",@"musicRoom",@"archive",@"modal"]){NSDictionary *candidate=Dict(state[key]);if(candidate&&Num(candidate[@"id"])&&[candidate[@"id"] unsignedLongLongValue]>0){kind=key;model=candidate;break;}}
 NSString *language=Str(state[@"language"]),*epoch=Str(state[@"runtimeEpoch"]);
 if(!model){if(self.hidden&&!_model)return;++_galleryGeneration;++_listGeneration;_galleryGrid.hidden=YES;_galleryGrid.items=@[];_galleryArtToken=nil;[_galleryGrid configureOriginalArt:nil loader:nil];_listView.hidden=YES;_listView.items=@[];_listToken=nil;[_listView configureOriginalArt:nil loader:nil];self.hidden=YES;_fullCG=NO;_artToken=nil;_model=nil;_kind=nil;_rows=@[];_previewToken=nil;_preview.image=nil;[_images removeAllObjects];return;}
 BOOL changed=![_kind isEqual:kind]||![_model[@"id"] isEqual:model[@"id"]]||![_epoch isEqual:epoch]||![_language isEqual:language];if(!changed&&[_model isEqual:model])return;
 if(changed){[_images removeAllObjects];_previewToken=nil;_preview.image=nil;_galleryPage=0;_galleryArtToken=nil;_listPage=0;_listToken=nil;}
 _kind=[kind copy];_model=model;_language=[language copy];_epoch=[epoch copy];_artToken=[NSString stringWithFormat:@"%@/%@/%@/%@",epoch,language,kind,model[@"id"]];self.hidden=NO;_fullCG=[kind isEqual:@"gallery"]&&[model[@"group"] intValue]>=0;_listView.hidden=YES;_galleryGrid.hidden=YES;_preview.hidden=YES;++_galleryGeneration;++_listGeneration;self.backgroundColor=_fullCG?UIColor.blackColor:[UIColor colorWithRed:.035 green:.055 blue:.09 alpha:.98];
 if([kind isEqual:@"gallery"]){_rows=Rows(model[@"groups"]);if(!_fullCG){_previewToken=nil;_preview.image=nil;[self showGalleryPage:_galleryPage];return;}_preview.hidden=NO;__weak ExtraPanel *weakSelf=self;for(NSDictionary *v in Rows(model[@"variants"])){if(![v[@"index"] isEqual:model[@"variant"]])continue;NSString *name=Str(v[@"name"]),*token=[NSString stringWithFormat:@"%@/%@",_artToken,name];if(![_previewToken isEqual:token]){_previewToken=token;_preview.image=nil;[_scene loadExtraImage:name language:language crop:CGRectZero maxSize:1920 completion:^(UIImage *image){ExtraPanel *s=weakSelf;if(s&&[s->_previewToken isEqual:token])s->_preview.image=image;}];}break;}return;}
 _rows=Rows(model[[kind isEqual:@"musicRoom"]?@"tracks":@"entries"]);[self showListPage:_listPage];
}
@end
