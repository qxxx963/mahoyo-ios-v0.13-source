#import "RuntimeSession.h"
#include "runtime_api.h"
#include <exception>
static NSError *RuntimeError(NSString *message) {
    return [NSError errorWithDomain:@"MahoyoRuntime" code:1 userInfo:@{NSLocalizedDescriptionKey:message}];
}
static NSDictionary *Parse(const char *result, NSError **error) {
    if (!result) { if(error)*error=RuntimeError(@"Runtime returned null"); return nil; }
    NSString *copy = [NSString stringWithUTF8String:result];
    if (!copy) { if(error)*error=RuntimeError(@"Invalid UTF-8 snapshot"); return nil; }
    NSData *data = [copy dataUsingEncoding:NSUTF8StringEncoding];
    id value = [NSJSONSerialization JSONObjectWithData:data options:0 error:error];
    if (![value isKindOfClass:NSDictionary.class]) {
        if(error && value)*error=RuntimeError(@"Expected a JSON object"); return nil;
    }
    return value;
}
@implementation RuntimeSession { uint64_t _handle; BOOL _rewinding; }
- (NSDictionary *)openRoot:(NSURL *)root language:(NSString *)language error:(NSError **)error {
    NSAssert(NSThread.isMainThread,@"Runtime must stay on the main thread");
    if(_rewinding){if(error)*error=RuntimeError(@"History rewind in progress");return nil;}
    [self close];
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
    try { return Parse(woh_command(_handle,type.UTF8String,payload.UTF8String),error); }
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
