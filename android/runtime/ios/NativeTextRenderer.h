#import <UIKit/UIKit.h>
// Main-thread CoreText adapter. Portable layout is cached across reveal ticks.
@interface WOHNativeTextRenderer : NSObject
- (void)clear;
- (void)draw:(NSArray *)items language:(NSString *)language context:(CGContextRef)context separateCursor:(BOOL)separateCursor cursorRect:(CGRect *)cursorRect cursorAlpha:(CGFloat *)cursorAlpha;
@end
// History uses the same parser; annotations are displayed in parentheses in TextKit.
NSAttributedString *WOHHistoryText(NSString *text, NSString *language, BOOL initialItalic);
// Imported fonts are copied into Application Support, separate from game data.
BOOL WOHImportFont(NSURL *url, NSString *language, NSError **error);
void WOHRestoreFonts(void);
