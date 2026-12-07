#import "Importer.h"
#import "RawInstaller.h"
#include "PackedAssets.h"
#include "ChengkongText.h"
#include <exception>
static BOOL Fail(NSError **error, NSString *message) {
    if(error)*error=[NSError errorWithDomain:@"MahoyoImport" code:1 userInfo:@{NSLocalizedDescriptionKey:message}]; return NO;
}
static BOOL Regular(NSURL *url, NSNumber **size, NSError **error) {
    NSDictionary *v=[url resourceValuesForKeys:@[NSURLIsRegularFileKey,NSURLIsSymbolicLinkKey,NSURLFileSizeKey] error:error];
    if(!v)return NO;
    if(![v[NSURLIsRegularFileKey] boolValue]||[v[NSURLIsSymbolicLinkKey] boolValue])return Fail(error,[NSString stringWithFormat:@"不是普通文件：%@",url.lastPathComponent]);
    if(size)*size=v[NSURLFileSizeKey];return YES;
}
static BOOL Directory(NSURL *url, NSError **error) {
    NSDictionary *v=[url resourceValuesForKeys:@[NSURLIsDirectoryKey,NSURLIsSymbolicLinkKey] error:error];
    if(!v)return NO;
    if(![v[NSURLIsDirectoryKey] boolValue]||[v[NSURLIsSymbolicLinkKey] boolValue])return Fail(error,[NSString stringWithFormat:@"不是普通文件夹：%@",url.lastPathComponent]);
    return YES;
}
static NSDictionary *JSON(NSURL *url,NSError **error) {
    NSNumber *size=nil;if(!Regular(url,&size,error))return nil;
    if(!size||size.unsignedLongLongValue>8*1024*1024){Fail(error,@"资源清单大小无效");return nil;}
    NSData *data=[NSData dataWithContentsOfURL:url options:0 error:error];if(!data)return nil;
    id value=[NSJSONSerialization JSONObjectWithData:data options:0 error:error];
    if(![value isKindOfClass:NSDictionary.class]){Fail(error,@"资源清单不是 JSON 对象");return nil;}return value;
}
static NSDictionary *Profile(NSError **error) {
    NSURL *url=[NSBundle.mainBundle URLForResource:@"steam11-source-profile" withExtension:@"json"];
    if(!url){Fail(error,@"IPA 缺少 Steam 1.1 资源版本清单，请重新构建");return nil;}
    return JSON(url,error);
}
static NSDictionary<NSString *,NSNumber *> *Expected(NSError **error) {
    NSDictionary *profile=Profile(error);if(!profile)return nil;
    NSMutableDictionary *expected=[NSMutableDictionary dictionary];
    for(NSDictionary *row in profile[@"archives"])expected[row[@"name"]]=@1;
    if(expected.count!=52){Fail(error,@"内置资源版本清单不完整");return nil;}return expected;
}
static NSArray<NSString *> *ValidateMetadata(NSURL *root,NSString *language,NSDictionary *expected,NSError **error) {
    NSString *suffix=@{@"ja":@"ja",@"en":@"en",@"zh-Hans":@"zc",@"zh-Hant":@"zt"}[language];
    if(!suffix){Fail(error,@"不支持所选语言");return nil;}
    NSDictionary *manifest=JSON([root URLByAppendingPathComponent:@"ios-prepared.json"],error);if(!manifest)return nil;
    id names=manifest[@"archives"];
    if((![manifest[@"schema"] isEqual:@2]&&![manifest[@"schema"] isEqual:@3])||![names isKindOfClass:NSArray.class]||[names count]!=expected.count){Fail(error,@"资源清单不匹配 Steam 1.1（需要 schema 2 或 3）");return nil;}
    NSMutableSet *seen=[NSMutableSet set];for(id name in names){if(![name isKindOfClass:NSString.class]||!expected[name]||[seen containsObject:name]){Fail(error,@"HFA 清单包含重复、未知或非法文件名");return nil;}[seen addObject:name];}
    for(NSString *name in @[@"scripts",@"text",@"images",@"meta"]){if(!Directory([root URLByAppendingPathComponent:name],error))return nil;}
    for(NSString *name in @[@"meta/bitmap-recipes.json",@"meta/image-dimensions.tsv",@"meta/native-exact-layouts.tsv",@"meta/native-composite-geometry.tsv",@"meta/effects.tsv",@"meta/ios-media.json",@"scripts/1_0.chs",[NSString stringWithFormat:@"text/script_text_%@.ctd",suffix]]){
        NSNumber *size=nil;if(!Regular([root URLByAppendingPathComponent:name],&size,NULL)||!size.unsignedLongLongValue){Fail(error,[NSString stringWithFormat:@"缺少或为空的准备文件：%@",name]);return nil;}}
    return names;
}
static BOOL CheckArchives(NSURL *root,NSArray<NSString *> *names,NSDictionary *expected,NSError **error) {
    if(!Directory(root,error))return NO;
    for(NSString *name in names){NSNumber *size=nil;NSURL *url=[root URLByAppendingPathComponent:name];
        if(!Regular(url,&size,NULL))return Fail(error,[NSString stringWithFormat:@"缺少游戏档案：%@",name]);
        if(!size||size.unsignedLongLongValue<64||size.unsignedLongLongValue>8ULL*1024*1024*1024)return Fail(error,[NSString stringWithFormat:@"%@ 文件大小超出安全范围（%@ 字节）。",name,size]);
    }
    // Validate HFA directory/index structure and every member range; no pinned
    // digest or exact archive byte-size is required.
    try { woh_ios::PackedAssets parsed(std::filesystem::path(root.fileSystemRepresentation)); (void)parsed; }
    catch(const std::exception& e){return Fail(error,[NSString stringWithFormat:@"HFA 档案结构或成员范围无效：%s",e.what()]);}
    return YES;
}
static BOOL Walk(NSURL *root,NSError **error) {
    if(!Directory(root,error))return NO;
    NSArray *keys=@[NSURLIsSymbolicLinkKey,NSURLIsDirectoryKey,NSURLIsRegularFileKey];__block NSError *walkError=nil;
    NSDirectoryEnumerator *it=[NSFileManager.defaultManager enumeratorAtURL:root includingPropertiesForKeys:keys options:0 errorHandler:^BOOL(NSURL *u,NSError *e){walkError=e;return NO;}];
    if(!it)return Fail(error,@"无法读取所选目录");
    for(NSURL *item in it){NSDictionary *v=[item resourceValuesForKeys:keys error:error];if(!v)return NO;
        if([v[NSURLIsSymbolicLinkKey] boolValue]||(![v[NSURLIsDirectoryKey] boolValue]&&![v[NSURLIsRegularFileKey] boolValue]))return Fail(error,@"导入目录包含符号链接或不支持的文件类型");}
    if(walkError){if(error)*error=walkError;return NO;}return YES;
}
// The split package deliberately omits MP4 duplicates. Extract only the exact
// names in the trusted local media manifest, from bounded HFA subranges.
static BOOL MaterializeMovies(NSURL *root,WOHImportProgress progress,NSError **error) {
    NSDictionary *map=JSON([root URLByAppendingPathComponent:@"meta/ios-media.json"],error);if(!map)return NO;
    NSCharacterSet *unsafe=[[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyz0123456789_ .-"] invertedSet];
    NSMutableArray<NSString *> *movies=[NSMutableArray array];
    for(id item in map){
      if(![item isKindOfClass:NSString.class])return Fail(error,@"无效的音视频索引");NSString *name=item;
      if(![name hasSuffix:@".mp4"])continue;
      if([name hasPrefix:@"."]||[name rangeOfCharacterFromSet:unsafe].location!=NSNotFound||![map[name] isEqual:[@"video/" stringByAppendingString:name]])return Fail(error,@"无效的视频索引路径");
      [movies addObject:name];
    }
    if(!movies.count)return YES;
    NSURL *video=[root URLByAppendingPathComponent:@"video" isDirectory:YES];NSFileManager *fm=NSFileManager.defaultManager;
    if(![fm createDirectoryAtURL:video withIntermediateDirectories:YES attributes:nil error:error])return NO;
    if(!Directory(video,error))return NO;
    try {
      woh_ios::PackedAssets packed(std::filesystem::path([root URLByAppendingPathComponent:@"archives"].fileSystemRepresentation));
      for(NSString *name in movies){
        NSURL *target=[video URLByAppendingPathComponent:name];auto member=packed.range(name.UTF8String);NSNumber *size=nil;
        if([fm fileExistsAtPath:target.path]){if(!Regular(target,&size,error)||size.unsignedLongLongValue!=member.length)return Fail(error,[NSString stringWithFormat:@"视频文件不完整：%@",name]);continue;}
        if(progress)progress([NSString stringWithFormat:@"正在从 HFA 提取视频：%@",name],1);
        packed.extract(name.UTF8String,std::filesystem::path(target.fileSystemRepresentation));
        if(!Regular(target,&size,error)||size.unsignedLongLongValue!=member.length)return Fail(error,@"提取的视频长度不正确");
      }
    }catch(const std::exception& e){return Fail(error,[NSString stringWithUTF8String:e.what()]?:@"提取视频失败");}
    return YES;
}
// A text-only opt-in, deliberately separate from archive/font installation.
static NSURL *ChineseTable(NSURL *root){return [root URLByAppendingPathComponent:@"text/script_text_zc.ctd"];}
static NSURL *ChineseBackup(NSURL *root){return [root URLByAppendingPathComponent:@"text/script_text_zc.official.bak"];}
static NSData *ReadChinese(NSURL *url,NSError **error){NSNumber *size=nil;if(!Regular(url,&size,error))return nil;if(!size||!size.unsignedLongLongValue||size.unsignedLongLongValue>woh_ios::chengkong::maxBytes){Fail(error,@"中文文本文件大小无效");return nil;}NSData *data=[NSData dataWithContentsOfURL:url options:0 error:error];if(data.length!=size.unsignedLongLongValue){Fail(error,@"中文文本读取不完整");return nil;}return data;}
static BOOL ValidateChinese(NSData *original,NSData *translated,NSError **error){if(!original||!translated)return NO;try{woh_ios::chengkong::verify({static_cast<const char*>(original.bytes),original.length},{static_cast<const char*>(translated.bytes),translated.length});return YES;}catch(const std::exception& e){return Fail(error,[NSString stringWithFormat:@"汉化文本验证失败：%s",e.what()]);}}
static BOOL InstallChinese(NSURL *root,NSURL *source,NSError **error){
 if(![source.lastPathComponent isEqual:@"woh_chs_fixed.txt"])return Fail(error,@"请选择澄空项目中未重编码的 woh_chs_fixed.txt，不要选择 remapped.txt 或 EXE/DLL。");
 if(!Directory([root URLByAppendingPathComponent:@"text"],error))return NO;
 NSURL *target=ChineseTable(root),*backup=ChineseBackup(root);BOOL exists=[NSFileManager.defaultManager fileExistsAtPath:backup.path];
 NSData *current=ReadChinese(target,error);if(!current)return NO;NSData *original=exists?ReadChinese(backup,error):current;if(!original)return NO;
 BOOL scoped=[source startAccessingSecurityScopedResource];NSData *translated=nil;@try{translated=ReadChinese(source,error);}@finally{if(scoped)[source stopAccessingSecurityScopedResource];}
 if(!ValidateChinese(original,translated,error))return NO;
 if(!exists&&![original writeToURL:backup options:NSDataWritingAtomic error:error])return NO;
 return [translated writeToURL:target options:NSDataWritingAtomic error:error];
}
@implementation Importer
+ (NSURL *)destination {
    NSURL *base=[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
    return [base URLByAppendingPathComponent:@"PreparedGame" isDirectory:YES];
}
+ (BOOL)chineseTranslationActiveOrUnknown:(NSURL *)root {
 // A missing backup is normal on an unmodified installation. A present
 // backup that differs from the active CTD, or cannot be checked, blocks
 // experimental bitmap drawing. No marker is modified by this query.
 NSURL *backup=ChineseBackup(root);if(![NSFileManager.defaultManager fileExistsAtPath:backup.path])return NO;
 NSData *before=ReadChinese(backup,NULL),*current=ReadChinese(ChineseTable(root),NULL);
 return !before||!current||![before isEqualToData:current];
}
+ (BOOL)hasChineseBackup {return [NSFileManager.defaultManager fileExistsAtPath:ChineseBackup(self.destination).path];}
+ (BOOL)installChengkong:(NSURL *)source error:(NSError **)error {return InstallChinese(self.destination,source,error);}
+ (BOOL)restoreOfficialChinese:(NSError **)error {NSURL *root=self.destination;if(!Directory([root URLByAppendingPathComponent:@"text"],error))return NO;NSData *original=ReadChinese(ChineseBackup(root),error);if(!original)return NO;if(!Regular(ChineseTable(root),NULL,error)||!ValidateChinese(original,original,error))return NO;return [original writeToURL:ChineseTable(root) options:NSDataWritingAtomic error:error];}
+ (BOOL)validate:(NSURL *)root language:(NSString *)language error:(NSError **)error {
    NSDictionary *expected=Expected(error);if(!expected)return NO;
    NSArray *names=ValidateMetadata(root,language,expected,error);if(!names)return NO;
    return CheckArchives([root URLByAppendingPathComponent:@"archives" isDirectory:YES],names,expected,error);
}
+ (BOOL)importFolder:(NSURL *)source language:(NSString *)language progress:(WOHImportProgress)progress error:(NSError **)error {
    NSFileManager *fm=NSFileManager.defaultManager;NSURL *dst=self.destination;
    if([fm fileExistsAtPath:dst.path])return Fail(error,@"已安装游戏资源。请点击「打开」；不会覆盖现有资源或存档。");
    BOOL access=[source startAccessingSecurityScopedResource];
    __block BOOL ok=NO;__block NSError *localError=nil;NSError *coordError=nil;
    @try {
      if(progress)progress(@"正在读取所选文件夹…",0);
      NSFileCoordinator *coordinator=[[NSFileCoordinator alloc]initWithFilePresenter:nil];
      [coordinator coordinateReadingItemAtURL:source options:0 error:&coordError byAccessor:^(NSURL *readURL){
        NSURL *root=readURL,*archiveRoot=[root URLByAppendingPathComponent:@"archives" isDirectory:YES];
        if(!Directory(root,&localError))return;
        NSDictionary *expected=Expected(&localError);if(!expected)return;
        BOOL native=NO;NSURL *exe=nil;NSDictionary *hashes=nil;
        BOOL raw=![fm fileExistsAtPath:[root URLByAppendingPathComponent:@"ios-prepared.json"].path];
        if(raw){
          NSArray *files=[fm contentsOfDirectoryAtPath:root.path error:&localError];if(!files)return;
          BOOL hasHFA=NO;for(NSString *file in files)if([file.lowercaseString hasSuffix:@".hfa"]){hasHFA=YES;break;}
          if(!hasHFA){Fail(&localError,@"没有找到游戏资源。请选择包含 WoH.exe 或 WoH.steam.exe 和完整 data*.hfa 档案的游戏目录，或包含 ios-prepared.json 的准备文件夹（不是其上一级目录）。");return;}
          archiveRoot=root;root=[root URLByAppendingPathComponent:@"MahoyoMetadata" isDirectory:YES];
          if(![fm fileExistsAtPath:[root URLByAppendingPathComponent:@"ios-prepared.json"].path]){
            native=YES;
            // Some local folders contain a launcher called WoH.exe and the
            // engine under WoH.steam.exe. Accept only verified engine variants.
            NSMutableArray<NSString *> *diagnostics=[NSMutableArray array];
            for(NSString *candidateName in @[@"WoH.steam.exe", @"WoH.exe"]){
              NSURL *candidate=[archiveRoot URLByAppendingPathComponent:candidateName];
              if(![fm fileExistsAtPath:candidate.path])continue;
              NSNumber *candidateSize=nil; NSError *candidateError=nil;
              if(!Regular(candidate,&candidateSize,&candidateError)){
                [diagnostics addObject:[NSString stringWithFormat:@"%@：%@",candidateName,candidateError.localizedDescription?:@"无法读取普通文件"]];continue;
              }
              if(progress)progress([NSString stringWithFormat:@"正在验证 %@ 版本…",candidateName],0);
              if(WOHCheckRawExecutable(candidate,&candidateError)){exe=candidate;break;}
              [diagnostics addObject:[NSString stringWithFormat:@"%@（%@ 字节）：%@",candidateName,candidateSize,candidateError.localizedDescription?:@"校验失败"]];
            }
            if(!exe){
              NSString *detail=diagnostics.count?[diagnostics componentsJoinedByString:@"\n"]:@"没有找到 WoH.exe 或 WoH.steam.exe。";
              Fail(&localError,[NSString stringWithFormat:@"没有找到与原版 Steam 1.1 匹配的引擎文件。若 WoH.exe 是启动器，请确认同目录有原始 WoH.steam.exe。也可通过 Steam 验证游戏文件完整性。\n%@",detail]);return;
            }
            NSMutableSet *actual=[NSMutableSet set];for(NSString *name in files)if([name.lowercaseString hasSuffix:@".hfa"])[actual addObject:name];
            if(![actual isEqualToSet:[NSSet setWithArray:expected.allKeys]]){Fail(&localError,@"HFA 文件列表不匹配 Steam 1.1 的 52 个档案，请检查是否缺少文件或包含其他版本档案。");return;}
            hashes=@{};
          }
        }
        if(progress)progress(@"正在检查资源清单与 52 个 HFA 文件…",0);
        if(!native&&!Directory(root,&localError))return;
        if(!raw&&[root.lastPathComponent isEqualToString:@"MahoyoMetadata"]&&![fm fileExistsAtPath:archiveRoot.path]){Fail(&localError,@"选中了元数据子文件夹。请返回上一级，选择包含所有 data*.hfa 和 MahoyoMetadata 的整个原始游戏目录。");return;}
        NSArray<NSString *> *names=native?[expected.allKeys sortedArrayUsingSelector:@selector(compare:)]:ValidateMetadata(root,language,expected,&localError);if(!names||!CheckArchives(archiveRoot,names,expected,&localError))return;
        // Only copy runtime resources, never the source EXE or unrelated folders.
        NSArray *required=@[@"scripts",@"text",@"images",@"meta"],*optional=@[@"fonts",@"video",@"audio-ios"];
        NSMutableArray<NSString *> *dirs=native?[NSMutableArray array]:[required mutableCopy];if(!native)for(NSString *name in optional)if([fm fileExistsAtPath:[root URLByAppendingPathComponent:name].path])[dirs addObject:name];
        for(NSString *name in dirs)if(!Walk([root URLByAppendingPathComponent:name],&localError))return;
        NSURL *parent=[dst URLByDeletingLastPathComponent];if(![fm createDirectoryAtURL:parent withIntermediateDirectories:YES attributes:nil error:&localError])return;
        NSURL *staging=[parent URLByAppendingPathComponent:[@"import-" stringByAppendingString:NSUUID.UUID.UUIDString] isDirectory:YES];
        @try {
          NSURL *outArchives=[staging URLByAppendingPathComponent:@"archives" isDirectory:YES];
          if(![fm createDirectoryAtURL:outArchives withIntermediateDirectories:YES attributes:nil error:&localError])return;
          if(progress)progress(native?@"正在准备原始 HFA 安装…":@"正在复制脚本、元数据和视频…",0);
          for(NSString *name in dirs)if(![fm copyItemAtURL:[root URLByAppendingPathComponent:name] toURL:[staging URLByAppendingPathComponent:name] error:&localError])return;
          if(!native&&![fm copyItemAtURL:[root URLByAppendingPathComponent:@"ios-prepared.json"] toURL:[staging URLByAppendingPathComponent:@"ios-prepared.json"] error:&localError])return;
          unsigned long long total=0,done=0;for(NSString *name in names){NSDictionary *attrs=[fm attributesOfItemAtPath:[archiveRoot URLByAppendingPathComponent:name].path error:nil];total+=[attrs[NSFileSize] unsignedLongLongValue];}
          for(NSUInteger i=0;i<names.count;++i){NSString *name=names[i];
            double fraction=(total?(double)done/total:0)*(native?0.70:1.0);
            if(progress)progress([NSString stringWithFormat:@"正在复制游戏档案 %lu/%lu：%@",(unsigned long)(i+1),(unsigned long)names.count,name],fraction);
            NSURL *copy=[outArchives URLByAppendingPathComponent:name];
            if(![fm copyItemAtURL:[archiveRoot URLByAppendingPathComponent:name] toURL:copy error:&localError])return;
            
            NSDictionary *copiedAttrs=[fm attributesOfItemAtPath:copy.path error:nil];done+=[copiedAttrs[NSFileSize] unsignedLongLongValue];
          }
          if(native&&!WOHPrepareRaw(exe,staging,names,progress,&localError))return;
          NSURL *translation=[readURL URLByAppendingPathComponent:@"woh_chs_fixed.txt"];
          if([fm fileExistsAtPath:translation.path]){if(progress)progress(@"正在验证并安装澄空汉化文本…",0.94);if(!InstallChinese(staging,translation,&localError))return;}

          if(!MaterializeMovies(staging,progress,&localError))return;
          if(raw){
            NSURL *manifestURL=[staging URLByAppendingPathComponent:@"ios-prepared.json"];
            NSDictionary *installedManifest=JSON(manifestURL,&localError);if(!installedManifest)return;
            NSMutableDictionary *complete=[installedManifest mutableCopy];complete[@"metadataOnly"]=@NO;
            NSData *bytes=[NSJSONSerialization dataWithJSONObject:complete options:NSJSONWritingPrettyPrinted error:&localError];
            if(!bytes||![bytes writeToURL:manifestURL options:NSDataWritingAtomic error:&localError])return;
          }
          if(progress)progress(@"正在检查安装结果…",1);
          if(![self validate:staging language:language error:&localError]||![fm moveItemAtURL:staging toURL:dst error:&localError])return;
          ok=YES;
        } @finally {if(!ok)[fm removeItemAtURL:staging error:NULL];}
      }];
    } @catch(NSException *exception){Fail(&localError,exception.reason?:@"读取资源时发生异常");}
      @finally {if(access)[source stopAccessingSecurityScopedResource];}
    if(!ok&&error)*error=localError?:coordError?:[NSError errorWithDomain:@"MahoyoImport" code:2 userInfo:@{NSLocalizedDescriptionKey:@"无法访问所选文件夹。请确认已下载到本机并有足够存储空间。"}];
    return ok;
}
@end
