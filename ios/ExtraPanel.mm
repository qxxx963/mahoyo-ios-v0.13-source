#import "ExtraPanel.h"
#import "SceneView.h"
#include "ExtraFrontend.h"
static NSDictionary *Dict(id x){return [x isKindOfClass:NSDictionary.class]?x:nil;}
static NSArray *Rows(id x){return [x isKindOfClass:NSArray.class]?x:@[];}
static NSString *Str(id x){return [x isKindOfClass:NSString.class]?x:@"";}
static BOOL Num(id x){return [x isKindOfClass:NSNumber.class];}
@interface WOHExtraCell : UITableViewCell
@property(nonatomic,copy) NSString *imageToken;
@end
@implementation WOHExtraCell
- (void)prepareForReuse{[super prepareForReuse];self.imageToken=nil;self.imageView.image=nil;}
@end
@implementation ExtraPanel {
 __weak SceneView *_scene;
 NSDictionary *_model;
 NSString *_kind,*_language,*_epoch;
 NSArray *_rows;
 UITableView *_table;
 UILabel *_heading;
 UIImageView *_preview;
 UIStackView *_buttons;
 NSString *_previewToken;
 NSCache<NSString *,UIImage *> *_images;
}
- (instancetype)initWithScene:(SceneView *)scene {
 if(!(self=[super initWithFrame:CGRectZero]))return nil;
 _scene=scene;self.backgroundColor=[UIColor colorWithWhite:.06 alpha:.97];self.hidden=YES;
 _images=[NSCache new];_images.totalCostLimit=20*1024*1024;_images.countLimit=100;
 _heading=[UILabel new];_heading.textColor=UIColor.whiteColor;_heading.font=[UIFont boldSystemFontOfSize:21];_heading.textAlignment=NSTextAlignmentCenter;
 _table=[[UITableView alloc]initWithFrame:CGRectZero style:UITableViewStylePlain];_table.backgroundColor=UIColor.clearColor;_table.rowHeight=68;_table.dataSource=self;_table.delegate=self;[_table registerClass:WOHExtraCell.class forCellReuseIdentifier:@"extra"];
 _preview=[UIImageView new];_preview.contentMode=UIViewContentModeScaleAspectFit;_preview.backgroundColor=UIColor.blackColor;_preview.hidden=YES;
 _buttons=[UIStackView new];_buttons.axis=UILayoutConstraintAxisHorizontal;_buttons.distribution=UIStackViewDistributionFillEqually;_buttons.spacing=6;
 UIStackView *layout=[[UIStackView alloc]initWithArrangedSubviews:@[_heading,_table,_preview,_buttons]];layout.axis=UILayoutConstraintAxisVertical;layout.spacing=6;layout.translatesAutoresizingMaskIntoConstraints=NO;[self addSubview:layout];
 [NSLayoutConstraint activateConstraints:@[[layout.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:12],[layout.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-12],[layout.topAnchor constraintEqualToAnchor:self.topAnchor constant:10],[layout.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-10],[_heading.heightAnchor constraintEqualToConstant:30],[_buttons.heightAnchor constraintEqualToConstant:44]]];return self;
}
- (void)button:(NSString *)title enabled:(BOOL)enabled block:(void (^)(void))block {
 UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];[b setTitle:title forState:UIControlStateNormal];[b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];b.titleLabel.font=[UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];b.backgroundColor=[UIColor colorWithWhite:.22 alpha:1];b.layer.cornerRadius=6;b.enabled=enabled;b.alpha=enabled?1:.4;[b addAction:[UIAction actionWithHandler:^(__unused UIAction *a){block();}] forControlEvents:UIControlEventTouchUpInside];[_buttons addArrangedSubview:b];
}
- (void)send:(NSString *)type payload:(NSString *)payload {if(payload.length&&self.onAction)self.onAction(type,payload);}
- (void)action:(NSString *)name {
 uint64_t idValue=[_model[@"id"] unsignedLongLongValue];if(!idValue)return;
 if([_kind isEqual:@"gallery"]){auto p=woh_ios::extraPayload(idValue,name.UTF8String,[_model[@"group"] intValue]);if(!p.empty())[self send:@"galleryAction" payload:[NSString stringWithUTF8String:p.c_str()]];}
 else if([_kind isEqual:@"musicRoom"]){if([name isEqual:@"next"]||[name isEqual:@"previous"])[self send:@"musicAction" payload:[NSString stringWithFormat:@"%llu %@",(unsigned long long)idValue,name]];else{auto p=woh_ios::extraPayload(idValue,name.UTF8String,[_model[@"selected"] intValue]);if(!p.empty())[self send:@"musicAction" payload:[NSString stringWithUTF8String:p.c_str()]];}}
 else if([_kind isEqual:@"archive"]&&[name isEqual:@"back"])[self send:@"archiveBack" payload:[NSString stringWithFormat:@"%llu",(unsigned long long)idValue]];
 else if([_kind isEqual:@"modal"]&&Num(_model[@"revision"]))[self send:@"modalAction" payload:[NSString stringWithFormat:@"%llu %@ %@",(unsigned long long)idValue,_model[@"revision"],name]];
}
- (void)update:(NSDictionary *)state {
 NSString *kind=nil;NSDictionary *model=nil;for(NSString *key in @[@"gallery",@"musicRoom",@"archive",@"modal"]){NSDictionary *candidate=Dict(state[key]);if(candidate&&Num(candidate[@"id"])&&[candidate[@"id"] unsignedLongLongValue]>0){kind=key;model=candidate;break;}}
 NSString *language=Str(state[@"language"]),*epoch=Str(state[@"runtimeEpoch"]);
 if(!model){if(self.hidden&&!_model)return;self.hidden=YES;_model=nil;_kind=nil;_rows=@[];_previewToken=nil;_preview.image=nil;[_images removeAllObjects];[_table reloadData];return;}
 BOOL changedKind=![_kind isEqual:kind]||![_model[@"id"] isEqual:model[@"id"]]||![_epoch isEqual:epoch]||![_language isEqual:language];
 if(!changedKind&&[_model isEqual:model])return;
 if(changedKind){[_images removeAllObjects];_previewToken=nil;_preview.image=nil;}
 _kind=[kind copy];_model=model;_language=[language copy];_epoch=[epoch copy];self.hidden=NO;
 NSArray *oldRows=_rows;BOOL wasHidden=_table.hidden;_table.hidden=NO;_preview.hidden=YES;for(UIView *v in [_buttons.arrangedSubviews copy]){[_buttons removeArrangedSubview:v];[v removeFromSuperview];}
 __weak ExtraPanel *weakSelf=self;
 if([kind isEqual:@"gallery"]){BOOL selected=[model[@"group"] intValue]>=0;_heading.text=selected?@"CG 鉴赏 · 全图":@"CG 鉴赏";_rows=Rows(model[@"groups"]);_table.hidden=selected;_preview.hidden=!selected;
  if(selected){for(id obj in Rows(model[@"variants"])){NSDictionary *v=Dict(obj);if(Num(v[@"index"])&&[v[@"index"] isEqual:model[@"variant"]]){NSString *name=Str(v[@"name"]);NSString *token=[NSString stringWithFormat:@"%@/%@/%@/%@",epoch,model[@"id"],language,name];if(![_previewToken isEqual:token]){_previewToken=token;_preview.image=nil;[_scene loadExtraImage:name language:language crop:CGRectZero maxSize:1920 completion:^(UIImage *image){ExtraPanel *s=weakSelf;if(s&&[s->_previewToken isEqual:token])s->_preview.image=image;}];}break;}}
   [self button:@"上一张" enabled:YES block:^{[weakSelf action:@"previous"];}];[self button:@"下一张" enabled:YES block:^{[weakSelf action:@"next"];}];}
  else{_previewToken=nil;_preview.image=nil;}
 }else if([kind isEqual:@"musicRoom"]){_heading.text=[NSString stringWithFormat:@"音乐鉴赏 · %@",Str(model[@"phase"])];_rows=Rows(model[@"tracks"]);BOOL enabled=![model[@"phase"] isEqual:@"closing"];[self button:@"上一首" enabled:enabled block:^{[weakSelf action:@"previous"];}];[self button:@"下一首" enabled:enabled block:^{[weakSelf action:@"next"];}];[self button:@"停止" enabled:enabled block:^{[weakSelf action:@"stop"];}];[self button:[model[@"repeat"] boolValue]?@"循环✓":@"循环" enabled:enabled block:^{[weakSelf action:@"repeat"];}];}
 else if([kind isEqual:@"archive"]){_heading.text=@"书库 · 剧情章节";_rows=Rows(model[@"entries"]);}
 else{_heading.text=@"茶会 · 章节间休息";_rows=@[];_table.hidden=NO;NSString *phase=Str(model[@"phase"]);if([phase isEqual:@"saving"]){[self button:@"选择存档槽" enabled:YES block:^{ExtraPanel *s=weakSelf;if(s.onSave)s.onSave();}];[self button:@"返回茶会" enabled:YES block:^{[weakSelf action:@"save-return"];}];}else for(id obj in Rows(model[@"actions"])){NSDictionary *a=Dict(obj);NSString *name=Str(a[@"id"]);NSString *label=@{@"archive":@"书库",@"save":@"存档",@"title":@"标题",@"next":@"下一章"}[name];if(label)[self button:label enabled:[a[@"enabled"] boolValue] block:^{[weakSelf action:name];}];}}
 if(![kind isEqual:@"modal"])[self button:@"返回" enabled:![model[@"phase"] isEqual:@"closing"] block:^{[weakSelf action:@"back"];}];
 if(changedKind||wasHidden!=_table.hidden||![oldRows isEqual:_rows])[ _table reloadData];else if([kind isEqual:@"musicRoom"]){for(UITableViewCell *cell in _table.visibleCells){NSIndexPath *idx=[_table indexPathForCell:cell];cell.accessoryType=idx&&idx.row==[model[@"row"] integerValue]?UITableViewCellAccessoryCheckmark:UITableViewCellAccessoryNone;}}
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section{return MIN(_rows.count,420u);}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
 WOHExtraCell *cell=[tableView dequeueReusableCellWithIdentifier:@"extra" forIndexPath:indexPath];NSDictionary *row=Dict(_rows[indexPath.row]);BOOL gallery=[_kind isEqual:@"gallery"],music=[_kind isEqual:@"musicRoom"];BOOL unlocked=gallery?[row[@"count"] intValue]>0:[row[@"unlocked"] boolValue];
 NSString *label=gallery?[NSString stringWithFormat:@"CG %@ · %@ 张",row[@"id"],row[@"count"]]:music?[NSString stringWithFormat:@"Track %02d",[row[@"row"] intValue]+1]:Str(row[@"label"]);if(!unlocked)label=@"🔒 未解锁";cell.textLabel.text=label;cell.textLabel.textColor=unlocked?UIColor.whiteColor:UIColor.grayColor;cell.textLabel.numberOfLines=2;cell.backgroundColor=[UIColor colorWithWhite:.10 alpha:1];cell.selectionStyle=unlocked?UITableViewCellSelectionStyleDefault:UITableViewCellSelectionStyleNone;cell.accessoryType=music&&[row[@"row"] isEqual:_model[@"row"]]?UITableViewCellAccessoryCheckmark:UITableViewCellAccessoryNone;cell.imageView.image=nil;cell.imageToken=nil;
 if(!unlocked)return cell;NSString *name=Str(row[music?@"atlas":@"preview"]);CGRect crop=CGRectZero;
 if(music){NSArray *rect=Rows(row[@"crop"]);if(rect.count!=4)return cell;for(id n in rect)if(!Num(n))return cell;int x=[rect[0] intValue],y=[rect[1] intValue],w=[rect[2] intValue],h=[rect[3] intValue];if(!woh_ios::musicCrop(x,y,w,h))return cell;crop=CGRectMake(x,y,w,h);}
 if(!name.length||!woh_ios::extraResource(name.UTF8String))return cell;
 NSString *token=[NSString stringWithFormat:@"%@/%@/%@/%@",_epoch,_language,name,NSStringFromCGRect(crop)];cell.imageToken=token;UIImage *cached=[_images objectForKey:token];if(cached){cell.imageView.image=cached;return cell;}
 __weak WOHExtraCell *weakCell=cell;__weak ExtraPanel *weakSelf=self;NSString *epoch=[_epoch copy],*language=[_language copy];[_scene loadExtraImage:name language:language crop:crop maxSize:(music?420:160) completion:^(UIImage *image){ExtraPanel *s=weakSelf;WOHExtraCell *c=weakCell;if(!s||!image||s.hidden||![s->_epoch isEqual:epoch]||![s->_language isEqual:language])return;[s->_images setObject:image forKey:token cost:(NSUInteger)(image.size.width*image.size.height*4)];if([c.imageToken isEqual:token]){c.imageView.image=image;[c setNeedsLayout];}}];return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
 [tableView deselectRowAtIndexPath:indexPath animated:YES];if(indexPath.row>=_rows.count)return;NSDictionary *row=Dict(_rows[indexPath.row]);uint64_t idValue=[_model[@"id"] unsignedLongLongValue];if(!idValue)return;
 if([_kind isEqual:@"gallery"]&&[row[@"count"] intValue]>0&&Num(row[@"id"])){auto p=woh_ios::extraPayload(idValue,"select",[row[@"id"] intValue]);if(!p.empty())[self send:@"galleryAction" payload:[NSString stringWithUTF8String:p.c_str()]];}
 else if([_kind isEqual:@"musicRoom"]&&[row[@"unlocked"] boolValue]&&Num(row[@"row"])&&![_model[@"phase"] isEqual:@"closing"]){auto p=woh_ios::extraPayload(idValue,"play",[row[@"row"] intValue]);if(!p.empty())[self send:@"musicAction" payload:[NSString stringWithUTF8String:p.c_str()]];}
 else if([_kind isEqual:@"archive"]&&[row[@"unlocked"] boolValue]&&Num(row[@"id"])&&[row[@"id"] intValue]>=1&&[row[@"id"] intValue]<=73)[self send:@"archivePlay" payload:[NSString stringWithFormat:@"%llu %@",(unsigned long long)idValue,row[@"id"]]];
}
@end
