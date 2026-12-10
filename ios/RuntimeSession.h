#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// All public calls must be on the main thread. During rewind the handle is exclusively owned by a worker.
@interface RuntimeSession : NSObject
- (nullable NSDictionary *)openRoot:(NSURL *)root language:(NSString *)language error:(NSError **)error;
- (nullable NSDictionary *)command:(NSString *)type payload:(NSString *)payload error:(NSError **)error;
- (nullable NSDictionary *)snapshot:(NSError **)error;
- (void)restoreHistory:(NSString *)payload command:(NSString *)command completion:(void (^)(NSDictionary * _Nullable state,NSError * _Nullable error))completion;
- (NSString *)performanceDiagnostic;
- (void)close;
- (void)waveClock:(uint64_t)milliseconds;
@end
NS_ASSUME_NONNULL_END
