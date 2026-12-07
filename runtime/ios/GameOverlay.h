#import <UIKit/UIKit.h>
// Custom-drawn game-space menu. Coordinates are in the same 1920x1080 space as Metal.
typedef void (^WOHOriginalArtLoader)(NSString *name, void (^completion)(UIImage *image));
@interface WOHGameOverlay : UIView
@property(nonatomic,copy) NSString *heading;
// Finite display-link driven presentation; callers need not wait to reopen.
- (void)playEntrance;
- (void)playExitWithCompletion:(void (^)(void))completion;
@property(nonatomic,strong) UIImage *originalTitle;
// Original assets are decoded from the installed HFA, never bundled.
- (void)configureOriginalArt:(NSString *)style loader:(WOHOriginalArtLoader)loader;
@property(nonatomic,copy) NSString *subtitle;
@property(nonatomic,copy) NSArray<NSDictionary *> *items;
@property(nonatomic,copy) void (^onSelect)(NSString *key);
@property(nonatomic,copy) void (^onAdjust)(NSString *key,double value);
@end
NSDictionary *WOHMenuItem(NSString *key, NSString *label, CGRect rect, BOOL enabled);
NSDictionary *WOHSliderItem(NSString *key,NSString *label,CGRect rect,double value,double low,double high,NSString *caption);
