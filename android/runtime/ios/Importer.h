#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
typedef void (^WOHImportProgress)(NSString *message, double fraction);
@interface Importer : NSObject
+ (NSURL *)destination;
+ (BOOL)validate:(NSURL *)root language:(NSString *)language error:(NSError **)error;
+ (BOOL)importFolder:(NSURL *)source language:(NSString *)language progress:(nullable WOHImportProgress)progress error:(NSError **)error;
@end
NS_ASSUME_NONNULL_END
