#import <UIKit/UIKit.h>
// Main-thread CoreText adapter. Portable layout is cached across reveal ticks.
#ifdef __cplusplus
#include <memory>
namespace woh_ios { class PackedAssets; }
#endif
// One immutable page atlas. Rects refer to the original 1920x1080 design space.
@interface WOHTextAtlasGlyph : NSObject
@property(nonatomic) CGRect destination, source, ink;
@property(nonatomic) NSInteger start;
@property(nonatomic) CGFloat baseline, advanceEnd;
@end
@interface WOHTextAtlasPage : NSObject
@property(nonatomic,strong) NSData *pixels;
@property(nonatomic) NSUInteger width,height;
@property(nonatomic,copy) NSArray<WOHTextAtlasGlyph *> *glyphs;
@property(nonatomic) NSInteger characters;
@property(nonatomic) CGFloat font,leftEdge,rightEdge,rubyTop;
@end
@interface WOHNativeTextRenderer : NSObject
#ifdef __cplusplus
- (void)setBitmapAssets:(const std::shared_ptr<woh_ios::PackedAssets>&)assets translatedOrUnknown:(BOOL)translated;
#endif
- (void)clear;
- (NSString *)rasterCacheDiagnostic;
- (WOHTextAtlasPage *)buildGPUAtlas:(NSDictionary *)item language:(NSString *)language textEdge:(BOOL)textEdge;
- (void)draw:(NSArray *)items language:(NSString *)language context:(CGContextRef)context textEdge:(BOOL)textEdge separateCursor:(BOOL)separateCursor cursorRect:(CGRect *)cursorRect cursorAlpha:(CGFloat *)cursorAlpha;
@end
// History uses the same parser; annotations are displayed in parentheses in TextKit.
NSAttributedString *WOHHistoryText(NSString *text, NSString *language, BOOL initialItalic);
// Imported fonts are copied into Application Support, separate from game data.
BOOL WOHImportFont(NSURL *url, NSString *language, NSError **error);
void WOHRestoreFonts(void);

// Shared language-aware fallback for textual UI (original bitmap art stays untouched).
UIFont *WOHTextFont(NSString *language, CGFloat size, BOOL italic);
NSUInteger WOHFontRevision(void);
