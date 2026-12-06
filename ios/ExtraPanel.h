#import <UIKit/UIKit.h>
@class SceneView;
@interface ExtraPanel : UIView <UITableViewDataSource,UITableViewDelegate>
@property(nonatomic,copy) void (^onAction)(NSString *,NSString *);
@property(nonatomic,copy) void (^onSave)(void);
- (instancetype)initWithScene:(SceneView *)scene;
- (void)update:(NSDictionary *)state;
@end
