#import "Importer.h"
// staging contains only the copied, verified original HFA files in archives/.
BOOL WOHPrepareRaw(NSURL *exe, NSURL *staging, NSArray<NSString *> *names, WOHImportProgress progress, NSError **error);
BOOL WOHCheckRawExecutable(NSURL *exe,NSError **error);
BOOL WOHVerifyArchive(NSURL *file,NSString *sha,NSError **error);
