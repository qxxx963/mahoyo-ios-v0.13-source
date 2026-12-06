#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
@interface Importer : NSObject
+ (NSURL *)destination;
+ (BOOL)validate:(NSURL *)root language:(NSString *)language error:(NSError **)error;
+ (BOOL)importFolder:(NSURL *)source language:(NSString *)language error:(NSError **)error;
@end
NS_ASSUME_NONNULL_END
