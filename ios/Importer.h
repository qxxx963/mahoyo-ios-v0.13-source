#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
typedef void (^WOHImportProgress)(NSString *message, double fraction);
@interface Importer : NSObject
+ (NSURL *)destination;
// Only called at the title / before opening Runtime. Preserve the official CTD.
+ (BOOL)installChengkong:(NSURL *)source error:(NSError **)error;
+ (BOOL)restoreOfficialChinese:(NSError **)error;
+ (BOOL)hasChineseBackup;
// Conservative gate for experimental bitmap rendering.
+ (BOOL)chineseTranslationActiveOrUnknown:(NSURL *)root;
+ (BOOL)validate:(NSURL *)root language:(NSString *)language error:(NSError **)error;
+ (BOOL)importFolder:(NSURL *)source language:(NSString *)language progress:(nullable WOHImportProgress)progress error:(NSError **)error;
@end
NS_ASSUME_NONNULL_END
