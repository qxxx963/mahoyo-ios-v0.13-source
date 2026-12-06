#import "Importer.h"
static BOOL Fail(NSError **error, NSString *message) {
    if(error)*error=[NSError errorWithDomain:@"MahoyoImport" code:1 userInfo:@{NSLocalizedDescriptionKey:message}]; return NO;
}
@implementation Importer
+ (NSURL *)destination {
    NSURL *base=[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
    return [base URLByAppendingPathComponent:@"PreparedGame" isDirectory:YES];
}
+ (BOOL)validate:(NSURL *)root language:(NSString *)language error:(NSError **)error {
    NSDictionary *suffix=@{@"ja":@"ja",@"en":@"en",@"zh-Hans":@"zc",@"zh-Hant":@"zt"};
    NSString *s=suffix[language]; if(!s)return Fail(error,@"Unsupported language");
    NSFileManager *fm=NSFileManager.defaultManager;
    for(NSString *name in @[@"scripts",@"text",@"images"]) {
        BOOL dir=NO; if(![fm fileExistsAtPath:[root URLByAppendingPathComponent:name].path isDirectory:&dir]||!dir)
            return Fail(error,[NSString stringWithFormat:@"Missing prepared directory: %@. Run ios/desktop/prepare.py first.",name]);
    }
    NSString *table=[NSString stringWithFormat:@"text/script_text_%@.ctd",s];
    BOOL dir=NO;if(![fm fileExistsAtPath:[root URLByAppendingPathComponent:table].path isDirectory:&dir]||dir)
        return Fail(error,[NSString stringWithFormat:@"Missing prepared file: %@",table]);
    NSURL *marker=[root URLByAppendingPathComponent:@"ios-prepared.json"];
    if([fm fileExistsAtPath:marker.path]){
        NSData *bytes=[NSData dataWithContentsOfURL:marker];if(!bytes||bytes.length>1024*1024)return Fail(error,@"Invalid prepared manifest size");
        id manifest=[NSJSONSerialization JSONObjectWithData:bytes options:0 error:error];if(![manifest isKindOfClass:NSDictionary.class]||(![manifest[@"schema"] isEqual:@2]&&![manifest[@"schema"] isEqual:@3])||![manifest[@"buildId"] isEqual:@13060638]||![manifest[@"archives"] isKindOfClass:NSArray.class]||[manifest[@"archives"] count]==0)return Fail(error,@"Invalid prepared manifest; run v0.5 desktop prepare.py");
        for(id name in manifest[@"archives"]){if(![name isKindOfClass:NSString.class]||![name hasSuffix:@".hfa"]||[name containsString:@"/"]||[name containsString:@"\\"]||[name containsString:@":"]||![[root URLByAppendingPathComponent:[@"archives/" stringByAppendingString:name]] checkResourceIsReachableAndReturnError:NULL])return Fail(error,@"Missing or invalid packed archive");}
        for(NSString *file in @[@"meta/bitmap-recipes.json",@"meta/image-dimensions.tsv",@"meta/native-exact-layouts.tsv",@"meta/native-composite-geometry.tsv",@"meta/effects.tsv",@"meta/ios-media.json",@"scripts/1_0.chs"]){if(![[root URLByAppendingPathComponent:file] checkResourceIsReachableAndReturnError:NULL])return Fail(error,[NSString stringWithFormat:@"Missing prepared data: %@",file]);}
    } else return Fail(error,@"Missing prepared manifest (schema 2 or 3)");
    return YES; // Desktop preparation verifies hashes; phone import checks structure only.
}
+ (BOOL)importFolder:(NSURL *)source language:(NSString *)language error:(NSError **)error {
    NSFileManager *fm=NSFileManager.defaultManager; NSURL *dst=self.destination;
    // Never replace an existing installation: its runtime may own saved progress.
    if([fm fileExistsAtPath:dst.path])return Fail(error,@"Prepared data already installed; replacement disabled in this diagnostic build to protect saves.");
    BOOL access=[source startAccessingSecurityScopedResource];
    @try {
        if(![self validate:source language:language error:error])return NO;
        NSArray *keys=@[NSURLIsSymbolicLinkKey,NSURLIsDirectoryKey,NSURLIsRegularFileKey];
        __block NSError *walkError=nil;
        NSDirectoryEnumerator *it=[fm enumeratorAtURL:source includingPropertiesForKeys:keys options:0 errorHandler:^BOOL(NSURL *u,NSError *e){walkError=e;return NO;}];
        if(!it)return Fail(error,@"Cannot enumerate selected folder");
        for(NSURL *item in it){
            NSDictionary *v=[item resourceValuesForKeys:keys error:error]; if(!v)return NO;
            if([v[NSURLIsSymbolicLinkKey] boolValue]||(![v[NSURLIsDirectoryKey] boolValue]&&![v[NSURLIsRegularFileKey] boolValue]))return Fail(error,@"Unsupported file type or symbolic link in import");
        }
        if(walkError){if(error)*error=walkError;return NO;}
        NSURL *parent=[dst URLByDeletingLastPathComponent];
        if(![fm createDirectoryAtURL:parent withIntermediateDirectories:YES attributes:nil error:error])return NO;
        NSURL *staging=[parent URLByAppendingPathComponent:[@"import-" stringByAppendingString:NSUUID.UUID.UUIDString] isDirectory:YES];
        if(![fm copyItemAtURL:source toURL:staging error:error]){[fm removeItemAtURL:staging error:NULL];return NO;}
        if(![self validate:staging language:language error:error]||![fm moveItemAtURL:staging toURL:dst error:error]){[fm removeItemAtURL:staging error:NULL];return NO;}
        // Large user-supplied game assets can be restored from the original source.
        // Do not exclude the directory from backups: runtime also stores progress here.
        return YES;
    } @finally { if(access)[source stopAccessingSecurityScopedResource]; }
}
@end
