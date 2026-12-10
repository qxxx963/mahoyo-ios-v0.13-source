#import "RuntimeSession.h"
#include "runtime_api.h"
#include <exception>
#include <cstring>
#include <chrono>
#include <algorithm>
static NSError *RuntimeError(NSString *message) {
    return [NSError errorWithDomain:@"MahoyoRuntime" code:1 userInfo:@{NSLocalizedDescriptionKey:message}];
}
static NSDictionary *Parse(const char *result, NSError **error) {
    if (!result) { if(error)*error=RuntimeError(@"Runtime returned null"); return nil; }
    // The runtime owns its result string. Copy the bytes once before parsing;
    // do not round-trip through NSString and a second UTF-8 encoding.
    NSData *data = [NSData dataWithBytes:result length:std::strlen(result)];
    id value = [NSJSONSerialization JSONObjectWithData:data options:0 error:error];
    if (![value isKindOfClass:NSDictionary.class]) {
        if(error && value)*error=RuntimeError(@"Expected a JSON object"); return nil;
    }
    return value;
}
@implementation RuntimeSession { uint64_t _handle; BOOL _rewinding;
    uint64_t _timedCommands; double _nativeMs,_parseMs,_parsePeakMs;
}
- (NSString *)performanceDiagnostic {
    double n=_timedCommands?double(_timedCommands):1.;
    return [NSString stringWithFormat:@"Runtime bridge: %llu commands / native avg %.2f ms / JSON parse avg %.2f ms / peak %.2f ms",(unsigned long long)_timedCommands,_nativeMs/n,_parseMs/n,_parsePeakMs];
}
- (NSDictionary *)openRoot:(NSURL *)root language:(NSString *)language error:(NSError **)error {
    NSAssert(NSThread.isMainThread,@"Runtime must stay on the main thread");
    if(_rewinding){if(error)*error=RuntimeError(@"History rewind in progress");return nil;}
    [self close];
    _timedCommands=0;_nativeMs=_parseMs=_parsePeakMs=0;
    try {
        _handle=woh_create_configured(root.fileSystemRepresentation, "vanilla", language.UTF8String);
        if(!_handle){if(error)*error=RuntimeError(@"Cannot create runtime");return nil;}
        return [self snapshot:error];
    } catch(const std::exception &e) { if(error)*error=RuntimeError([NSString stringWithUTF8String:e.what()] ?: @"C++ exception"); }
      catch(...) { if(error)*error=RuntimeError(@"Unknown C++ exception"); }
    return nil;
}
- (NSDictionary *)command:(NSString *)type payload:(NSString *)payload error:(NSError **)error {
    NSAssert(NSThread.isMainThread,@"Runtime must stay on the main thread");
    if(_rewinding||!_handle){if(error)*error=RuntimeError(_rewinding?@"History rewind in progress":@"Import and open data first");return nil;}
    try {
        using Clock=std::chrono::steady_clock;
        auto start=Clock::now();
        const char *result=woh_command(_handle,type.UTF8String,payload.UTF8String);
        auto nativeEnd=Clock::now();
        NSDictionary *state=Parse(result,error);
        auto end=Clock::now();
        double native=std::chrono::duration<double,std::milli>(nativeEnd-start).count();
        double parse=std::chrono::duration<double,std::milli>(end-nativeEnd).count();
        ++_timedCommands;_nativeMs+=native;_parseMs+=parse;_parsePeakMs=std::max(_parsePeakMs,parse);
        return state;
    }
    catch(const std::exception &e){if(error)*error=RuntimeError([NSString stringWithUTF8String:e.what()] ?: @"C++ exception");}
    catch(...){if(error)*error=RuntimeError(@"Unknown C++ exception");}
    return nil;
}
- (NSDictionary *)snapshot:(NSError **)error {
    NSAssert(NSThread.isMainThread,@"Runtime must stay on the main thread");
    if(_rewinding||!_handle){if(error)*error=RuntimeError(_rewinding?@"History rewind in progress":@"Runtime not open");return nil;}
    try { return Parse(woh_snapshot(_handle),error); }
    catch(...){if(error)*error=RuntimeError(@"Snapshot failed");return nil;}
}
- (void)restoreHistory:(NSString *)payload command:(NSString *)command completion:(void (^)(NSDictionary *,NSError *))completion {
    NSAssert(NSThread.isMainThread,@"Main thread required");
    if(_rewinding||!_handle){completion(nil,RuntimeError(@"Runtime not ready"));return;}
    _rewinding=YES;uint64_t handle=_handle;NSString *request=[payload copy];NSString *action=[command copy];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{@autoreleasepool{
      NSError *error=nil;NSDictionary *state=nil;
      try{state=Parse(woh_command(handle,action.UTF8String,request.UTF8String),&error);}
      catch(const std::exception& e){error=RuntimeError([NSString stringWithUTF8String:e.what()]?:@"Rewind error");}catch(...){error=RuntimeError(@"Rewind error");}
      dispatch_async(dispatch_get_main_queue(),^{self->_rewinding=NO;completion(state,error);});
    }});
}
- (void)waveClock:(uint64_t)milliseconds {if(_handle&&!_rewinding)woh_wave_clock(_handle,milliseconds);}
- (void)close { if(_rewinding)return; if(_handle){try{woh_destroy(_handle);}catch(...){} _handle=0;} }
- (void)dealloc { [self close]; }
@end
