#import "NativeTextRenderer.h"
#import <CoreText/CoreText.h>
#include "NativeText.h"
#include "GPUTextAtlas.h"
#include "NativeBitmapFont.h"
#include "PackedAssets.h"
#include "KnifeFrontendGeometry.h"
#include <map>
#include <algorithm>
using namespace woh_ios::text;
static String U16(NSString *s){String out(s.length,u'\0');if(!out.empty())[s getCharacters:reinterpret_cast<unichar *>(out.data()) range:NSMakeRange(0,s.length)];return out;}
static NSString *NS(View s){if(s.empty())return @"";return [[NSString alloc] initWithCharacters:reinterpret_cast<const unichar *>(s.data()) length:s.size()];}
static double Number(NSDictionary *d,NSString *key,double def){id v=d[key];if(![v isKindOfClass:NSNumber.class])return def;double n=[v doubleValue];return std::isfinite(n)?n:def;}
static UIColor *Ink(uint32_t rgb,CGFloat a=1){return [UIColor colorWithRed:((rgb>>16)&255)/255. green:((rgb>>8)&255)/255. blue:(rgb&255)/255. alpha:std::clamp(a,0.,1.)];}
static UIColor *ItemColor(id v){if([v isKindOfClass:NSNumber.class])return Ink([v unsignedIntValue]);if([v isKindOfClass:NSString.class]&&[v length]==7&&[v hasPrefix:@"#"]){unsigned n=0;NSScanner *sc=[NSScanner scannerWithString:[v substringFromIndex:1]];if([sc scanHexInt:&n]&&sc.isAtEnd)return Ink(n);}return UIColor.whiteColor;}
static NSMutableDictionary<NSString *,NSString *> *CustomFaces;
static NSUInteger FontRevision=0;
static NSURL *FontRoot(){NSURL *base=[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;return [base URLByAppendingPathComponent:@"MahoyoFonts" isDirectory:YES];}
static NSString *FontError= @"MahoyoFont";
static BOOL FontFail(NSError **error,NSString *message){if(error)*error=[NSError errorWithDomain:FontError code:1 userInfo:@{NSLocalizedDescriptionKey:message}];return NO;}
static BOOL ValidLanguage(NSString *lang){return [@[@"zh-Hans",@"zh-Hant",@"ja",@"en"] containsObject:lang];}
static NSString *RegisterFont(NSURL *url){
 CFArrayRef raw=CTFontManagerCreateFontDescriptorsFromURL((__bridge CFURLRef)url);if(!raw)return nil;NSArray *descs=CFBridgingRelease(raw);if(!descs.count)return nil;
 CTFontDescriptorRef d=(__bridge CTFontDescriptorRef)descs.firstObject;NSString *name=CFBridgingRelease(CTFontDescriptorCopyAttribute(d,kCTFontNameAttribute));if(!name.length)return nil;
 CFErrorRef issue=NULL;BOOL ok=CTFontManagerRegisterFontsForURL((__bridge CFURLRef)url,kCTFontManagerScopeProcess,&issue);if(issue)CFRelease(issue);
 if(!ok){
   // A same-name installed font is not proof that this imported file registered.
   CTFontRef existing=CTFontCreateWithName((__bridge CFStringRef)name,16,NULL);
   CFTypeRef origin=existing?CTFontCopyAttribute(existing,kCTFontURLAttribute):NULL;
   NSURL *actual=origin&&CFGetTypeID(origin)==CFURLGetTypeID()?(__bridge NSURL *)origin:nil;
   BOOL same=actual.isFileURL&&[actual.URLByStandardizingPath.path isEqual:url.URLByStandardizingPath.path];
   if(origin)CFRelease(origin);if(existing)CFRelease(existing);if(!same)return nil;
 }
 return name;
}
void WOHRestoreFonts(void){if(!CustomFaces)CustomFaces=[NSMutableDictionary new];NSDictionary *saved=[NSUserDefaults.standardUserDefaults dictionaryForKey:@"woh.customFonts"];for(NSString *lang in saved){NSString *file=saved[lang];if(!ValidLanguage(lang)||![file isKindOfClass:NSString.class]||![file.lastPathComponent isEqual:file])continue;NSString *name=RegisterFont([FontRoot() URLByAppendingPathComponent:file]);if(name.length)CustomFaces[lang]=name;}}
BOOL WOHImportFont(NSURL *url,NSString *language,NSError **error){if(!ValidLanguage(language))return FontFail(error,@"不支持的字体语言");NSString *ext=url.pathExtension.lowercaseString;if(![@[@"ttf",@"otf",@"ttc"] containsObject:ext])return FontFail(error,@"请选择 TTF、OTF 或 TTC 字体文件");
 BOOL scoped=[url startAccessingSecurityScopedResource];NSNumber *size=nil;[url getResourceValue:&size forKey:NSURLFileSizeKey error:nil];if(!size||size.unsignedLongLongValue==0||size.unsignedLongLongValue>128ull*1024*1024){if(scoped)[url stopAccessingSecurityScopedResource];return FontFail(error,@"字体大小无效（最大 128 MiB）");}
 NSFileManager *fm=NSFileManager.defaultManager;NSURL *dir=FontRoot();if(![fm createDirectoryAtURL:dir withIntermediateDirectories:YES attributes:nil error:error]){if(scoped)[url stopAccessingSecurityScopedResource];return NO;}
 NSString *file=[NSString stringWithFormat:@"%@-%@.%@",language,NSUUID.UUID.UUIDString,ext];NSURL *dst=[dir URLByAppendingPathComponent:file];BOOL copied=[fm copyItemAtURL:url toURL:dst error:error];if(scoped)[url stopAccessingSecurityScopedResource];if(!copied)return NO;
 NSString *name=RegisterFont(dst);if(!name.length){[fm removeItemAtURL:dst error:nil];return FontFail(error,@"CoreText 无法读取此字体");}
 if(!CustomFaces)CustomFaces=[NSMutableDictionary new];CustomFaces[language]=name;++FontRevision;NSMutableDictionary *saved=[[NSUserDefaults.standardUserDefaults dictionaryForKey:@"woh.customFonts"] mutableCopy]?:[NSMutableDictionary new];saved[language]=file;[NSUserDefaults.standardUserDefaults setObject:saved forKey:@"woh.customFonts"];return YES;
}
static CTFontRef Face(NSString *language,CGFloat size,BOOL italic) CF_RETURNS_RETAINED;
static CTFontRef Face(NSString *language,CGFloat size,BOOL italic){
 NSString *name=CustomFaces[language]?:@{@"ja":@"HiraMinProN-W3",@"zh-Hans":@"STSongti-SC-Regular",@"zh-Hant":@"STSongti-TC-Regular",@"en":@"TimesNewRomanPSMT"}[language];
 UIFont *ui=name?[UIFont fontWithName:name size:size]:nil;
 if(!ui){UIFontDescriptor *desc=[[UIFont systemFontOfSize:size].fontDescriptor fontDescriptorWithDesign:UIFontDescriptorSystemDesignSerif];ui=desc?[UIFont fontWithDescriptor:desc size:size]:[UIFont systemFontOfSize:size];}
 CTFontRef base=CTFontCreateWithName((__bridge CFStringRef)ui.fontName,size,NULL);
 if(!italic)return base;
 CTFontRef slant=CTFontCreateCopyWithSymbolicTraits(base,size,NULL,kCTFontItalicTrait,kCTFontItalicTrait);
 if(!slant){CGAffineTransform shear=CGAffineTransformMake(1,0,.20,1,0,0);slant=CTFontCreateCopyWithAttributes(base,size,&shear,NULL);}
 if(slant){CFRelease(base);return slant;}return base;
}
UIFont *WOHTextFont(NSString *language,CGFloat size,BOOL italic){
 if(![language isKindOfClass:NSString.class]||!ValidLanguage(language))language=@"zh-Hans";
 CTFontRef face=Face(language,size,NO);NSString *name=CFBridgingRelease(CTFontCopyPostScriptName(face));CFRelease(face);
 UIFont *result=[UIFont fontWithName:name size:size]?:[UIFont systemFontOfSize:size];if(italic){UIFontDescriptor *d=[result.fontDescriptor fontDescriptorWithSymbolicTraits:result.fontDescriptor.symbolicTraits|UIFontDescriptorTraitItalic];if(d)result=[UIFont fontWithDescriptor:d size:size];else{CGAffineTransform shear=CGAffineTransformMake(1,0,.20,1,0,0);result=[UIFont fontWithDescriptor:[result.fontDescriptor fontDescriptorWithMatrix:shear] size:size];}}return result;
}
NSUInteger WOHFontRevision(void){return FontRevision;}
static CTLineRef Line(View s, CTFontRef face,NSString *language,UIColor *fill,UIColor *outline) CF_RETURNS_RETAINED;
static CTLineRef Line(View s, CTFontRef face,NSString *language,UIColor *fill,UIColor *outline){
 NSMutableDictionary *attrs=[@{(__bridge NSString *)kCTFontAttributeName:(__bridge id)face,(__bridge NSString *)kCTLanguageAttributeName:language?:@"zh-Hans"} mutableCopy];
 if(fill)attrs[(__bridge NSString *)kCTForegroundColorAttributeName]=(__bridge id)fill.CGColor;
 if(outline){attrs[(__bridge NSString *)kCTStrokeColorAttributeName]=(__bridge id)outline.CGColor;attrs[(__bridge NSString *)kCTStrokeWidthAttributeName]=@(std::max(6.5,100./CTFontGetSize(face)));}
 NSAttributedString *a=[[NSAttributedString alloc]initWithString:NS(s) attributes:attrs];return CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)a);
}
static CGFloat Measure(View s,CTFontRef face,NSString *language){if(s.empty())return 0;CTLineRef line=Line(s,face,language,nil,nil);CGFloat w=CTLineGetTypographicBounds(line,NULL,NULL,NULL);CFRelease(line);return w;}
// Reuse shaped CoreText runs across reveal/fade frames. The key includes the
// actual font, language, text and both inks; opacity remains a context span.
@interface WOHTextLinePair : NSObject {
@public CTLineRef fillLine,edgeLine;
}
@end
@implementation WOHTextLinePair
- (void)dealloc {if(fillLine)CFRelease(fillLine);if(edgeLine)CFRelease(edgeLine);}
@end
static void Draw(NSCache<NSArray *,WOHTextLinePair *> *cache,View s,CTFontRef face,NSString *language,UIColor *fill,UIColor *outline,CGContextRef ctx,CGFloat x,CGFloat y){
 if(s.empty())return;
 NSArray *key=@[NS(s),(__bridge id)face,language,fill,(id)outline?:NSNull.null];
 WOHTextLinePair *pair=[cache objectForKey:key];
 if(!pair){pair=[WOHTextLinePair new];pair->fillLine=Line(s,face,language,fill,nil);if(outline)pair->edgeLine=Line(s,face,language,outline,outline);[cache setObject:pair forKey:key cost:512+s.size()*64];}
 CGContextSaveGState(ctx);CGContextSetBlendMode(ctx,kCGBlendModeNormal);
 if(pair->edgeLine){CGContextSetTextPosition(ctx,x,y);CTLineDraw(pair->edgeLine,ctx);}
 CGContextSetTextDrawingMode(ctx,kCGTextFill);CGContextSetFillColorWithColor(ctx,fill.CGColor);CGContextSetTextPosition(ctx,x,y);CTLineDraw(pair->fillLine,ctx);CGContextRestoreGState(ctx);
}
@interface WOHTextLayout : NSObject {
@public Layout value;
@public CTFontRef faces[4];
}
- (instancetype)initWithText:(NSString *)text language:(NSString *)language font:(CGFloat)font width:(CGFloat)width;
@end
@implementation WOHTextLayout
- (instancetype)initWithText:(NSString *)text language:(NSString *)language font:(CGFloat)font width:(CGFloat)width {
 if((self=[super init])){for(int i=0;i<4;i++)faces[i]=Face(language,font*(i>=2?.45:1),i%2);
 std::map<std::pair<int,String>,float> advances;auto tokens=parse(U16(text));value=layout(std::move(tokens),width,font,CTFontGetAscent(faces[0]),std::max(CTFontGetAscent(faces[2]),CTFontGetAscent(faces[3])),[&](View s,float size,bool italic){int face=(size<font*.7?2:0)+(italic?1:0);auto key=std::make_pair(face,String(s));auto it=advances.find(key);if(it!=advances.end())return it->second;float w=(float)Measure(s,faces[face],language);if(advances.size()<4096)advances.emplace(std::move(key),w);return w;});}return self;
}
- (void)dealloc {for(auto f:faces)if(f)CFRelease(f);}
@end
// Each glyph holds both validated inverse masks. A partial decode never draws.
@interface WOHBitmapGlyph : NSObject {
@public CGImageRef fillMask,edgeMask;
 uint32_t width,height;
}
@end
@implementation WOHBitmapGlyph
- (void)dealloc {if(fillMask)CGImageRelease(fillMask);if(edgeMask)CGImageRelease(edgeMask);}
@end
static CGImageRef GlyphMask(const std::vector<uint8_t>& bytes,size_t w,size_t h) CF_RETURNS_RETAINED;
static CGImageRef GlyphMask(const std::vector<uint8_t>& bytes,size_t w,size_t h){
 NSData *d=[NSData dataWithBytes:bytes.data() length:bytes.size()];CGDataProviderRef provider=CGDataProviderCreateWithCFData((__bridge CFDataRef)d);if(!provider)return NULL;
 CGImageRef image=CGImageMaskCreate(w,h,8,8,w,provider,NULL,true);CGDataProviderRelease(provider);return image;
}
static void PaintGlyph(CGContextRef ctx,CGImageRef mask,CGRect rect,UIColor *ink){
 CGContextSaveGState(ctx);CGContextTranslateCTM(ctx,rect.origin.x,rect.origin.y+rect.size.height);CGContextScaleCTM(ctx,1,-1);CGRect local=CGRectMake(0,0,rect.size.width,rect.size.height);CGContextClipToMask(ctx,local,mask);CGContextSetFillColorWithColor(ctx,ink.CGColor);CGContextFillRect(ctx,local);CGContextRestoreGState(ctx);
}
@implementation WOHTextAtlasGlyph
@end
@implementation WOHTextAtlasPage
@end
@implementation WOHTextAtlasSlot
@end
// Cache immutable raster tiles, keyed by the full style and exact tile-local
// positions. No quantization of the glyph's subpixel phase is performed.
@interface WOHGlyphRaster : NSObject
@property(nonatomic,strong) NSData *pixels;
@property(nonatomic) CGRect ink;
@end
@implementation WOHGlyphRaster
@end
@implementation WOHNativeTextRenderer {
 NSCache<NSArray *,WOHTextLayout *> *_layouts;
 NSCache<NSArray *,WOHTextLinePair *> *_lines;
 NSCache<NSArray *,WOHGlyphRaster *> *_rasterTiles;
 NSUInteger _rasterHits,_rasterBuilds,_rasterReused;
 std::unique_ptr<woh_ios::bitmap_font::Store> _bitmap;
 NSCache<NSNumber *,WOHBitmapGlyph *> *_glyphMasks;
 BOOL _translatedOrUnknown;
}
- (instancetype)init {if((self=[super init])){_rasterTiles=[NSCache new];_rasterTiles.totalCostLimit=24*1024*1024;_rasterTiles.countLimit=1024;_lines=[NSCache new];_lines.countLimit=4096;_lines.totalCostLimit=8*1024*1024;_layouts=[NSCache new];_layouts.countLimit=6;_layouts.totalCostLimit=4*1024*1024;_glyphMasks=[NSCache new];_glyphMasks.countLimit=1024;_glyphMasks.totalCostLimit=12*1024*1024;_translatedOrUnknown=YES;}return self;}
- (void)clear {[_rasterTiles removeAllObjects];_rasterHits=_rasterBuilds=_rasterReused=0;[_lines removeAllObjects];[_layouts removeAllObjects];[_glyphMasks removeAllObjects];if(_bitmap)_bitmap->clearPages();}
- (void)setBitmapAssets:(const std::shared_ptr<woh_ios::PackedAssets>&)assets translatedOrUnknown:(BOOL)translated {
 [self clear];_bitmap.reset();_translatedOrUnknown=translated;
 if(assets)_bitmap=std::make_unique<woh_ios::bitmap_font::Store>([assets](const std::string& name){return assets->read(name,16*1024*1024);});
}
- (BOOL)drawBitmap:(View)text glyph:(const Glyph&)g locale:(woh_ios::bitmap_font::Locale)locale font:(CGFloat)font context:(CGContextRef)ctx fill:(UIColor *)fill edge:(UIColor *)edge {
 if(!_bitmap)return NO;auto cp=woh_ios::bitmap_font::candidate(text,!g.token.reading.value.empty());if(!cp)return NO;
 NSNumber *key=@(woh_ios::bitmap_font::glyphKey(locale,g.token.italic,*cp));WOHBitmapGlyph *glyph=[_glyphMasks objectForKey:key];if(!glyph){auto m=_bitmap->glyph(locale,g.token.italic,*cp);if(!m)return NO;glyph=[WOHBitmapGlyph new];glyph->width=m->w;glyph->height=m->h;glyph->fillMask=GlyphMask(m->fill,m->w,m->h);glyph->edgeMask=GlyphMask(m->edge,m->w,m->h);if(!glyph->fillMask||!glyph->edgeMask)return NO;[_glyphMasks setObject:glyph forKey:key cost:m->fill.size()+m->edge.size()];}
 // Deliberately retain the old CoreText advances. Cell alignment is an
 // experimental approximation, not a verified PC baseline/scale.
 CGFloat bw=woh_ios::bitmap_font::drawWidth(glyph->width,glyph->height,font);CGRect r=CGRectMake(g.x+(g.width-bw)/2,g.baseline-font*.85,bw,font);
 if(edge)PaintGlyph(ctx,glyph->edgeMask,r,edge);PaintGlyph(ctx,glyph->fillMask,r,fill);return YES;
}
- (NSString *)rasterCacheDiagnostic {return [NSString stringWithFormat:@"Glyph tiles: raster builds %lu / cache hits %lu / same-page reused %lu / budget 24 MiB",(unsigned long)_rasterBuilds,(unsigned long)_rasterHits,(unsigned long)_rasterReused];}
// Rasterize only once per unique tile; the ordinary CoreText renderer remains the
// authority for unsupported clusters, multi-character ruby and unusual layouts.
- (WOHTextAtlasPage *)buildCachedGPUAtlas:(NSDictionary *)d language:(NSString *)language textEdge:(BOOL)textEdge store:(WOHTextAtlasStore)store {
 if(!ValidLanguage(language))language=@"zh-Hans";
 if([NSUserDefaults.standardUserDefaults boolForKey:@"woh.experimentalBitmapFont"])return nil;
 NSString *text=[d[@"text"] isKindOfClass:NSString.class]?d[@"text"]:@"";
 CGFloat font=std::clamp(Number(d,@"fontSize",52),12.,512.),w=std::clamp(Number(d,@"w",1320),1.,7680.),x=Number(d,@"x",300),y=Number(d,@"y",120);
 if(!text.length||text.length>2048||font>96||fabs(x)>7680||fabs(y)>4320)return nil;
 NSArray *key=@[text,language,@(font),@(w),@(FontRevision)];WOHTextLayout *p=[_layouts objectForKey:key];
 if(!p){p=[[WOHTextLayout alloc]initWithText:text language:language font:font width:w];[_layouts setObject:p forKey:key cost:text.length*128];}
 const auto& lay=p->value;if(lay.glyphs.empty()||lay.glyphs.size()>384)return nil;
 woh_ios::gpu_text::Packer pack;
 NSMutableArray<WOHTextAtlasGlyph *> *records=[NSMutableArray array];
 NSMutableArray<NSArray *> *tileKeys=[NSMutableArray array];
 NSMutableDictionary<NSArray *,NSValue *> *slots=[NSMutableDictionary dictionary];
 UIColor *fallback=ItemColor(d[@"color"]);
 const CGFloat pad=ceil(font*.25)+5;
 for(const auto& g:lay.glyphs){
  // Cache complete ruby words; partial reveal stays on the native path.
  if(g.characters<1||g.characters>16||g.token.base.size()!=(size_t)g.characters||(g.characters>1&&g.token.reading.value.empty()))return nil;
  for(char16_t ch:g.token.base){
   if(!((ch>=0x20&&ch<=0x7e)||(ch>=0x2000&&ch<=0x206f&&ch!=0x200d)||(ch>=0x3000&&ch<=0x30ff&&ch!=0x3099&&ch!=0x309a)||(ch>=0x3400&&ch<=0x9fff)||(ch>=0xff01&&ch<=0xff60)))return nil;
  }
  int face=g.token.italic?1:0;BOOL ruby=!g.token.reading.value.empty();
  if(ruby&&(g.token.reading.value.size()>32||fabs((double)g.rubyX)>10000||fabs((double)g.rubyY)>10000))return nil;
  CGFloat rw=ruby?Measure(g.token.reading.value,p->faces[2+face],language):0;
  CGFloat left=floor(x+std::min((CGFloat)g.x,ruby?(CGFloat)g.rubyX:(CGFloat)g.x)-pad),right=ceil(x+std::max((CGFloat)(g.x+g.width),ruby?(CGFloat)g.rubyX+rw:(CGFloat)(g.x+g.width))+pad);
  CGFloat top=floor(y-font*.2+std::min(g.baseline-font*1.4,ruby?g.rubyY-font*.9:g.baseline-font*1.4)-pad),bottom=ceil(y-font*.2+std::max(g.baseline+font*.5,ruby?g.rubyY+font*.4:g.baseline+font*.5)+pad);
  if(!std::isfinite(left)||!std::isfinite(right)||!std::isfinite(top)||!std::isfinite(bottom)||right-left>2048||bottom-top>2048||right<=left||bottom<=top)return nil;
  int tw=(int)(right-left),th=(int)(bottom-top);
  UIColor *fill=g.token.color<0?[fallback colorWithAlphaComponent:1]:Ink((uint32_t)g.token.color);UIColor *edge=textEdge?Ink(g.token.shadow):nil;
  // Integer atlas translations do not change pixel phase. Include the exact
  // local baseline, optional ruby origin, dimensions, font and resolved inks.
  CGFloat bx=x-left+g.x,by=y-font*.2-top+g.baseline;
  CGFloat rx=ruby?x-left+g.rubyX:0,ry=ruby?y-font*.2-top+g.rubyY:0;
  NSArray *tileKey=@[NS(g.token.base),NS(g.token.reading.value),language,@(FontRevision),@(font),@(face),(__bridge id)p->faces[face],(__bridge id)p->faces[2+face],fill,(id)edge?:NSNull.null,@(tw),@(th),@(bx),@(by),@(rx),@(ry)];
  NSValue *slot=slots[tileKey];CGRect source;
  if(slot){source=slot.CGRectValue;++_rasterReused;}
  else {int ax=0,ay=0;if(!store&&!pack.add(tw,th,ax,ay))return nil;source=CGRectMake(ax,ay,tw,th);slots[tileKey]=[NSValue valueWithCGRect:source];}
  WOHTextAtlasGlyph *rec=[WOHTextAtlasGlyph new];rec.destination=CGRectMake(left,top,tw,th);rec.source=source;rec.start=g.start;rec.characters=g.characters;rec.baseline=g.baseline;rec.advanceEnd=g.x+g.width;[records addObject:rec];[tileKeys addObject:tileKey];
 }
 const NSUInteger aw=woh_ios::gpu_text::Packer::side,ah=store?aw:pack.height();if(!store&&!pack.height())return nil;
 NSMutableData *pixels=store?nil:[NSMutableData dataWithLength:aw*ah*4];if(!store&&!pixels)return nil;
 NSMutableDictionary<NSArray *,WOHTextAtlasSlot *> *persistentSlots=store?[NSMutableDictionary dictionary]:nil;
 NSMutableDictionary<NSArray *,WOHGlyphRaster *> *pageTiles=[NSMutableDictionary dictionary];
 for(NSUInteger i=0;i<records.count;++i){const auto& g=lay.glyphs[i];WOHTextAtlasGlyph *rec=records[i];CGRect dst=rec.destination,src=rec.source;
  NSArray *tileKey=tileKeys[i];int tw=(int)src.size.width,th=(int)src.size.height;
  WOHTextAtlasSlot *persistent=store?(persistentSlots[tileKey]?:store(tileKey,nil,CGRectZero,tw,th)):nil;
  if(persistent){
   persistentSlots[tileKey]=persistent;
   CGRect ink=persistent.ink;if(CGRectIsEmpty(ink)){rec.ink=CGRectZero;continue;}
   rec.ink=CGRectOffset(ink,dst.origin.x,dst.origin.y);CGRect padded=CGRectInset(ink,-1,-1);
   rec.destination=CGRectOffset(padded,dst.origin.x,dst.origin.y);rec.source=CGRectOffset(padded,persistent.source.origin.x,persistent.source.origin.y);continue;
  }
  WOHGlyphRaster *tile=pageTiles[tileKey];
  if(!tile){
   tile=[_rasterTiles objectForKey:tileKey];
   if(tile)++_rasterHits;
   else {
    NSMutableData *rgba=[NSMutableData dataWithLength:(NSUInteger)tw*th*4];if(!rgba)return nil;
    CGColorSpaceRef rgb=CGColorSpaceCreateDeviceRGB();CGContextRef ctx=rgb?CGBitmapContextCreate(rgba.mutableBytes,tw,th,8,tw*4,rgb,kCGImageAlphaPremultipliedLast|kCGBitmapByteOrder32Big):NULL;if(rgb)CGColorSpaceRelease(rgb);if(!ctx)return nil;
    struct ReleaseContext {CGContextRef c;~ReleaseContext(){CGContextRelease(c);}} guard{ctx};
    CGContextTranslateCTM(ctx,0,th);CGContextScaleCTM(ctx,1,-1);CGContextSetLineJoin(ctx,kCGLineJoinRound);CGContextSetTextMatrix(ctx,CGAffineTransformMakeScale(1,-1));
    UIColor *fill=g.token.color<0?[fallback colorWithAlphaComponent:1]:Ink((uint32_t)g.token.color);UIColor *edge=textEdge?Ink(g.token.shadow):nil;int face=g.token.italic?1:0;
    Draw(_lines,g.token.base,p->faces[face],language,fill,edge,ctx,x-dst.origin.x+g.x,y-font*.2-dst.origin.y+g.baseline);
    if(!g.token.reading.value.empty())Draw(_lines,g.token.reading.value,p->faces[2+face],language,fill,edge,ctx,x-dst.origin.x+g.rubyX,y-font*.2-dst.origin.y+g.rubyY);
    CGContextFlush(ctx);
    auto bounds=woh_ios::gpu_text::scanTileInk((const uint8_t *)rgba.bytes,tw,th);if(bounds.status==woh_ios::gpu_text::InkStatus::clipped)return nil;
    tile=[WOHGlyphRaster new];tile.pixels=rgba;tile.ink=bounds.status==woh_ios::gpu_text::InkStatus::empty?CGRectZero:CGRectMake(bounds.x,bounds.y,bounds.w,bounds.h);
    [_rasterTiles setObject:tile forKey:tileKey cost:rgba.length+512];++_rasterBuilds;
   }
   if(tile.pixels.length!=(NSUInteger)tw*th*4)return nil;
   if(!store&&!woh_ios::gpu_text::copyTileRGBA((uint8_t *)pixels.mutableBytes,(int)aw,(int)ah,(int)src.origin.x,(int)src.origin.y,(const uint8_t *)tile.pixels.bytes,tw,th))return nil;
   pageTiles[tileKey]=tile;
  }
  if(store){persistent=store(tileKey,tile.pixels,tile.ink,tw,th);if(!persistent)return nil;persistentSlots[tileKey]=persistent;src=persistent.source;}
  CGRect ink=tile.ink;if(CGRectIsEmpty(ink)){rec.ink=CGRectZero;continue;}
  rec.ink=CGRectOffset(ink,dst.origin.x,dst.origin.y);CGRect padded=CGRectInset(ink,-1,-1);
  rec.destination=CGRectOffset(padded,dst.origin.x,dst.origin.y);rec.source=CGRectOffset(padded,src.origin.x,src.origin.y);
 }
 WOHTextAtlasPage *page=[WOHTextAtlasPage new];page.pixels=pixels;page.width=aw;page.height=ah;page.glyphs=records;page.characters=lay.characters;page.font=font;page.leftEdge=lay.leftEdge;page.rightEdge=lay.rightEdge;page.rubyTop=lay.rubyTop;return page;
}
- (WOHTextAtlasPage *)buildLegacyGPUAtlas:(NSDictionary *)d language:(NSString *)language textEdge:(BOOL)textEdge {
 if(!ValidLanguage(language))language=@"zh-Hans";
 if([NSUserDefaults.standardUserDefaults boolForKey:@"woh.experimentalBitmapFont"])return nil;
 NSString *text=[d[@"text"] isKindOfClass:NSString.class]?d[@"text"]:@"";
 CGFloat font=std::clamp(Number(d,@"fontSize",52),12.,512.),w=std::clamp(Number(d,@"w",1320),1.,7680.),x=Number(d,@"x",300),y=Number(d,@"y",120);
 if(!text.length||text.length>2048||font>96||fabs(x)>7680||fabs(y)>4320)return nil;
 NSArray *key=@[text,language,@(font),@(w),@(FontRevision)];WOHTextLayout *p=[_layouts objectForKey:key];
 if(!p){p=[[WOHTextLayout alloc]initWithText:text language:language font:font width:w];[_layouts setObject:p forKey:key cost:text.length*128];}
 const auto& lay=p->value;if(lay.glyphs.empty()||lay.glyphs.size()>384)return nil;
 woh_ios::gpu_text::Packer pack;
 NSMutableArray<WOHTextAtlasGlyph *> *records=[NSMutableArray array];
 const CGFloat pad=ceil(font*.25)+5;
 for(const auto& g:lay.glyphs){
  // Cache complete ruby words; partial reveal stays on the native path.
  if(g.characters<1||g.characters>16||g.token.base.size()!=(size_t)g.characters||(g.characters>1&&g.token.reading.value.empty()))return nil;
  for(char16_t ch:g.token.base){
   if(!((ch>=0x20&&ch<=0x7e)||(ch>=0x2000&&ch<=0x206f&&ch!=0x200d)||(ch>=0x3000&&ch<=0x30ff&&ch!=0x3099&&ch!=0x309a)||(ch>=0x3400&&ch<=0x9fff)||(ch>=0xff01&&ch<=0xff60)))return nil;
  }
  int face=g.token.italic?1:0;BOOL ruby=!g.token.reading.value.empty();
  if(ruby&&(g.token.reading.value.size()>32||fabs((double)g.rubyX)>10000||fabs((double)g.rubyY)>10000))return nil;
  CGFloat rw=ruby?Measure(g.token.reading.value,p->faces[2+face],language):0;
  CGFloat left=floor(x+std::min((CGFloat)g.x,ruby?(CGFloat)g.rubyX:(CGFloat)g.x)-pad),right=ceil(x+std::max((CGFloat)(g.x+g.width),ruby?(CGFloat)g.rubyX+rw:(CGFloat)(g.x+g.width))+pad);
  CGFloat top=floor(y-font*.2+std::min(g.baseline-font*1.4,ruby?g.rubyY-font*.9:g.baseline-font*1.4)-pad),bottom=ceil(y-font*.2+std::max(g.baseline+font*.5,ruby?g.rubyY+font*.4:g.baseline+font*.5)+pad);
  if(!std::isfinite(left)||!std::isfinite(right)||!std::isfinite(top)||!std::isfinite(bottom)||right-left>2048||bottom-top>2048||right<=left||bottom<=top)return nil;
  int ax=0,ay=0,tw=(int)(right-left),th=(int)(bottom-top);if(!pack.add(tw,th,ax,ay))return nil;
  WOHTextAtlasGlyph *rec=[WOHTextAtlasGlyph new];rec.destination=CGRectMake(left,top,tw,th);rec.source=CGRectMake(ax,ay,tw,th);rec.start=g.start;rec.characters=g.characters;rec.baseline=g.baseline;rec.advanceEnd=g.x+g.width;[records addObject:rec];
 }
 const NSUInteger aw=woh_ios::gpu_text::Packer::side,ah=pack.height();if(!ah)return nil;
 NSMutableData *pixels=[NSMutableData dataWithLength:aw*ah*4];if(!pixels)return nil;
 CGColorSpaceRef rgb=CGColorSpaceCreateDeviceRGB();CGContextRef ctx=rgb?CGBitmapContextCreate(pixels.mutableBytes,aw,ah,8,aw*4,rgb,kCGImageAlphaPremultipliedLast|kCGBitmapByteOrder32Big):NULL;if(rgb)CGColorSpaceRelease(rgb);if(!ctx)return nil;
 struct ReleaseContext {CGContextRef c;~ReleaseContext(){CGContextRelease(c);}} guard{ctx};
 CGContextTranslateCTM(ctx,0,ah);CGContextScaleCTM(ctx,1,-1);CGContextSetLineJoin(ctx,kCGLineJoinRound);
 UIColor *fallback=ItemColor(d[@"color"]);
 for(NSUInteger i=0;i<records.count;++i){const auto& g=lay.glyphs[i];WOHTextAtlasGlyph *rec=records[i];CGRect dst=rec.destination,src=rec.source;
  CGContextSaveGState(ctx);CGContextClipToRect(ctx,src);CGContextTranslateCTM(ctx,src.origin.x-dst.origin.x+x,src.origin.y-dst.origin.y+y-font*.2);CGContextSetTextMatrix(ctx,CGAffineTransformMakeScale(1,-1));
  UIColor *fill=g.token.color<0?[fallback colorWithAlphaComponent:1]:Ink((uint32_t)g.token.color);UIColor *edge=textEdge?Ink(g.token.shadow):nil;int face=g.token.italic?1:0;
  Draw(_lines,g.token.base,p->faces[face],language,fill,edge,ctx,g.x,g.baseline);
  if(!g.token.reading.value.empty())Draw(_lines,g.token.reading.value,p->faces[2+face],language,fill,edge,ctx,g.rubyX,g.rubyY);
  CGContextRestoreGState(ctx);
 }
 CGContextFlush(ctx);
 // Tight ink bounds plus a transparent one-pixel guard. Reject clipped tiles.
 const uint8_t *bytes=(const uint8_t *)pixels.bytes;
 for(WOHTextAtlasGlyph *rec in records){CGRect s=rec.source,dst=rec.destination;int sx=(int)s.origin.x,sy=(int)s.origin.y,tw=(int)s.size.width,th=(int)s.size.height;int l=tw,t=th,rr=-1,b=-1;
  for(int yy=0;yy<th;++yy)for(int xx=0;xx<tw;++xx)if(bytes[((size_t)(sy+yy)*aw+sx+xx)*4+3]){l=std::min(l,xx);t=std::min(t,yy);rr=std::max(rr,xx);b=std::max(b,yy);}
  if(rr<0){rec.ink=CGRectZero;continue;}
  if(l<1||t<1||rr>=tw-1||b>=th-1)return nil;
  rec.ink=CGRectMake(dst.origin.x+l,dst.origin.y+t,rr-l+1,b-t+1);--l;--t;++rr;++b;
  rec.destination=CGRectMake(dst.origin.x+l,dst.origin.y+t,rr-l+1,b-t+1);rec.source=CGRectMake(sx+l,sy+t,rr-l+1,b-t+1);
 }
 WOHTextAtlasPage *page=[WOHTextAtlasPage new];page.pixels=pixels;page.width=aw;page.height=ah;page.glyphs=records;page.characters=lay.characters;page.font=font;page.leftEdge=lay.leftEdge;page.rightEdge=lay.rightEdge;page.rubyTop=lay.rubyTop;return page;
}
// Preserve the Build 403 atlas builder for A/B tests and raster failures.
- (WOHTextAtlasPage *)buildPersistentGPUAtlas:(NSDictionary *)item language:(NSString *)language textEdge:(BOOL)textEdge store:(WOHTextAtlasStore)store {
 if(!store||[NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableGlyphRasterCache"])return nil;
 return [self buildCachedGPUAtlas:item language:language textEdge:textEdge store:store];
}
- (WOHTextAtlasPage *)buildGPUAtlas:(NSDictionary *)item language:(NSString *)language textEdge:(BOOL)textEdge {
 if(![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableGlyphRasterCache"]){WOHTextAtlasPage *page=[self buildCachedGPUAtlas:item language:language textEdge:textEdge store:nil];if(page)return page;}
 return [self buildLegacyGPUAtlas:item language:language textEdge:textEdge];
}
- (void)draw:(NSArray *)items language:(NSString *)language context:(CGContextRef)ctx textEdge:(BOOL)textEdge separateCursor:(BOOL)separateCursor cursorRect:(CGRect *)cursorRect cursorAlpha:(CGFloat *)cursorAlpha {
 if(cursorRect)*cursorRect=CGRectZero;if(cursorAlpha)*cursorAlpha=0;
 if(![language isKindOfClass:NSString.class]||!ValidLanguage(language))language=@"zh-Hans";
 auto bitmapLocale=woh_ios::bitmap_font::locale(language.UTF8String);BOOL bitmapEnabled=bitmapLocale&&woh_ios::bitmap_font::enabled([NSUserDefaults.standardUserDefaults boolForKey:@"woh.experimentalBitmapFont"],_translatedOrUnknown,CustomFaces[language]!=nil,*bitmapLocale);
 for(id raw in items){if(![raw isKindOfClass:NSDictionary.class])continue;NSDictionary *d=raw;NSString *s=[d[@"text"] isKindOfClass:NSString.class]?d[@"text"]:@"";if(!s.length)continue;
  CGFloat font=std::clamp(Number(d,@"fontSize",52),12.,512.),w=std::clamp(Number(d,@"w",1320),1.,7680.),h=std::clamp(Number(d,@"h",840),1.,4320.),alpha=std::clamp(Number(d,@"alpha",1),0.,1.);alpha=woh_ios::knifeSlotAlpha(alpha);if(alpha<=0)continue;
  if(s.length>65536)throw std::runtime_error("Native text layout budget exceeded");
  NSArray *key=@[s,language,@(font),@(w),@(FontRevision)];WOHTextLayout *p=[_layouts objectForKey:key];if(!p){p=[[WOHTextLayout alloc]initWithText:s language:language font:font width:w];[_layouts setObject:p forKey:key cost:s.length*128];}
  int visible=(int)std::clamp(Number(d,@"visibleCharacters",INT32_MAX),0.,double(INT32_MAX)),active=(int)std::clamp(Number(d,@"activeFrom",0),0.,double(INT32_MAX));BOOL cursor=[d[@"cursor"] boolValue];int nextAlpha8=(int)std::clamp(Number(d,@"nextGlyphAlpha8",0),0.,255.);
  const auto& lay=p->value;CGFloat offset=scroll(lay,visible<lay.characters&&nextAlpha8>0?visible+1:visible,font,h);auto bounds=clipBounds(lay,Number(d,@"x",300),Number(d,@"y",120),font,cursor,[d[@"cursorPage"] boolValue]);if(bounds.right<=bounds.left||h<=bounds.top)continue;
  CGContextSaveGState(ctx);CGContextTranslateCTM(ctx,Number(d,@"x",300),Number(d,@"y",120));CGContextClipToRect(ctx,CGRectMake(bounds.left,bounds.top,bounds.right-bounds.left,h-bounds.top));CGContextTranslateCTM(ctx,0,-offset-font*.2);CGContextSetTextMatrix(ctx,CGAffineTransformMakeScale(1,-1));CGContextSetLineJoin(ctx,kCGLineJoinRound);
  UIColor *fallback=ItemColor(d[@"color"]);const Glyph *last=nullptr;
  // Old and active text are contiguous opacity spans. Composite the opaque
  // fill and outline together, then apply opacity once to each span, rather
  // than darkening edges by blending two separately translucent passes.
  CGFloat spanAlpha=-1;bool spanOpen=false;
  auto endSpan=[&](){if(spanOpen){CGContextEndTransparencyLayer(ctx);CGContextRestoreGState(ctx);spanOpen=false;}};
  auto beginSpan=[&](CGFloat a){if(a!=spanAlpha){endSpan();spanAlpha=a;if(a<1){CGContextSaveGState(ctx);CGContextSetAlpha(ctx,a);CGContextBeginTransparencyLayer(ctx,NULL);spanOpen=true;}}};
  // Only previously current ranges animate; older ranges remain at the final alpha.
  const double readBase=std::clamp(Number(d,@"readFadeBase8",.45*255),0.,255.)/255.;
  NSArray *readFades=[d[@"readFades"] isKindOfClass:NSArray.class]?d[@"readFades"]:@[];
  auto readOpacity=[&](int start){if(start>=active)return 1.;for(id value in readFades){if(![value isKindOfClass:NSDictionary.class])continue;NSDictionary *r=value;if(start>=Number(r,@"from",-1)&&start<Number(r,@"to",-1))return std::clamp(Number(r,@"alpha8",readBase*255),0.,255.)/255.;}return readBase;};
  for(const auto& g:lay.glyphs){auto slice=revealSlice(visible,g.start,g.characters,count(g.token.reading.value),nextAlpha8);if(slice.solid+slice.partial<=0)break;last=&g;if(g.baseline-offset<-font||g.baseline-offset>h+font)continue;CGFloat a=alpha*readOpacity(g.start);UIColor *fill=g.token.color<0?[fallback colorWithAlphaComponent:1]:Ink((uint32_t)g.token.color);UIColor *edge=textEdge?Ink(g.token.shadow):nil;int face=g.token.italic?1:0;
   auto text=prefix(g.token.base,slice.solid);auto rubyText=prefix(g.token.reading.value,slice.rubySolid);
   if(slice.solid){beginSpan(a);if(!bitmapEnabled||slice.solid!=g.characters||![self drawBitmap:text glyph:g locale:*bitmapLocale font:font context:ctx fill:fill edge:edge])Draw(_lines,text,p->faces[face],language,fill,edge,ctx,g.x,g.baseline);if(slice.rubySolid)Draw(_lines,rubyText,p->faces[2+face],language,fill,edge,ctx,g.rubyX,g.rubyY);}
   if(slice.partial){beginSpan(a*slice.partialAlpha);auto next=scalarSlice(g.token.base,slice.solid,1);if(!bitmapEnabled||g.characters!=1||![self drawBitmap:next glyph:g locale:*bitmapLocale font:font context:ctx fill:fill edge:edge])Draw(_lines,next,p->faces[face],language,fill,edge,ctx,g.x+Measure(text,p->faces[face],language),g.baseline);if(slice.rubyPartial)Draw(_lines,scalarSlice(g.token.reading.value,slice.rubySolid,slice.rubyPartial),p->faces[2+face],language,fill,edge,ctx,g.rubyX+Measure(rubyText,p->faces[2+face],language),g.rubyY);}
  }
  endSpan();
  if(cursor&&last&&visible>=lay.characters){CGFloat x=last->x+last->width-font*.12,y=last->baseline-font*.48,cw=font*.70*([d[@"cursorPage"] boolValue]?60./45.:1.),ch=font*.70;
   if(separateCursor){if(cursorRect)*cursorRect=CGRectMake(Number(d,@"x",300)+x,Number(d,@"y",120)+y-offset-font*.2,cw,ch);if(cursorAlpha)*cursorAlpha=alpha;}else{CGContextSaveGState(ctx);CGContextSetAlpha(ctx,alpha);CGContextSetFillColorWithColor(ctx,[UIColor colorWithRed:.75 green:.88 blue:.97 alpha:1].CGColor);CGContextMoveToPoint(ctx,x+cw*.5,y+ch*.85);CGContextAddLineToPoint(ctx,x+cw*.15,y+ch*.35);CGContextAddLineToPoint(ctx,x+cw*.5,y+ch*.52);CGContextAddLineToPoint(ctx,x+cw*.85,y+ch*.35);CGContextClosePath(ctx);CGContextFillPath(ctx);CGContextRestoreGState(ctx);}
  }
  CGContextRestoreGState(ctx);
 }
}
@end
NSAttributedString *WOHHistoryText(NSString *s,NSString *language,BOOL initialItalic){
 NSMutableAttributedString *out=[NSMutableAttributedString new];
 if(![language isKindOfClass:NSString.class]||!ValidLanguage(language))language=@"zh-Hans";
 UIFont *fonts[2]={WOHTextFont(language,17,NO),WOHTextFont(language,17,YES)};
 try{for(auto& t:parse(U16(s),initialItalic)){NSString *str=t.newline?@"\n":NS(t.base);UIColor *ink=t.color<0?UIColor.whiteColor:Ink((uint32_t)t.color);NSDictionary *attrs=@{NSFontAttributeName:fonts[t.italic?1:0],NSForegroundColorAttributeName:ink};[out appendAttributedString:[[NSAttributedString alloc]initWithString:str attributes:attrs]];
 if(!t.reading.value.empty()){NSString *reading=[NSString stringWithFormat:@"（%@）",NS(t.reading.value)];[out appendAttributedString:[[NSAttributedString alloc]initWithString:reading attributes:@{NSFontAttributeName:WOHTextFont(language,12,t.italic),NSForegroundColorAttributeName:[ink colorWithAlphaComponent:.8]}]];}
 }}catch(const std::exception&){return [[NSAttributedString alloc]initWithString:s attributes:@{NSFontAttributeName:fonts[0],NSForegroundColorAttributeName:UIColor.whiteColor}];}return out;
}
