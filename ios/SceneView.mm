#include "RenderTimingPolicy.h"
#include "MaterialCachePolicy.h"
#include "AnimationRenderPolicy.h"
#include "ExtraFrontend.h"
#include "SettingsMath.h"
#import "SceneView.h"
#import "SystemSoundEvent.h"
#import "NativeTextRenderer.h"
#import <QuartzCore/CAMetalLayer.h>
#import <QuartzCore/CAMediaTiming.h>
#import <ImageIO/ImageIO.h>
#include "PackedAssets.h"
#import "Importer.h"
#include "MetalGeometry.h"
#include "GPUTextAtlas.h"
#include "GlyphDrawBatch.h"
#include "GlyphVertexPool.h"
#include "TransitionTextPolicy.h"
#include "RenderReusePolicy.h"
#include "KnifeFrontendGeometry.h"
#include "GameCanvas.h"
#include "DialogueFrame.h"
#include "ParticleGeometry.h"
#include "LocalWave.h"
#include "WindowWave.h"
#include "NoiseTimeline.h"
#include "WindowGeometry.h"
#include "WindowRenderMath.h"
#include "AdvancedRenderMath.h"
#include "WikFrontend.h"
#include "WarmImages.h"
#include "WarmCachePolicy.h"
#include "ImageTexturePolicy.h"
#include "../runtime/image_header.h"
#include <fstream>
#include "ReadingCursor.h"
#include "ReadingMode.h"
#include "CaptureFrame.h"
#include "FramePipeline.h"
#include "PerformanceHUDPolicy.h"
#include "../runtime/title_frontend.h"
#include "MenuInteraction.h"
#include <memory>
#include <os/proc.h>
#include <algorithm>
#include <cstdint>
#include <array>
#include <vector>
#include <cfloat>
#include <cmath>
#include <cstring>
static constexpr NSUInteger W=1920,H=1080;
static CGFloat N(NSDictionary *d,NSString *key,CGFloat fallback){id v=d[key];if(![v isKindOfClass:NSNumber.class])return fallback;double n=[v doubleValue];return std::isfinite(n)?n:fallback;}
static NSString *S(NSDictionary *d,NSString *key){id v=d[key];return [v isKindOfClass:NSString.class]?v:@"";}
static NSDictionary *D(id v){return [v isKindOfClass:NSDictionary.class]?v:nil;}
static NSString *FrontendContext(NSDictionary *state,NSString *style){
 NSString *scene=S(state,@"scene"),*epoch=S(state,@"runtimeEpoch");
 if(!woh_ios::frontendStyleAllowed(style.UTF8String?:"",scene.UTF8String?:""))return @"";
 if([style isEqual:@"choice"]||[style isEqual:@"wik"]){NSDictionary *choice=D(state[@"choice"]);NSString *rev=S(choice,@"revision"),*profile=S(choice,@"profile");NSString *expected=[style isEqual:@"wik"]?@"wik164":@"text161";if(!rev.length||![expected isEqual:profile])return @"";return [NSString stringWithFormat:@"%@/%@/%@/%@",epoch,scene,profile,rev];}
 if([style isEqual:@"teatime"]||([style isEqual:@"save"]&&[scene isEqual:@"teatime"])){NSDictionary *modal=D(state[@"modal"]);NSNumber *mid=modal[@"id"],*revision=modal[@"revision"];if(![mid isKindOfClass:NSNumber.class]||!mid.unsignedLongLongValue||![revision isKindOfClass:NSNumber.class])return @"";return [NSString stringWithFormat:@"%@/%@/%@/%@/%@",epoch,scene,style,mid,revision];}
 return [NSString stringWithFormat:@"%@/%@/%@",epoch,scene,style];
}
static NSArray *A(id v){return [v isKindOfClass:NSArray.class]?v:@[];}
// Runtime serializes both particle family dictionaries even while inactive.
// Do not confuse dictionary presence with an active effect or resource ACK.
static BOOL HasActiveParticles(id raw){
 NSDictionary *particles=D(raw);if(!particles)return NO;
 for(NSString *name in @[@"fallNote",@"focusLine"]){NSDictionary *f=D(particles[name]);if(!f)continue;
  if([f[@"active"] boolValue]||[f[@"pendingResource"] boolValue]||A(f[@"sprites"]).count>0)return YES;
 }
 return NO;
}
static void ActiveLayerEffects(NSDictionary *state,BOOL *wave,BOOL *noise){
 *wave=NO;*noise=NO;
 for(id raw in A(state[@"layers"])){NSDictionary *layer=D(raw);if(!layer||N(layer,@"alpha",1)<=.0001)continue;
  if(D(layer[@"wave"]))*wave=YES;if(D(layer[@"noise"]))*noise=YES;
 }
}
static BOOL ParticleBlocksReuse(id raw){
 if(!raw||raw==NSNull.null)return NO;
 NSDictionary *particles=D(raw);if(!particles||particles.count!=2)return YES;
 for(NSString *name in @[@"fallNote",@"focusLine"]){NSDictionary *f=D(particles[name]);
  BOOL valid=f&&[f[@"active"] isKindOfClass:NSNumber.class]&&[f[@"pendingResource"] isKindOfClass:NSNumber.class]&&[f[@"resources"] isKindOfClass:NSArray.class]&&[f[@"sprites"] isKindOfClass:NSArray.class];
  if(!valid)return YES;
  if(woh_ios::render_reuse::familyBlocks(valid,[f[@"active"] boolValue],[f[@"pendingResource"] boolValue],A(f[@"resources"]).count!=0,A(f[@"sprites"]).count!=0))return YES;
 }
 return NO;
}
// Only cache the layer pass when every particle is drawn AFTER all root
// layers. Never move an interleaved sprite across a blend/window operation.
static BOOL LayeredBackgroundEnabled(){
#ifdef WOH_DISABLE_LAYERED_CACHE
 return NO;
#else
 return ![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableLayeredBackground"];
#endif
}
static BOOL ParticleSuffixSafe(NSDictionary *state){
 id raw=state[@"particles"];if(!ParticleBlocksReuse(raw))return YES;
 NSDictionary *families=D(raw);if(!families||families.count!=2)return NO;
 double lastZ=-DBL_MAX;
 for(id item in A(state[@"layers"])){NSDictionary *l=D(item);if(!l)return NO;if(N(l,@"parent",-1)<0){if(l[@"z"]&&![l[@"z"] isKindOfClass:NSNumber.class])return NO;double z=N(l,@"z",0);if(!std::isfinite(z))return NO;lastZ=std::max(lastZ,z);}}
 for(NSString *name in @[@"fallNote",@"focusLine"]){NSDictionary *f=D(families[name]);
  if(!f||![f[@"active"] isKindOfClass:NSNumber.class]||![f[@"pendingResource"] isKindOfClass:NSNumber.class]||![f[@"resources"] isKindOfClass:NSArray.class]||![f[@"sprites"] isKindOfClass:NSArray.class]||[f[@"pendingResource"] boolValue])return NO;
  for(id item in A(f[@"resources"]))if(![item isKindOfClass:NSString.class])return NO;
  for(id item in A(f[@"sprites"])){NSDictionary *sprite=D(item);id priority=sprite[@"priority"];if(![priority isKindOfClass:NSNumber.class]||!woh_ios::render_reuse::suffixParticle([priority doubleValue],lastZ))return NO;}
 }
 return YES;
}
static void CountRenderReason(NSMutableDictionary<NSString *,NSNumber *> *counts,NSString *reason){
 if(reason.length)counts[reason]=@([counts[reason] unsignedIntegerValue]+1);
}
static NSString *RenderReasons(NSDictionary<NSString *,NSNumber *> *counts){
 NSMutableArray<NSString *> *parts=[NSMutableArray array];
 for(NSString *reason in [[counts allKeys] sortedArrayUsingSelector:@selector(compare:)]) [parts addObject:[NSString stringWithFormat:@"%@: %@",reason,counts[reason]]];
 return parts.count?[parts componentsJoinedByString:@" / "]:@"—";
}

static uint32_t RGB(id v,uint32_t fallback){if([v isKindOfClass:NSNumber.class])return [v unsignedIntValue]&0xffffff;if([v isKindOfClass:NSString.class]){NSString *s=v;if([s hasPrefix:@"#"]&&s.length==7){unsigned int n;NSScanner *scan=[NSScanner scannerWithString:[s substringFromIndex:1]];if([scan scanHexInt:&n]&&scan.isAtEnd)return n;}if([s isEqual:@"white"])return 0xffffff;if([s isEqual:@"black"])return 0;}return fallback;}
static void Note(NSString **issue,NSString *message){if(!*issue)*issue=message;}
struct alignas(16) MetalParams {float tint[4]={1,1,1,1},bounds[4]={0,0,1,1};float opacity=1;int32_t blend=0,flag=0,colorMode=0,brightness=0,contrast=0,rgb=0,premultiplied=0,kind=0,progress=0,strength=256,pad=0;
 float center[4]={0,0,1920,1080},windowColor[4]={},patchDst[8][4]={},patchSrc[8][4]={};int32_t patchCount=0,atlasSide=1,finalFamily=0,reserved=0;};
// Six float4s per instance, matching ParticleInstance in SceneShaders.metal.
struct alignas(16) ParticleInstance {woh_ios::Quad quad;float bounds[4];float opacity,premultiplied,pad[2];};
static_assert(sizeof(ParticleInstance)==96,"Particle instance ABI");
static constexpr size_t particleBatchLimit=4096/sizeof(ParticleInstance);
static_assert(sizeof(MetalParams)==384&&sizeof(woh_ios::Vertex)==16,"MSL ABI");
static void WindowParams(MetalParams &p,const woh_ios::WindowSpec &spec,bool inverse=false){
 auto center=spec.center();std::memcpy(p.center,center.data(),sizeof(p.center));auto color=spec.color();p.windowColor[0]=((color>>16)&255)/255.f;p.windowColor[1]=((color>>8)&255)/255.f;p.windowColor[2]=(color&255)/255.f;p.windowColor[3]=(color>>24)/255.f;
 auto patches=spec.patches(inverse);p.patchCount=patches.count;p.atlasSide=spec.atlas;for(int i=0;i<patches.count;++i){std::memcpy(p.patchDst[i],patches.items[i].dst.data(),sizeof(p.patchDst[i]));std::memcpy(p.patchSrc[i],patches.items[i].src.data(),sizeof(p.patchSrc[i]));}
}
static int WindowInt(NSDictionary *w,NSString *key){double n=N(w,key,0);if(n<-65536||n>65536||floor(n)!=n)throw std::runtime_error("Invalid window integer");return int(n);}
struct GroupDraw{MetalParams p;woh_ios::Quad q;__strong id<MTLTexture> image=nil,palette=nil;__strong id<MTLBuffer> waveBuffer=nil;NSUInteger waveCount=0,sourceWidth=0,sourceHeight=0;};
@interface WOHMetalImage : NSObject
@property(nonatomic,strong) id<MTLTexture> texture;
@property(nonatomic) BOOL premultiplied;
@property(nonatomic) CGRect cursorRect;
@property(nonatomic) CGFloat cursorAlpha;
@property(nonatomic) BOOL cursorPage;
@property(nonatomic) BOOL fallback;
@property(nonatomic) CGFloat sourceScaleX;
@property(nonatomic) CGFloat sourceScaleY;
@property(nonatomic) NSUInteger sourceWidth;
@property(nonatomic) NSUInteger sourceHeight;
@property(nonatomic) NSUInteger sourceSample;
@end
@implementation WOHMetalImage
- (instancetype)init {if((self=[super init])){_sourceScaleX=1.;_sourceScaleY=1.;_sourceSample=1;}return self;}
@end
@interface WOHMetalTextPage : NSObject
@property(nonatomic,strong) WOHTextAtlasPage *page;
@property(nonatomic,strong) id<MTLTexture> texture;
@end
@implementation WOHMetalTextPage
@end
static woh_ios::gpu_text::Rect AtlasRect(CGRect r){return {r.origin.x,r.origin.y,r.size.width,r.size.height};}
static double SourceStart(double value,WOHMetalImage *image,BOOL horizontal){NSUInteger sample=image.sourceSample?:1;return woh_ios::imageTextureSourceStart(value,(uint32_t)sample,horizontal?image.sourceScaleX:image.sourceScaleY);}
static double SourceEnd(double value,WOHMetalImage *image,BOOL horizontal){NSUInteger sample=image.sourceSample?:1;return woh_ios::imageTextureSourceEnd(value,(uint32_t)sample,horizontal?image.sourceScaleX:image.sourceScaleY);}
@interface WOHNoiseFrame : NSObject {
@public woh_ios::NoiseTimeline timeline;
}
@property(nonatomic,copy) NSDictionary *layer;
@property(nonatomic) int profile;
@end
@implementation WOHNoiseFrame
@end
@interface SceneView () <MTKViewDelegate>
- (UIImage *)thumbnailWithCompletion:(void (^)(UIImage *))completion;
- (void)pumpWarm;
- (void)requestSceneDisplay;
- (void)updateWarm:(NSDictionary *)state;
- (void)clearWarmCache;
- (void)removeWarmImage:(NSString *)name;
- (void)clearStaticBackgrounds;
- (void)storeWindow:(id<MTLTexture>)texture key:(NSArray *)key;
- (BOOL)copyBackgroundTexture:(id<MTLTexture>)source to:(id<MTLTexture>)destination command:(id<MTLCommandBuffer>)cmd;
- (void)updateAnimationRenderSize;
- (void)applyRequestedRenderSize;
@end
@implementation SceneView {
 std::shared_ptr<woh_ios::PackedAssets> _packed;
 NSURL *_root; NSDictionary *_recipes,*_state;
 NSCache<NSString *,WOHMetalImage *> *_cache;
 // Warm textures are main-thread owned, with explicit cost and eviction order.
 NSMutableDictionary<NSString *,WOHMetalImage *> *_warmCache;
 NSMutableArray<NSString *> *_warmOrder;
 NSMutableDictionary<NSString *,NSNumber *> *_warmDeferred;
 NSUInteger _warmResidentBytes,_warmEvictions,_warmEvictedBytes,_warmAdmissionRejected,_warmCapacityDeferred,_warmPressureClears,_warmLargePromotions;
 std::map<std::string,std::array<int,2>> _warmImageSizes;
 NSArray<NSString *> *_warmNames; NSArray<NSString *> *_lookaheadNames; NSMutableSet<NSString *> *_warmAttempted;
 dispatch_queue_t _warmQueue; BOOL _warmBusy; NSUInteger _warmEpoch,_warmDiscarded,_warmListChanges,_warmLateKept,_warmDuplicate,_warmVisibleWhileBusy,_warmBudgetRejected; NSString *_warmBusyName; NSUInteger _warmBusyEpoch;
 // Main-thread only. Hold the images used by the previous and current frame,
 // independently of NSCache eviction. Release obsolete images after encoding.
 NSMutableDictionary<NSString *,WOHMetalImage *> *_sceneImages,*_frameImages;
 NSMutableDictionary<NSString *,NSString *> *_failedImages; WOHMetalImage *_missingImage;
 NSString *_lastImageLoad,*_peakImageLoad; double _peakImageLoadMs;
 NSCache<NSArray *,WOHMetalImage *> *_textCache;
 NSCache<NSArray *,WOHMetalTextPage *> *_gpuTextPages;
 NSCache<NSArray *,NSNumber *> *_gpuTextRejectedKeys;
 // Append-only texture generation; never write while a render is in flight.
 id<MTLTexture> _persistentGlyphTexture;
 NSMutableDictionary<NSArray *,WOHTextAtlasSlot *> *_persistentGlyphSlots;
 woh_ios::gpu_text::Packer _persistentGlyphPack;
 NSUInteger _persistentGlyphHits,_persistentGlyphUploads,_persistentGlyphBytes,_persistentGlyphPages,_persistentGlyphRotations,_persistentGlyphFallbacks;
 BOOL _persistentGlyphFault;
 NSCache<NSArray *,id<MTLTexture>> *_gpuTextGroups;
 NSUInteger _gpuTextGroupEpoch,_gpuTextGroupBuilds,_gpuTextGroupHits,_gpuTextGroupedFrames;
 NSUInteger _croppedGroupBuilds,_croppedGroupDraws,_croppedGroupHits,_recurrentBackgroundAdmissions;
 uint64_t _croppedGroupPixelsSaved;
 BOOL _croppedGroupFault;
 woh_ios::render_timing::Timing _croppedGroupGPU;
 NSUInteger _gpuTextBuilds,_gpuTextHits,_gpuTextFrames,_gpuTextFallbacks;
 NSUInteger _transitionTextOldAttempts,_transitionTextNewAttempts,_transitionTextOldGPU,_transitionTextNewGPU;
 BOOL _transitionTextFault;
 NSUInteger _glyphDrawCalls,_glyphLegacyDrawCalls,_glyphBufferedBatches,_glyphBufferBytes,_glyphBufferFailures;
 woh_ios::glyph_pool::Pool _glyphPool;
 id<MTLBuffer> _glyphPoolBuffers[woh_ios::glyph_pool::slots];
 NSUInteger _glyphPoolHits,_glyphPoolAllocations,_glyphPoolFallbacks,_glyphPoolAllocationBytes;
 double _gpuTextBuildMs,_gpuTextEncodeMs,_gpuTextPeakMs;
 NSString *_gpuTextLast;
 NSMutableDictionary<NSString *,NSNumber *> *_gpuTextReasons,*_backgroundReasons;
 // Immutable private textures; ordered command queue protects reads before completion.
 NSMutableDictionary<NSArray *,id<MTLTexture>> *_backgroundTextures;
 NSMutableArray<NSArray *> *_backgroundOrder; NSArray *_backgroundLastCandidate;
 NSMutableArray<NSArray *> *_backgroundRecentCandidates;
 NSMutableDictionary<NSArray *,id<MTLTexture>> *_prefixTextures;
 NSMutableArray<NSArray *> *_prefixOrder;
 NSArray *_prefixPreviousContext,*_prefixPreviousUnits;
 NSUInteger _prefixHits,_prefixStores,_prefixRootsSkipped,_prefixEvictions;
 woh_ios::render_timing::Timing _prefixFrameGPU,_windowFrameGPU;
 NSMutableDictionary<NSArray *,id<MTLTexture>> *_windowTextures;
 NSMutableArray<NSArray *> *_windowOrder;
 NSMutableSet<NSArray *> *_windowCandidates;
 NSUInteger _windowHits,_windowStores,_windowEvictions;
 NSUInteger _blendRegionCopies; uint64_t _blendCopyPixelsSaved;
 NSUInteger _fixedBlendDraws,_quietSceneReuse,_tileBlendDraws,_tileBlendLegacyDraws;
 uint64_t _tileBlendCopyPixels;
 id<MTLRenderPipelineState> _tileBlendPSO;
 NSMutableDictionary<NSNumber *,id<MTLRenderPipelineState>> *_tileManualPSOs,*_tileLinearPSOs;
 NSUInteger _tileSpecializedManualDraws,_tileSpecializedLinearDraws,_tileGenericDraws,_exactWaitReuse;
 NSMutableDictionary<NSNumber *,id<MTLRenderPipelineState>> *_tileConstantPSOs;
 id<MTLRenderPipelineState> _multiply21PSO,_multiply21ManualPSO;
 id<MTLComputePipelineState> _materialPSO,_grayMaterialPSO;
 NSMutableDictionary<NSNumber *,id<MTLRenderPipelineState>> *_grayManualPSOs,*_grayLinearPSOs;
 NSMutableDictionary<NSString *,NSNumber *> *_materialAdmission;
 NSUInteger _grayManualDraws,_grayLinearDraws,_grayStores,_grayHits,_grayEagerStores;
 uint64_t _materialFrameSerial,_materialNextIdentity,_grayMaxSourcePixels;
 NSMapTable<id<MTLTexture>,NSNumber *> *_materialIdentities;
 NSMutableDictionary<NSArray *,NSNumber *> *_materialRetryAfter;
 NSMutableArray<NSArray *> *_materialRetryOrder;
 BOOL _grayEnabled;
 NSMutableDictionary<NSArray *,id<MTLTexture>> *_materialTextures;
 NSMutableArray<NSArray *> *_materialOrder,*_materialCandidates;
 NSMutableDictionary<NSString *,NSNumber *> *_materialReasons;
 NSUInteger _materialBytes,_materialHits,_materialStores,_materialEvictions,_materialConstantDraws,_materialMultiplyDraws,_materialMultiplyManualDraws;
 BOOL _materialEnabled,_materialBuildUsed;
 woh_ios::render_timing::Timing _tileLinearFrameGPU,_tileManualFrameGPU,_exactWaitFrameGPU,_grayLinearFrameGPU,_grayManualFrameGPU,_grayBuildFrameGPU;
 NSMutableDictionary<NSString *,NSNumber *> *_tileBlendModes,*_tileLinearModes,*_tileManualModes,*_tileGenericModes;
 woh_ios::render_timing::Timing _tileBlendFrameGPU,_legacyTileBlendFrameGPU;
 NSMutableDictionary<NSString *,NSNumber *> *_legacyBlendModes,*_fixedBlendModes,*_backgroundChanges;
 NSMutableDictionary<NSNumber *,id<MTLRenderPipelineState>> *_fixedBlendPSOs;
 NSUInteger _backgroundBytes,_backgroundStores,_backgroundEvictions,_backgroundInlineHits,_mergedTransitions,_boundedTextGroups;
 woh_ios::render_timing::Timing _cachedBackgroundGPU,_uncachedBackgroundGPU,_idleSceneGPU,_coldImageTiming;
 NSString *_transitionWarmKey; NSArray<NSString *> *_transitionWarmNames; CFTimeInterval _transitionWarmDeadline;
 NSUInteger _transitionWarmWaits,_transitionWarmTimeouts; BOOL _transitionWarmTimerArmed;
 NSMutableData *_textPixels;
 NSUInteger _textBuilds,_textHits,_backgroundHits,_backgroundEligible,_backgroundMisses; double _textDrawMs,_textUploadMs,_textPeakMs,_framePeakMs;
 WOHNativeTextRenderer *_textRenderer;
 NSDictionary<NSString *,NSNumber *> *_textPreferences;
 UIImage *_dialogueTop,*_dialogueBottom; BOOL _dialogueTried;
 WOHMetalImage *_cursorAtlas,*_pageCursorAtlas; BOOL _cursorTried,_pageCursorTried;
 woh_ios::reading_cursor::Clock _cursorClock;
 woh_ios::reading_mode::Clock _modeClock;
 WOHMetalImage *_modeAtlas,*_modeRing; BOOL _modeArtTried;
 id<MTLCommandQueue> _queue;
 id<MTLRenderPipelineState> _scenePSO,_displayPSO,_rawPSO,_particlePSO;
 woh_ios::render_timing::Timing _particleEncode,_transitionEncode;
 NSUInteger _particleBackgroundHits;
 NSUInteger _particleSpritesDrawn,_particleDrawCalls,_particleBatchedSprites,_linearFastDraws;
 BOOL _fastLinearSampling;
 id<MTLTexture> _current,_old,_destination,_white,_effect,_group;
 NSMutableDictionary<NSString *,WOHNoiseFrame *> *_noiseFrames,*_oldNoiseFrames;
 NSString *_noiseTransitionKey;
 CGRect _canvas;
 NSString *_captureKey,*_particleAckSent;
 NSUInteger _generation;
 NSUInteger _renderWidth,_renderHeight,_requestedRenderWidth,_requestedRenderHeight;
 NSInteger _baseRenderPreset,_animationRenderPreset;
 NSArray<id<MTLTexture>> *_alternateSurfaces;
 NSUInteger _failedRenderWidth,_failedRenderHeight,_sizeSwitches,_surfaceReuse,_surfaceAllocations,_sizeFailures,_animationOverlaps,_transitionBackgroundHits,_animationLowFrames;
 BOOL _animationRenderLock; CFTimeInterval _lastAnimationActivityTime; NSString *_animationActivityReason;
 NSUInteger _cacheHits,_cacheMisses,_warmCacheHits,_warmLoads,_warmBytes,_warmCacheBudgetMiB,_warmImageLimitMiB;
 NSUInteger _warmCandidateCount,_warmAttemptCount,_warmTotalLoads,_warmTotalBytes,_warmFailures,_warmOversizeSkips;
 NSString *_warmLastResult;
 BOOL _busy,_pending,_hasRenderedFrame,_titleMenuSuppressed;
 woh_ios::frame_pipeline::Batch _frameBatch;
 id<MTLTexture> _pipelineSpare;
 BOOL _pipelineFirstEligible,_pipelineFault;
 NSUInteger _pipelineGeneration,_pipelineRevision,_pipelineOverlaps,_pipelineDefers,_pipelinePeak;
 NSUInteger _uncachedOverlaps,_stablePhaseReuse;
 woh_ios::render_timing::Timing _uncachedOverlapGPU,_stablePhaseGPU;
 NSDictionary *_pipelineFirstState;
 NSString *_pipelineFailure;
 void (^_pipelineFinish)(void);
 BOOL _titleHoverActive; int _titleHoverRow;
 woh_ios::ImageLookupTotals _imageTotals;
 woh_ios::DynamicCadence _dynamicCadence;
 woh_ios::render_timing::PipelineTiming _renderTiming;
 woh_ios::render_timing::Timing _reducedAnimationGPU,_nativeAnimationGPU,_revealGPU,_resizeTiming;
 NSMutableDictionary<NSString *,NSNumber *> *_pipelineBlockReasons;
 uint64_t _dynamicSegment; NSInteger _dynamicKind;
 NSUInteger _perfFrames,_perfGPUFrames,_perfCommands; double _perfGPUSeconds; BOOL _historyCaptureBusy;
 NSDictionary *_renderedSnapshot; NSUInteger _renderedCursorFrame,_renderRevision;
 __weak id _pcMenuOwner;
 NSArray<UIImage *> *_pcMenuSources;
 NSArray<WOHMetalImage *> *_pcMenuTextures;
 woh_ios::PCMenuFrame _pcMenuFrame;
 std::vector<woh_ios::FrontendSprite> _frontendSprites;
 NSArray<WOHMetalImage *> *_frontendTextures; NSArray<UIImage *> *_frontendSourceImages;
 NSString *_frontendScene,*_frontendStyle,*_frontendContext;
 NSCache<UIImage *,WOHMetalImage *> *_frontendCache;
 NSCache<NSString *,UIImage *> *_titleArtCache;
 NSCache<NSString *,NSString *> *_localizedNames;
}
- (instancetype)initWithFrame:(CGRect)frame {
 if((self=[super initWithFrame:frame device:MTLCreateSystemDefaultDevice()])){
  self.backgroundColor=UIColor.blackColor;self.opaque=YES;self.colorPixelFormat=MTLPixelFormatBGRA8Unorm;self.framebufferOnly=YES;
  self.paused=YES;self.enableSetNeedsDisplay=YES;self.delegate=self;self.clearColor=MTLClearColorMake(0,0,0,1);
  _renderWidth=W;_renderHeight=H;_animationRenderPreset=2;id animationLockStored=[NSUserDefaults.standardUserDefaults objectForKey:@"woh.animationRenderLock"];_animationRenderLock=animationLockStored?[animationLockStored boolValue]:YES;if(!animationLockStored)[NSUserDefaults.standardUserDefaults setBool:YES forKey:@"woh.animationRenderLock"];_animationActivityReason=@"idle";_localizedNames=[NSCache new];_localizedNames.countLimit=2048;_frontendCache=[NSCache new];_frontendCache.totalCostLimit=48*1024*1024;_titleArtCache=[NSCache new];_titleArtCache.totalCostLimit=24*1024*1024;_noiseFrames=[NSMutableDictionary dictionary];_cache=[NSCache new];_cache.totalCostLimit=96*1024*1024;_warmCache=[NSMutableDictionary dictionary];_warmOrder=[NSMutableArray array];_warmDeferred=[NSMutableDictionary dictionary];id warmBudgetStored=[NSUserDefaults.standardUserDefaults objectForKey:@"woh.warmCacheBudgetMiB"];NSUInteger requestedWarmBudget=[warmBudgetStored isKindOfClass:NSNumber.class]?[warmBudgetStored unsignedIntegerValue]:woh_ios::warmCacheDefaultMiB;_warmCacheBudgetMiB=woh_ios::clampWarmCacheBudgetMiB(requestedWarmBudget);id singleStored=[NSUserDefaults.standardUserDefaults objectForKey:@"woh.warmImageLimitMiB"];_warmImageLimitMiB=woh_ios::clampWarmImageMiB([singleStored isKindOfClass:NSNumber.class]?[singleStored unsignedIntegerValue]:woh_ios::warmImageDefaultMiB);_warmQueue=dispatch_queue_create("org.mahoyo.scene-prefetch",dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL,QOS_CLASS_USER_INITIATED,0));_warmAttempted=[NSMutableSet new];_sceneImages=[NSMutableDictionary dictionary];_failedImages=[NSMutableDictionary dictionary];_textCache=[NSCache new];_textCache.totalCostLimit=32*1024*1024;_gpuTextRejectedKeys=[NSCache new];_gpuTextRejectedKeys.countLimit=12;_gpuTextPages=[NSCache new];_gpuTextPages.totalCostLimit=32*1024*1024;_gpuTextPages.countLimit=12;_gpuTextGroups=[NSCache new];_gpuTextGroups.countLimit=8;_gpuTextGroups.totalCostLimit=16*1024*1024;_textRenderer=[WOHNativeTextRenderer new];_gpuTextReasons=[NSMutableDictionary new];_backgroundReasons=[NSMutableDictionary new];
  [self addGestureRecognizer:[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(tapped:)]];
  [self addGestureRecognizer:[[UIHoverGestureRecognizer alloc]initWithTarget:self action:@selector(hardwareHover:)]];
  [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(memoryWarning:) name:UIApplicationDidReceiveMemoryWarningNotification object:nil];
 }return self;
}
- (void)dealloc {[[NSNotificationCenter defaultCenter] removeObserver:self];}
- (void)resetPersistentGlyphAtlas {
 [_gpuTextPages removeAllObjects];[_gpuTextGroups removeAllObjects];++_gpuTextGroupEpoch;_persistentGlyphTexture=nil;_persistentGlyphSlots=nil;_persistentGlyphPack=woh_ios::gpu_text::Packer{};
}
- (void)purgeGlyphPool {
 _glyphPool.purge();for(size_t i=0;i<woh_ios::glyph_pool::slots;++i)if(!_glyphPool.entries[i].busy)_glyphPoolBuffers[i]=nil;
}
- (id<MTLBuffer>)glyphBufferForBytes:(size_t)bytes command:(id<MTLCommandBuffer>)cmd {
 namespace gp=woh_ios::glyph_pool;
 if(![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableGlyphVertexPool"]){
  auto lease=_glyphPool.acquire(bytes);
  if(lease){
   const size_t i=lease.index;id<MTLBuffer> buffer=_glyphPoolBuffers[i];
   if(buffer&&buffer.length>=bytes&&buffer.contents)++_glyphPoolHits;
   else{
    _glyphPoolBuffers[i]=nil;_glyphPool.allocated(lease,0);
    buffer=[self.device newBufferWithLength:gp::capacityFor(bytes) options:MTLResourceStorageModeShared];
    if(buffer&&buffer.contents){_glyphPoolBuffers[i]=buffer;_glyphPool.allocated(lease,buffer.length);++_glyphPoolAllocations;_glyphPoolAllocationBytes+=buffer.length;}
    else buffer=nil;
   }
   if(buffer){
    __weak SceneView *weakSelf=self;
    [cmd addCompletedHandler:^(id<MTLCommandBuffer> done){
     const BOOL success=done.status==MTLCommandBufferStatusCompleted;
     dispatch_async(dispatch_get_main_queue(),^{SceneView *v=weakSelf;if(!v)return;
      if(v->_glyphPool.release(lease,success)&&!v->_glyphPool.entries[lease.index].capacity)v->_glyphPoolBuffers[lease.index]=nil;
     });
    }];
    return buffer;
   }
   _glyphPool.release(lease,false);
  }
  ++_glyphPoolFallbacks;
 }else [self purgeGlyphPool];
 return [self.device newBufferWithLength:bytes options:MTLResourceStorageModeShared];
}
- (void)memoryWarning:(NSNotification *)note {_alternateSurfaces=nil;[self purgeGlyphPool];[self resetPersistentGlyphAtlas];_pipelineSpare=nil;_textPixels=nil;[self clearStaticBackgrounds];++_renderRevision;_renderedSnapshot=nil;[_localizedNames removeAllObjects];[_frontendCache removeAllObjects];[_titleArtCache removeAllObjects];++_warmEpoch;_warmNames=nil;_lookaheadNames=nil;[_warmAttempted removeAllObjects];_warmCandidateCount=_warmAttemptCount=0;_warmTotalLoads=_warmTotalBytes=_warmFailures=_warmOversizeSkips=0;_warmListChanges=_warmDiscarded=_warmLateKept=_warmDuplicate=_warmVisibleWhileBusy=_warmBudgetRejected=0;_warmEvictions=_warmEvictedBytes=_warmAdmissionRejected=_warmCapacityDeferred=_warmPressureClears=_warmLargePromotions=0;_warmLastResult=@"memory warning: prefetch caches cleared";[self clearWarmCache];[_cache removeAllObjects];[_sceneImages removeAllObjects];_frameImages=nil;[_failedImages removeAllObjects];[_textCache removeAllObjects];[_gpuTextPages removeAllObjects];[_gpuTextGroups removeAllObjects];++_gpuTextGroupEpoch;[_gpuTextRejectedKeys removeAllObjects];[_textRenderer clear];_dialogueTop=nil;_dialogueBottom=nil;_dialogueTried=NO;_cursorAtlas=nil;_pageCursorAtlas=nil;_cursorTried=NO;_pageCursorTried=NO;_captureKey=nil;[self requestSceneDisplay];}
- (id<MTLTexture>)textureWidth:(NSUInteger)w height:(NSUInteger)h bytes:(const void *)bytes {
 if(!woh_ios::imageTextureFits((uint32_t)w,(uint32_t)h)||!bytes)return nil;
 MTLTextureDescriptor *d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm width:w height:h mipmapped:NO];d.storageMode=MTLStorageModeShared;d.usage=MTLTextureUsageShaderRead;
 id<MTLTexture> t=[self.device newTextureWithDescriptor:d];if(t)[t replaceRegion:MTLRegionMake2D(0,0,w,h) mipmapLevel:0 withBytes:bytes bytesPerRow:w*4];return t;
}
- (id<MTLTexture>)frameTextureWidth:(NSUInteger)width height:(NSUInteger)height {
 if(!width||!height||width>W||height>H)return nil;MTLTextureDescriptor *d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm width:width height:height mipmapped:NO];d.storageMode=MTLStorageModePrivate;d.usage=MTLTextureUsageRenderTarget|MTLTextureUsageShaderRead;return [self.device newTextureWithDescriptor:d];
}
- (id<MTLTexture>)frameTexture {return [self frameTextureWidth:_renderWidth height:_renderHeight];}
- (void)updateAnimationRenderSize {
 BOOL movie=D(_state[@"movie"])!=nil;
 BOOL sameRuntime=_lastAnimationActivityTime>0;
 unsigned elapsedMs=sameRuntime?(unsigned)std::clamp((CACurrentMediaTime()-_lastAnimationActivityTime)*1000.,0.,60000.):60000u;
 BOOL grace=woh_ios::animation_render::holdAfterEffect(_animationRenderLock,sameRuntime,!movie,elapsedMs);
 BOOL dynamic=woh_ios::animation_render::useReduced([S(_state,@"scene") isEqual:@"play"],movie,_pcMenuTextures!=nil||_frontendTextures!=nil,_dynamicKind==2,grace);
 auto size=woh_ios::animation_render::target((int)_baseRenderPreset,(int)_animationRenderPreset,dynamic);
 if(size.width==_renderWidth&&size.height==_renderHeight){_requestedRenderWidth=_requestedRenderHeight=0;_failedRenderWidth=_failedRenderHeight=0;return;}
 if(size.width==_failedRenderWidth&&size.height==_failedRenderHeight){_requestedRenderWidth=_requestedRenderHeight=0;return;}
 _requestedRenderWidth=size.width;_requestedRenderHeight=size.height;
}
- (void)applyRequestedRenderSize {
 if(!woh_ios::animation_render::canResize(_busy,_historyCaptureBusy)||!_requestedRenderWidth||!_requestedRenderHeight)return;
 NSUInteger w=_requestedRenderWidth,h=_requestedRenderHeight;double resizeStart=CACurrentMediaTime();
 BOOL poolEnabled=![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableSceneSurfaceReuse"];
 if(!poolEnabled)_alternateSurfaces=nil;
 BOOL reuse=_alternateSurfaces.count==4&&_alternateSurfaces[0].width==w&&_alternateSurfaces[0].height==h;
 id<MTLTexture> current=reuse?_alternateSurfaces[0]:[self frameTextureWidth:w height:h];
 id<MTLTexture> old=reuse?_alternateSurfaces[1]:[self frameTextureWidth:w height:h];
 id<MTLTexture> destination=reuse?_alternateSurfaces[2]:[self frameTextureWidth:w height:h];
 id<MTLTexture> effect=reuse?_alternateSurfaces[3]:[self frameTextureWidth:w height:h];
 _requestedRenderWidth=_requestedRenderHeight=0;
 _resizeTiming.add(CACurrentMediaTime()-resizeStart);
 if(!current||!old||!destination||!effect){++_sizeFailures;_failedRenderWidth=w;_failedRenderHeight=h;_alternateSurfaces=nil;return;}
 // Only swap completed private surfaces. A single alternate set is retained;
 // all cached contents become invalid. Scratch group/spare are lazy.
 BOOL keep=woh_ios::animation_render::keepAlternate(poolEnabled,os_proc_available_memory());
 _alternateSurfaces=keep&&_current&&_old&&_destination&&_effect?@[_current,_old,_destination,_effect]:nil;
 if(reuse)++_surfaceReuse;else ++_surfaceAllocations;++_sizeSwitches;
 _pipelineSpare=nil;_current=current;_old=old;_destination=destination;_effect=effect;_group=nil;_renderWidth=w;_renderHeight=h;_hasRenderedFrame=NO;_renderedSnapshot=nil;_captureKey=nil;++_renderRevision;
}
- (NSUInteger)warmImageLimitMiB {return _warmImageLimitMiB?:woh_ios::warmImageDefaultMiB;}
- (void)setWarmImageLimitMiB:(NSUInteger)limitMiB {
 if(!NSThread.isMainThread){dispatch_async(dispatch_get_main_queue(),^{[self setWarmImageLimitMiB:limitMiB];});return;}
 NSUInteger normalized=woh_ios::clampWarmImageMiB(limitMiB);if(normalized==_warmImageLimitMiB)return;
 if(normalized<_warmImageLimitMiB)[self clearWarmCache];
 _warmImageLimitMiB=normalized;++_warmEpoch;[_warmDeferred removeAllObjects];[_warmAttempted removeAllObjects];_warmAttemptCount=0;if(_state)[self updateWarm:_state];else [self pumpWarm];
}
- (NSUInteger)warmCacheBudgetMiB {return _warmCacheBudgetMiB?:woh_ios::warmCacheDefaultMiB;}
- (void)setWarmCacheBudgetMiB:(NSUInteger)budgetMiB {
 if(!NSThread.isMainThread){dispatch_async(dispatch_get_main_queue(),^{[self setWarmCacheBudgetMiB:budgetMiB];});return;}
 NSUInteger normalized=woh_ios::clampWarmCacheBudgetMiB((size_t)budgetMiB);if(_warmCacheBudgetMiB==normalized)return;
 if(normalized<_warmCacheBudgetMiB)[self clearWarmCache];++_warmEpoch;_warmCacheBudgetMiB=normalized;
 // Revisit candidates after a budget change. An in-flight serial decode is
 // allowed to finish; publication rechecks the current strict cost limit.
 [_warmDeferred removeAllObjects];[_warmAttempted removeAllObjects];_warmAttemptCount=0;if(_state)[self updateWarm:_state];else [self pumpWarm];
}
- (void)setRenderPreset:(NSInteger)preset {
 _baseRenderPreset=woh_ios::renderResolutionIndex((int)preset);_failedRenderWidth=_failedRenderHeight=0;
 if(!_queue){auto size=woh_ios::animation_render::baseSize((int)_baseRenderPreset);_renderWidth=size.width;_renderHeight=size.height;return;}
 [self updateAnimationRenderSize];[self requestSceneDisplay];
}
- (void)setAnimationRenderPreset:(NSInteger)preset {
 _animationRenderPreset=woh_ios::animation_render::preset((int)preset);_failedRenderWidth=_failedRenderHeight=0;
 [self updateAnimationRenderSize];if(_queue)[self requestSceneDisplay];
}
- (void)setAnimationRenderLock:(BOOL)enabled {
 if(!NSThread.isMainThread){dispatch_async(dispatch_get_main_queue(),^{[self setAnimationRenderLock:enabled];});return;}
 if(_animationRenderLock==enabled)return;_animationRenderLock=enabled;[NSUserDefaults.standardUserDefaults setBool:enabled forKey:@"woh.animationRenderLock"];
 if(_state)[self showState:_state];else{[self updateAnimationRenderSize];if(_queue)[self requestSceneDisplay];}
}
- (id<MTLRenderPipelineState>)pipeline:(id<MTLLibrary>)lib format:(MTLPixelFormat)format blending:(BOOL)blending error:(NSError **)error {
 MTLRenderPipelineDescriptor *d=[MTLRenderPipelineDescriptor new];d.vertexFunction=[lib newFunctionWithName:@"woh_vertex"];d.fragmentFunction=[lib newFunctionWithName:@"woh_fragment"];
 if(!d.vertexFunction||!d.fragmentFunction){if(error)*error=[NSError errorWithDomain:@"MahoyoMetal" code:2 userInfo:@{NSLocalizedDescriptionKey:@"Missing Metal shader functions"}];return nil;}
 MTLRenderPipelineColorAttachmentDescriptor *a=d.colorAttachments[0];a.pixelFormat=format;a.blendingEnabled=blending;a.sourceRGBBlendFactor=MTLBlendFactorOne;a.destinationRGBBlendFactor=MTLBlendFactorOneMinusSourceAlpha;a.sourceAlphaBlendFactor=MTLBlendFactorOne;a.destinationAlphaBlendFactor=MTLBlendFactorOneMinusSourceAlpha;
 return [self.device newRenderPipelineStateWithDescriptor:d error:error];
}
- (BOOL)setupMetal:(NSError **)error {
 if(_queue&&_scenePSO&&_displayPSO&&_rawPSO&&_current&&_old&&_destination&&_white&&_effect)return YES;
 NSURL *url=[NSBundle.mainBundle URLForResource:@"SceneShaders" withExtension:@"metallib"];
 if(!self.device||!url){if(error)*error=[NSError errorWithDomain:@"MahoyoMetal" code:1 userInfo:@{NSLocalizedDescriptionKey:@"Metal device or compiled SceneShaders.metallib missing"}];return NO;}
 id<MTLLibrary> lib=[self.device newLibraryWithURL:url error:error];if(!lib)return NO;
 _scenePSO=[self pipeline:lib format:MTLPixelFormatRGBA8Unorm blending:YES error:error];if(!_scenePSO)return NO;_displayPSO=[self pipeline:lib format:self.colorPixelFormat blending:YES error:error];if(!_displayPSO)return NO;
 _rawPSO=[self pipeline:lib format:MTLPixelFormatRGBA8Unorm blending:NO error:error];if(!_rawPSO)return NO;
 // Opaque scene targets start with alpha 1; these five equations can use
 // fixed-function blending without copying the destination out of the tile.
 _fixedBlendPSOs=[NSMutableDictionary dictionary];
 for(NSNumber *mode in @[@1,@2,@7,@9,@10]){
  MTLRenderPipelineDescriptor *d=[MTLRenderPipelineDescriptor new];d.vertexFunction=[lib newFunctionWithName:@"woh_vertex"];d.fragmentFunction=[lib newFunctionWithName:@"woh_fragment"];
  MTLRenderPipelineColorAttachmentDescriptor *a=d.colorAttachments[0];a.pixelFormat=MTLPixelFormatRGBA8Unorm;a.blendingEnabled=YES;a.rgbBlendOperation=MTLBlendOperationAdd;a.sourceRGBBlendFactor=MTLBlendFactorOne;a.destinationRGBBlendFactor=MTLBlendFactorOne;a.sourceAlphaBlendFactor=MTLBlendFactorZero;a.destinationAlphaBlendFactor=MTLBlendFactorOne;
  switch(mode.intValue){case 2:a.destinationRGBBlendFactor=MTLBlendFactorOneMinusSourceAlpha;break;case 7:a.sourceRGBBlendFactor=MTLBlendFactorZero;a.destinationRGBBlendFactor=MTLBlendFactorSourceColor;break;case 9:a.destinationRGBBlendFactor=MTLBlendFactorOneMinusSourceColor;break;case 10:a.rgbBlendOperation=MTLBlendOperationReverseSubtract;break;default:break;}
  id<MTLRenderPipelineState> pso=[self.device newRenderPipelineStateWithDescriptor:d error:NULL];if(pso)_fixedBlendPSOs[mode]=pso;
 }
 // Optional framebuffer fetch for destination-dependent scene materials.
 // A missing shader / unsupported GPU / pipeline failure leaves the legacy path intact.
 _tileBlendPSO=nil;_tileManualPSOs=[NSMutableDictionary dictionary];_tileLinearPSOs=[NSMutableDictionary dictionary];
 if([self.device supportsFamily:MTLGPUFamilyApple4]){
  MTLRenderPipelineDescriptor *td=[MTLRenderPipelineDescriptor new];td.vertexFunction=[lib newFunctionWithName:@"woh_vertex"];td.fragmentFunction=[lib newFunctionWithName:@"woh_tile_blend"];
  if(td.vertexFunction&&td.fragmentFunction){td.colorAttachments[0].pixelFormat=MTLPixelFormatRGBA8Unorm;td.colorAttachments[0].blendingEnabled=NO;_tileBlendPSO=[self.device newRenderPipelineStateWithDescriptor:td error:NULL];}
  // Missing or failed specialized PSOs independently fall back to the
  // original framebuffer-fetch pipeline, not the copied-destination path.
  if(_tileBlendPSO)for(NSNumber *mode in @[@19,@21,@22])for(NSString *variant in @[@"manual",@"linear"]){
   td.fragmentFunction=[lib newFunctionWithName:[NSString stringWithFormat:@"woh_tile_%@_%@",mode,variant]];
   if(!td.fragmentFunction)continue;
   id<MTLRenderPipelineState> specialized=[self.device newRenderPipelineStateWithDescriptor:td error:NULL];
   if(specialized){if([variant isEqual:@"linear"])_tileLinearPSOs[mode]=specialized;else _tileManualPSOs[mode]=specialized;}
  }
 }
 // Optional material conversion / constant-RGB paths. All use the old
 // per-texel math; if any PSO fails, the previous specialized path survives.
 _tileConstantPSOs=[NSMutableDictionary dictionary];_materialReasons=[NSMutableDictionary dictionary];_multiply21PSO=nil;_multiply21ManualPSO=nil;_materialPSO=nil;_grayMaterialPSO=nil;_grayManualPSOs=[NSMutableDictionary dictionary];_grayLinearPSOs=[NSMutableDictionary dictionary];_materialAdmission=[NSMutableDictionary dictionary];
 if(_tileBlendPSO){
  MTLRenderPipelineDescriptor *md=[MTLRenderPipelineDescriptor new];md.vertexFunction=[lib newFunctionWithName:@"woh_vertex"];
  md.colorAttachments[0].pixelFormat=MTLPixelFormatRGBA8Unorm;md.colorAttachments[0].blendingEnabled=NO;
  for(NSNumber *mode in @[@19,@21,@22]){md.fragmentFunction=[lib newFunctionWithName:[NSString stringWithFormat:@"woh_tile_%@_constant",mode]];if(md.fragmentFunction){id<MTLRenderPipelineState> ps=[self.device newRenderPipelineStateWithDescriptor:md error:NULL];if(ps)_tileConstantPSOs[mode]=ps;}}
  for(NSNumber *mode in @[@19,@22])for(NSString *variant in @[@"manual",@"linear"]){
   md.fragmentFunction=[lib newFunctionWithName:[NSString stringWithFormat:@"woh_tile_%@_gray_%@",mode,variant]];
   if(md.fragmentFunction){id<MTLRenderPipelineState> ps=[self.device newRenderPipelineStateWithDescriptor:md error:NULL];if(ps){if([variant isEqual:@"linear"])_grayLinearPSOs[mode]=ps;else _grayManualPSOs[mode]=ps;}}
  }
  id<MTLFunction> grayPrep=[lib newFunctionWithName:@"woh_prepare_tile_gray"];if(grayPrep)_grayMaterialPSO=[self.device newComputePipelineStateWithFunction:grayPrep error:NULL];
  md.fragmentFunction=[lib newFunctionWithName:@"woh_multiply21_linear"];
  if(md.fragmentFunction){MTLRenderPipelineColorAttachmentDescriptor *a=md.colorAttachments[0];a.blendingEnabled=YES;a.rgbBlendOperation=MTLBlendOperationAdd;a.sourceRGBBlendFactor=MTLBlendFactorZero;a.destinationRGBBlendFactor=MTLBlendFactorSourceColor;a.sourceAlphaBlendFactor=MTLBlendFactorZero;a.destinationAlphaBlendFactor=MTLBlendFactorOne;_multiply21PSO=[self.device newRenderPipelineStateWithDescriptor:md error:NULL];}
  md.fragmentFunction=[lib newFunctionWithName:@"woh_multiply21_manual"];
  if(md.fragmentFunction){MTLRenderPipelineColorAttachmentDescriptor *a=md.colorAttachments[0];a.blendingEnabled=YES;a.rgbBlendOperation=MTLBlendOperationAdd;a.sourceRGBBlendFactor=MTLBlendFactorZero;a.destinationRGBBlendFactor=MTLBlendFactorSourceColor;a.sourceAlphaBlendFactor=MTLBlendFactorZero;a.destinationAlphaBlendFactor=MTLBlendFactorOne;_multiply21ManualPSO=[self.device newRenderPipelineStateWithDescriptor:md error:NULL];}
  id<MTLFunction> prep=[lib newFunctionWithName:@"woh_prepare_tile_material"];if(prep)_materialPSO=[self.device newComputePipelineStateWithFunction:prep error:NULL];
 }
 // Optional fast path: the original per-sprite renderer remains available.
 MTLRenderPipelineDescriptor *pd=[MTLRenderPipelineDescriptor new];pd.vertexFunction=[lib newFunctionWithName:@"woh_particle_vertex"];pd.fragmentFunction=[lib newFunctionWithName:@"woh_particle_fragment"];
 if(pd.vertexFunction&&pd.fragmentFunction){auto a=pd.colorAttachments[0];a.pixelFormat=MTLPixelFormatRGBA8Unorm;a.blendingEnabled=YES;a.sourceRGBBlendFactor=MTLBlendFactorOne;a.destinationRGBBlendFactor=MTLBlendFactorOneMinusSourceAlpha;a.sourceAlphaBlendFactor=MTLBlendFactorOne;a.destinationAlphaBlendFactor=MTLBlendFactorOneMinusSourceAlpha;_particlePSO=[self.device newRenderPipelineStateWithDescriptor:pd error:NULL];}
 _effect=[self frameTexture];_queue=[self.device newCommandQueue];_current=[self frameTexture];_old=[self frameTexture];_destination=[self frameTexture];uint8_t white[4]={255,255,255,255};_white=[self textureWidth:1 height:1 bytes:white];uint8_t checker[16*16*4];for(int y=0;y<16;++y)for(int x=0;x<16;++x){bool hot=((x/4)^(y/4))&1;size_t at=(size_t(y)*16+x)*4;checker[at]=hot?255:48;checker[at+1]=hot?24:12;checker[at+2]=hot?180:48;checker[at+3]=255;}_missingImage=[WOHMetalImage new];_missingImage.texture=[self textureWidth:16 height:16 bytes:checker];_missingImage.premultiplied=NO;_missingImage.fallback=YES;if(!_missingImage.texture){_missingImage.texture=_white;_missingImage.fallback=YES;}
 if(!_queue||!_current||!_old||!_destination||!_white||!_effect){if(error)*error=[NSError errorWithDomain:@"MahoyoMetal" code:3 userInfo:@{NSLocalizedDescriptionKey:@"Cannot allocate Metal frame textures"}];return NO;}return YES;
}
- (BOOL)openRoot:(NSURL *)root error:(NSError **)error {
 _imageTotals={};_dynamicCadence={};_renderTiming={};_pipelineBlockReasons=[NSMutableDictionary dictionary];++_dynamicSegment;_dynamicKind=0;
 [self clearPCMenuForOwner:nil];_alternateSurfaces=nil;_failedRenderWidth=_failedRenderHeight=0;_sizeSwitches=_surfaceReuse=_surfaceAllocations=_sizeFailures=_animationOverlaps=_transitionBackgroundHits=_animationLowFrames=0;_particleEncode={};_transitionEncode={};_cachedBackgroundGPU={};_uncachedBackgroundGPU={};_idleSceneGPU={};_coldImageTiming={};_backgroundStores=_backgroundEvictions=_backgroundInlineHits=_mergedTransitions=_boundedTextGroups=_blendRegionCopies=0;_blendCopyPixelsSaved=0;_fixedBlendDraws=_quietSceneReuse=_tileBlendDraws=_tileBlendLegacyDraws=0;_prefixHits=_prefixStores=_prefixRootsSkipped=_prefixEvictions=0;_prefixFrameGPU={};_windowFrameGPU={};_windowHits=_windowStores=_windowEvictions=0;_tileBlendCopyPixels=0;_materialHits=_materialStores=_materialEvictions=_materialConstantDraws=_materialMultiplyDraws=_materialMultiplyManualDraws=0;_materialReasons=[NSMutableDictionary dictionary];_materialAdmission=[NSMutableDictionary dictionary];_grayManualDraws=_grayLinearDraws=_grayStores=_grayHits=_grayEagerStores=0;_grayMaxSourcePixels=0;_grayLinearFrameGPU={};_grayManualFrameGPU={};_grayBuildFrameGPU={};_tileSpecializedManualDraws=_tileSpecializedLinearDraws=_tileGenericDraws=_exactWaitReuse=0;_tileLinearFrameGPU={};_tileManualFrameGPU={};_exactWaitFrameGPU={};_uncachedOverlaps=_stablePhaseReuse=0;_uncachedOverlapGPU={};_stablePhaseGPU={};_tileBlendModes=[NSMutableDictionary dictionary];_tileLinearModes=[NSMutableDictionary dictionary];_tileManualModes=[NSMutableDictionary dictionary];_tileGenericModes=[NSMutableDictionary dictionary];_tileBlendFrameGPU={};_legacyTileBlendFrameGPU={};_legacyBlendModes=[NSMutableDictionary dictionary];_fixedBlendModes=[NSMutableDictionary dictionary];_backgroundChanges=[NSMutableDictionary dictionary];_transitionWarmWaits=_transitionWarmTimeouts=0;_transitionWarmKey=nil;_transitionWarmNames=nil;_transitionWarmDeadline=0;_transitionWarmTimerArmed=NO;_particleBackgroundHits=_particleSpritesDrawn=_particleDrawCalls=_particleBatchedSprites=_linearFastDraws=0;_reducedAnimationGPU={};_nativeAnimationGPU={};_revealGPU={};_resizeTiming={};[self purgeGlyphPool];_glyphPoolHits=_glyphPoolAllocations=_glyphPoolFallbacks=_glyphPoolAllocationBytes=0;[self resetPersistentGlyphAtlas];_persistentGlyphHits=_persistentGlyphUploads=_persistentGlyphBytes=_persistentGlyphPages=_persistentGlyphRotations=_persistentGlyphFallbacks=0;_persistentGlyphFault=NO;_textPixels=nil;[self clearStaticBackgrounds];_textBuilds=_textHits=_backgroundHits=_backgroundEligible=_backgroundMisses=0;_gpuTextBuilds=_gpuTextHits=_gpuTextFrames=_gpuTextFallbacks=0;_transitionTextOldAttempts=_transitionTextNewAttempts=_transitionTextOldGPU=_transitionTextNewGPU=0;_transitionTextFault=NO;_glyphDrawCalls=_glyphLegacyDrawCalls=_glyphBufferedBatches=_glyphBufferBytes=_glyphBufferFailures=0;_gpuTextGroupBuilds=_gpuTextGroupHits=_gpuTextGroupedFrames=0;_croppedGroupBuilds=_croppedGroupDraws=_croppedGroupHits=_recurrentBackgroundAdmissions=0;_croppedGroupPixelsSaved=0;_croppedGroupGPU={};_gpuTextBuildMs=_gpuTextEncodeMs=_gpuTextPeakMs=0;_gpuTextLast=nil;[_gpuTextReasons removeAllObjects];[_backgroundReasons removeAllObjects];_textDrawMs=_textUploadMs=_textPeakMs=_framePeakMs=0;[_localizedNames removeAllObjects];[_titleArtCache removeAllObjects];++_generation;++_renderRevision;_renderedSnapshot=nil;_hasRenderedFrame=NO;++_warmEpoch;_warmNames=nil;_lookaheadNames=nil;[_warmAttempted removeAllObjects];[self clearWarmCache];_warmCandidateCount=_warmAttemptCount=_warmTotalLoads=_warmTotalBytes=_warmFailures=_warmOversizeSkips=_warmListChanges=_warmDiscarded=0;_warmLateKept=_warmDuplicate=_warmVisibleWhileBusy=_warmBudgetRejected=0;_warmEvictions=_warmEvictedBytes=_warmAdmissionRejected=_warmCapacityDeferred=_warmPressureClears=_warmLargePromotions=0;_state=nil;_titleHoverActive=NO;_captureKey=nil;[_noiseFrames removeAllObjects];_oldNoiseFrames=nil;_noiseTransitionKey=nil;_root=root;_packed.reset();_warmImageSizes.clear();[_textRenderer setBitmapAssets:_packed translatedOrUnknown:YES];_recipes=@{};[_cache removeAllObjects];[_sceneImages removeAllObjects];_frameImages=nil;_lastImageLoad=nil;_peakImageLoad=nil;_peakImageLoadMs=0;[_failedImages removeAllObjects];[_textCache removeAllObjects];[_gpuTextPages removeAllObjects];[_gpuTextGroups removeAllObjects];++_gpuTextGroupEpoch;[_gpuTextRejectedKeys removeAllObjects];[_textRenderer clear];_dialogueTop=nil;_dialogueBottom=nil;_dialogueTried=NO;_cursorAtlas=nil;_pageCursorAtlas=nil;_cursorTried=NO;_pageCursorTried=NO;_cursorClock.reset();_modeClock.reset();_modeArtTried=NO;_modeAtlas=nil;_modeRing=nil;
 if(![self setupMetal:error])return NO;
 @try {try {
  NSURL *archives=[root URLByAppendingPathComponent:@"archives" isDirectory:YES];if([NSFileManager.defaultManager fileExistsAtPath:archives.path])_packed=std::make_shared<woh_ios::PackedAssets>(archives.fileSystemRepresentation);
  NSData *data=[NSData dataWithContentsOfURL:[root URLByAppendingPathComponent:@"meta/bitmap-recipes.json"]];if(data){id json=[NSJSONSerialization JSONObjectWithData:data options:0 error:error];if(!json)return NO;NSMutableDictionary *r=[NSMutableDictionary dictionary];for(id obj in A(D(json)[@"records"])){NSDictionary *row=D(obj);NSString *key=S(row,@"key");if(key.length)r[key]=row;}_recipes=r;}
  // Optional size hints only. A missing/malformed inventory never prevents
  // opening the game or changes the decoder's authoritative budget check.
  try{NSURL *url=[root URLByAppendingPathComponent:@"meta/image-dimensions.tsv"];std::filesystem::path path(url.fileSystemRepresentation);std::error_code ec;auto n=std::filesystem::file_size(path,ec);if(!ec&&n<=4*1024*1024){std::ifstream f(path);_warmImageSizes=mahoyo::image_header::dimensions(f);}}catch(...){_warmImageSizes.clear();}
  [_textRenderer setBitmapAssets:_packed translatedOrUnknown:[Importer chineseTranslationActiveOrUnknown:root]];
  return YES;
 }catch(const std::exception &e){if(error)*error=[NSError errorWithDomain:@"MahoyoAssets" code:1 userInfo:@{NSLocalizedDescriptionKey:[NSString stringWithUTF8String:e.what()]?:@"HFA error"}];return NO;}}@catch(NSException *e){if(error)*error=[NSError errorWithDomain:@"MahoyoAssets" code:2 userInfo:@{NSLocalizedDescriptionKey:e.reason?:@"Asset error"}];return NO;}
}
- (NSString *)localized:(NSString *)name language:(NSString *)language {
 if(!_packed)return name;NSString *suffix=@{@"ja":@"ja",@"en":@"en",@"zh-Hans":@"zc",@"zh-Hant":@"zt"}[language];if(!suffix)return name;
 NSString *key=[NSString stringWithFormat:@"%@/%@",suffix,name],*cached=[_localizedNames objectForKey:key];if(cached)return cached;
 static NSRegularExpression *re;static dispatch_once_t once;dispatch_once(&once,^{re=[NSRegularExpression regularExpressionWithPattern:@"_(ja|en|zc|zt)(?=[_.])" options:0 error:NULL];});NSString *resolved=name;NSTextCheckingResult *m=[re firstMatchInString:name options:0 range:NSMakeRange(0,name.length)];if(m){NSString *candidate=[name stringByReplacingCharactersInRange:m.range withString:[@"_" stringByAppendingString:suffix]];if(_packed->contains(candidate.UTF8String))resolved=candidate;}[_localizedNames setObject:resolved forKey:key];return resolved;
}
- (void)loadChoiceImage:(NSString *)name language:(NSString *)language completion:(void (^)(UIImage *))completion {
 // Runtime only emits fixed WIK names. Do not accept arbitrary paths.
 if(!name.length||!woh_ios::validWikImageName(name.UTF8String)||!_packed){completion(nil);return;}
 [self loadExtraImage:name language:language crop:CGRectZero maxSize:600 completion:completion];
}
- (void)loadExtraImage:(NSString *)name language:(NSString *)language crop:(CGRect)crop maxSize:(CGFloat)maxSize completion:(void (^)(UIImage *))completion {
 if(!name.length||!woh_ios::extraResource(name.UTF8String)||!_packed||maxSize<=0||maxSize>4096){completion(nil);return;}
 auto packed=_packed;NSString *resolved=[self localized:name language:language];NSDictionary *recipe=D(_recipes[resolved]);
 // Reuse only the five full title/Extra images, never gallery/CG thumbs.
 BOOL titleArt=CGRectIsEmpty(crop)&&maxSize==1920&&[@[@"title_bg1.cbg",@"title_titlelogo_ja.cbg",@"title_since.cbg",@"title_menu_ja.cbg",@"extra_menu_ja.cbg"] containsObject:name];
 if(titleArt){UIImage *cached=[_titleArtCache objectForKey:resolved];if(cached){completion(cached);return;}}
 NSString *primary=S(recipe,@"primary"),*alias=S(recipe,@"alias");if(!primary.length)primary=resolved;
 uint64_t generation=_generation;__weak SceneView *weakSelf=self;
 static dispatch_queue_t queue;static dispatch_once_t once;dispatch_once(&once,^{queue=dispatch_queue_create("org.mahoyo.choice-assets",DISPATCH_QUEUE_SERIAL);});
 dispatch_async(queue,^{@autoreleasepool{
   UIImage *result=nil;
   try{auto pixels=packed->image(primary.UTF8String,alias.UTF8String);uint64_t count=uint64_t(pixels.width)*pixels.height;
     if(pixels.width&&pixels.height&&count<=16*1024*1024&&count*4==pixels.rgba.size()&&(![name hasPrefix:@"menu_btn_"]||MAX(pixels.width,pixels.height)<=maxSize)){
       NSData *data=[NSData dataWithBytes:pixels.rgba.data() length:pixels.rgba.size()];CGDataProviderRef provider=CGDataProviderCreateWithCFData((__bridge CFDataRef)data);
       CGColorSpaceRef rgb=CGColorSpaceCreateDeviceRGB();CGImageRef image=(provider&&rgb)?CGImageCreate(pixels.width,pixels.height,8,32,pixels.width*4,rgb,kCGImageAlphaLast|kCGBitmapByteOrder32Big,provider,NULL,true,kCGRenderingIntentDefault):NULL;
       if(image&&!CGRectIsEmpty(crop)){CGImageRef cropped=NULL;if(woh_ios::cropWithin((int)crop.origin.x,(int)crop.origin.y,(int)crop.size.width,(int)crop.size.height,pixels.width,pixels.height))cropped=CGImageCreateWithImageInRect(image,crop);CGImageRelease(image);image=cropped;}
       if(image){
         size_t w=CGImageGetWidth(image),h=CGImageGetHeight(image);CGFloat scale=MIN(1.,maxSize/MAX(w,h));CGSize size=CGSizeMake(MAX(1.,floor(w*scale)),MAX(1.,floor(h*scale)));
         UIGraphicsImageRendererFormat *format=[UIGraphicsImageRendererFormat defaultFormat];format.scale=1;format.opaque=NO;
         UIImage *source=[UIImage imageWithCGImage:image];UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc]initWithSize:size format:format];
         if(w==size.width&&h==size.height)result=source;else result=[renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx){[source drawInRect:CGRectMake(0,0,size.width,size.height)];}];CGImageRelease(image);
       }
       if(rgb)CGColorSpaceRelease(rgb);if(provider)CGDataProviderRelease(provider);
     }
   }catch(const std::exception&){}
   dispatch_async(dispatch_get_main_queue(),^{SceneView *view=weakSelf;BOOL valid=view&&view->_generation==generation;if(valid&&titleArt&&result.CGImage){[view->_titleArtCache setObject:result forKey:resolved cost:CGImageGetBytesPerRow(result.CGImage)*CGImageGetHeight(result.CGImage)];}completion(valid?result:nil);});
 }});
}
- (WOHMetalImage *)imageFromCG:(CGImageRef)cg {
 if(!cg)return nil;size_t sourceW=CGImageGetWidth(cg),sourceH=CGImageGetHeight(cg);if(!sourceW||!sourceH)return nil;
 double sourcePixels=double(sourceW)*double(sourceH);double scale=std::min({1.0,double(woh_ios::imageTextureMaxDimension)/double(std::max(sourceW,sourceH)),std::sqrt(double(woh_ios::imageTextureMaxPixels)/sourcePixels)});
 size_t w=std::max<size_t>(1,(size_t)std::floor(sourceW*scale)),h=std::max<size_t>(1,(size_t)std::floor(sourceH*scale));if(!woh_ios::imageTextureFits((uint32_t)w,(uint32_t)h))return nil;
 NSMutableData *data=[NSMutableData dataWithLength:w*h*4];if(!data)return nil;CGColorSpaceRef rgb=CGColorSpaceCreateDeviceRGB();if(!rgb)return nil;CGContextRef c=CGBitmapContextCreate(data.mutableBytes,w,h,8,w*4,rgb,kCGImageAlphaPremultipliedLast|kCGBitmapByteOrder32Big);CGColorSpaceRelease(rgb);if(!c)return nil;
 CGContextSetBlendMode(c,kCGBlendModeCopy);CGContextSetInterpolationQuality(c,kCGInterpolationHigh);CGContextDrawImage(c,CGRectMake(0,0,w,h),cg);CGContextRelease(c);
 WOHMetalImage *image=[WOHMetalImage new];image.texture=[self textureWidth:w height:h bytes:data.bytes];
 image.premultiplied=YES;image.sourceWidth=sourceW;image.sourceHeight=sourceH;
 image.sourceScaleX=(CGFloat)w/(CGFloat)sourceW;image.sourceScaleY=(CGFloat)h/(CGFloat)sourceH;
 return image.texture?image:nil;
}
- (void)clearPCMenuForOwner:(id)owner {
 if(owner&&_pcMenuOwner!=owner)return;
 BOOL had=_pcMenuTextures!=nil||_frontendTextures!=nil;_pcMenuOwner=nil;_pcMenuTextures=nil;_pcMenuSources=nil;_frontendTextures=nil;_frontendSourceImages=nil;_frontendScene=nil;_frontendStyle=nil;_frontendContext=nil;_frontendSprites.clear();[_frontendCache removeAllObjects];
 if(had)[self requestSceneDisplay];
}
- (BOOL)showPCMenuFrame:(const woh_ios::PCMenuFrame &)frame window:(UIImage *)window title:(UIImage *)title atlas:(UIImage *)atlas owner:(id)owner {
 if(!owner||!_queue||!_displayPSO||!_white||self.hidden||![S(_state,@"scene") isEqual:@"play"]||D(_state[@"movie"])||!window.CGImage||!title.CGImage||!atlas.CGImage)return NO;
 if(!woh_ios::validPCMenuArt((int)CGImageGetWidth(window.CGImage),(int)CGImageGetHeight(window.CGImage),(int)CGImageGetWidth(title.CGImage),(int)CGImageGetHeight(title.CGImage),(int)CGImageGetWidth(atlas.CGImage),(int)CGImageGetHeight(atlas.CGImage)))return NO;
 if(_pcMenuOwner!=owner||_pcMenuSources.count!=3||_pcMenuSources[0]!=window||_pcMenuSources[1]!=title||_pcMenuSources[2]!=atlas){
  WOHMetalImage *w=[self imageFromCG:window.CGImage],*t=[self imageFromCG:title.CGImage],*a=[self imageFromCG:atlas.CGImage];
  if(!w||!t||!a)return NO;
  _pcMenuOwner=owner;_pcMenuSources=@[window,title,atlas];_pcMenuTextures=@[w,t,a];
 }
 _frontendTextures=nil;_frontendSourceImages=nil;_frontendScene=nil;_frontendStyle=nil;_frontendContext=nil;_frontendSprites.clear();_pcMenuFrame=frame;[self requestSceneDisplay];return YES;
}
- (BOOL)showFrontendSprites:(const std::vector<woh_ios::FrontendSprite> &)sprites images:(NSArray<UIImage *> *)images style:(NSString *)style owner:(id)owner {
 NSString *context=FrontendContext(_state,style);
 if(!owner||!_queue||!_displayPSO||!_white||self.hidden||!self.window||!context.length||D(_state[@"movie"])||sprites.empty()||sprites.size()>256||images.count>128)return NO;
 // Build atomically: a failed upload never publishes a half-composed page.
 if(_pcMenuOwner!=owner)[_frontendCache removeAllObjects];
 NSMutableArray<WOHMetalImage *> *textures=[NSMutableArray arrayWithCapacity:images.count];
 for(UIImage *image in images){NSUInteger prior=_pcMenuOwner==owner&&_frontendSourceImages?[_frontendSourceImages indexOfObjectIdenticalTo:image]:NSNotFound;WOHMetalImage *t=prior!=NSNotFound&&prior<_frontendTextures.count?_frontendTextures[prior]:[_frontendCache objectForKey:image];if(!t){t=[self imageFromCG:image.CGImage];if(!t)return NO;[_frontendCache setObject:t forKey:image cost:t.texture.width*t.texture.height*4];}[textures addObject:t];}
 std::vector<woh_ios::FrontendSprite> adjusted;adjusted.reserve(sprites.size());
 for(const auto &raw:sprites){auto s=raw;if(s.image < -1||s.image>=(int)textures.count)return NO;
  id<MTLTexture> t=_white;if(s.image>=0){WOHMetalImage *source=textures[(NSUInteger)s.image];t=source.texture;s.src.x*=source.sourceScaleX;s.src.w*=source.sourceScaleX;s.cell.x*=source.sourceScaleX;s.cell.w*=source.sourceScaleX;s.src.y*=source.sourceScaleY;s.src.h*=source.sourceScaleY;s.cell.y*=source.sourceScaleY;s.cell.h*=source.sourceScaleY;}
  if(!woh_ios::validFrontendSprite(s,(int)t.width,(int)t.height))return NO;adjusted.push_back(s);
 }
 _pcMenuOwner=owner;_pcMenuSources=nil;_pcMenuTextures=nil;_frontendTextures=[textures copy];_frontendSourceImages=[images copy];_frontendSprites=std::move(adjusted);_frontendScene=[S(_state,@"scene") copy];_frontendStyle=[style copy];_frontendContext=[context copy];[self requestSceneDisplay];return YES;
}
- (void)encodeFrontend:(id<MTLRenderCommandEncoder>)encoder {
 if(!_pcMenuOwner||!_frontendTextures||!woh_ios::frontendSceneMatches(_frontendScene.UTF8String?:"",S(_state,@"scene").UTF8String?:"")||!woh_ios::frontendContextMatches(_frontendContext.UTF8String?:"",FrontendContext(_state,_frontendStyle).UTF8String?:"")||D(_state[@"movie"]))return;
 for(const auto &s:_frontendSprites){if(s.alpha<=0)continue;MetalParams p;p.opacity=(float)s.alpha;id<MTLTexture> texture=_white;auto r=s.dst;
  if(s.image<0){std::copy(s.tint.begin(),s.tint.end(),p.tint);auto q=woh_ios::quad(r.x,r.y,r.w,r.h,0,.5,.5,0,0,1,1);[self encodeQuad:q params:p image:texture palette:_white encoder:encoder];continue;}
  texture=_frontendTextures[s.image].texture;p.kind=15;auto uv=woh_ios::pcMenuUV(s.src,(int)texture.width,(int)texture.height,false);auto bounds=woh_ios::pcMenuUV(s.cell,(int)texture.width,(int)texture.height,true);std::copy(bounds.begin(),bounds.end(),p.bounds);auto q=woh_ios::quad(r.x,r.y,r.w,r.h,0,.5,.5,uv[0],uv[1],uv[2],uv[3]);[self encodeQuad:q params:p image:texture palette:_white encoder:encoder];
 }
}
- (void)encodePCMenu:(id<MTLRenderCommandEncoder>)encoder {
 if(!_pcMenuOwner||_pcMenuTextures.count!=3||![S(_state,@"scene") isEqual:@"play"]||D(_state[@"movie"]))return;
 for(const auto& sprite:_pcMenuFrame.sprites){
  if(sprite.alpha<=0)continue;
  MetalParams p;p.opacity=(float)sprite.alpha;id<MTLTexture> texture=_white;
  if(sprite.art==woh_ios::PCMenuArt::Dim){p.tint[0]=p.tint[1]=p.tint[2]=0;}
  else {NSUInteger index=(NSUInteger)sprite.art-1;WOHMetalImage *source=_pcMenuTextures[index];texture=source.texture;p.kind=15;
   auto src=sprite.src;src.x*=source.sourceScaleX;src.w*=source.sourceScaleX;src.y*=source.sourceScaleY;src.h*=source.sourceScaleY;
   if(!woh_ios::pcMenuCropFits(src,(int)texture.width,(int)texture.height))continue;
   auto uv=woh_ios::pcMenuUV(src,(int)texture.width,(int)texture.height,false);auto bounds=woh_ios::pcMenuUV(src,(int)texture.width,(int)texture.height,true);std::copy(bounds.begin(),bounds.end(),p.bounds);
   const auto& r=sprite.dst;auto q=woh_ios::quad(r.x,r.y,r.w,r.h,0,.5,.5,uv[0],uv[1],uv[2],uv[3]);[self encodeQuad:q params:p image:texture palette:_white encoder:encoder];continue;
  }
  auto uv=woh_ios::pcMenuUV(sprite.src,(int)texture.width,(int)texture.height,false);
  auto bounds=woh_ios::pcMenuUV(sprite.src,(int)texture.width,(int)texture.height,true);
  std::copy(bounds.begin(),bounds.end(),p.bounds);
  const auto& r=sprite.dst;auto q=woh_ios::quad(r.x,r.y,r.w,r.h,0,.5,.5,uv[0],uv[1],uv[2],uv[3]);
  [self encodeQuad:q params:p image:texture palette:_white encoder:encoder];
 }
}
- (void)recordAssetWarning:(NSString *)name reason:(NSString *)reason {
 NSString *detail=[NSString stringWithFormat:@"Image fallback: %@ (%@)",name?:@"",reason?:@"unknown load failure"];NSUserDefaults *defaults=NSUserDefaults.standardUserDefaults;if(![[defaults stringForKey:@"woh.lastAssetDiagnostic"] isEqual:detail]){NSLog(@"Mahoyo asset: %@",detail);[defaults setObject:detail forKey:@"woh.lastAssetDiagnostic"];}
}
// Visible assets follow the pre-391 synchronous cache-miss path. Advisory
// warming can improve a hit, but never becomes a prerequisite to rendering.
- (WOHMetalImage *)image:(NSString *)name language:(NSString *)language {
 if(!name.length||[name containsString:@"/"]||[name containsString:@"\\"]||[name containsString:@":"]||[name isEqual:@".."]||[name isEqual:@"."])return nil;
 if(!name.pathExtension.length)name=[name stringByAppendingString:@".mzp"];
 name=[self localized:name.lowercaseString language:language];
 WOHMetalImage *cached=_frameImages[name]?:_sceneImages[name]?:[_cache objectForKey:name];
 if(cached){++_cacheHits;++_imageTotals.normal;if(_frameImages)_frameImages[name]=cached;return cached;}
 cached=[_warmCache objectForKey:name];
 if(cached){++_warmCacheHits;++_imageTotals.warm;[self removeWarmImage:name];[_cache setObject:cached forKey:name cost:cached.texture.width*cached.texture.height*4];if(_frameImages)_frameImages[name]=cached;return cached;}
 ++_cacheMisses;++_imageTotals.cold;
 if(_warmBusy&&_warmBusyEpoch==_warmEpoch&&[_warmBusyName isEqual:name])++_warmVisibleWhileBusy;
 NSString *failure=_failedImages[name];if(failure.length){[self recordAssetWarning:name reason:failure];return _missingImage;}
 CFTimeInterval start=CACurrentMediaTime();WOHMetalImage *prepared=nil;
 @autoreleasepool {
  try {
   @try {
    NSURL *loose=[_root URLByAppendingPathComponent:[NSString stringWithFormat:@"images/%@.png",name]];UIImage *png=[UIImage imageWithContentsOfFile:loose.path];if(png.CGImage)prepared=[self imageFromCG:png.CGImage];
    if(!prepared&&_packed){NSDictionary *recipe=D(_recipes[name]);NSString *primary=S(recipe,@"primary"),*alias=S(recipe,@"alias");if(!primary.length)primary=name;uint32_t sample=1,sourceW=0,sourceH=0;
     auto pixels=_packed->imageForTexture(primary.UTF8String,alias.UTF8String,&sample,&sourceW,&sourceH);
     if(!pixels.width||!pixels.height||!sourceW||!sourceH||uint64_t(pixels.width)*pixels.height*4!=pixels.rgba.size())throw std::runtime_error("Bad or empty decoded RGBA asset");
     prepared=[WOHMetalImage new];prepared.texture=[self textureWidth:pixels.width height:pixels.height bytes:pixels.rgba.data()];prepared.premultiplied=NO;prepared.sourceWidth=sourceW;prepared.sourceHeight=sourceH;prepared.sourceSample=sample;prepared.sourceScaleX=(CGFloat)pixels.width/(CGFloat)sourceW;prepared.sourceScaleY=(CGFloat)pixels.height/(CGFloat)sourceH;
     if(!prepared.texture)throw std::runtime_error("Metal texture allocation failed after safe image sampling");
    }
    if(!prepared.texture)failure=@"No readable loose PNG or matching HFA image";
   } @catch(NSException *e) {failure=e.reason?:@"Image decode raised an Objective-C exception";}
  } catch(const std::exception &e) {failure=[NSString stringWithUTF8String:e.what()]?:@"HFA image decode failed";}
 }
 double elapsed=(CACurrentMediaTime()-start)*1000.;_coldImageTiming.add(elapsed/1000.);
 BOOL success=prepared.texture!=nil&&!failure.length;
 _lastImageLoad=[NSString stringWithFormat:@"%@ %.1f ms / %@ / %lux%lu / sample %u",name,elapsed,success?@"OK":(failure?:@"unknown error"),(unsigned long)prepared.texture.width,(unsigned long)prepared.texture.height,(unsigned)prepared.sourceSample];
 if(elapsed>=_peakImageLoadMs){_peakImageLoadMs=elapsed;_peakImageLoad=[_lastImageLoad copy];}
 if(success){[_cache setObject:prepared forKey:name cost:prepared.texture.width*prepared.texture.height*4];if(_frameImages)_frameImages[name]=prepared;return prepared;}
 failure=failure?:@"Unknown image load failure";_failedImages[name]=failure;[self recordAssetWarning:name reason:failure];return _missingImage;
}
- (NSString *)imageLoadDiagnostic {
 uint64_t bytes=0;for(WOHMetalImage *image in _sceneImages.allValues)bytes+=uint64_t(image.texture.width)*image.texture.height*4;
 NSDictionary *scan=D(_state[@"imageLookaheadStats"]);NSString *scanText=[NSString stringWithFormat:@"scanned %@ / image ops %@ / malformed %@ / control flow %@ / recognized %@ / inventory miss %@ / accepted %@ / stop %@ / reasons %@ / last reject %@",scan[@"scanned"]?:@"—",scan[@"imageOpcodes"]?:@"—",scan[@"malformed"]?:@"—",scan[@"controlFlow"]?:@"—",scan[@"recognized"]?:@"—",scan[@"inventoryMisses"]?:@"—",scan[@"accepted"]?:@"—",scan[@"stop"]?:@"—",scan[@"rejectReasons"]?:@"—",scan[@"lastRejected"]?:@"—"];
 return [NSString stringWithFormat:@"Visible: warm HFA + loose PNG / synchronous fallback / pinned %lu (%.1f MiB)\nMemory headroom: %.1f MiB / warm budget %lu MiB / single image %lu MiB (effective budget %lu MiB)\nWarm: candidates %lu / attempted %lu / busy %@ / total %lu (%.1f MiB) / failed %lu / oversize %lu\nWarm list changes %lu / discarded %lu\nWarm outcomes: late kept %lu / duplicate %lu / visible while busy %lu / budget precheck %lu\nWarm resident: %lu (%.1f MiB) / evicted %lu (%.1f MiB) / admission deferred %lu / capacity deferred %lu / pressure clears %lu / blocked now %lu / large promotions %lu\nWarm names: %@\nLookahead candidates: %@\nLookahead scan: %@\nWarm last: %@\nLast image: %@\nPeak image: %@",(unsigned long)_sceneImages.count,bytes/1048576.,os_proc_available_memory()/1048576.,(unsigned long)_warmCacheBudgetMiB,(unsigned long)_warmImageLimitMiB,(unsigned long)(woh_ios::effectiveWarmImageBytes(_warmImageLimitMiB,_warmCacheBudgetMiB)/1048576),(unsigned long)_warmCandidateCount,(unsigned long)_warmAttemptCount,_warmBusy?@"yes":@"no",(unsigned long)_warmTotalLoads,_warmTotalBytes/1048576.,(unsigned long)_warmFailures,(unsigned long)_warmOversizeSkips,(unsigned long)_warmListChanges,(unsigned long)_warmDiscarded,(unsigned long)_warmLateKept,(unsigned long)_warmDuplicate,(unsigned long)_warmVisibleWhileBusy,(unsigned long)_warmBudgetRejected,(unsigned long)_warmCache.count,_warmResidentBytes/1048576.,(unsigned long)_warmEvictions,_warmEvictedBytes/1048576.,(unsigned long)_warmAdmissionRejected,(unsigned long)_warmCapacityDeferred,(unsigned long)_warmPressureClears,(unsigned long)_warmDeferred.count,(unsigned long)_warmLargePromotions,[_warmNames componentsJoinedByString:@", "]?:@"—",[_lookaheadNames componentsJoinedByString:@", "]?:@"—",scanText,_warmLastResult?:@"—",_lastImageLoad?:@"—",_peakImageLoad?:@"—"];
}

- (id<MTLTexture>)palette:(int)mode {
 if(mode!=3&&mode<8)return _white;
 NSString *key=[NSString stringWithFormat:@"$palette-%d",mode];WOHMetalImage *cached=[_cache objectForKey:key];if(cached)return cached.texture;
 NSData *data=[NSData dataWithContentsOfURL:[_root URLByAppendingPathComponent:[NSString stringWithFormat:@"meta/color%d-rgb.bin",mode]]];if(data.length!=768)return nil;
 const uint8_t *src=(const uint8_t *)data.bytes;uint8_t rgba[1024];for(int i=0;i<256;i++){for(int c=0;c<3;c++)rgba[i*4+c]=src[i*3+c];rgba[i*4+3]=255;}
 WOHMetalImage *img=[WOHMetalImage new];img.texture=[self textureWidth:256 height:1 bytes:rgba];if(img.texture)[_cache setObject:img forKey:key cost:1024];return img.texture;
}
- (WOHMetalImage *)cursorAtlasForLanguage:(NSString *)language page:(BOOL)page {
 if(page){if(!_pageCursorTried){WOHMetalImage *img=[self image:@"pageBreak_a.cbg" language:language];if(img){_pageCursorTried=YES;if(!img.fallback&&img.texture.width==1200&&img.texture.height==120)_pageCursorAtlas=img;}}return _pageCursorAtlas;}
 if(!_cursorTried){WOHMetalImage *img=[self image:@"lineBreak_a.cbg" language:language];if(img){_cursorTried=YES;if(!img.fallback&&img.texture.width==900&&img.texture.height==124)_cursorAtlas=img;}}return _cursorAtlas;
}
- (void)loadDialogueFrame {
 if(_dialogueTried)return;_dialogueTried=YES;
 // Read the ornament from the player's existing HFA files, never package commercial art.
 if(!_packed)return;try{NSString *name=@"txtwindow00.mzp";NSDictionary *recipe=D(_recipes[name]);NSString *primary=S(recipe,@"primary"),*alias=S(recipe,@"alias");auto raw=_packed->image((primary.length?primary:name).UTF8String,alias.UTF8String);if(raw.width!=W||raw.height!=H||raw.rgba.size()!=W*H*4)return;
 for(size_t i=0;i<raw.rgba.size();i+=4)woh_ios::removeDialogueBackdrop(raw.rgba.data()+i);
 NSData *bytes=[NSData dataWithBytes:raw.rgba.data() length:raw.rgba.size()];CGDataProviderRef provider=CGDataProviderCreateWithCFData((__bridge CFDataRef)bytes);CGColorSpaceRef rgb=CGColorSpaceCreateDeviceRGB();CGImageRef image=provider&&rgb?CGImageCreate(W,H,8,32,W*4,rgb,kCGImageAlphaLast|kCGBitmapByteOrder32Big,provider,NULL,true,kCGRenderingIntentDefault):NULL;
 if(image){CGImageRef top=CGImageCreateWithImageInRect(image,CGRectMake(0,0,W,96)),bottom=CGImageCreateWithImageInRect(image,CGRectMake(0,H-96,W,96));if(top){_dialogueTop=[UIImage imageWithCGImage:top];CGImageRelease(top);}if(bottom){_dialogueBottom=[UIImage imageWithCGImage:bottom];CGImageRelease(bottom);}CGImageRelease(image);}if(rgb)CGColorSpaceRelease(rgb);if(provider)CGDataProviderRelease(provider);
 }catch(const std::exception&){} // Missing or modified ornament is nonfatal.
}
- (WOHMetalImage *)textImage:(NSArray *)textArray scene:(NSDictionary *)scene {
 if(!textArray.count)return nil;NSString *language=S(scene,@"language");BOOL cursor=NO,page=NO;for(id v in textArray)if([D(v)[@"cursor"] boolValue]){cursor=YES;page=[D(v)[@"cursorPage"] boolValue];break;}
 WOHMetalImage *atlas=cursor?[self cursorAtlasForLanguage:language page:page]:nil;
 CGFloat backdrop=0;if([S(scene,@"scene") isEqual:@"play"]&&!D(scene[@"movie"]))backdrop=std::clamp(N(scene,@"windowAlphaFixed16",N(D(textArray.firstObject),@"alpha",1)*65536)/65536.,0.,1.);
 backdrop=woh_ios::dialogueBackdrop(backdrop,[_textPreferences[@"windowTransparency"] intValue]);
 BOOL textEdge=!_textPreferences[@"textEdge"]||[_textPreferences[@"textEdge"] boolValue];
 if(backdrop>0)[self loadDialogueFrame];
 NSArray *key=@[textArray,language,@(backdrop),@(textEdge),@(atlas!=nil),@(_dialogueTop!=nil),@(WOHFontRevision()),@([NSUserDefaults.standardUserDefaults boolForKey:@"woh.experimentalBitmapFont"])];WOHMetalImage *cached=[_textCache objectForKey:key];if(cached){++_textHits;return cached;}
 // Draw once into the same premultiplied RGBA layout the Metal uploader uses.
 // Keep the 1920x1080 design coordinates and original opacity groups intact.
 CFTimeInterval started=CACurrentMediaTime();++_textBuilds;
 __block CGRect cursorRect=CGRectZero;__block CGFloat cursorAlpha=0;
 void (^paint)(CGContextRef)=^(CGContextRef c){
  if(backdrop>0){CGContextSetRGBFillColor(c,0,0,0,backdrop*.6);CGContextFillRect(c,CGRectMake(0,0,W,H));if(_dialogueTop)[_dialogueTop drawInRect:CGRectMake(0,0,W,96) blendMode:kCGBlendModeNormal alpha:backdrop];if(_dialogueBottom)[_dialogueBottom drawInRect:CGRectMake(0,H-96,W,96) blendMode:kCGBlendModeNormal alpha:backdrop];}
  [_textRenderer draw:textArray language:language context:c textEdge:textEdge separateCursor:atlas!=nil cursorRect:&cursorRect cursorAlpha:&cursorAlpha];
 };
 // replaceRegion copies the CPU data before returning. This buffer is never
 // shared with a GPU command, and all uses occur on the main thread.
 if(!_textPixels)_textPixels=[NSMutableData dataWithLength:W*H*4];NSMutableData *pixels=_textPixels;
 if(pixels)std::memset(pixels.mutableBytes,0,pixels.length);
 CGColorSpaceRef rgb=CGColorSpaceCreateDeviceRGB();
 CGContextRef c=(pixels&&rgb)?CGBitmapContextCreate(pixels.mutableBytes,W,H,8,W*4,rgb,kCGImageAlphaPremultipliedLast|kCGBitmapByteOrder32Big):NULL;if(rgb)CGColorSpaceRelease(rgb);
 WOHMetalImage *tex=nil;CFTimeInterval drawn=started;
 if(c){
  // Match UIKit's top-left drawing coordinates. Scope the context even when
  // a C++ layout exception propagates to drawScene's existing error handler.
  struct ContextScope {CGContextRef c;~ContextScope(){UIGraphicsPopContext();CGContextRelease(c);}};
  CGContextTranslateCTM(c,0,H);CGContextScaleCTM(c,1,-1);UIGraphicsPushContext(c);
  {ContextScope scope{c};paint(c);}drawn=CACurrentMediaTime();
  tex=[WOHMetalImage new];tex.texture=[self textureWidth:W height:H bytes:pixels.bytes];tex.premultiplied=YES;tex.sourceWidth=W;tex.sourceHeight=H;if(!tex.texture)tex=nil;
 }else{
  // Preserve the old UIKit rendering path as an allocation fallback.
  UIGraphicsImageRendererFormat *format=[UIGraphicsImageRendererFormat defaultFormat];format.scale=1;format.opaque=NO;format.preferredRange=UIGraphicsImageRendererFormatRangeStandard;
  UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc]initWithSize:CGSizeMake(W,H) format:format];
  UIImage *image=[renderer imageWithActions:^(UIGraphicsImageRendererContext *context){paint(context.CGContext);}];drawn=CACurrentMediaTime();tex=[self imageFromCG:image.CGImage];
 }
 CFTimeInterval end=CACurrentMediaTime();_textDrawMs+=(drawn-started)*1000;_textUploadMs+=(end-drawn)*1000;_textPeakMs=std::max(_textPeakMs,(end-started)*1000);
 if(tex){tex.cursorRect=cursorRect;tex.cursorAlpha=cursorAlpha;tex.cursorPage=page;[_textCache setObject:tex forKey:key cost:W*H*4];}return tex;
}
- (void)setTextPreferences:(NSDictionary<NSString *,NSNumber *> *)values {NSDictionary *next=@{@"windowTransparency":values[@"windowTransparency"]?:@0,@"textEdge":values[@"textEdge"]?:@1};if([next isEqual:_textPreferences])return;_textPreferences=[next copy];[self refreshFont];}
- (void)refreshFont {[self resetPersistentGlyphAtlas];++_renderRevision;_renderedSnapshot=nil;[_textRenderer clear];[_textCache removeAllObjects];[_gpuTextPages removeAllObjects];[_gpuTextGroups removeAllObjects];++_gpuTextGroupEpoch;[_gpuTextRejectedKeys removeAllObjects];_captureKey=nil;[self requestSceneDisplay];}
// Exclude opacity fields so unrelated scene ticks do not restart animation.
static NSArray *CursorIdentity(NSDictionary *state){
 if(![S(state,@"scene") isEqual:@"play"]||D(state[@"transition"])||D(state[@"movie"]))return nil;
 for(id v in A(state[@"text"])){NSDictionary *d=D(v);if([d[@"cursor"] boolValue])return @[S(state,@"runtimeEpoch"),S(state,@"language"),S(d,@"text"),d[@"activeFrom"]?:@0,d[@"cursorPage"]?:@NO];}return nil;
}
// Only the supported auto/skip state is mapped. No inferred rewind/scene-jump state.
static BOOL ReadingModeAllowed(NSDictionary *s){return [S(s,@"scene") isEqual:@"play"]&&!D(s[@"choice"])&&!D(s[@"movie"])&&![D(s[@"inputRegion"])[@"active"] boolValue]&&!S(s,@"error").length;}
- (void)refreshTextCursorAtTime:(CFTimeInterval)time {
 BOOL changed=NO;if(!CursorIdentity(_state))_cursorClock.reset();else changed=_cursorClock.update(time);
 if(ReadingModeAllowed(_state))changed=_modeClock.update(time)||changed;else _modeClock.reset();
 if(changed)[self requestSceneDisplay];
}
- (void)suspendTextCursor { _cursorClock.suspend();_modeClock.suspend();if(_dynamicKind){++_dynamicSegment;_dynamicKind=0;} }
- (void)encodeReadingMode:(id<MTLRenderCommandEncoder>)enc state:(NSDictionary *)state {
 if(!ReadingModeAllowed(state)||!_modeClock.visible())return;
 if(!_modeArtTried){WOHMetalImage *atlas=[self image:@"mode_disp.cbg" language:S(state,@"language")];WOHMetalImage *ring=[self image:@"mode_ring_0.cbg" language:S(state,@"language")];if(atlas&&ring){_modeArtTried=YES;if(!atlas.fallback&&atlas.texture.width==432&&atlas.texture.height==80)_modeAtlas=atlas;if(!ring.fallback&&ring.texture.width==176&&ring.texture.height==176)_modeRing=ring;}}
 for(int i=0;i<3;++i){auto s=i==0?_modeClock.ring():_modeClock.icon(i==2);WOHMetalImage *img=i==0?_modeRing:_modeAtlas;if(s.alpha<=0||!img.texture||s.dst.w<=0||s.dst.h<=0)continue;
  auto r=s.dst,c=s.src;float tw=img.texture.width,th=img.texture.height,u=c.x/tw,v=c.y/th,u1=(c.x+c.w)/tw,v1=(c.y+c.h)/th;MetalParams p;p.opacity=s.alpha;p.premultiplied=img.premultiplied;p.bounds[0]=u+.5f/tw;p.bounds[1]=v+.5f/th;p.bounds[2]=u1-.5f/tw;p.bounds[3]=v1-.5f/th;
  auto q=woh_ios::quad(r.x,r.y,r.w,r.h,s.rotation,.5,.5,u,v,u1,v1);[self encodeQuad:q params:p image:img.texture palette:_white encoder:enc];
 }
}
- (id<MTLRenderCommandEncoder>)encoder:(id<MTLCommandBuffer>)cmd target:(id<MTLTexture>)target clear:(BOOL)clear {
 MTLRenderPassDescriptor *pass=[MTLRenderPassDescriptor renderPassDescriptor];pass.colorAttachments[0].texture=target;pass.colorAttachments[0].loadAction=clear?MTLLoadActionClear:MTLLoadActionLoad;pass.colorAttachments[0].storeAction=MTLStoreActionStore;pass.colorAttachments[0].clearColor=MTLClearColorMake(0,0,0,1);
 id<MTLRenderCommandEncoder> enc=[cmd renderCommandEncoderWithDescriptor:pass];[enc setRenderPipelineState:_scenePSO];return enc;
}
- (void)encodeQuad:(const woh_ios::Quad&)quad params:(const MetalParams&)p image:(id<MTLTexture>)image palette:(id<MTLTexture>)palette atlas:(id<MTLTexture>)atlas encoder:(id<MTLRenderCommandEncoder>)enc {
 MetalParams effective=p;
 // Straight-RGBA layers without color transforms can use hardware filtering.
 // Premultiplied textures and unreviewed blends keep the original sampling.
 if(_fastLinearSampling&&(p.kind==17||(p.kind==0&&(p.blend==0||p.blend==3)))&&!p.premultiplied&&!p.colorMode&&!p.brightness&&!p.contrast&&!p.pad){effective.reserved=1;++_linearFastDraws;}
 [enc setVertexBytes:quad.data() length:sizeof(quad) atIndex:0];[enc setFragmentBytes:&effective length:sizeof(effective) atIndex:0];[enc setFragmentTexture:image atIndex:0];[enc setFragmentTexture:_destination atIndex:1];[enc setFragmentTexture:palette?:_white atIndex:2];[enc setFragmentTexture:atlas?:_white atIndex:3];[enc drawPrimitives:MTLPrimitiveTypeTriangleStrip vertexStart:0 vertexCount:4];
}
- (void)encodeQuad:(const woh_ios::Quad&)quad params:(const MetalParams&)p image:(id<MTLTexture>)image palette:(id<MTLTexture>)palette encoder:(id<MTLRenderCommandEncoder>)enc {
 [self encodeQuad:quad params:p image:image palette:palette atlas:_white encoder:enc];
}
// Render cached glyphs in contiguous opacity batches using the existing
// premultiplied Metal pipeline. No new shader or VM state is required.
- (BOOL)encodeGPUText:(NSArray *)items scene:(NSDictionary *)s command:(id<MTLCommandBuffer>)cmd target:(id<MTLTexture>)target encoder:(id<MTLRenderCommandEncoder> __strong *)encoder oldScene:(BOOL)oldScene {
 id<MTLRenderCommandEncoder> enc=*encoder;
 NSDictionary *transition=D(oldScene?_state[@"transition"]:s[@"transition"]);
 BOOL transitionPass=oldScene||transition!=nil;
 if(transitionPass){if(oldScene)++_transitionTextOldAttempts;else ++_transitionTextNewAttempts;
  if(!woh_ios::transition_text::allowed(![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableGPUTransitionText"],_transitionTextFault,oldScene,transition!=nil,N(transition,@"mode",-1),oldScene&&D(s[@"transition"])!=nil,target==(oldScene?_old:_current))){_gpuTextLast=oldScene?@"old transition scene":@"transition";return NO;}
 }
 if([NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableGPUText"]){_gpuTextLast=@"disabled";return NO;}
 if(items.count!=1){_gpuTextLast=@"multiple text items";return NO;}
 if(![S(s,@"scene") isEqual:@"play"]){_gpuTextLast=@"non-play scene";return NO;}
 if(D(s[@"movie"])){_gpuTextLast=@"movie";return NO;}
 NSDictionary *d=D(items.firstObject);if(!d){_gpuTextLast=@"invalid text item";return NO;}
 NSString *lang=S(s,@"language");BOOL edge=!_textPreferences[@"textEdge"]||[_textPreferences[@"textEdge"] boolValue];
 if([NSUserDefaults.standardUserDefaults boolForKey:@"woh.experimentalBitmapFont"]){_gpuTextLast=@"bitmap font";return NO;}
 CGFloat alpha=woh_ios::knifeSlotAlpha(N(d,@"alpha",1)),x=N(d,@"x",300),y=N(d,@"y",120),h=std::clamp(N(d,@"h",840),1.,4320.);
 int visible=(int)std::clamp(N(d,@"visibleCharacters",INT32_MAX),0.,double(INT32_MAX)),active=(int)std::clamp(N(d,@"activeFrom",0),0.,double(INT32_MAX)),next8=(int)std::clamp(N(d,@"nextGlyphAlpha8",0),0.,255.);
 BOOL cursor=[d[@"cursor"] boolValue],cursorPage=[d[@"cursorPage"] boolValue];
 NSArray *key=@[S(d,@"text"),lang,@(N(d,@"fontSize",52)),@(N(d,@"w",1320)),@(x),@(y),d[@"color"]?:NSNull.null,@(edge),@(WOHFontRevision())];
 if([_gpuTextRejectedKeys objectForKey:key]){_gpuTextLast=@"unsupported atlas layout";return NO;}
 WOHMetalTextPage *entry=[_gpuTextPages objectForKey:key];
 if(!entry){
  CFTimeInterval begin=CACurrentMediaTime();WOHTextAtlasPage *page=nil;id<MTLTexture> tex=nil;
  const BOOL enabled=![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disablePersistentGlyphAtlas"]&&![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableGlyphRasterCache"];
  if(woh_ios::gpu_text::persistentWriteAllowed(enabled,_busy,_persistentGlyphFault)){
   if(!_persistentGlyphTexture){
    constexpr NSUInteger side=woh_ios::gpu_text::Packer::side;
    MTLTextureDescriptor *desc=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm width:side height:side mipmapped:NO];desc.storageMode=MTLStorageModeShared;desc.usage=MTLTextureUsageShaderRead;
    _persistentGlyphTexture=[self.device newTextureWithDescriptor:desc];if(_persistentGlyphTexture)_persistentGlyphSlots=[NSMutableDictionary dictionary];
   }
   if(_persistentGlyphTexture){
    __block BOOL full=NO;
    WOHTextAtlasStore store=^WOHTextAtlasSlot *(NSArray *tileKey,NSData *pixels,CGRect ink,NSUInteger w,NSUInteger h){
     WOHTextAtlasSlot *slot=self->_persistentGlyphSlots[tileKey];if(slot){if(!pixels)++self->_persistentGlyphHits;return slot;}
     if(!pixels)return nil;
     if(!w||!h||w>2048||h>2048||pixels.length!=w*h*4)return nil;
     int ax=0,ay=0;if(self->_persistentGlyphSlots.count>=2048||!woh_ios::gpu_text::appendSlot(self->_persistentGlyphPack,(int)w,(int)h,ax,ay)){full=YES;return nil;}
     [self->_persistentGlyphTexture replaceRegion:MTLRegionMake2D(ax,ay,w,h) mipmapLevel:0 withBytes:pixels.bytes bytesPerRow:w*4];
     slot=[WOHTextAtlasSlot new];slot.source=CGRectMake(ax,ay,w,h);slot.ink=ink;self->_persistentGlyphSlots[tileKey]=slot;++self->_persistentGlyphUploads;self->_persistentGlyphBytes+=pixels.length;return slot;
    };
    @try {try {page=[_textRenderer buildPersistentGPUAtlas:d language:lang textEdge:edge store:store];}catch(const std::exception &){} } @catch(NSException *e){page=nil;}
    if(page){tex=_persistentGlyphTexture;++_persistentGlyphPages;}
    else if(full){++_persistentGlyphRotations;[self resetPersistentGlyphAtlas];}
   }
  }
  if(!page){
   if(enabled)++_persistentGlyphFallbacks;

  @try {try {page=[_textRenderer buildGPUAtlas:d language:lang textEdge:edge];}catch(const std::exception &){} } @catch(NSException *e){}
  if(!page||!page.pixels){[_gpuTextRejectedKeys setObject:@YES forKey:key];_gpuTextLast=@"unsupported atlas layout";return NO;}
  tex=[self textureWidth:page.width height:page.height bytes:page.pixels.bytes];
  }
  if(!tex){_gpuTextLast=@"atlas allocation failed";return NO;}
  entry=[WOHMetalTextPage new];entry.page=page;entry.texture=tex;NSUInteger cost=tex==_persistentGlyphTexture?std::max((NSUInteger)4096,page.glyphs.count*512):tex.width*tex.height*4;page.pixels=nil;[_gpuTextPages setObject:entry forKey:key cost:cost];
  double ms=(CACurrentMediaTime()-begin)*1000.;++_gpuTextBuilds;_gpuTextBuildMs+=ms;_gpuTextPeakMs=std::max(_gpuTextPeakMs,ms);
 }else ++_gpuTextHits;
 CFTimeInterval encodeStart=CACurrentMediaTime();WOHTextAtlasPage *page=entry.page;CGFloat font=page.font;
 int scrolling=visible<page.characters&&next8>0?visible+1:visible;float tail=0;
 for(WOHTextAtlasGlyph *g in page.glyphs)if(scrolling>g.start)tail=(float)g.baseline-(float)font*.2f+(float)font*.25f;
 CGFloat offset=std::max(0.f,tail-(float)h);
 // A fractional scroll would resample CoreText's pixel phase. Keep exact
 // scrolling behavior on the fallback until verified on real hardware.
 if(!woh_ios::render_reuse::exactScroll(offset)){_gpuTextLast=@"fractional scroll";return NO;}
 CGFloat left=std::max(-x,page.leftEdge),right=std::min(1920.-x,page.rightEdge+(cursor?font*.70*(cursorPage?60./45.:1.):0)),top=std::max(-y,std::min(0.,page.rubyTop-font*.2));
 if(right<=left||h<=top){_gpuTextLast=@"empty clip";return NO;}
 namespace gt = woh_ios::gpu_text;
 gt::Rect clip=gt::intersect({x+left,y+top,right-left,h-top},{0,0,1920,1080});
 const double readBase=std::clamp(N(d,@"readFadeBase8",.45*255),0.,255.)/255.;
 NSArray *readFades=A(d[@"readFades"]);
 struct Batch {double alpha;bool grouped;std::vector<woh_ios::Vertex> vertices;};std::vector<Batch> batches;std::vector<gt::Rect> spanInk;
 double span=-1;bool newSpan=true;
 for(WOHTextAtlasGlyph *g in page.glyphs){
  if(gt::clusterNeedsNative(visible,(int)g.start,(int)g.characters,next8)){_gpuTextLast=@"partial ruby cluster";return NO;}
  double a=gt::revealAlpha(visible,(int)g.start,next8);if(a<=0)break;
  if(g.baseline-offset<-font||g.baseline-offset>h+font)continue;
  double read=1.;if(g.start<active){read=readBase;for(id v in readFades){NSDictionary *f=D(v);if(!f)continue;if(g.start>=N(f,@"from",-1)&&g.start<N(f,@"to",-1)){read=std::clamp(N(f,@"alpha8",readBase*255),0.,255.)/255.;break;}}}
  a*=alpha*read;
  if(a!=span){span=a;spanInk.clear();newSpan=true;}
  if(a<=0||CGRectIsEmpty(g.ink))continue;
  gt::Rect dst=AtlasRect(g.destination),src=AtlasRect(g.source),ink=AtlasRect(g.ink);dst.y-=offset;ink.y-=offset;
  gt::Rect clipped=gt::intersect(dst,clip);if(clipped.w<=0||clipped.h<=0)continue;
  gt::Rect actualInk=gt::intersect({ink.x-1,ink.y-1,ink.w+2,ink.h+2},clip);
  bool needsGroup=!gt::spanSafe(spanInk,actualInk,a);
  if(needsGroup&&[NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableGPUTextGroups"]){_gpuTextLast=@"overlapping translucent glyphs";return NO;}
  if(a<1)spanInk.push_back(actualInk);
  gt::Rect uv=gt::sourceCrop(dst,src,clipped);
  auto q=woh_ios::quad(clipped.x,clipped.y,clipped.w,clipped.h,0,.5,.5,uv.x/page.width,uv.y/page.height,(uv.x+uv.w)/page.width,(uv.y+uv.h)/page.height);
  if(newSpan||batches.empty()){batches.push_back({a,false,{}});newSpan=false;}
  batches.back().grouped|=needsGroup;
  auto &verts=batches.back().vertices;for(int j:{0,1,2,2,1,3})verts.push_back(q[j]);
 }
 WOHMetalImage *cursorArt=nil;CGRect cursorRect=CGRectZero;
 if(cursor&&visible>=page.characters&&alpha>0&&page.glyphs.count){
  cursorArt=[self cursorAtlasForLanguage:lang page:cursorPage];if(!cursorArt){_gpuTextLast=@"native cursor fallback";return NO;}
  WOHTextAtlasGlyph *last=page.glyphs.lastObject;cursorRect=CGRectMake(x+last.advanceEnd-font*.12,y+last.baseline-font*.48-offset-font*.2,font*.70*(cursorPage?60./45.:1.),font*.70);
 }
 // Cache the unchanged window/background ornament separately from text.
 CGFloat backdrop=woh_ios::dialogueBackdrop(std::clamp(N(s,@"windowAlphaFixed16",N(d,@"alpha",1)*65536)/65536.,0.,1.),[_textPreferences[@"windowTransparency"] intValue]);
 WOHMetalImage *back=nil;if(backdrop>0){back=[self textImage:@[@{@"text":@"",@"alpha":@(N(d,@"alpha",1))}] scene:s];if(!back.texture){_gpuTextLast=@"window allocation failed";return NO;}}
 // Prepare only overlapping translucent spans offscreen, at the original
 // 1080p pixel grid. Leave the current scene untouched until every span
 // is ready, so allocation failures can still use the original CPU path.
 size_t groupedCount=0;for(const auto &batch:batches)if(batch.grouped)++groupedCount;
 if(groupedCount>gt::maxGroupedSpans){_gpuTextLast=@"opacity group budget";return NO;}
 NSMutableArray *groupTextures=[NSMutableArray arrayWithCapacity:batches.size()];
 NSMutableArray *groupKeys=[NSMutableArray arrayWithCapacity:batches.size()];
 NSMutableIndexSet *newGroups=[NSMutableIndexSet indexSet];
 std::vector<woh_ios::render_reuse::PixelBounds> groupCrops(batches.size());
 const BOOL cropEnabled=!_croppedGroupFault&&!transitionPass&&target.width==W&&target.height==H&&![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableCroppedTextGroups"];
 for(size_t i=0;i<batches.size();++i){auto &batch=batches[i];
  if(!batch.grouped){[groupTextures addObject:NSNull.null];[groupKeys addObject:NSNull.null];continue;}
  // Opacity is deliberately not part of the key: the opaque span is
  // unchanged during a fade. Geometry includes clipping and scrolling.
  NSData *geometry=[NSData dataWithBytes:batch.vertices.data() length:batch.vertices.size()*sizeof(woh_ios::Vertex)];
  NSArray *groupKey=@[entry.texture,geometry];
  id<MTLTexture> texture=nil;
  auto crop=woh_ios::render_reuse::guardedBounds(batch.vertices,W,H,W,H);
  if(cropEnabled&&woh_ios::render_reuse::useCroppedGroup(crop,W,H)){
   NSArray *croppedKey=@[entry.texture,geometry,@(crop.x),@(crop.y),@(crop.w),@(crop.h)];
   texture=[_gpuTextGroups objectForKey:croppedKey];
   if(texture){++_gpuTextGroupHits;++_croppedGroupHits;}
   else{texture=[self frameTextureWidth:crop.w height:crop.h];if(texture){[newGroups addIndex:i];++_croppedGroupBuilds;_croppedGroupPixelsSaved+=uint64_t(W)*H-uint64_t(crop.w)*crop.h;
     // Original geometry remains in the cache key. Translate only the
     // vertices actually uploaded for a new cropped intermediate.
     for(auto &v:batch.vertices)woh_ios::render_reuse::translateGroupVertex(v,crop,W,H);
   }}
   if(texture){groupKey=croppedKey;groupCrops[i]=crop;}
  }
  if(!texture){texture=[_gpuTextGroups objectForKey:groupKey];if(texture){++_gpuTextGroupHits;}else{texture=[self frameTextureWidth:W height:H];if(!texture){_gpuTextLast=@"opacity group allocation failed";return NO;}[newGroups addIndex:i];}}
  [groupTextures addObject:texture];[groupKeys addObject:groupKey];
 }
 namespace gd=woh_ios::glyph_draw;
 static_assert(sizeof(woh_ios::Vertex)==gd::vertexBytes,"glyph vertex ABI");
 // Only upload geometry that will actually be drawn (not cached opacity groups).
 // A pooled lease or an independent fallback is immutable until its own
 // command completes, including old/new transition passes and frame overlap.
 std::vector<size_t> offsets(batches.size(),gd::noOffset);size_t vertexBytes=0;
 if(![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableGlyphDrawBatch"]){
  for(size_t i=0;i<batches.size();++i){if(batches[i].grouped&&![newGroups containsIndex:i])continue;offsets[i]=gd::reserve(batches[i].vertices.size(),vertexBytes);}
 }
 id<MTLBuffer> glyphBuffer=nil;
 if(vertexBytes){
  glyphBuffer=[self glyphBufferForBytes:vertexBytes command:cmd];
  if(glyphBuffer&&glyphBuffer.contents){
   auto *dst=static_cast<uint8_t *>(glyphBuffer.contents);
   for(size_t i=0;i<batches.size();++i)if(offsets[i]!=gd::noOffset)std::memcpy(dst+offsets[i],batches[i].vertices.data(),batches[i].vertices.size()*sizeof(woh_ios::Vertex));
   _glyphBufferBytes+=vertexBytes;
  }else{glyphBuffer=nil;++_glyphBufferFailures;}
 }
 auto encodeBatch=[&](id<MTLRenderCommandEncoder> out,size_t i,float opacity){
  const auto &batch=batches[i];
  [out setFragmentTexture:entry.texture atIndex:0];[out setFragmentTexture:_destination atIndex:1];[out setFragmentTexture:_white atIndex:2];[out setFragmentTexture:_white atIndex:3];
  MetalParams p;p.kind=14;p.premultiplied=YES;p.opacity=opacity;[out setFragmentBytes:&p length:sizeof(p) atIndex:0];
  _glyphLegacyDrawCalls+=gd::draws(batch.vertices.size(),gd::inlineVertices);
  const bool buffered=glyphBuffer&&offsets[i]!=gd::noOffset;
  if(buffered)++_glyphBufferedBatches;
  const size_t chunk=buffered?gd::bufferVertices:gd::inlineVertices;
  for(size_t pos=0;pos<batch.vertices.size();pos+=chunk){
   size_t n=std::min(chunk,batch.vertices.size()-pos);
   if(buffered)[out setVertexBuffer:glyphBuffer offset:offsets[i]+pos*sizeof(woh_ios::Vertex) atIndex:0];
   else [out setVertexBytes:batch.vertices.data()+pos length:n*sizeof(woh_ios::Vertex) atIndex:0];
   [out drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:n];++_glyphDrawCalls;
  }
 };
 if(newGroups.count){
  [enc endEncoding];*encoder=nil;enc=nil;
  BOOL prepared=YES;
  for(NSUInteger i=newGroups.firstIndex;i!=NSNotFound;i=[newGroups indexGreaterThanIndex:i]){
   id<MTLTexture> texture=groupTextures[i];
   MTLRenderPassDescriptor *pass=[MTLRenderPassDescriptor renderPassDescriptor];
   pass.colorAttachments[0].texture=texture;pass.colorAttachments[0].loadAction=MTLLoadActionClear;pass.colorAttachments[0].storeAction=MTLStoreActionStore;pass.colorAttachments[0].clearColor=MTLClearColorMake(0,0,0,0);
   id<MTLRenderCommandEncoder> groupEnc=[cmd renderCommandEncoderWithDescriptor:pass];
   if(!groupEnc){prepared=NO;break;}[groupEnc setRenderPipelineState:_scenePSO];encodeBatch(groupEnc,i,1.f);[groupEnc endEncoding];
  }
  enc=[self encoder:cmd target:target clear:NO];*encoder=enc;
  if(!enc||!prepared){_gpuTextLast=@"opacity group encoder failed";return NO;}
  _gpuTextGroupBuilds+=newGroups.count;
  // Publish only completed textures. Independent allocations and the
  // command buffer's retained resources protect a second in-flight frame.
  NSUInteger generation=_generation,epoch=_gpuTextGroupEpoch;
  __weak SceneView *weakSelf=self;
  NSArray *textures=[groupTextures copy],*keys=[groupKeys copy];NSIndexSet *indices=[newGroups copy];
  [cmd addCompletedHandler:^(id<MTLCommandBuffer> done){
   if(done.status!=MTLCommandBufferStatusCompleted)return;
   dispatch_async(dispatch_get_main_queue(),^{SceneView *v=weakSelf;if(!v||v->_generation!=generation||v->_gpuTextGroupEpoch!=epoch)return;
    for(NSUInteger i=indices.firstIndex;i!=NSNotFound;i=[indices indexGreaterThanIndex:i]){id<MTLTexture> t=textures[i];[v->_gpuTextGroups setObject:t forKey:keys[i] cost:t.width*t.height*4];}
   });
  }];
 }
 if(back){MetalParams p;p.kind=14;p.premultiplied=YES;auto q=woh_ios::quad(0,0,W,H,0,.5,.5,0,0,1,1);[self encodeQuad:q params:p image:back.texture palette:_white encoder:enc];}
 for(size_t i=0;i<batches.size();++i){const auto &batch=batches[i];
  if(batch.grouped){MetalParams p;p.kind=14;p.premultiplied=YES;p.opacity=(float)batch.alpha;auto q=woh_ios::quad(0,0,W,H,0,.5,.5,0,0,1,1);
   const auto crop=groupCrops[i];
   if(crop.valid){q=woh_ios::quad(crop.x,crop.y,crop.w,crop.h,0,.5,.5,0,0,1,1);[self encodeQuad:q params:p image:groupTextures[i] palette:_white encoder:enc];++_croppedGroupDraws;continue;}
   // Keep the original full-size 1080p group and identical UV/filtering;
   // skip only transparent pixels outside the glyph envelope (with guard).
   auto bounds=woh_ios::render_reuse::guardedBounds(batch.vertices,target.width,target.height, W,H);
   BOOL clipped=bounds.valid&&![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableTextGroupScissor"];
   if(clipped){[enc setScissorRect:MTLScissorRect{bounds.x,bounds.y,bounds.w,bounds.h}];++_boundedTextGroups;}
   [self encodeQuad:q params:p image:groupTextures[i] palette:_white encoder:enc];
   if(clipped)[enc setScissorRect:MTLScissorRect{0,0,target.width,target.height}];}
  else encodeBatch(enc,i,(float)batch.alpha);
 }
 if(groupedCount)++_gpuTextGroupedFrames;
 if(cursorArt&&!CGRectIsEmpty(cursorRect)){auto c=woh_ios::reading_cursor::cell(cursorPage,woh_ios::transition_text::cursorFrame(oldScene,_cursorClock.frame()));float u=float(c.x)/c.atlasW,v=float(c.y)/c.atlasH,u1=float(c.x+c.w)/c.atlasW,v1=float(c.y+c.h)/c.atlasH;MetalParams cp;cp.premultiplied=cursorArt.premultiplied;cp.opacity=alpha*woh_ios::transition_text::cursorAlpha8(oldScene,_cursorClock.alpha8())/255.;cp.bounds[0]=u+.5f/c.atlasW;cp.bounds[1]=v+.5f/c.atlasH;cp.bounds[2]=u1-.5f/c.atlasW;cp.bounds[3]=v1-.5f/c.atlasH;auto q=woh_ios::quad(cursorRect.origin.x,cursorRect.origin.y,cursorRect.size.width,cursorRect.size.height*c.h/45.,0,.5,.5,u,v,u1,v1);[self encodeQuad:q params:cp image:cursorArt.texture palette:_white encoder:enc];}
 if(transitionPass){if(oldScene)++_transitionTextOldGPU;else ++_transitionTextNewGPU;}
 ++_gpuTextFrames;_gpuTextEncodeMs+=(CACurrentMediaTime()-encodeStart)*1000.;_gpuTextLast=groupedCount?@"GPU atlas + opacity groups":@"GPU atlas";return YES;
}
// A scratch straight-RGBA prepass is reused only between ordered encoders.
- (id<MTLRenderCommandEncoder>)rawEncoder:(id<MTLCommandBuffer>)cmd target:(id<MTLTexture>)target clear:(BOOL)clear {
 MTLRenderPassDescriptor *pass=[MTLRenderPassDescriptor renderPassDescriptor];pass.colorAttachments[0].texture=target;pass.colorAttachments[0].loadAction=clear?MTLLoadActionClear:MTLLoadActionLoad;pass.colorAttachments[0].storeAction=MTLStoreActionStore;pass.colorAttachments[0].clearColor=MTLClearColorMake(0,0,0,0);
 id<MTLRenderCommandEncoder> enc=[cmd renderCommandEncoderWithDescriptor:pass];[enc setRenderPipelineState:_rawPSO];return enc;
}
- (id<MTLRenderCommandEncoder>)effectEncoder:(id<MTLCommandBuffer>)cmd {return [self rawEncoder:cmd target:_effect clear:YES];}
- (BOOL)copyTexture:(id<MTLTexture>)src to:(id<MTLTexture>)dst command:(id<MTLCommandBuffer>)cmd {
 id<MTLBlitCommandEncoder> b=[cmd blitCommandEncoder];if(!b)return NO;[b copyFromTexture:src sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(0,0,0) sourceSize:MTLSizeMake(src.width,src.height,1) toTexture:dst destinationSlice:0 destinationLevel:0 destinationOrigin:MTLOriginMake(0,0,0)];[b endEncoding];return YES;
}
- (BOOL)prepareLocalEffect:(NSDictionary *)layer scene:(NSDictionary *)scene image:(id<MTLTexture>)image sourceWidth:(NSUInteger)sourceWidth sourceHeight:(NSUInteger)sourceHeight palette:(id<MTLTexture>)palette quad:(const woh_ios::Quad&)quad params:(MetalParams&)p command:(id<MTLCommandBuffer>)cmd target:(id<MTLTexture>)target encoder:(id<MTLRenderCommandEncoder> __strong *)encoder oldScene:(BOOL)oldScene issue:(NSString **)issue {
 NSDictionary *wave=D(layer[@"wave"]),*noise=D(layer[@"noise"]);if(!wave&&!noise)return YES;
 if(D(layer[@"alphaRule"])||A(layer[@"source"]).count||[S(layer,@"kind") isEqual:@"ui"]||!S(layer,@"image").length||(wave&&noise))throw std::runtime_error("Unreviewed local effect combination");
 for(id candidate in A(scene[@"layers"]))if(N(D(candidate),@"parent",-1)==N(layer,@"id",-2))throw std::runtime_error("Parent effect requires window composition");
 MetalParams raw=p;raw.opacity=1;raw.blend=0;raw.flag=0;raw.kind=4;raw.pad=0;
 auto effectQuad=quad;std::vector<woh_ios::Vertex> vertices;id<MTLBuffer> meshBuffer=nil;id<MTLTexture> source=image,lookup=palette;
 if(wave){
  double elapsed=N(wave,@"elapsedMs",-1),preset=N(wave,@"preset",-1);if(elapsed<0||elapsed>4294967295.||floor(elapsed)!=elapsed||preset<2||preset>48||floor(preset)!=preset)throw std::runtime_error("Invalid local wave clock/preset");
  woh_ios::local_wave::Spec spec(int(preset),float(N(wave,@"strength",-1)),uint32_t(elapsed));
  if(spec.preset==20||spec.preset==35)throw std::runtime_error("Wave preset requires parent window");
  int k=spec.preset;if(k>=24&&k<=36){const int blends[]={0,0,0,0,0,0,0,11,0,19,0,0,0},colors[]={39,39,39,39,0,39,39,70,52,0,27,0,0};if(p.blend!=blends[k-24]||p.flag||p.colorMode!=colors[k-24]||p.contrast!=(k==33?89:0)||p.brightness||p.rgb)throw std::runtime_error("Unreviewed wave24..36 material");}
  if(k>=37&&k<=40){const int blends[]={0,20,11,17},flags[]={0,0,0,1},colors[]={0,39,37,0};if(p.blend!=blends[k-37]||p.flag!=flags[k-37]||p.colorMode!=colors[k-37]||p.contrast||p.brightness||p.rgb)throw std::runtime_error("Unreviewed wave37..40 material");}
  if((k>=41&&(p.blend||p.flag))||(k==19&&(p.blend!=16||p.flag||p.colorMode||p.rgb))||(k==21&&(p.blend||p.flag||p.colorMode!=1||p.rgb!=0x8e0707))||(k==22&&(p.blend!=17||p.flag||p.colorMode!=1||p.rgb!=0x8e0707))||(k==23&&(p.blend!=22||p.flag||p.colorMode!=1||p.rgb!=0x4ca5ff)))throw std::runtime_error("Unreviewed local wave root material");
  vertices=woh_ios::local_wave::mesh(int(sourceWidth?:image.width),int(sourceHeight?:image.height),spec,quad);
  meshBuffer=[self.device newBufferWithBytes:vertices.data() length:vertices.size()*sizeof(woh_ios::Vertex) options:MTLResourceStorageModeShared];if(!meshBuffer)throw std::runtime_error("Cannot allocate local wave vertex buffer");
  if(woh_ios::local_wave::quantizedRoot(spec.preset,p.blend))p.opacity=woh_ios::local_wave::rootOpacity(p.opacity);
 }else{
  NSString *token=S(noise,@"token");double selector=N(noise,@"selector",-1),period=N(noise,@"periodMs",-1),clock=N(noise,@"clockMs",-1),profile=N(noise,@"profile",0);
  if(!token.length||floor(selector)!=selector||selector<1||selector>2||(period!=50&&period!=100&&period!=150)||clock<0||clock>9007199254740991.||floor(clock)!=clock||(profile!=0&&profile!=78&&profile!=82&&profile!=85))throw std::runtime_error("Unsupported noise state/profile");
  if((profile==78||profile==82)&&(![S(layer,@"image") isEqual:@"img0408.mzp"]||p.blend!=6||p.flag||p.colorMode!=(profile==78?17:0)||p.brightness||p.contrast||p.rgb))throw std::runtime_error("Unreviewed special noise material");
  if(profile==85&&(![layer[@"nativeFullBitmapGeometryReviewed"] boolValue]||![S(layer,@"image") isEqual:@"aok_n_06_02_07_40_00.mzp"]||N(layer,@"finalCallback28",0)!=85||p.blend!=17||p.flag||(p.colorMode!=0&&p.colorMode!=70)||p.brightness||p.contrast||p.rgb))throw std::runtime_error("Unreviewed noise85 material");
  NSString *key=[NSString stringWithFormat:@"%@/%@",S(_state,@"runtimeEpoch"),token];WOHNoiseFrame *frame=oldScene?_oldNoiseFrames[key]:_noiseFrames[key];
  NSString *noiseName=selector==1?@"noise0.mzp":@"noise1.mzp";WOHMetalImage *noiseImg=[self image:noiseName language:S(scene,@"language")];BOOL skipNoise=NO;
  if(!noiseImg){throw std::runtime_error("Missing native noise texture");}
  if(noiseImg.fallback||noiseImg.texture.width!=W||noiseImg.texture.height!=H){skipNoise=YES;[self recordAssetWarning:noiseName reason:@"Native noise texture unavailable; effect omitted"];}else{
   if(!frame){frame=[WOHNoiseFrame new];frame.profile=int(profile);}
   if(frame.profile!=int(profile))throw std::runtime_error("Noise token profile changed");
   auto timeline=frame->timeline;NSDictionary *frozen=frame.layer;
   if(!oldScene||!frozen){if(timeline.sample(int(selector),int(period),uint64_t(clock)))frozen=layer;}
   if(!frozen)throw std::runtime_error("Missing frozen noise layer");
   NSString *frozenName=S(frozen,@"image");WOHMetalImage *frozenImage=[self image:frozenName language:S(scene,@"language")];if(!frozenImage){throw std::runtime_error("Missing frozen noise image");}
   if(frozenImage.fallback){skipNoise=YES;[self recordAssetWarning:frozenName reason:@"Frozen noise source unavailable; effect omitted"];}else{
    source=frozenImage.texture;lookup=noiseImg.texture;
    effectQuad=woh_ios::quad(N(frozen,@"x",0)+N(frozen,@"pixelOffsetX",0),N(frozen,@"y",0)+N(frozen,@"pixelOffsetY",0),N(frozen,@"w",W),N(frozen,@"h",H),N(frozen,@"rotation",0),N(frozen,@"pivotX",.5),N(frozen,@"pivotY",.5),0,0,1,1,(int)N(frozen,@"matrixMode",0),N(frozen,@"intrinsicWidth",1),N(frozen,@"intrinsicHeight",1));
    raw=MetalParams{};raw.kind=profile==85?11:profile==78?6:profile==82?7:5;raw.progress=timeline.orientation;raw.premultiplied=frozenImage.premultiplied;
    raw.bounds[0]=.5f/source.width;raw.bounds[1]=.5f/source.height;raw.bounds[2]=1-.5f/source.width;raw.bounds[3]=1-.5f/source.height;
    frame->timeline=timeline;frame.layer=frozen;if(oldScene)_oldNoiseFrames[key]=frame;else _noiseFrames[key]=frame;
   }
  }
  if(skipNoise){source=image;lookup=palette;effectQuad=quad;raw=p;raw.opacity=1;raw.blend=0;raw.flag=0;raw.kind=4;raw.pad=0;raw.bounds[0]=.5f/source.width;raw.bounds[1]=.5f/source.height;raw.bounds[2]=1-.5f/source.width;raw.bounds[3]=1-.5f/source.height;}
 }
 [*encoder endEncoding];*encoder=nil;id<MTLRenderCommandEncoder> pre=[self effectEncoder:cmd];if(!pre){Note(issue,@"Cannot allocate local effect encoder");return NO;}
 if(meshBuffer){[pre setVertexBuffer:meshBuffer offset:0 atIndex:0];[pre setFragmentBytes:&raw length:sizeof(raw) atIndex:0];[pre setFragmentTexture:source atIndex:0];[pre setFragmentTexture:_destination atIndex:1];[pre setFragmentTexture:lookup atIndex:2];[pre setFragmentTexture:_white atIndex:3];[pre drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:vertices.size()];}
 else [self encodeQuad:effectQuad params:raw image:source palette:lookup encoder:pre];
 [pre endEncoding];
 if(raw.kind==11){
  // Copy mask to destination; the full-screen pass must include pixels outside the source quad.
  if(![self copyTexture:_effect to:_destination command:cmd]){Note(issue,@"Cannot copy noise85 mask");return NO;}
  id<MTLRenderCommandEncoder> pass=[self effectEncoder:cmd];if(!pass){Note(issue,@"Cannot allocate noise85 pass");return NO;}
  MetalParams n;n.kind=12;n.progress=raw.progress;auto full=woh_ios::quad(0,0,W,H,0,.5,.5,0,0,1,1);[self encodeQuad:full params:n image:lookup palette:_white encoder:pass];[pass endEncoding];
 }
 *encoder=[self encoder:cmd target:target clear:NO];if(!*encoder){Note(issue,@"Cannot resume local effect pass");return NO;}
 int blend=p.blend,flag=p.flag;float opacity=p.opacity;p=MetalParams{};p.blend=raw.kind==11?28:blend;p.flag=flag;p.opacity=raw.kind==11?woh_ios::groupOpacity(opacity):opacity;p.finalFamily=raw.kind==11?85:0;p.bounds[0]=.5f/W;p.bounds[1]=.5f/H;p.bounds[2]=1-.5f/W;p.bounds[3]=1-.5f/H;return YES;
}
- (id<MTLTexture>)windowAtlas:(int)side inverse:(BOOL)inverse {
 NSString *key=[NSString stringWithFormat:@"$window-%@-%03d",inverse?@"inv":@"normal",side];WOHMetalImage *cached=[_cache objectForKey:key];if(cached)return cached.texture;
 NSURL *url=[_root URLByAppendingPathComponent:[NSString stringWithFormat:@"meta/window-atlas-%@-%03d.png",inverse?@"inv":@"normal",side]];UIImage *png=[UIImage imageWithContentsOfFile:url.path];WOHMetalImage *img=[self imageFromCG:png.CGImage];if(!img||img.texture.width!=side||img.texture.height!=side)throw std::runtime_error("Missing/invalid native window atlas");[_cache setObject:img forKey:key cost:side*side*4];return img.texture;
}
- (GroupDraw)groupChild:(NSDictionary *)l scene:(NSDictionary *)s spec:(const woh_ios::WindowSpec &)spec {
 GroupDraw child;auto &p=child.p;p.blend=WindowInt(l,@"blend");p.flag=WindowInt(l,@"blendFlag");p.colorMode=WindowInt(l,@"colorMode");p.brightness=WindowInt(l,@"brightness");p.contrast=WindowInt(l,@"colorValue");p.rgb=(int)N(l,@"rgb",0)&0xffffff;p.kind=9;
 if(!woh_ios::supportedWindowChild(p.blend,p.flag)||p.colorMode<0||p.colorMode>82||p.brightness<-255||p.brightness>255||p.contrast<-127||p.contrast>127)throw std::runtime_error("Unsupported window child material");
 p.opacity=l[@"groupOpacityByte"]?std::clamp(WindowInt(l,@"groupOpacityByte"),0,255)/255.f:woh_ios::groupOpacity(N(l,@"alpha",1));WindowParams(p,spec);
 NSString *name=S(l,@"image");uint32_t tint=RGB(l[name.length?@"tint":@"color"],0xffffff);p.tint[0]=((tint>>16)&255)/255.f;p.tint[1]=((tint>>8)&255)/255.f;p.tint[2]=(tint&255)/255.f;
 WOHMetalImage *img=name.length?[self image:name language:S(s,@"language")]:nil;if(name.length&&!img){NSString *message=[NSString stringWithFormat:@"Missing native child image: %@",name];throw std::runtime_error(message.UTF8String);}if(img.fallback){p.opacity=0;child.image=_white;child.palette=_white;child.q=woh_ios::quad(0,0,1,1,0,.5,.5,0,0,1,1);return child;}child.image=img?img.texture:_white;child.sourceWidth=img.sourceWidth?:img.texture.width;child.sourceHeight=img.sourceHeight?:img.texture.height;p.premultiplied=img.premultiplied;child.palette=[self palette:p.colorMode];if(!child.palette)throw std::runtime_error("Missing native child palette");
 float tw=child.image.width,th=child.image.height,u0=0,v0=0,u1=1,v1=1;NSArray *crop=A(l[@"source"]);
 if(crop.count){if(crop.count!=4)throw std::runtime_error("Invalid child crop");for(id v in crop)if(![v isKindOfClass:NSNumber.class]||!std::isfinite([v doubleValue]))throw std::runtime_error("Invalid child crop");double x0=SourceStart([crop[0] doubleValue],img,YES),y0=SourceStart([crop[1] doubleValue],img,NO),x1=SourceEnd([crop[0] doubleValue]+[crop[2] doubleValue],img,YES),y1=SourceEnd([crop[1] doubleValue]+[crop[3] doubleValue],img,NO);u0=x0/tw;v0=y0/th;u1=x1/tw;v1=y1/th;}
 if(std::min(u0,u1)<-.00001||std::min(v0,v1)<-.00001||std::max(u0,u1)>1.00001||std::max(v0,v1)>1.00001||u0==u1||v0==v1)throw std::runtime_error("Child crop out of bounds");
 p.bounds[0]=std::min(u0,u1)+.5f/tw;p.bounds[1]=std::min(v0,v1)+.5f/th;p.bounds[2]=std::max(u0,u1)-.5f/tw;p.bounds[3]=std::max(v0,v1)-.5f/th;
 child.q=woh_ios::quad(N(l,@"x",0)+N(l,@"pixelOffsetX",0),N(l,@"y",0)+N(l,@"pixelOffsetY",0),N(l,@"w",W),N(l,@"h",H),N(l,@"rotation",0),N(l,@"pivotX",.5),N(l,@"pivotY",.5),u0,v0,u1,v1,(int)N(l,@"matrixMode",0),N(l,@"intrinsicWidth",1),N(l,@"intrinsicHeight",1));return child;
}
// Native109/q0 straight RGBA mesh prepass. Validate and allocate before ending
// the active scene encoder; never acknowledge an unsupported window combination.
- (id<MTLBuffer>)windowWaveBuffer:(NSDictionary *)layer image:(id<MTLTexture>)image sourceWidth:(NSUInteger)sourceWidth sourceHeight:(NSUInteger)sourceHeight quad:(const woh_ios::Quad&)quad count:(NSUInteger *)count {
 NSDictionary *wave=D(layer[@"wave"]);double elapsed=N(wave,@"elapsedMs",-1),preset=N(wave,@"preset",-1);
 if(!wave||D(layer[@"alphaRule"])||D(layer[@"noise"])||A(layer[@"source"]).count||[S(layer,@"kind") isEqual:@"ui"]||!S(layer,@"image").length||elapsed<0||elapsed>4294967295.||floor(elapsed)!=elapsed||preset<2||preset>48||floor(preset)!=preset)throw std::runtime_error("Invalid window wave source");
 woh_ios::local_wave::Spec spec(int(preset),float(N(wave,@"strength",-1)),uint32_t(elapsed));auto vertices=woh_ios::local_wave::mesh(int(sourceWidth?:image.width),int(sourceHeight?:image.height),spec,quad);*count=vertices.size();id<MTLBuffer> buffer=[self.device newBufferWithBytes:vertices.data() length:vertices.size()*sizeof(woh_ios::Vertex) options:MTLResourceStorageModeShared];if(!buffer)throw std::runtime_error("Cannot allocate window wave mesh");return buffer;
}
- (void)encodeWindowWave:(id<MTLBuffer>)buffer count:(NSUInteger)count params:(const MetalParams&)p image:(id<MTLTexture>)image palette:(id<MTLTexture>)palette encoder:(id<MTLRenderCommandEncoder>)enc {
 MetalParams raw=p;raw.kind=4;raw.opacity=1;raw.blend=0;raw.flag=0;raw.pad=0;[enc setVertexBuffer:buffer offset:0 atIndex:0];[enc setFragmentBytes:&raw length:sizeof(raw) atIndex:0];[enc setFragmentTexture:image atIndex:0];[enc setFragmentTexture:_destination atIndex:1];[enc setFragmentTexture:palette?:_white atIndex:2];[enc setFragmentTexture:_white atIndex:3];[enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:count];
}
- (BOOL)prepareWindow:(NSDictionary *)layer scene:(NSDictionary *)scene image:(id<MTLTexture>)image sourceWidth:(NSUInteger)sourceWidth sourceHeight:(NSUInteger)sourceHeight palette:(id<MTLTexture>)palette quad:(const woh_ios::Quad&)quad params:(MetalParams&)p command:(id<MTLCommandBuffer>)cmd target:(id<MTLTexture>)target encoder:(id<MTLRenderCommandEncoder> __strong *)encoder result:(id<MTLTexture> __strong *)result issue:(NSString **)issue {
 NSDictionary *w=D(layer[@"window"]);woh_ios::WindowSpec spec(WindowInt(w,@"x"),WindowInt(w,@"y"),WindowInt(w,@"width"),WindowInt(w,@"height"),WindowInt(w,@"softEdge"),WindowInt(w,@"colorMode"));
 BOOL ownWave=D(layer[@"wave"])!=nil;NSUInteger ownCount=0;id<MTLBuffer> ownBuffer=nil;
 if(D(layer[@"noise"])||D(layer[@"alphaRule"])||p.blend==18||N(layer,@"decimalMode",0))throw std::runtime_error("Unsupported own-window noise/alpha-rule/blend18");
 if(ownWave){BOOL hasChildren=NO;for(id obj in A(scene[@"layers"]))if(N(D(obj),@"parent",-1)==N(layer,@"id",-2)){hasChildren=YES;break;}if(!woh_ios::ownWindowWave(WindowInt(D(layer[@"wave"]),@"preset"),p.blend,p.flag,hasChildren)||N(layer,@"finalCallback28",0))throw std::runtime_error("Unreviewed own-window wave");ownBuffer=[self windowWaveBuffer:layer image:image sourceWidth:sourceWidth sourceHeight:sourceHeight quad:quad count:&ownCount];}
 int family=WindowInt(layer,@"finalCallback28");if(family!=0&&(family!=120||![S(layer,@"image") isEqual:@"img2376.mzp"]||p.flag||p.colorMode||p.brightness||p.contrast||p.rgb||A(layer[@"source"]).count))throw std::runtime_error("Unreviewed window final28 material");
 id<MTLTexture> normal=spec.hasEdges()?[self windowAtlas:spec.atlas inverse:NO]:_white,inverse=spec.hasEdges()&&spec.color()?[self windowAtlas:spec.atlas inverse:YES]:_white;
 std::vector<GroupDraw> children;for(id obj in A(scene[@"layers"])){NSDictionary *l=D(obj);if(N(l,@"parent",-1)!=N(layer,@"id",-2))continue;
  if(l==layer||D(l[@"window"])||D(l[@"noise"])||D(l[@"alphaRule"])||N(l,@"decimalMode",0)||N(l,@"finalCallback28",0)||family)throw std::runtime_error("Unsupported nested/effect/final28 child");
  for(id nested in A(scene[@"layers"]))if(N(D(nested),@"parent",-1)==N(l,@"id",-2))throw std::runtime_error("Unsupported nested window group");
  if(N(l,@"blend",0)==7&&(A(l[@"source"]).count||A(layer[@"source"]).count))throw std::runtime_error("Unsupported cropped child7");
  if(N(l,@"alpha",1)<=0)continue;auto child=[self groupChild:l scene:scene spec:spec];if(D(l[@"wave"])&&child.p.opacity>0){auto &c=child.p;if(!woh_ios::childWindowWave(WindowInt(D(l[@"wave"]),@"preset"),c.blend,c.flag,c.colorMode,c.rgb,c.brightness,c.contrast,spec,p.blend,p.flag,p.colorMode,p.rgb,ownWave))throw std::runtime_error("Unreviewed child window wave");child.waveBuffer=[self windowWaveBuffer:l image:child.image sourceWidth:child.sourceWidth sourceHeight:child.sourceHeight quad:child.q count:&child.waveCount];}if(child.p.opacity>0)children.push_back(std::move(child));
 }
 NSArray *windowKey=nil;BOOL windowAdmit=NO;
 // All existing validation and child source lookups ran above. Never cache
 // wave/noise/mask-rule prepasses or fallback images. Only root alpha and
 // advisory preload may be ignored; child alpha and geometry remain exact.
 if(![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableStaticBackground"]&&LayeredBackgroundEnabled()&&[S(scene,@"scene") isEqual:@"play"]&&!ownWave&&!_failedImages.count&&!*issue){
  NSMutableArray *members=[NSMutableArray array];BOOL safe=YES;NSMutableDictionary *root=[layer mutableCopy];[root removeObjectForKey:@"alpha"];[root removeObjectForKey:@"preload"];[members addObject:[root copy]];
  for(NSDictionary *l in A(scene[@"layers"]))if(N(l,@"parent",-1)==N(layer,@"id",-2)){if(D(l[@"wave"])||D(l[@"noise"])||D(l[@"alphaRule"]))safe=NO;NSMutableDictionary *child=[l mutableCopy];[child removeObjectForKey:@"preload"];[members addObject:[child copy]];}
  if(safe){windowKey=@[S(scene,@"runtimeEpoch"),S(scene,@"language"),@(target.width),@(target.height),[members copy]];id<MTLTexture> hit=_windowTextures[windowKey];if(hit){[_windowOrder removeObject:windowKey];[_windowOrder addObject:windowKey];++_windowHits;*result=hit;int blend=p.blend,flag=p.flag;float opacity=p.opacity;p=MetalParams{};p.blend=family==120?28:blend;p.flag=flag;p.opacity=family==120?woh_ios::groupOpacity(opacity):opacity;p.finalFamily=family;p.bounds[0]=.5f/W;p.bounds[1]=.5f/H;p.bounds[2]=1-.5f/W;p.bounds[3]=1-.5f/H;return YES;}
   if(!_windowCandidates)_windowCandidates=[NSMutableSet set];windowAdmit=[_windowCandidates containsObject:windowKey];if(_windowCandidates.count>=16)[_windowCandidates removeAllObjects];[_windowCandidates addObject:windowKey];}
 }
 if(!_group)_group=[self frameTexture];if(!_group)throw std::runtime_error("Cannot allocate window canvas");
 MetalParams base=p;base.kind=8;base.opacity=1;base.blend=0;base.flag=0;
 [*encoder endEncoding];*encoder=nil;
 id<MTLRenderCommandEncoder> raw=[self rawEncoder:cmd target:_group clear:YES];if(!raw){Note(issue,@"Cannot create window base pass");return NO;}if(ownBuffer)[self encodeWindowWave:ownBuffer count:ownCount params:base image:image palette:palette encoder:raw];else [self encodeQuad:quad params:base image:image palette:palette encoder:raw];[raw endEncoding];
 for(auto &child:children){
  if(child.waveBuffer){raw=[self effectEncoder:cmd];if(!raw){Note(issue,@"Cannot create child wave pass");return NO;}[self encodeWindowWave:child.waveBuffer count:child.waveCount params:child.p image:child.image palette:child.palette encoder:raw];[raw endEncoding];auto &c=child.p;c.colorMode=c.brightness=c.contrast=c.rgb=c.premultiplied=0;for(float &v:c.tint)v=1;c.bounds[0]=.5f/W;c.bounds[1]=.5f/H;c.bounds[2]=1-.5f/W;c.bounds[3]=1-.5f/H;child.q=woh_ios::quad(0,0,W,H,0,.5,.5,0,0,1,1);child.image=_effect;child.palette=_white;}
  if(![self copyTexture:_group to:_destination command:cmd]){Note(issue,@"Cannot copy window child destination");return NO;}raw=[self rawEncoder:cmd target:_group clear:NO];if(!raw){Note(issue,@"Cannot create window child pass");return NO;}[self encodeQuad:child.q params:child.p image:child.image palette:child.palette atlas:normal encoder:raw];[raw endEncoding];}
 auto full=woh_ios::quad(0,0,W,H,0,.5,.5,0,0,1,1);MetalParams mask;mask.kind=10;WindowParams(mask,spec);raw=[self effectEncoder:cmd];if(!raw){Note(issue,@"Cannot create window mask pass");return NO;}[self encodeQuad:full params:mask image:_group palette:_white atlas:normal encoder:raw];[raw endEncoding];
 if(spec.hasEdges()&&spec.color()){mask.kind=13;raw=[self rawEncoder:cmd target:_group clear:YES];if(!raw){Note(issue,@"Cannot create window color edge pass");return NO;}[self encodeQuad:full params:mask image:_effect palette:_white atlas:normal encoder:raw];[raw endEncoding];WindowParams(mask,spec,true);raw=[self effectEncoder:cmd];if(!raw){Note(issue,@"Cannot create inverse window edge pass");return NO;}[self encodeQuad:full params:mask image:_group palette:_white atlas:inverse encoder:raw];[raw endEncoding];}
 *result=_effect;
 if(windowAdmit&&!_failedImages.count&&!*issue&&os_proc_available_memory()>=256ull*1024*1024){id<MTLTexture> fresh=[self frameTextureWidth:target.width height:target.height];if(fresh&&[self copyBackgroundTexture:_effect to:fresh command:cmd])[self storeWindow:fresh key:windowKey];}
 *encoder=[self encoder:cmd target:target clear:NO];if(!*encoder){Note(issue,@"Cannot resume window scene pass");return NO;}
 int blend=p.blend,flag=p.flag;float opacity=p.opacity;p=MetalParams{};p.blend=family==120?28:blend;p.flag=flag;p.opacity=family==120?woh_ios::groupOpacity(opacity):opacity;p.finalFamily=family;p.bounds[0]=.5f/W;p.bounds[1]=.5f/H;p.bounds[2]=1-.5f/W;p.bounds[3]=1-.5f/H;return YES;
}
// Insert the global raster at the native priority boundary. The unwarped
// base remains underneath, matching Android's transparent mesh edge behavior.
- (BOOL)drawScreenWave:(NSDictionary *)wave command:(id<MTLCommandBuffer>)cmd target:(id<MTLTexture>)target encoder:(id<MTLRenderCommandEncoder> __strong *)encoder issue:(NSString **)issue {
 int preset=(int)N(wave,@"preset",0);double phase=N(wave,@"elapsedMs",-1),strength=N(wave,@"strength",-1);
 if(!S(wave,@"id").length||(preset!=1&&preset!=9)||phase<0||phase>4294967295.||floor(phase)!=phase||strength<0||strength>1||N(wave,@"captureMaxPriority",0)!=22559||N(wave,@"priority",0)!=22560){Note(issue,@"Invalid global screen raster state");return NO;}
 [*encoder endEncoding];*encoder=nil;
 id<MTLBlitCommandEncoder> blit=[cmd blitCommandEncoder];if(!blit){Note(issue,@"Cannot create raster copy");return NO;}
 [blit copyFromTexture:target sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(0,0,0) sourceSize:MTLSizeMake(target.width,target.height,1) toTexture:_destination destinationSlice:0 destinationLevel:0 destinationOrigin:MTLOriginMake(0,0,0)];[blit endEncoding];
 *encoder=[self encoder:cmd target:target clear:NO];if(!*encoder){Note(issue,@"Cannot resume raster pass");return NO;}
 MetalParams p;p.kind=3;p.blend=preset;p.progress=(int32_t)(uint32_t)phase;p.opacity=(float)strength;
 auto q=woh_ios::quad(0,0,W,H,0,.5,.5,0,0,1,1);[self encodeQuad:q params:p image:_destination palette:_white encoder:*encoder];return YES;
}
- (BOOL)drawParticles:(NSArray<NSDictionary *> *)sprites cursor:(NSUInteger *)cursor before:(double)before language:(NSString *)language encoder:(id<MTLRenderCommandEncoder>)enc issue:(NSString **)issue {
 if(*cursor>=sprites.count||N(sprites[*cursor],@"priority",DBL_MAX)>=before)return YES;
 const double started=CACurrentMediaTime();
 const BOOL batchEnabled=_particlePSO&&![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableParticleBatch"];
 std::array<ParticleInstance,particleBatchLimit> batch{};size_t count=0;id<MTLTexture> texture=nil;
 auto flush=[&](){if(!count)return;[enc setRenderPipelineState:_particlePSO];[enc setVertexBytes:batch.data() length:count*sizeof(ParticleInstance) atIndex:0];[enc setFragmentTexture:texture atIndex:0];[enc drawPrimitives:MTLPrimitiveTypeTriangleStrip vertexStart:0 vertexCount:4 instanceCount:count];[enc setRenderPipelineState:_scenePSO];++_particleDrawCalls;_particleBatchedSprites+=count;count=0;};
 while(*cursor<sprites.count){NSDictionary *sprite=sprites[*cursor];double priority=N(sprite,@"priority",DBL_MAX);if(priority>=before)break;++*cursor;
  try {
   if(priority!=22576&&priority!=22577)throw std::runtime_error("Unreviewed particle priority");
   int opacity=(int)N(sprite,@"opacity8",0);if(opacity<=0)continue;if(opacity>255)throw std::runtime_error("Particle opacity outside byte range");
   WOHMetalImage *img=[self image:S(sprite,@"resource") language:language];if(!img){NSString *resource=S(sprite,@"resource");NSString *message=[NSString stringWithFormat:@"Missing particle texture: %@",resource];throw std::runtime_error(message.UTF8String);}if(img.fallback)continue;
   NSArray *src=A(sprite[@"sourceRect"]),*points=A(sprite[@"quad"]);if(src.count!=4||points.count!=8)throw std::runtime_error("Invalid particle geometry");
   std::array<int,4> source{};std::array<float,8> xy{};
   for(int i=0;i<4;++i){id v=src[(NSUInteger)i];if(![v isKindOfClass:NSNumber.class]||floor([v doubleValue])!=[v doubleValue]||[v doubleValue]<INT32_MIN||[v doubleValue]>INT32_MAX)throw std::runtime_error("Invalid particle source rectangle");source[(size_t)i]=(int)[v intValue];}
   for(int i=0;i<8;++i){id v=points[(NSUInteger)i];if(![v isKindOfClass:NSNumber.class]||!std::isfinite([v doubleValue]))throw std::runtime_error("Invalid particle quad");xy[(size_t)i]=(float)[v doubleValue];}
   {int x0=(int)SourceStart(source[0],img,YES),y0=(int)SourceStart(source[1],img,NO),x1=(int)SourceEnd(source[0]+source[2],img,YES),y1=(int)SourceEnd(source[1]+source[3],img,NO);source={x0,y0,x1-x0,y1-y0};}
   auto q=woh_ios::particleQuad(xy,source,(float)img.texture.width,(float)img.texture.height);MetalParams p;p.opacity=opacity/255.f;p.premultiplied=img.premultiplied;
   p.bounds[0]=(float)source[0]/img.texture.width+.5f/img.texture.width;p.bounds[1]=(float)source[1]/img.texture.height+.5f/img.texture.height;
   p.bounds[2]=(float)(source[0]+source[2])/img.texture.width-.5f/img.texture.width;p.bounds[3]=(float)(source[1]+source[3])/img.texture.height-.5f/img.texture.height;
   ++_particleSpritesDrawn;
   if(batchEnabled){if(texture!=img.texture||count==batch.size())flush();texture=img.texture;auto &item=batch[count++];item.quad=q;std::memcpy(item.bounds,p.bounds,sizeof(item.bounds));item.opacity=p.opacity;item.premultiplied=(float)p.premultiplied;}
   else{[self encodeQuad:q params:p image:img.texture palette:_white encoder:enc];++_particleDrawCalls;}
  }catch(const std::exception &e){flush();_particleEncode.add(CACurrentMediaTime()-started);Note(issue,[NSString stringWithUTF8String:e.what()]?:@"Particle render failed");return NO;}
 }
 flush();_particleEncode.add(CACurrentMediaTime()-started);return YES;
}
- (NSString *)backgroundBlockReason:(NSDictionary *)s oldScene:(BOOL)oldScene target:(id<MTLTexture>)target {
 if([NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableStaticBackground"])return @"disabled";
 if(oldScene||target!=_current)return @"old or non-current target";
 if(![S(s,@"scene") isEqual:@"play"])return @"non-play scene";
 NSDictionary *tr=D(s[@"transition"]);
 if(!woh_ios::animation_render::staticTransition(![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableTransitionBackgroundReuse"],tr!=nil,(int)N(tr,@"mode",-1)))return @"transition";
 if(D(s[@"movie"]))return @"movie";
 if(!ParticleSuffixSafe(s))return @"particle interleaved or pending";
 if(D(s[@"screenWave"]))return @"screen wave";
 // Quiet no-text play frames are deterministic too; keep the same effect exclusions.
 if(_failedImages.count)return @"failed image";
 for(id raw in A(s[@"layers"])){NSDictionary *l=D(raw);
  if(!woh_ios::render_reuse::layerBlocks(l!=nil,D(l[@"window"])!=nil,N(l,@"parent",-1)>=0,D(l[@"wave"])!=nil,D(l[@"noise"])!=nil,D(l[@"alphaRule"])!=nil,N(l,@"decimalMode",0)!=0,N(l,@"finalCallback28",0)!=0,true))continue;
  if(!l)return @"invalid layer";if(D(l[@"wave"]))return @"layer wave";if(D(l[@"noise"]))return @"layer noise";if(D(l[@"alphaRule"]))return @"alpha rule";if(N(l,@"decimalMode",0)!=0)return @"decimal mode";return @"special callback";
 }
 return nil;
}
- (NSArray *)staticBackgroundKey:(NSDictionary *)s oldScene:(BOOL)oldScene target:(id<MTLTexture>)target {
 if([self backgroundBlockReason:s oldScene:oldScene target:target])return nil;
 // All layer fields, including window geometry and child relationships,
 // must remain equal. Only the layer pass is cached; suffix particles are redrawn.
 // preload is an advisory VM hint only, not an input to drawScene.
 NSMutableArray *layers=[NSMutableArray array];BOOL grouped=NO;for(NSDictionary *l in A(s[@"layers"]))if(D(l[@"window"])||N(l,@"parent",-1)>=0){grouped=YES;break;}
 for(NSDictionary *layer in A(s[@"layers"])){
  // drawScene skips these simple invisible roots before texture lookup. Keep
  // every member of a window group, and all special materials, in the key.
  if(!grouped&&N(layer,@"alpha",1)<=.0001&&!D(layer[@"alphaRule"])&&!D(layer[@"wave"])&&!D(layer[@"noise"]))continue;
  NSMutableDictionary *visual=[layer mutableCopy];[visual removeObjectForKey:@"preload"];[layers addObject:[visual copy]];
 }
 return @[S(s,@"runtimeEpoch"),S(s,@"language"),[layers copy],@(target.width),@(target.height),@(_fastLinearSampling),@(![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableFixedSceneBlend"]),@(_tileBlendPSO!=nil&&![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableTileSceneBlend"]),@(_tileManualPSOs.count),@(_tileLinearPSOs.count),@(_materialEnabled),@(_tileConstantPSOs.count),@(_materialPSO!=nil),@(_multiply21PSO!=nil),@(_multiply21ManualPSO!=nil),@(_grayEnabled),@(_grayManualPSOs.count),@(_grayLinearPSOs.count),@(_grayMaterialPSO!=nil)];
}
- (void)clearMaterialCache {[_materialTextures removeAllObjects];[_materialOrder removeAllObjects];[_materialCandidates removeAllObjects];[_materialIdentities removeAllObjects];[_materialRetryAfter removeAllObjects];[_materialRetryOrder removeAllObjects];_materialBytes=0;}
- (void)clearStaticBackgrounds {[self clearMaterialCache];[_backgroundTextures removeAllObjects];[_backgroundOrder removeAllObjects];_backgroundBytes=0;_backgroundLastCandidate=nil;[_backgroundRecentCandidates removeAllObjects];[_prefixTextures removeAllObjects];[_prefixOrder removeAllObjects];_prefixPreviousContext=nil;_prefixPreviousUnits=nil;[_windowTextures removeAllObjects];[_windowOrder removeAllObjects];[_windowCandidates removeAllObjects];}
// Source textures are immutable. Weak pointer identities avoid retaining source
// allocations. Monotonic tokens prevent false hits after address reuse.
- (NSNumber *)materialIdentity:(id<MTLTexture>)texture {
 if(!_materialIdentities)_materialIdentities=[NSMapTable mapTableWithKeyOptions:(NSPointerFunctionsWeakMemory|NSPointerFunctionsObjectPointerPersonality) valueOptions:NSPointerFunctionsStrongMemory];
 NSNumber *token=[_materialIdentities objectForKey:texture];
 if(!token){token=@(++_materialNextIdentity);[_materialIdentities setObject:token forKey:texture];}
 return token;
}
- (void)deferMaterialKey:(NSArray *)key {
 using namespace woh_ios::material_cache;
 if(!_materialRetryAfter){_materialRetryAfter=[NSMutableDictionary dictionary];_materialRetryOrder=[NSMutableArray array];}
 [_materialRetryOrder removeObject:key];
 while(_materialRetryOrder.count>=maxCooldowns){NSArray *first=_materialRetryOrder.firstObject;[_materialRetryAfter removeObjectForKey:first];[_materialRetryOrder removeObjectAtIndex:0];}
 _materialRetryAfter[key]=@(_materialFrameSerial+retryFrames);[_materialRetryOrder addObject:key];
}
static uint64_t MaterialOutputCost(id<MTLTexture> t,BOOL gray){return woh_ios::material_cache::outputCost(t.width,t.height,gray,t.allocatedSize);}
- (id<MTLTexture>)preparedTileMaterial:(id<MTLTexture>)source palette:(id<MTLTexture>)palette params:(const MetalParams&)p gray:(BOOL)gray command:(id<MTLCommandBuffer>)cmd target:(id<MTLTexture>)target encoder:(id<MTLRenderCommandEncoder> __strong *)encoder {
 using namespace woh_ios::material_cache;
 id<MTLComputePipelineState> pso=gray?_grayMaterialPSO:_materialPSO;
 if(!_materialEnabled||!pso){CountRenderReason(_materialAdmission,@"disabled or missing PSO");return nil;}
 if(!source||!palette||source.pixelFormat!=MTLPixelFormatRGBA8Unorm||p.colorMode==1||!(p.colorMode||p.brightness||p.contrast)){CountRenderReason(_materialAdmission,@"unsupported input");return nil;}
 uint64_t cost=outputCost(source.width,source.height,gray),available=os_proc_available_memory();
 if(gray)_grayMaxSourcePixels=std::max(_grayMaxSourcePixels,uint64_t(source.width)*source.height);
 if(available<reserve){[self clearMaterialCache];CountRenderReason(_materialAdmission,@"memory pressure");return nil;}
 if(cost>budget){CountRenderReason(_materialAdmission,@"oversize output");return nil;}
 if(!_materialTextures){_materialTextures=[NSMutableDictionary dictionary];_materialOrder=[NSMutableArray array];_materialCandidates=[NSMutableArray array];}
 // Geometry, opacity and tint remain draw parameters. Gray ignores RGB/palette.
 NSArray *key=@[[self materialIdentity:source],(p.colorMode==2?@0:[self materialIdentity:palette]),@(p.colorMode),@(p.colorMode==2?0:p.rgb),@(p.brightness),@(p.contrast),@(p.premultiplied),@(gray)];
 id<MTLTexture> cached=_materialTextures[key];if(cached){++_materialHits;if(gray)++_grayHits;[_materialOrder removeObject:key];[_materialOrder addObject:key];return cached;}
 NSNumber *retry=_materialRetryAfter[key];
 if(retry&&_materialFrameSerial<retry.unsignedLongLongValue){CountRenderReason(_materialAdmission,@"eviction cooldown");return nil;}
 if(retry){[_materialRetryAfter removeObjectForKey:key];[_materialRetryOrder removeObject:key];}
 BOOL repeated=[_materialCandidates containsObject:key];
 if(repeated)[_materialCandidates removeObject:key];else CountRenderReason(_materialAdmission,@"first observation");
 while(_materialCandidates.count>=maxObservations){[_materialCandidates removeObjectAtIndex:0];CountRenderReason(_materialAdmission,@"candidate metadata evicted");}
 [_materialCandidates addObject:key];
 BOOL eager=![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableEagerGrayMaterial"];
 BOOL room=fits(_materialBytes,(unsigned)_materialOrder.count,cost);
 if(!canBuild(repeated,gray,eager,room,cost)){CountRenderReason(_materialAdmission,@"await repeat");return nil;}
 if(_materialBuildUsed){CountRenderReason(_materialAdmission,@"per frame build limit");return nil;}
 if(!hasHeadroom(available,cost)){CountRenderReason(_materialAdmission,@"projected memory pressure");return nil;}
 MTLTextureDescriptor *d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:(gray?MTLPixelFormatRG8Unorm:MTLPixelFormatRGBA8Unorm) width:source.width height:source.height mipmapped:NO];d.storageMode=MTLStorageModePrivate;d.usage=MTLTextureUsageShaderRead|MTLTextureUsageShaderWrite;
 id<MTLTexture> fresh=[self.device newTextureWithDescriptor:d];if(!fresh){[self deferMaterialKey:key];CountRenderReason(_materialAdmission,@"allocation failed");return nil;}
 // Recheck actual Metal allocation before encoding; eager builds never evict.
 cost=MaterialOutputCost(fresh,gray);room=fits(_materialBytes,(unsigned)_materialOrder.count,cost);
 if(cost>budget||!hasHeadroom(available,cost)){[self deferMaterialKey:key];CountRenderReason(_materialAdmission,@"actual allocation exceeds budget/headroom");return nil;}
 if(!canBuild(repeated,gray,eager,room,cost)){CountRenderReason(_materialAdmission,@"actual allocation awaits repeat");return nil;}
 [*encoder endEncoding];*encoder=nil;
 id<MTLComputeCommandEncoder> compute=[cmd computeCommandEncoder];
 if(compute){_materialBuildUsed=YES;[compute setComputePipelineState:pso];[compute setBytes:&p length:sizeof(p) atIndex:0];[compute setTexture:source atIndex:0];if(!gray)[compute setTexture:palette atIndex:2];[compute setTexture:fresh atIndex:3];
  NSUInteger x=std::max<NSUInteger>(1,pso.threadExecutionWidth),y=std::max<NSUInteger>(1,std::min<NSUInteger>(8,pso.maxTotalThreadsPerThreadgroup/x));
  [compute dispatchThreads:MTLSizeMake(source.width,source.height,1) threadsPerThreadgroup:MTLSizeMake(x,y,1)];[compute endEncoding];}
 *encoder=[self encoder:cmd target:target clear:NO];if(!compute||!*encoder){[self deferMaterialKey:key];CountRenderReason(_materialAdmission,@"encoder failed");return nil;}
 while(_materialOrder.count&&!fits(_materialBytes,(unsigned)_materialOrder.count,cost)){NSArray *victim=_materialOrder.firstObject;id<MTLTexture> t=_materialTextures[victim];_materialBytes-=(NSUInteger)MaterialOutputCost(t,[victim[7] boolValue]);[_materialTextures removeObjectForKey:victim];[_materialOrder removeObjectAtIndex:0];[self deferMaterialKey:victim];++_materialEvictions;}
 _materialTextures[key]=fresh;[_materialOrder addObject:key];[_materialCandidates removeObject:key];_materialBytes+=(NSUInteger)cost;++_materialStores;if(gray){++_grayStores;if(!repeated)++_grayEagerStores;}return fresh;
}
// Separate bounded LRU of immutable, exact RGBA8 prefix surfaces.
- (void)storePrefix:(id<MTLTexture>)texture key:(NSArray *)key {
 if(!texture||!key||os_proc_available_memory()<256ull*1024*1024)return;
 if(!_prefixTextures){_prefixTextures=[NSMutableDictionary dictionary];_prefixOrder=[NSMutableArray array];}
 if(_prefixTextures[key])return;NSUInteger cost=texture.width*texture.height*4,bytes=0;constexpr NSUInteger budget=16*1024*1024;
 if(cost>budget)return;for(id<MTLTexture> t in _prefixTextures.allValues)bytes+=t.width*t.height*4;
 while(_prefixOrder.count&&(_prefixOrder.count>=2||bytes+cost>budget)){NSArray *victim=_prefixOrder.firstObject;id<MTLTexture> t=_prefixTextures[victim];bytes-=t.width*t.height*4;[_prefixTextures removeObjectForKey:victim];[_prefixOrder removeObjectAtIndex:0];++_prefixEvictions;}
 _prefixTextures[key]=texture;[_prefixOrder addObject:key];++_prefixStores;
}
// Independent straight-RGBA window prepass cache. Alpha of the parent is
// applied only in the final scene composite, never in the cached prepass.
- (void)storeWindow:(id<MTLTexture>)texture key:(NSArray *)key {
 if(!texture||!key||os_proc_available_memory()<256ull*1024*1024)return;
 if(!_windowTextures){_windowTextures=[NSMutableDictionary dictionary];_windowOrder=[NSMutableArray array];}
 if(_windowTextures[key])return;NSUInteger cost=texture.width*texture.height*4,bytes=0;constexpr NSUInteger budget=16*1024*1024;
 if(cost>budget)return;for(id<MTLTexture> t in _windowTextures.allValues)bytes+=t.width*t.height*4;
 while(_windowOrder.count&&(_windowOrder.count>=2||bytes+cost>budget)){NSArray *victim=_windowOrder.firstObject;id<MTLTexture> t=_windowTextures[victim];bytes-=t.width*t.height*4;[_windowTextures removeObjectForKey:victim];[_windowOrder removeObjectAtIndex:0];++_windowEvictions;}
 _windowTextures[key]=texture;[_windowOrder addObject:key];++_windowStores;
}
// Root + all children in original order. Never split a window group or
// move a destination-dependent blend ahead of its preceding root draws.
- (NSArray *)prefixUnits:(NSDictionary *)s {
 NSArray *layers=A(s[@"layers"]);NSMutableDictionary *roots=[NSMutableDictionary dictionary],*children=[NSMutableDictionary dictionary];NSMutableSet *ids=[NSMutableSet set];
 for(id raw in layers){NSDictionary *l=D(raw);NSNumber *lid=l[@"id"],*parent=l[@"parent"];if(!l||![lid isKindOfClass:NSNumber.class]||![parent isKindOfClass:NSNumber.class]||[ids containsObject:lid])return nil;[ids addObject:lid];
  if(parent.doubleValue<0)roots[lid]=l;else{NSMutableArray *group=children[parent];if(!group){group=[NSMutableArray array];children[parent]=group;}[group addObject:l];}}
 for(NSNumber *parent in children)if(!D(D(roots[parent])[@"window"]))return nil;
 NSMutableArray *units=[NSMutableArray array];for(NSDictionary *l in layers){if(N(l,@"parent",-1)>=0)continue;
  NSMutableArray *members=[NSMutableArray arrayWithObject:l];[members addObjectsFromArray:children[l[@"id"]]?:@[]];NSMutableArray *visual=[NSMutableArray array];
  for(NSDictionary *member in members){NSMutableDictionary *m=[member mutableCopy];[m removeObjectForKey:@"preload"];[visual addObject:[m copy]];}[units addObject:[visual copy]];
 }return [units copy];
}
- (void)pinCachedLayers:(NSArray *)layers language:(NSString *)language {
 if(!_frameImages||!_sceneImages)return;for(NSDictionary *layer in layers){NSString *name=S(layer,@"image");if(!name.length)continue;if(!name.pathExtension.length)name=[name stringByAppendingString:@".mzp"];name=[self localized:name.lowercaseString language:language];WOHMetalImage *img=_sceneImages[name];if(img)_frameImages[name]=img;}
}
- (id<MTLTexture>)cachedBackground:(NSArray *)key {
 if(!key)return nil;return _backgroundTextures[key];
}
- (void)storeBackground:(id<MTLTexture>)texture key:(NSArray *)key {
 if(!texture||!key)return;
 constexpr NSUInteger budget=32*1024*1024;
 NSUInteger cost=texture.width*texture.height*4;
 if(cost>budget||os_proc_available_memory()<192ull*1024*1024)return;
 if(!_backgroundTextures){_backgroundTextures=[NSMutableDictionary dictionary];_backgroundOrder=[NSMutableArray array];}
 if(_backgroundTextures[key])return;
 while(_backgroundOrder.count&&(_backgroundOrder.count>=4||_backgroundBytes+cost>budget)){
  NSArray *first=_backgroundOrder.firstObject;id<MTLTexture> victim=_backgroundTextures[first];_backgroundBytes-=victim.width*victim.height*4;[_backgroundTextures removeObjectForKey:first];[_backgroundOrder removeObjectAtIndex:0];++_backgroundEvictions;
 }
 _backgroundTextures[key]=texture;[_backgroundOrder addObject:key];_backgroundBytes+=cost;++_backgroundStores;
}
- (BOOL)copyBackgroundTexture:(id<MTLTexture>)source to:(id<MTLTexture>)destination command:(id<MTLCommandBuffer>)cmd {
 if(!source||!destination||source.width!=destination.width||source.height!=destination.height)return NO;
 id<MTLBlitCommandEncoder> b=[cmd blitCommandEncoder];if(!b)return NO;
 [b copyFromTexture:source sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(0,0,0) sourceSize:MTLSizeMake(source.width,source.height,1) toTexture:destination destinationSlice:0 destinationLevel:0 destinationOrigin:MTLOriginMake(0,0,0)];[b endEncoding];return YES;
}
- (void)encodeOldTransition:(NSDictionary *)tr state:(NSDictionary *)state encoder:(id<MTLRenderCommandEncoder>)enc {
 MetalParams p;p.kind=1;p.opacity=std::clamp((float)N(tr,@"oldOpacity",1),0.f,1.f);id<MTLTexture> rule=_white;
  if(N(tr,@"maskId",0)>0){p.kind=2;p.progress=(int)N(tr,@"progress256",0);p.strength=(int)N(tr,@"strength",256);try{NSString *maskName=S(tr,@"mask");WOHMetalImage *img=[self image:maskName language:S(state,@"language")];if(!img){rule=nil;[self recordAssetWarning:maskName reason:@"Missing transition rule; transition rendered without mask"];}else if(img.fallback){rule=nil;}else if(!woh_ios::reviewedRuleDimensions(img.texture.width,img.texture.height)){rule=nil;[self recordAssetWarning:maskName reason:@"Invalid transition rule dimensions; transition rendered without mask"];}else{rule=img.texture;p.premultiplied=img.premultiplied;}}catch(const std::exception &e){rule=nil;[self recordAssetWarning:S(tr,@"mask") reason:[NSString stringWithUTF8String:e.what()]?:@"Rule decode failed"];}}
  if(rule){auto q=woh_ios::quad(0,0,W,H,0,.5,.5,0,0,1,1);[self encodeQuad:q params:p image:_old palette:rule encoder:enc];}
}
- (BOOL)drawScene:(NSDictionary *)s command:(id<MTLCommandBuffer>)cmd target:(id<MTLTexture>)target issue:(NSString **)issue particleAck:(NSString **)particleAck oldScene:(BOOL)oldScene compositeOld:(BOOL)compositeOld merged:(BOOL *)merged {
 NSArray *backgroundKey=[self staticBackgroundKey:s oldScene:oldScene target:target];
 if(backgroundKey)++_backgroundEligible;else CountRenderReason(_backgroundReasons,[self backgroundBlockReason:s oldScene:oldScene target:target]);
 id<MTLTexture> cached=[self cachedBackground:backgroundKey];
 BOOL inlineCopy=cached&&![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableInlineBackground"];
 BOOL reused=cached&&(inlineCopy||[self copyBackgroundTexture:cached to:target command:cmd]);
 if(backgroundKey&&!reused){++_backgroundMisses;
  if(_backgroundLastCandidate&& ![_backgroundLastCandidate isEqual:backgroundKey]){
   NSArray *previous=_backgroundLastCandidate[2],*now=backgroundKey[2];
   if(previous.count!=now.count)CountRenderReason(_backgroundChanges,@"visible layer count");
   else for(NSUInteger i=0;i<now.count;++i){NSDictionary *a=previous[i],*b=now[i];if([a isEqual:b])continue;if(![a[@"id"] isEqual:b[@"id"]]){CountRenderReason(_backgroundChanges,@"layer order/id");continue;}for(NSString *k in b)if(![a[k] isEqual:b[k]])CountRenderReason(_backgroundChanges,k);for(NSString *k in a)if(!b[k])CountRenderReason(_backgroundChanges,k);}
  }
 }
 // Avoid allocating/copying a new full surface for every changing fade frame.
 BOOL admit=backgroundKey&&([_backgroundLastCandidate isEqual:backgroundKey]||[S(s,@"waiting") isEqual:@"transitionReady"]);
 // A second observation need not be consecutive. Keep only eight exact
 // snapshot keys, no textures; never admit a one-off animation frame.
 if(!oldScene&&backgroundKey&&!reused&&![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableRecurrentBackgroundAdmission"]){
  if(!_backgroundRecentCandidates)_backgroundRecentCandidates=[NSMutableArray array];
  BOOL seen=[_backgroundRecentCandidates containsObject:backgroundKey];
  if(seen&&!admit){admit=YES;++_recurrentBackgroundAdmissions;}
  [_backgroundRecentCandidates removeObject:backgroundKey];
  if(!admit){while(_backgroundRecentCandidates.count>=8)[_backgroundRecentCandidates removeObjectAtIndex:0];[_backgroundRecentCandidates addObject:backgroundKey];}
 }
 if(!oldScene)_backgroundLastCandidate=backgroundKey;
 if(reused){[_backgroundOrder removeObject:backgroundKey];[_backgroundOrder addObject:backgroundKey];}
 NSUInteger prefixSkip=0,prefixSave=0;NSArray *prefixSaveKey=nil;id<MTLTexture> prefixTexture=nil;
 if(!oldScene){
  BOOL allow=backgroundKey&&!ParticleBlocksReuse(s[@"particles"])&&LayeredBackgroundEnabled();
  NSArray *units=allow?[self prefixUnits:s]:nil;NSMutableArray *context=units?[backgroundKey mutableCopy]:nil;if(context)[context removeObjectAtIndex:2];
  if(units.count>1&&!reused){
   for(NSArray *key in _prefixOrder){NSArray *part=key[1];if(![key[0] isEqual:context]||part.count>=units.count||part.count<=prefixSkip)continue;
    if([part isEqual:[units subarrayWithRange:NSMakeRange(0,part.count)]]){prefixSkip=part.count;prefixTexture=_prefixTextures[key];}}
   if(prefixTexture){NSArray *hit=@[context,[units subarrayWithRange:NSMakeRange(0,prefixSkip)]];[_prefixOrder removeObject:hit];[_prefixOrder addObject:hit];}
   if(!admit&&[_prefixPreviousContext isEqual:context]){NSUInteger common=woh_ios::render_reuse::commonPrefix(units.count,_prefixPreviousUnits.count,[&](size_t i){return [units[i] isEqual:_prefixPreviousUnits[i]];});
    if(woh_ios::render_reuse::partialPrefix(common,prefixSkip,units.count)){BOOL worthwhile=common>=2;for(NSUInteger i=0;i<common&&!worthwhile;++i){NSDictionary *root=[units[i] firstObject];worthwhile=D(root[@"window"])!=nil||(N(root,@"blend",0)!=0&&N(root,@"blend",0)!=3);}if(worthwhile){prefixSave=common;prefixSaveKey=@[[context copy],[units subarrayWithRange:NSMakeRange(0,common)]];}}}
  }
  _prefixPreviousContext=[context copy];_prefixPreviousUnits=units;
 }
 if(prefixTexture){++_prefixHits;_prefixRootsSkipped+=prefixSkip;[self pinCachedLayers:A(s[@"layers"]) language:S(s,@"language")];}
 if(reused){++_backgroundHits;if(D(s[@"transition"]))++_transitionBackgroundHits;if(_frameImages&&_sceneImages)for(NSDictionary *layer in A(s[@"layers"])){
   NSString *name=S(layer,@"image");if(!name.length)continue;if(!name.pathExtension.length)name=[name stringByAppendingString:@".mzp"];
   name=[self localized:name.lowercaseString language:S(s,@"language")];WOHMetalImage *img=_sceneImages[name];if(img)_frameImages[name]=img;
  }}
 id<MTLRenderCommandEncoder> enc=[self encoder:cmd target:target clear:!reused||inlineCopy];if(!enc){Note(issue,@"Cannot create scene render encoder");return NO;}BOOL ok=YES,particlesOK=YES;
 // The base is opaque (scene pass clears to alpha 1). Exact texel reads,
 // same target dimensions, no resampling or extra blit/load pass on a hit.
 if(inlineCopy||prefixTexture){if(prefixTexture)[enc setRenderPipelineState:_rawPSO];MetalParams p;p.kind=16;auto q=woh_ios::quad(0,0,W,H,0,.5,.5,0,0,1,1);[self encodeQuad:q params:p image:(inlineCopy?cached:prefixTexture) palette:_white encoder:enc];if(prefixTexture)[enc setRenderPipelineState:_scenePSO];if(inlineCopy)++_backgroundInlineHits;}
 NSDictionary *wave=D(s[@"screenWave"]);BOOL waveDrawn=NO;
 NSDictionary *particleState=D(s[@"particles"]);NSMutableArray<NSDictionary *> *particleSprites=[NSMutableArray array];NSString *fallRevision=@"0",*focusRevision=@"0";BOOL particlePending=NO;
 for(NSString *familyName in @[@"fallNote",@"focusLine"]){NSDictionary *family=D(particleState[familyName]);if(!family)continue;
  if([family[@"pendingResource"] boolValue]){particlePending=YES;NSString *revision=S(family,@"revision");if(!revision.length||[revision rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet]].location!=NSNotFound){particlesOK=NO;Note(issue,@"Invalid particle resource revision");}if([familyName isEqual:@"fallNote"])fallRevision=revision;else focusRevision=revision;}
  NSArray *resources=A(family[@"resources"]);if([family[@"pendingResource"] boolValue]&&resources.count==0){particlesOK=NO;Note(issue,@"Pending particle family has no resources");}
  for(id resource in resources){if(![resource isKindOfClass:NSString.class]){particlesOK=NO;Note(issue,@"Invalid particle resource name");continue;}WOHMetalImage *loaded=[self image:resource language:S(s,@"language")];if(!loaded){particlesOK=NO;Note(issue,[NSString stringWithFormat:@"Missing particle resource: %@",resource]);}}
  for(id sprite in A(family[@"sprites"]))if(D(sprite))[particleSprites addObject:sprite];
 }
 NSUInteger particleCursor=0,rootCursor=0;
 if(!reused){
 for(id obj in A(s[@"layers"])) {NSDictionary *l=D(obj);if(!l)continue;if(N(l,@"parent",-1)<0){
  if(prefixSave&&rootCursor==prefixSave&&ok&&particlesOK&&!*issue&&!_failedImages.count&&os_proc_available_memory()>=256ull*1024*1024){id<MTLTexture> fresh=[self frameTextureWidth:target.width height:target.height];if(fresh){[enc endEncoding];if([self copyBackgroundTexture:target to:fresh command:cmd])[self storePrefix:fresh key:prefixSaveKey];enc=[self encoder:cmd target:target clear:NO];if(!enc){Note(issue,@"Cannot resume prefix pass");return NO;}}}
  if(rootCursor++<prefixSkip)continue;if(wave&&!waveDrawn&&N(l,@"z",0)>22559){waveDrawn=YES;if(![self drawScreenWave:wave command:cmd target:target encoder:&enc issue:issue]){[enc endEncoding];return NO;}}if(![self drawParticles:particleSprites cursor:&particleCursor before:N(l,@"z",0) language:S(s,@"language") encoder:enc issue:issue])particlesOK=NO;}if(_titleMenuSuppressed&&[S(s,@"scene") isEqual:@"title"]){NSInteger layerID=(NSInteger)N(l,@"id",-1);if(layerID>=10&&layerID<=15)continue;}float a=N(l,@"alpha",1);BOOL zeroWave40=N(D(l[@"wave"]),@"preset",0)==40&&N(l,@"blend",0)==17&&N(l,@"blendFlag",0)==1&&[l[@"enabled"] boolValue];if(a<=.0001&&!D(l[@"alphaRule"])&&!zeroWave40)continue;
  if(N(l,@"decimalMode",0)!=0&&!D(l[@"noise"])){ok=NO;Note(issue,@"Unsupported decimal noise without state");continue;}
  if(N(l,@"parent",-1)>=0){BOOL valid=NO;for(id obj2 in A(s[@"layers"])){NSDictionary *parent=D(obj2);if(N(parent,@"id",-2)==N(l,@"parent",-1)&&D(parent[@"window"])&&N(parent,@"parent",-1)<0){valid=YES;break;}}if(!valid){ok=NO;Note(issue,@"Missing or nested native window parent");}continue;}
  NSString *name=S(l,@"image");if(!name.length&&!l[@"color"])continue;
  try {
   float x=N(l,@"x",0)+N(l,@"pixelOffsetX",0),y=N(l,@"y",0)+N(l,@"pixelOffsetY",0),w=N(l,@"w",W),h=N(l,@"h",H);if(w==0||h==0)continue;
   MetalParams p;p.opacity=std::clamp(a,0.f,1.f);p.blend=(int)N(l,@"blend",0);p.flag=(int)N(l,@"blendFlag",0);p.colorMode=(int)N(l,@"colorMode",0);p.brightness=(int)std::clamp(N(l,@"brightness",0),-255.,255.);p.contrast=(int)std::clamp(N(l,@"colorValue",0),-127.,127.);p.rgb=(int)N(l,@"rgb",0)&0xffffff;
   if(p.blend<0||p.blend>25||p.colorMode<0||p.colorMode>82||(N(l,@"finalCallback28",0)!=0&&!(N(l,@"finalCallback28",0)==85&&N(D(l[@"noise"]),@"profile",0)==85)&&!(N(l,@"finalCallback28",0)==120&&D(l[@"window"]))))throw std::runtime_error("Unsupported blend/color material");
   id<MTLTexture> palette=[self palette:p.colorMode];if(!palette)throw std::runtime_error("Missing original color lookup table");
   uint32_t tint=RGB(l[name.length?@"tint":@"color"],0xffffff);p.tint[0]=((tint>>16)&255)/255.f;p.tint[1]=((tint>>8)&255)/255.f;p.tint[2]=(tint&255)/255.f;
   WOHMetalImage *img=name.length?[self image:name language:S(s,@"language")]:nil;if(name.length&&!img){throw std::runtime_error("Missing image: "+std::string(name.UTF8String));}id<MTLTexture> tex=img?img.texture:_white;p.premultiplied=img.premultiplied;
   NSDictionary *rule=D(l[@"alphaRule"]);
   if(rule&&img.fallback)continue;
   if(rule){
    int index=(int)N(rule,@"rule",0),P=(int)N(rule,@"P",-1),strength=(int)N(rule,@"S",-1);NSString *expected=[NSString stringWithFormat:@"rule_%02d.cbg",index];
    BOOL children=NO;for(id obj in A(s[@"layers"]))if(N(D(obj),@"parent",-1)==N(l,@"id",-2)){children=YES;break;}
    if(index<1||index>14||![S(rule,@"image") isEqual:expected]||!S(rule,@"token").length||P<0||P>256||strength<=0||strength>256||N(rule,@"sourceFormat",0)!=2||N(rule,@"reference",-1)!=0||N(rule,@"liveAlphaFixed16",0)!=65536||!img||img.premultiplied||wave||children||A(l[@"source"]).count||(p.blend!=0&&p.blend!=16)||p.flag||p.colorMode>1||p.brightness||p.contrast||(p.colorMode==0&&p.rgb))throw std::runtime_error("Unreviewed mask7 context");
    WOHMetalImage *mask=[self image:expected language:S(s,@"language")];if(mask.fallback)continue;if(!mask){throw std::runtime_error("Missing mask7 rule texture");}if(!woh_ios::reviewedRuleTexture(mask.texture.width,mask.texture.height,mask.premultiplied))throw std::runtime_error("Wrong mask7 rule texture");
    palette=mask.texture;p.pad=1;p.progress=P;p.strength=strength;p.opacity=1;
   }
   float u0=0,v0=0,u1=1,v1=1;NSArray *crop=img.fallback?nil:A(l[@"source"]);if(!oldScene&&_titleHoverActive&&!_titleMenuSuppressed&&[S(s,@"scene") isEqual:@"title"]&&mahoyo::title_frontend::isMenuAtlas(name.UTF8String?:"")){int row=(int)N(l,@"id",-1)-10;if(row>=0&&row<6){auto cell=mahoyo::title_frontend::crop(row,row==_titleHoverRow);crop=@[@(cell.x),@(cell.y),@(cell.w),@(cell.h)];}}float tw=tex.width,th=tex.height;
   if(crop.count==4){for(id v in crop)if(![v isKindOfClass:NSNumber.class]||!std::isfinite([v doubleValue]))throw std::runtime_error("Invalid source crop");double x0=SourceStart([crop[0] doubleValue],img,YES),y0=SourceStart([crop[1] doubleValue],img,NO),x1=SourceEnd([crop[0] doubleValue]+[crop[2] doubleValue],img,YES),y1=SourceEnd([crop[1] doubleValue]+[crop[3] doubleValue],img,NO);u0=x0/tw;v0=y0/th;u1=x1/tw;v1=y1/th;}
   if(std::min(u0,u1)<-.00001||std::min(v0,v1)<-.00001||std::max(u0,u1)>1.00001||std::max(v0,v1)>1.00001||u0==u1||v0==v1)throw std::runtime_error("Source crop out of bounds");
   p.bounds[0]=std::min(u0,u1)+.5f/tw;p.bounds[1]=std::min(v0,v1)+.5f/th;p.bounds[2]=std::max(u0,u1)-.5f/tw;p.bounds[3]=std::max(v0,v1)-.5f/th;
   auto q=woh_ios::quad(x,y,w,h,N(l,@"rotation",0),N(l,@"pivotX",.5),N(l,@"pivotY",.5),u0,v0,u1,v1,(int)N(l,@"matrixMode",0),N(l,@"intrinsicWidth",1),N(l,@"intrinsicHeight",1));
   if(D(l[@"window"])){if(![self prepareWindow:l scene:s image:tex sourceWidth:img.sourceWidth?:tex.width sourceHeight:img.sourceHeight?:tex.height palette:palette quad:q params:p command:cmd target:target encoder:&enc result:&tex issue:issue]){if(enc)[enc endEncoding];return NO;}palette=_white;q=woh_ios::quad(0,0,W,H,0,.5,.5,0,0,1,1);}
   else if(D(l[@"wave"])||D(l[@"noise"])){if(![self prepareLocalEffect:l scene:s image:tex sourceWidth:img.sourceWidth?:tex.width sourceHeight:img.sourceHeight?:tex.height palette:palette quad:q params:p command:cmd target:target encoder:&enc oldScene:oldScene issue:issue]){if(enc)[enc endEncoding];return NO;}tex=_effect;palette=_white;q=woh_ios::quad(0,0,W,H,0,.5,.5,0,0,1,1);}
   id<MTLRenderPipelineState> fixedPSO=nil;
   if(p.kind==0&&!p.pad&&!rule&&!D(l[@"window"])&&!D(l[@"wave"])&&!D(l[@"noise"])&&![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableFixedSceneBlend"])fixedPSO=_fixedBlendPSOs[@(p.blend)];
   if(fixedPSO){MetalParams fixed=p;fixed.kind=17;[enc setRenderPipelineState:fixedPSO];[self encodeQuad:q params:fixed image:tex palette:palette encoder:enc];[enc setRenderPipelineState:_scenePSO];++_fixedBlendDraws;CountRenderReason(_fixedBlendModes,[@(p.blend) stringValue]);continue;}
   // Ordinary root layers only; window/effect prepasses keep their original path.
   if(_tileBlendPSO&&woh_ios::tileBlendSupported(p.blend)&&p.kind==0&&!p.pad&&!rule&&!D(l[@"window"])&&!D(l[@"wave"])&&!D(l[@"noise"])&&![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableTileSceneBlend"]){
    id<MTLRenderPipelineState> selected=nil;NSNumber *mode=@(p.blend);
    // Premultiplication and nonlinear per-texel transforms MUST precede
    // filtering. Only plain straight RGBA is equivalent to hardware linear.
    MetalParams material=p;id<MTLTexture> materialTexture=tex,materialPalette=palette;
    BOOL plain=_fastLinearSampling&&!p.premultiplied&&!p.colorMode&&!p.brightness&&!p.contrast;
    BOOL constantRGB=_materialEnabled&&p.colorMode==1&&_tileConstantPSOs[mode]!=nil;
    BOOL grayMaterial=_grayEnabled&&p.colorMode==2&&_grayMaterialPSO&&_grayLinearPSOs[mode]!=nil;
    BOOL grayConverted=NO;
    if(!plain&&!constantRGB){
     NSString *reason=p.colorMode?[NSString stringWithFormat:@"color mode %d",p.colorMode]:p.premultiplied?@"premultiplied":p.brightness?@"brightness":p.contrast?@"contrast":@"linear disabled";
     CountRenderReason(_materialReasons,reason);
     if(p.premultiplied&&p.colorMode)CountRenderReason(_materialReasons,@"premultiplied + color mode");
     if(grayMaterial||_tileLinearPSOs[mode]){id<MTLTexture> converted=[self preparedTileMaterial:tex palette:palette params:p gray:grayMaterial command:cmd target:target encoder:&enc];
      if(!enc){Note(issue,@"Cannot resume material conversion pass");return NO;}
      if(converted){materialTexture=converted;materialPalette=_white;material.colorMode=material.brightness=material.contrast=material.premultiplied=material.rgb=0;plain=YES;grayConverted=grayMaterial;}}
    }
    if(constantRGB){selected=_tileConstantPSOs[mode];++_materialConstantDraws;}
    else if(grayConverted){selected=_grayLinearPSOs[mode];++_grayLinearDraws;}
    else if(plain)selected=_tileLinearPSOs[mode];
    // Root scene starts opaque and all scene draws preserve alpha=1. Be
    // conservative with the special raster/effect paths and debug modes.
    BOOL multiply=_materialEnabled&&p.blend==21&&!wave&&![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableFixedSceneBlend"];
    if(selected){if(multiply&&_multiply21PSO){selected=_multiply21PSO;++_materialMultiplyDraws;}++_tileSpecializedLinearDraws;CountRenderReason(_tileLinearModes,mode.stringValue);}
    else if(multiply&&_multiply21ManualPSO){selected=_multiply21ManualPSO;++_materialMultiplyManualDraws;++_tileSpecializedManualDraws;CountRenderReason(_tileManualModes,mode.stringValue);}
    else {if(_grayEnabled&&p.colorMode==2&&_grayManualPSOs[mode]){selected=_grayManualPSOs[mode];++_grayManualDraws;}else selected=_tileManualPSOs[mode];if(selected){++_tileSpecializedManualDraws;CountRenderReason(_tileManualModes,mode.stringValue);}else{selected=_tileBlendPSO;++_tileGenericDraws;CountRenderReason(_tileGenericModes,mode.stringValue);}}
    [enc setRenderPipelineState:selected];[self encodeQuad:q params:material image:materialTexture palette:materialPalette encoder:enc];[enc setRenderPipelineState:_scenePSO];
    ++_tileBlendDraws;CountRenderReason(_tileBlendModes,[@(p.blend) stringValue]);
    auto region=woh_ios::render_reuse::guardedBounds(q,target.width,target.height,target.width,target.height);
    _tileBlendCopyPixels+=(region.valid&&![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableRegionBlendCopy"])?uint64_t(region.w)*region.h:uint64_t(target.width)*target.height;
    continue;
   }
   if(p.blend!=0&&p.blend!=3){if(woh_ios::tileBlendSupported(p.blend))++_tileBlendLegacyDraws;CountRenderReason(_legacyBlendModes,[@(p.blend) stringValue]);[enc endEncoding];id<MTLBlitCommandEncoder> blit=[cmd blitCommandEncoder];if(!blit){Note(issue,@"Cannot allocate blend copy encoder");return NO;}// Destination-dependent material reads the current pixel only. Copy the
    // guarded quad envelope; full-screen/window effects naturally remain full size.
    auto region=woh_ios::render_reuse::guardedBounds(q,target.width,target.height,target.width,target.height);
    if(!region.valid||[NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableRegionBlendCopy"])region={0,0,target.width,target.height,true};
    MTLOrigin origin=MTLOriginMake(region.x,region.y,0);MTLSize extent=MTLSizeMake(region.w,region.h,1);
    [blit copyFromTexture:target sourceSlice:0 sourceLevel:0 sourceOrigin:origin sourceSize:extent toTexture:_destination destinationSlice:0 destinationLevel:0 destinationOrigin:origin];
    uint64_t saved=uint64_t(target.width)*target.height-uint64_t(region.w)*region.h;if(saved){++_blendRegionCopies;_blendCopyPixelsSaved+=saved;}
    [blit endEncoding];enc=[self encoder:cmd target:target clear:NO];if(!enc){Note(issue,@"Cannot resume blend pass");return NO;}}
   [self encodeQuad:q params:p image:tex palette:palette encoder:enc];
  }catch(const std::exception &e){ok=NO;Note(issue,[NSString stringWithUTF8String:e.what()]?:@"Texture/geometry error");}
 }
 if(wave&&!waveDrawn){if(![self drawScreenWave:wave command:cmd target:target encoder:&enc issue:issue]){[enc endEncoding];return NO;}}
 if(admit&&!cached&&particleCursor==0&&ok&&particlesOK&&!*issue&&!_failedImages.count){
  id<MTLTexture> fresh=os_proc_available_memory()>=192ull*1024*1024?[self frameTextureWidth:target.width height:target.height]:nil;
  if(fresh){[enc endEncoding];if([self copyBackgroundTexture:target to:fresh command:cmd])[self storeBackground:fresh key:backgroundKey];enc=[self encoder:cmd target:target clear:NO];if(!enc){Note(issue,@"Cannot resume text pass");return NO;}}
 }
 } // cache only the layer pass, never suffix particles or text.
 if(![self drawParticles:particleSprites cursor:&particleCursor before:DBL_MAX language:S(s,@"language") encoder:enc issue:issue])particlesOK=NO;
 if(particleAck&&particlePending&&particlesOK){NSNumber *version=s[@"version"];if([version isKindOfClass:NSNumber.class])*particleAck=[NSString stringWithFormat:@"%llu %@ %@",(unsigned long long)version.unsignedLongLongValue,fallRevision,focusRevision];}
 if(reused&&HasActiveParticles(s[@"particles"]))++_particleBackgroundHits;
 NSArray *texts=A(s[@"text"]);if(texts.count){try{if(![self encodeGPUText:texts scene:s command:cmd target:target encoder:&enc oldScene:oldScene]){if(!enc){Note(issue,@"Cannot resume scene after opacity group pass");return NO;}++_gpuTextFallbacks;CountRenderReason(_gpuTextReasons,_gpuTextLast?:@"unknown");WOHMetalImage *text=[self textImage:texts scene:s];if(!text){ok=NO;Note(issue,@"Cannot create text overlay texture");}else{MetalParams p;p.kind=14;p.premultiplied=YES;p.bounds[0]=.5f/W;p.bounds[1]=.5f/H;p.bounds[2]=1-.5f/W;p.bounds[3]=1-.5f/H;auto q=woh_ios::quad(0,0,W,H,0,.5,.5,0,0,1,1);[self encodeQuad:q params:p image:text.texture palette:_white encoder:enc];
   if(!CGRectIsEmpty(text.cursorRect)){WOHMetalImage *atlas=[self cursorAtlasForLanguage:S(s,@"language") page:text.cursorPage];if(atlas){CGRect r=text.cursorRect;auto c=woh_ios::reading_cursor::cell(text.cursorPage,oldScene?0:_cursorClock.frame());float u=float(c.x)/c.atlasW,v=float(c.y)/c.atlasH,u1=float(c.x+c.w)/c.atlasW,v1=float(c.y+c.h)/c.atlasH;MetalParams cp;cp.premultiplied=atlas.premultiplied;cp.opacity=text.cursorAlpha*(oldScene?1.:_cursorClock.alpha8()/255.);cp.bounds[0]=u+.5f/c.atlasW;cp.bounds[1]=v+.5f/c.atlasH;cp.bounds[2]=u1-.5f/c.atlasW;cp.bounds[3]=v1-.5f/c.atlasH;auto cq=woh_ios::quad(r.origin.x,r.origin.y,r.size.width,r.size.height*c.h/45.,0,.5,.5,u,v,u1,v1);[self encodeQuad:cq params:cp image:atlas.texture palette:_white encoder:enc];}}

  }}}catch(const std::exception &e){ok=NO;Note(issue,[NSString stringWithUTF8String:e.what()]?:@"Native text layout failed");}}
 if(compositeOld&&merged&&![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableMergedTransition"]){[self encodeOldTransition:D(s[@"transition"]) state:s encoder:enc];*merged=YES;++_mergedTransitions;}
 [enc endEncoding];return ok&&particlesOK;
}
// The normal/pinned caches are unchanged. Only speculative warm textures are
// managed here; the byte count is logical RGBA cost, not process RSS.
- (void)clearWarmCache {
 for(NSString *key in _warmOrder)[_warmAttempted removeObject:key];
 [_warmCache removeAllObjects];[_warmOrder removeAllObjects];[_warmDeferred removeAllObjects];_warmResidentBytes=0;_warmAttemptCount=_warmAttempted.count;
}
- (void)removeWarmImage:(NSString *)name {
 WOHMetalImage *image=_warmCache[name];if(!image)return;
 NSUInteger bytes=image.texture.width*image.texture.height*4;
 _warmResidentBytes=bytes<=_warmResidentBytes?_warmResidentBytes-bytes:0;
 [_warmCache removeObjectForKey:name];[_warmOrder removeObject:name];
}
- (size_t)warmRank:(NSString *)name {
 NSUInteger i=[_warmNames indexOfObject:name];return !_warmNames||i==NSNotFound?woh_ios::warm_policy::unrequested:size_t(i);
}
- (std::vector<woh_ios::warm_policy::Entry>)warmPolicyEntries {
 std::vector<woh_ios::warm_policy::Entry> result;result.reserve(_warmOrder.count);
 for(NSString *key in _warmOrder){WOHMetalImage *image=_warmCache[key];result.push_back({uint64_t(image.texture.width)*image.texture.height*4,[self warmRank:key]});}
 return result;
}
- (BOOL)publishWarmImage:(WOHMetalImage *)image name:(NSString *)name cost:(NSUInteger)cost {
 const auto entries=[self warmPolicyEntries];
 const auto plan=woh_ios::warm_policy::plan(entries,woh_ios::warmCacheBudgetBytesForMiB(_warmCacheBudgetMiB),[self warmRank:name],cost);
 if(!plan.fits)return NO;
 NSArray<NSString *> *order=[_warmOrder copy];
 for(size_t i:plan.victims){NSString *key=order[i];NSUInteger bytes=(NSUInteger)entries[i].bytes;
  [self removeWarmImage:key];++_warmEvictions;_warmEvictedBytes+=bytes;
  if([_warmNames containsObject:key]){[_warmAttempted removeObject:key];_warmDeferred[key]=@(bytes);}
 }
 _warmCache[name]=image;[_warmOrder addObject:name];_warmResidentBytes+=cost;[_warmDeferred removeObjectForKey:name];_warmAttemptCount=_warmAttempted.count;return YES;
}
// Advisory prefetch shares the bounded decoder but never blocks visible loads.
- (void)pumpWarm {
 // Keep one bounded worker: large image decode and Metal upload happen off the
 // main thread, but multiple large images are never decoded concurrently.
 BOOL ready=[S(_state,@"waiting") isEqual:@"transitionReady"];
 if(!_packed||_warmBusy||!_warmNames.count||(ready&&(!_transitionWarmKey||CACurrentMediaTime()>=_transitionWarmDeadline)))return;
 const uint64_t headroom=os_proc_available_memory();
 if(!woh_ios::warmCanStart(headroom)){if(_warmCache.count){++_warmPressureClears;[self clearWarmCache];}return;}
 const size_t single=woh_ios::effectiveWarmImageBytes(_warmImageLimitMiB,_warmCacheBudgetMiB);
 std::vector<woh_ios::warm_policy::Entry> entries;bool haveEntries=false;
 NSString *name=nil;size_t chosenLimit=0;
 for(NSString *candidate in _warmNames){
  if(ready&&![_transitionWarmNames containsObject:candidate])continue;
  if([_warmAttempted containsObject:candidate]||_sceneImages[candidate]||[_cache objectForKey:candidate]||[_warmCache objectForKey:candidate]){[_warmDeferred removeObjectForKey:candidate];continue;}
  if(!haveEntries){entries=[self warmPolicyEntries];haveEntries=true;}
  const auto available=woh_ios::warm_policy::admissible(entries,woh_ios::warmCacheBudgetBytesForMiB(_warmCacheBudgetMiB),[self warmRank:candidate]);
  const auto limit=woh_ios::warm_policy::decodeLimit(headroom,single,available);
  if(!limit||[_warmDeferred[candidate] unsignedLongLongValue]>limit){if(!_warmDeferred[candidate]){_warmDeferred[candidate]=@1;++_warmCapacityDeferred;}continue;}
  name=candidate;chosenLimit=(size_t)limit;[_warmDeferred removeObjectForKey:name];break;
 }
 if(!name)return;
 [_warmAttempted addObject:name];_warmAttemptCount=_warmAttempted.count;_warmBusy=YES;
 NSUInteger epoch=_warmEpoch;_warmBusyEpoch=epoch;_warmBusyName=name;const size_t limit=chosenLimit;NSURL *loose=[_root URLByAppendingPathComponent:[NSString stringWithFormat:@"images/%@.png",name]];auto packed=_packed;NSDictionary *recipe=D(_recipes[name]);NSString *primary=S(recipe,@"primary"),*alias=S(recipe,@"alias");if(!primary.length)primary=name;
 _warmLastResult=[NSString stringWithFormat:@"%@ decoding",name];
 __weak SceneView *weakSelf=self;
 dispatch_async(_warmQueue,^{@autoreleasepool{
  std::shared_ptr<mahoyo::assets::Image> pixels;uint32_t sample=1,sourceW=0,sourceH=0;
  NSString *outcome=@"decode failed";BOOL oversize=NO,budgetRejected=NO;uint64_t requiredBytes=0;
  SceneView *owner=weakSelf;WOHMetalImage *prepared=nil;
  BOOL hasLoose=[NSFileManager.defaultManager fileExistsAtPath:loose.path];
  // Bound full PNG decode (not just the sampled output) before asking ImageIO
  // for pixels. On failure use the ordinary visible loader, not a placeholder.
  if(owner&&hasLoose){
   CGImageSourceRef source=NULL;CGImageRef cg=NULL;
   @try {
    source=CGImageSourceCreateWithURL((__bridge CFURLRef)loose,NULL);
    if(source){NSDictionary *props=CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(source,0,NULL));
     uint64_t w=[props[(__bridge NSString *)kCGImagePropertyPixelWidth] unsignedLongLongValue],h=[props[(__bridge NSString *)kCGImagePropertyPixelHeight] unsignedLongLongValue];
     // Reserve additional headroom for ImageIO's decoded source bitmap.
     if(w&&h&&w<=UINT32_MAX&&h<=UINT32_MAX&&w<=(limit/3*2)/4/h){cg=CGImageSourceCreateImageAtIndex(source,0,NULL);if(cg)prepared=[owner imageFromCG:cg];if(prepared.texture)outcome=@"loose PNG decoded + Metal uploaded";}
     else if(w&&h&&w<=UINT32_MAX&&h<=UINT32_MAX&&w<=UINT64_MAX/4/h){oversize=YES;outcome=@"loose PNG exceeds conservative warm decode budget";}
    }
   } @catch(NSException *e){prepared=nil;outcome=e.reason?:@"loose PNG decode exception";}
   @finally {if(cg)CGImageRelease(cg);if(source)CFRelease(source);}
  }
  try{
   if(!hasLoose&&packed->contains(primary.UTF8String)){
    auto value=packed->imageForTexture(primary.UTF8String,alias.UTF8String,&sample,&sourceW,&sourceH,limit);
    if(woh_ios::warmImageFits(value.width,value.height,value.rgba.size(),limit)){
     pixels=std::make_shared<mahoyo::assets::Image>(std::move(value));outcome=@"decoded";
    } else {
     uint64_t bytes=value.rgba.size();oversize=bytes>limit;
     outcome=oversize?[NSString stringWithFormat:@"decoded image %.1f MiB exceeds %lu MiB warm limit",bytes/1048576.,(unsigned long)(limit/1048576)]:@"decoded image has invalid dimensions/byte count";
    }
   } else if(!hasLoose)outcome=@"asset not present in packed archive";
  }catch(const woh_ios::TextureBudgetExceeded &e){oversize=YES;budgetRejected=YES;requiredBytes=e.bytes;outcome=[NSString stringWithFormat:@"sampled image %.1f MiB exceeds %lu MiB warm limit (before decode)",e.bytes/1048576.,(unsigned long)(limit/1048576)];}
  catch(const std::exception &e){outcome=[NSString stringWithUTF8String:e.what()]?:@"HFA decode exception";}
  if(owner&&pixels){
   prepared=[WOHMetalImage new];
   // Keep texture creation on the prefetch worker; only cache publication
   // is sent to the UIKit main queue below.
   prepared.texture=[owner textureWidth:pixels->width height:pixels->height bytes:pixels->rgba.data()];
   prepared.premultiplied=NO;prepared.sourceWidth=sourceW;prepared.sourceHeight=sourceH;prepared.sourceSample=sample;
   prepared.sourceScaleX=sourceW?(CGFloat)pixels->width/(CGFloat)sourceW:1.;prepared.sourceScaleY=sourceH?(CGFloat)pixels->height/(CGFloat)sourceH:1.;
   if(prepared.texture)outcome=@"decoded + Metal uploaded";else outcome=@"Metal texture allocation/upload failed";
  }
  // Metal replaceRegion has copied the pixels. Do not retain the potentially
  // large CPU buffer in the main-queue block while the UI is busy.
  const NSUInteger cost=prepared.texture?prepared.texture.width*prepared.texture.height*4:0;pixels.reset();
  NSString *result=[NSString stringWithFormat:@"%@ / %@ / sample %u",name,outcome,(unsigned)sample];
  dispatch_async(dispatch_get_main_queue(),^{
   SceneView *v=weakSelf;if(!v)return;v->_warmBusy=NO;v->_warmBusyName=nil;
   BOOL requested=[v->_warmNames containsObject:name];
   BOOL current=woh_ios::warmCanPublish(epoch,v->_warmEpoch,requested);
   BOOL late=prepared.texture&&woh_ios::warmCanKeepLate(epoch,v->_warmEpoch,[S(v->_state,@"scene") isEqual:@"play"],!v->_warmNames.count,cost,os_proc_available_memory());
   if(epoch==v->_warmEpoch&&budgetRejected)++v->_warmBudgetRejected;
   if(current||late){
    if(current){[v->_warmAttempted addObject:name];v->_warmAttemptCount=v->_warmAttempted.count;}
    if(prepared.texture){
     if(v->_sceneImages[name]||[v->_cache objectForKey:name]||[v->_warmCache objectForKey:name])++v->_warmDuplicate;
     else if(woh_ios::warmCanStart(os_proc_available_memory())&&[v publishWarmImage:prepared name:name cost:cost]){
      ++v->_warmLoads;v->_warmBytes+=cost;++v->_warmTotalLoads;++v->_imageTotals.produced;v->_warmTotalBytes+=cost;
      if(late&&!current)++v->_warmLateKept;
     }else{++v->_warmAdmissionRejected;if(current){[v->_warmAttempted removeObject:name];v->_warmDeferred[name]=@(cost);}v->_warmAttemptCount=v->_warmAttempted.count;v->_warmLastResult=[result stringByAppendingString:@" / admission deferred"];[v pumpWarm];if(v->_transitionWarmKey)[v requestSceneDisplay];return;}
    } else if(current&&budgetRejected&&requiredBytes<=single){
     // A capacity/headroom limit, not a permanent oversize asset. Retry only
     // if more space becomes available; do not repeatedly decode its header.
     ++v->_warmCapacityDeferred;[v->_warmAttempted removeObject:name];v->_warmDeferred[name]=@(requiredBytes);v->_warmAttemptCount=v->_warmAttempted.count;
    } else {++v->_warmFailures;if(oversize)++v->_warmOversizeSkips;}
    v->_warmLastResult=result;
   }else{++v->_warmDiscarded;}
   [v pumpWarm];if(v->_transitionWarmKey&&[S(v->_state,@"waiting") isEqual:@"transitionReady"])[v requestSceneDisplay];
  });
 }});
}
- (void)updateWarm:(NSDictionary *)state {
 if(!_packed)return;NSMutableOrderedSet<NSString *> *keys=[NSMutableOrderedSet orderedSet];NSString *language=S(state,@"language");
 // Exact resources only, during the existing VM transition-ready handshake.
 // No blocking dispatch or wait on main; a single 120 ms deadline per token.
 NSDictionary *readyTransition=D(state[@"transition"]);BOOL ready=[S(state,@"scene") isEqual:@"play"]&&[S(state,@"waiting") isEqual:@"transitionReady"]&&readyTransition[@"id"]&&![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableTransitionWarmGate"];
 NSString *readyKey=ready?[NSString stringWithFormat:@"%@/%@",S(state,@"runtimeEpoch"),readyTransition[@"id"]]:nil;
 if(!readyKey){_transitionWarmKey=nil;_transitionWarmNames=nil;_transitionWarmDeadline=0;_transitionWarmTimerArmed=NO;}
 else {
  if(![_transitionWarmKey isEqual:readyKey]){_transitionWarmKey=[readyKey copy];_transitionWarmDeadline=CACurrentMediaTime()+.120;_transitionWarmTimerArmed=NO;}
  NSMutableOrderedSet<NSString *> *urgent=[NSMutableOrderedSet orderedSet];
  auto add=[&](NSString *raw,NSString *lang){if(urgent.count>=woh_ios::warmMaxImages||!woh_ios::validWarmName(raw.UTF8String))return;NSString *name=raw.pathExtension.length?raw:[raw stringByAppendingString:@".mzp"];[urgent addObject:[self localized:name.lowercaseString language:lang]];};
  NSDictionary *old=D(readyTransition[@"old"]);for(NSDictionary *snapshot in (old?@[state,old]:@[state]))for(id item in A(snapshot[@"layers"])){NSDictionary *l=D(item);if(N(l,@"alpha",1)>.0001||D(l[@"alphaRule"]))add(S(l,@"image"),S(snapshot,@"language"));}
  if(N(readyTransition,@"maskId",0)>0)add(S(readyTransition,@"mask"),language);
  _transitionWarmNames=[urgent.array copy];[keys addObjectsFromArray:_transitionWarmNames];
 }
 // Preload layers are exact resource names; only invisible ones are advisory.
 for(id raw in A(state[@"layers"])){if(keys.count>=woh_ios::warmMaxImages)break;NSDictionary *l=D(raw);if(![l[@"preload"] boolValue]||N(l,@"alpha",1)>.0001)continue;NSString *name=S(l,@"image");if(!woh_ios::validWarmName(name.UTF8String))continue;if(!name.pathExtension.length)name=[name stringByAppendingString:@".mzp"];[keys addObject:[self localized:name.lowercaseString language:language]];if(keys.count>=woh_ios::warmMaxImages)break;}
 for(id raw in [A(state[@"preloads"]) reverseObjectEnumerator]){if(keys.count>=woh_ios::warmMaxImages)break;NSDictionary *h=D(raw);if([S(h,@"kind") isEqual:@"range"]){int limits[4];BOOL valid=YES;NSUInteger i=0;for(NSString *key in @[@"xMin",@"yMin",@"xMax",@"yMax"]){double n=N(h,key,-1);if(n<0||n>9999||floor(n)!=n){valid=NO;break;}limits[i++]=(int)n;}if(valid)for(const auto &name:woh_ios::warmSmallRange(S(h,@"base").UTF8String,limits[0],limits[1],limits[2],limits[3])){NSString *key=[NSString stringWithUTF8String:name.c_str()];if(key)[keys addObject:[self localized:key.lowercaseString language:language]];if(keys.count>=woh_ios::warmMaxImages)break;}continue;}if(![S(h,@"kind") isEqual:@"image"])continue;double x=N(h,@"variantX",0),y=N(h,@"variantY",0);if(x<0||y<0||x>9999||y>9999||floor(x)!=x||floor(y)!=y)continue;auto name=woh_ios::warmVariant(S(h,@"base").UTF8String,(int)x,(int)y);if(name.empty())continue;NSString *key=[NSString stringWithUTF8String:name.c_str()];if(key)[keys addObject:[self localized:key.lowercaseString language:language]];}
 // Exact particle resources and transition masks precede speculative hints.
 // These are advisory only; never acknowledge a particle family here.
 NSMutableArray<NSString *> *exact=[NSMutableArray array];NSDictionary *particles=D(state[@"particles"]),*transition=D(state[@"transition"]);
 for(NSString *family in @[@"fallNote",@"focusLine"])for(id value in A(D(particles[family])[@"resources"]))if([value isKindOfClass:NSString.class])[exact addObject:value];
 if(N(transition,@"maskId",0)>0)[exact addObject:S(transition,@"mask")];
 for(NSString *raw in exact){if(keys.count>=woh_ios::warmMaxImages)break;if(!woh_ios::validWarmName(raw.UTF8String))continue;NSString *name=raw.pathExtension.length?raw:[raw stringByAppendingString:@".mzp"];[keys addObject:[self localized:name.lowercaseString language:language]];}
 // Explicit engine hints have priority. Lexical lookahead is optional and
 // only contributes unused slots in the existing bounded candidate list.
 NSMutableArray<NSString *> *lookahead=[NSMutableArray array];
 NSString *lookaheadWait=S(state,@"waiting");BOOL safeLookaheadWait=[lookaheadWait isEqual:@"input"]||[lookaheadWait isEqual:@"frame"];
 if(![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableImageLookahead"]&&[S(state,@"scene") isEqual:@"play"]&&safeLookaheadWait){
  for(id raw in A(state[@"imageLookahead"])){if(keys.count+lookahead.count>=woh_ios::warmMaxImages||lookahead.count>=12)break;if(![raw isKindOfClass:NSString.class])continue;NSString *name=raw;if(!woh_ios::validWarmName(name.UTF8String))continue;name=[self localized:name.lowercaseString language:language];if(!name.length||[keys containsObject:name]||[lookahead containsObject:name])continue;[lookahead addObject:name];}
 }
 // Give a nearby expensive speculative image a small head start. Estimates
 // are used for ordering only; actual header/decoder checks remain mandatory.
 std::vector<uint64_t> estimates;const uint64_t single=woh_ios::effectiveWarmImageBytes(_warmImageLimitMiB,_warmCacheBudgetMiB);
 for(NSString *name in lookahead){auto it=_warmImageSizes.find(name.UTF8String?:"");uint64_t bytes=it==_warmImageSizes.end()?0:woh_ios::imageTextureDecodedBytes(it->second[0],it->second[1]);estimates.push_back(bytes<=single?bytes:0);}
 const size_t promoted=woh_ios::warm_policy::largePromotion(estimates);
 if(promoted){NSString *name=lookahead[promoted];[lookahead removeObjectAtIndex:promoted];[lookahead insertObject:name atIndex:0];}
 for(NSString *name in lookahead)[keys addObject:name];
 _lookaheadNames=[lookahead copy];
 NSArray *next=keys.array;if(![next isEqual:_warmNames]){
  ++_warmListChanges;if(promoted)++_warmLargePromotions;_warmNames=[next copy];
  // Preserve completed attempts for names that remain relevant. Do not
  // invalidate the serial worker simply because another candidate changed.
  [_warmAttempted intersectSet:[NSSet setWithArray:next]];
  for(NSString *key in [_warmDeferred.allKeys copy])if(![next containsObject:key])[_warmDeferred removeObjectForKey:key];
  for(NSString *key in next)if([_warmCache objectForKey:key])[_warmAttempted addObject:key];
 }
 _warmCandidateCount=next.count;_warmAttemptCount=_warmAttempted.count;
 if(!next.count)_warmLastResult=@"no explicit or recognized lookahead hints";
 [self pumpWarm];
}
- (void)refreshImageLookahead {if(_state)[self updateWarm:_state];}
- (void)showState:(NSDictionary *)state {
 BOOL sameRuntime=[S(_state,@"runtimeEpoch") isEqual:S(state,@"runtimeEpoch")];if(!sameRuntime)_lastAnimationActivityTime=0;
 BOOL movie=D(state[@"movie"])!=nil,layerWave=NO,layerNoise=NO;ActiveLayerEffects(state,&layerWave,&layerNoise);
 BOOL transition=D(state[@"transition"])!=nil,waitAnimation=[S(state,@"waiting") isEqual:@"animation"];
 BOOL screenWave=D(state[@"screenWave"])!=nil,particles=HasActiveParticles(state[@"particles"]);
 BOOL activity=woh_ios::animation_render::visualActivity(transition,waitAnimation,screenWave,particles,layerWave,layerNoise,_animationRenderLock);
 NSInteger kind=0;if([S(state,@"scene") isEqual:@"play"]&&!movie){if(activity)kind=2;else if([state[@"revealing"] boolValue])kind=1;}
 NSMutableArray<NSString *> *reasons=[NSMutableArray array];if(transition)[reasons addObject:@"transition"];if(waitAnimation)[reasons addObject:@"wait-animation"];if(_animationRenderLock){if(screenWave)[reasons addObject:@"screen-wave"];if(particles)[reasons addObject:@"particles"];if(layerWave)[reasons addObject:@"layer-wave"];if(layerNoise)[reasons addObject:@"layer-noise"];}
 _animationActivityReason=movie?@"movie: AVPlayerLayer (separate)":(reasons.count?[reasons componentsJoinedByString:@"+"]:@"idle");
 if(kind==2)_lastAnimationActivityTime=CACurrentMediaTime();
 if(kind!=_dynamicKind||!sameRuntime)++_dynamicSegment;
 _dynamicKind=kind;if(_state!=state)_particleAckSent=nil;if(![S(state,@"scene") isEqual:@"title"]||![S(state,@"runtimeEpoch") isEqual:S(_state,@"runtimeEpoch")])_titleHoverActive=NO;NSArray *before=CursorIdentity(_state),*after=CursorIdentity(state);if(!after||![before isEqual:after])_cursorClock.reset();if(!ReadingModeAllowed(state)||!ReadingModeAllowed(_state)||![S(_state,@"runtimeEpoch") isEqual:S(state,@"runtimeEpoch")])_modeClock.reset();if(ReadingModeAllowed(state))_modeClock.setMode([state[@"automatic"] boolValue],[state[@"skipping"] boolValue]);_state=state;[self updateWarm:state];[self requestSceneDisplay];}
- (void)setTitleMenuSuppressed:(BOOL)suppressed {
 if(_titleMenuSuppressed==suppressed)return;
 _titleMenuSuppressed=suppressed;if(suppressed)_titleHoverActive=NO;++_renderRevision;_renderedSnapshot=nil;_hasRenderedFrame=NO;_captureKey=nil;
 [self requestSceneDisplay];
}
- (void)mtkView:(MTKView *)view drawableSizeWillChange:(CGSize)size {[self requestSceneDisplay];}
- (void)requestSceneDisplay {
 ++_renderTiming.requests;
 if(_dynamicKind&&!self.hidden)_renderTiming.request.record(_dynamicSegment,CACurrentMediaTime());
 [self setNeedsDisplay];
}
- (void)recordDisplayCallbackAt:(CFTimeInterval)time {if(_dynamicKind&&!self.hidden)_renderTiming.display.record(_dynamicSegment,time);}
- (void)recordRuntimeTickAt:(CFTimeInterval)time {if(_dynamicKind&&!self.hidden)_renderTiming.tick.record(_dynamicSegment,time);}
- (void)recordRuntimeClockSkip {if(_dynamicKind&&!self.hidden)++_renderTiming.clockSkips;}
// The additional uncached path excludes window/child prepasses and particles.
static BOOL OrdinaryOverlapLayers(NSDictionary *state){
 if(!state||D(state[@"transition"])||ParticleBlocksReuse(state[@"particles"])||D(state[@"screenWave"])||D(state[@"movie"])||D(state[@"modal"]))return NO;
 for(id raw in A(state[@"layers"])){NSDictionary *l=D(raw);if(!l||D(l[@"window"])||N(l,@"parent",-1)>=0||D(l[@"wave"])||D(l[@"noise"])||D(l[@"alphaRule"])||N(l,@"decimalMode",0)!=0||N(l,@"finalCallback28",0)!=0)return NO;}
 return YES;
}
- (BOOL)canOverlapReveal:(NSDictionary *)state reason:(NSString **)reason {
 NSDictionary *input=D(state[@"inputRegion"]);NSString *release=S(input,@"jumpRelease");
 BOOL noInput=![input[@"active"] boolValue]&&![input[@"enabled"] boolValue]&&![input[@"readyPending"] boolValue]&&(!release.length||[release isEqual:@"0"]);
 BOOL quiet=ReadingModeAllowed(state)&&[S(state,@"waiting") isEqual:@"input"]&&[state[@"revealing"] boolValue]&&![state[@"automatic"] boolValue]&&![state[@"skipping"] boolValue]&&!D(state[@"modal"]);
 NSDictionary *tr=D(state[@"transition"]),*firstTr=D(_pipelineFirstState[@"transition"]);
 BOOL running=[S(state,@"waiting") isEqual:@"transition"];
 BOOL sameTransition=!_busy||(firstTr&&tr[@"id"]&&[tr[@"id"] isEqual:firstTr[@"id"]]&&[tr[@"mode"] isEqual:firstTr[@"mode"]]&&[S(state,@"runtimeEpoch") isEqual:S(_pipelineFirstState,@"runtimeEpoch")]);
 NSString *capture=tr[@"id"]?[NSString stringWithFormat:@"%@/%@",S(state,@"runtimeEpoch"),tr[@"id"]]:nil;
 BOOL transitionSafe=ReadingModeAllowed(state)&&!D(state[@"modal"])&&!D(state[@"movie"])&&!D(state[@"screenWave"])&&ParticleSuffixSafe(state)&&noInput;
 BOOL staticAnimation=!tr&&[S(state,@"waiting") isEqual:@"animation"]&&transitionSafe&&(!_busy||(!firstTr&&[S(_pipelineFirstState,@"waiting") isEqual:@"animation"]&&[S(state,@"runtimeEpoch") isEqual:S(_pipelineFirstState,@"runtimeEpoch")]));
 NSArray *key=(quiet||(tr&&running)||staticAnimation)?[self staticBackgroundKey:state oldScene:NO target:_current]:nil;
 BOOL enabled=!_pipelineFault&&![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableFramePipeline"]&&![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableGPUText"];
 BOOL background=[self cachedBackground:key]!=nil,sameRevision=!_busy||(_pipelineGeneration==_generation&&_pipelineRevision==_renderRevision),noResize=!_requestedRenderWidth&&!_requestedRenderHeight,noFrontend=!_pcMenuTextures&&!_frontendTextures&&!_historyCaptureBusy;
 const int transitionMode=(int)N(tr,@"mode",-1);
 BOOL transitionOverlap=woh_ios::animation_render::overlapTransition(![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableTransitionOverlap"],tr&&(transitionMode==0||transitionMode==1),running,capture&&(transitionMode==1||[_captureKey isEqual:capture]),background,transitionSafe,sameTransition);
 // Do not mix a reveal batch with a transition batch in either direction.
 if(_busy&&(((firstTr!=nil)!=(tr!=nil))||[S(_pipelineFirstState,@"waiting") isEqual:@"animation"]))quiet=NO;
 BOOL ordinaryPhase=(quiet&&!tr)||staticAnimation;
 // Same queue, tracked scratch resources, separate current targets. Glyph
 // atlas CPU writes remain prohibited while the preceding command is busy.
 BOOL samePhase=!_busy||([S(state,@"waiting") isEqual:S(_pipelineFirstState,@"waiting")]&&[state[@"revealing"] boolValue]==[_pipelineFirstState[@"revealing"] boolValue]);
 BOOL sameRuntime=!_busy||([S(state,@"runtimeEpoch") isEqual:S(_pipelineFirstState,@"runtimeEpoch")]&&[S(state,@"language") isEqual:S(_pipelineFirstState,@"language")]);
 BOOL reviewed=ordinaryPhase&&key&&!tr&&OrdinaryOverlapLayers(state)&&![state[@"automatic"] boolValue]&&![state[@"skipping"] boolValue];
 BOOL previousReviewed=!_busy||(OrdinaryOverlapLayers(_pipelineFirstState)&&![_pipelineFirstState[@"automatic"] boolValue]&&![_pipelineFirstState[@"skipping"] boolValue]);
 BOOL uncached=woh_ios::frame_pipeline::uncachedAllowed(![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableUncachedFrameOverlap"],reviewed,previousReviewed,samePhase,sameRuntime,os_proc_available_memory()>=512ull*1024*1024);
 quiet=ordinaryPhase||transitionOverlap;
 background=background||uncached;
 if(reason)*reason=!enabled?@"disabled":!quiet?@"not quiet reveal or safe transition":!background?@"background not cached":!sameRevision?@"revision changed":!noResize?@"resize":!noFrontend?@"frontend/history capture":!noInput?@"input active":nil;
 return woh_ios::frame_pipeline::eligible(enabled,quiet,background,sameRevision,noResize,noFrontend,noInput);
}
- (void)drawInMTKView:(MTKView *)view {
 if(!_state||!_queue)return;
 if(!_busy&&_transitionWarmKey&&[S(_state,@"waiting") isEqual:@"transitionReady"]){
  double remaining=_transitionWarmDeadline-CACurrentMediaTime();
  if(remaining>0){[self pumpWarm];if(_warmBusy&&_warmBusyEpoch==_warmEpoch&&[_transitionWarmNames containsObject:_warmBusyName]){
   if(!_transitionWarmTimerArmed){_transitionWarmTimerArmed=YES;++_transitionWarmWaits;NSString *token=[_transitionWarmKey copy];NSUInteger generation=_generation;__weak SceneView *weakSelf=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(remaining*NSEC_PER_SEC)),dispatch_get_main_queue(),^{SceneView *v=weakSelf;if(v&&v->_generation==generation&&[v->_transitionWarmKey isEqual:token]){if(v->_warmBusy&&[v->_transitionWarmNames containsObject:v->_warmBusyName])++v->_transitionWarmTimeouts;[v requestSceneDisplay];}});
   }return;
  }}
 }
 _fastLinearSampling=![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableFastLinearSampling"];
 _materialEnabled=_fastLinearSampling&&(_materialPSO||_grayMaterialPSO||_grayManualPSOs.count||_tileConstantPSOs.count||_multiply21PSO||_multiply21ManualPSO)&&![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableTileMaterialOptimization"];
 _grayEnabled=_materialEnabled&&![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableGrayTileMaterial"];
 _materialBuildUsed=NO;
 if([NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableSceneSurfaceReuse"])_alternateSurfaces=nil;
 [self updateAnimationRenderSize];[self applyRequestedRenderSize];
 ++_renderTiming.draws;if(_dynamicKind&&!self.hidden)_renderTiming.draw.record(_dynamicSegment,CACurrentMediaTime());
 NSString *blockReason=nil;BOOL eligible=[self canOverlapReveal:_state reason:&blockReason];BOOL overlap=_busy;
 if(!_frameBatch.canSubmit(eligible&&_pipelineFirstEligible&&_pipelineFirstState!=_state)){_pending=YES;++_pipelineDefers;CountRenderReason(_pipelineBlockReasons,_frameBatch.submitted>=2?@"batch full":!eligible?(blockReason?:@"not eligible"):!_pipelineFirstEligible?@"first frame ineligible":_pipelineFirstState==_state?@"same snapshot":@"batch draining");return;}
 if(overlap&&(!_pipelineSpare||_pipelineSpare.width!=_renderWidth||_pipelineSpare.height!=_renderHeight)){
  _pipelineSpare=[self frameTexture];if(!_pipelineSpare){_pending=YES;++_pipelineDefers;CountRenderReason(_pipelineBlockReasons,@"spare allocation");return;}
 }
 CFTimeInterval frameStart=CACurrentMediaTime();
 id<CAMetalDrawable> drawable=self.currentDrawable;MTLRenderPassDescriptor *pass=self.currentRenderPassDescriptor;_renderTiming.drawable.add(CACurrentMediaTime()-frameStart);if(!drawable||!pass){++_renderTiming.noDrawable;if(overlap)_pending=YES;return;}
 auto fit=woh_ios::gameCanvas(self.bounds.size.width,self.bounds.size.height);if(fit.w<=0)return;_canvas=CGRectMake(fit.x,fit.y,fit.w,fit.h);
 NSDictionary *state=_state;NSUInteger generation=_generation,renderRevision=_renderRevision,cursorFrame=_cursorClock.signature();NSString *issue=nil;id<MTLCommandBuffer> cmd=[_queue commandBuffer];if(!cmd){if(overlap){_pending=YES;return;}if(self.onFrame)self.onFrame(state,@"Cannot allocate Metal command buffer");return;}
 ++_materialFrameSerial;
 BOOL uncachedOverlap=overlap&&![self cachedBackground:[self staticBackgroundKey:state oldScene:NO target:_current]];
 if(uncachedOverlap)++_uncachedOverlaps;
 if(overlap){id<MTLTexture> previous=_current;_current=_pipelineSpare;_pipelineSpare=previous;++_pipelineOverlaps;if(D(state[@"transition"]))++_animationOverlaps;}
 else {_pipelineFirstEligible=eligible;_pipelineFirstState=state;_pipelineGeneration=generation;_pipelineRevision=renderRevision;_pipelineFailure=nil;_pipelineFinish=nil;}
 NSDictionary *tr=D(state[@"transition"]),*old=D(tr[@"old"]);int mode=(int)N(tr,@"mode",0);BOOL useOld=NO;NSString *particleAck=nil;
 BOOL reuse=woh_ios::canReuseMenuScene(_hasRenderedFrame,_renderedSnapshot==state,_renderedCursorFrame==cursorFrame,(_pcMenuTextures!=nil||_frontendTextures!=nil),tr!=nil,D(state[@"movie"])!=nil);
 // Mode-only redraws can reuse a completed quiet input frame. Keep all
 // wave/noise/particle/transition and movie paths on the normal renderer.
 BOOL stableStory=![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableStaticBackground"]&&ReadingModeAllowed(state)&&[S(state,@"waiting") isEqual:@"input"]&&!tr&&!D(state[@"screenWave"])&&!ParticleBlocksReuse(state[@"particles"]);if(stableStory)for(id v in A(state[@"layers"]))if(D(D(v)[@"wave"])||D(D(v)[@"noise"])){stableStory=NO;break;}
 reuse=reuse||woh_ios::reading_mode::canReuse(_hasRenderedFrame,_renderedSnapshot==state,_renderedCursorFrame==cursorFrame,_modeClock.visible(),stableStory);
 // Reuse the completed offscreen image even for ordinary quiet input redraws.
 // Still present and acknowledge the current state: no VM/input handshake is skipped.
 if(!overlap&&!reuse&&stableStory&&!_dynamicKind&&_hasRenderedFrame&&_renderedSnapshot&&_renderedCursorFrame==cursorFrame&&!_failedImages.count&&!D(state[@"modal"])&&!D(_renderedSnapshot[@"modal"])&&!D(_renderedSnapshot[@"transition"])&&!ParticleBlocksReuse(_renderedSnapshot[@"particles"])&&![_renderedSnapshot[@"revealing"] boolValue]&&[S(_renderedSnapshot,@"waiting") isEqual:@"input"]&&![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableQuietSceneReuse"]){
  NSArray *a=[self staticBackgroundKey:state oldScene:NO target:_current],*b=[self staticBackgroundKey:_renderedSnapshot oldScene:NO target:_current];
  if(a&&[a isEqual:b]&&![state[@"revealing"] boolValue]&&ReadingModeAllowed(_renderedSnapshot)&&[A(state[@"text"]) isEqual:A(_renderedSnapshot[@"text"])]&&(state[@"windowAlphaFixed16"]==_renderedSnapshot[@"windowAlphaFixed16"]||[state[@"windowAlphaFixed16"] isEqual:_renderedSnapshot[@"windowAlphaFixed16"]])&&[S(state,@"runtimeEpoch") isEqual:S(_renderedSnapshot,@"runtimeEpoch")]){reuse=YES;++_quietSceneReuse;}
 }
 // A VM frame wait can publish a new version without changing pixels.
 // Reuse only when the full reviewed visual state is equal; present and
 // acknowledge the new snapshot normally. Never skip an active effect.
 BOOL exactWaitReuse=NO;
 if(!overlap&&!reuse&&!_dynamicKind&&_hasRenderedFrame&&_renderedSnapshot&&_renderedCursorFrame==cursorFrame&&!_failedImages.count&&!_pcMenuTextures&&!_frontendTextures&&![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableQuietSceneReuse"]){
  NSDictionary *previous=_renderedSnapshot;
  if([S(state,@"waiting") isEqual:@"frame"]&&[S(previous,@"waiting") isEqual:@"frame"]&&ReadingModeAllowed(state)&&ReadingModeAllowed(previous)&&!tr&&!D(previous[@"transition"])&&!D(state[@"modal"])&&!D(previous[@"modal"])&&!ParticleBlocksReuse(state[@"particles"])&&!ParticleBlocksReuse(previous[@"particles"])&&![state[@"revealing"] boolValue]&&![previous[@"revealing"] boolValue]){
   NSArray *a=[self staticBackgroundKey:state oldScene:NO target:_current],*b=[self staticBackgroundKey:previous oldScene:NO target:_current];
   if(a&&[a isEqual:b]&&[A(state[@"text"]) isEqual:A(previous[@"text"])]&&(state[@"windowAlphaFixed16"]==previous[@"windowAlphaFixed16"]||[state[@"windowAlphaFixed16"] isEqual:previous[@"windowAlphaFixed16"]])){reuse=YES;exactWaitReuse=YES;++_exactWaitReuse;}
  }
 }
 // Exact completed visual state, not a dropped VM snapshot. Present and
 // acknowledge normally even if the offscreen image need not be redrawn.
 BOOL stablePhaseReuse=NO;
 if(!overlap&&!reuse&&_hasRenderedFrame&&_renderedSnapshot&&_renderedCursorFrame==cursorFrame&&!_failedImages.count&&!_pcMenuTextures&&!_frontendTextures&&!_historyCaptureBusy&&![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableQuietSceneReuse"]&&![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableStablePhaseReuse"]){
  NSDictionary *previous=_renderedSnapshot;NSString *aWait=S(state,@"waiting"),*bWait=S(previous,@"waiting");
  BOOL aReveal=[state[@"revealing"] boolValue],bReveal=[previous[@"revealing"] boolValue];
  BOOL idlePair=!_dynamicKind&&!aReveal&&!bReveal&&([aWait isEqual:@"input"]||[aWait isEqual:@"frame"])&&([bWait isEqual:@"input"]||[bWait isEqual:@"frame"]);
  BOOL revealPair=_dynamicKind==1&&aReveal&&bReveal&&[aWait isEqual:@"input"]&&[bWait isEqual:@"input"];
  BOOL animationPair=_dynamicKind==2&&!aReveal&&!bReveal&&[aWait isEqual:@"animation"]&&[bWait isEqual:@"animation"];
  if(woh_ios::render_reuse::exactStablePhase(idlePair,revealPair,animationPair)&&ReadingModeAllowed(state)&&ReadingModeAllowed(previous)&&!tr&&!D(previous[@"transition"])&&!D(state[@"modal"])&&!D(previous[@"modal"])&&!ParticleBlocksReuse(state[@"particles"])&&!ParticleBlocksReuse(previous[@"particles"])&&![state[@"automatic"] boolValue]&&![state[@"skipping"] boolValue]&&![previous[@"automatic"] boolValue]&&![previous[@"skipping"] boolValue]){
   NSArray *a=[self staticBackgroundKey:state oldScene:NO target:_current],*b=[self staticBackgroundKey:previous oldScene:NO target:_current];
   if(a&&[a isEqual:b]&&[A(state[@"text"]) isEqual:A(previous[@"text"])]&&(state[@"windowAlphaFixed16"]==previous[@"windowAlphaFixed16"]||[state[@"windowAlphaFixed16"] isEqual:previous[@"windowAlphaFixed16"]])){reuse=YES;stablePhaseReuse=YES;++_stablePhaseReuse;}
  }
 }
 if(overlap)reuse=NO;
 NSUInteger transitionGPUStart=_transitionTextOldGPU+_transitionTextNewGPU;
 NSUInteger croppedDrawsBefore=_croppedGroupDraws;
 NSUInteger backgroundHitsBefore=_backgroundHits,tileBefore=_tileBlendDraws,tileLegacyBefore=_tileBlendLegacyDraws,prefixBefore=_prefixHits,windowBefore=_windowHits,linearTileBefore=_tileSpecializedLinearDraws,manualTileBefore=_tileSpecializedManualDraws,grayLinearBefore=_grayLinearDraws,grayManualBefore=_grayManualDraws,grayStoresBefore=_grayStores;double sceneStart=CACurrentMediaTime();
 if(!reuse){
 _frameImages=[NSMutableDictionary dictionary];
 if(tr&&mode==0){NSString *key=[NSString stringWithFormat:@"%@/%@",S(state,@"runtimeEpoch"),tr[@"id"]];if(![_noiseTransitionKey isEqual:key]){_noiseTransitionKey=key;_oldNoiseFrames=[NSMutableDictionary dictionary];for(NSString *k in _noiseFrames){WOHNoiseFrame *src=_noiseFrames[k],*copy=[WOHNoiseFrame new];copy->timeline=src->timeline;copy.layer=src.layer;copy.profile=src.profile;_oldNoiseFrames[k]=copy;}}if(!old||!tr[@"id"]||D(old[@"movie"])){Note(&issue,@"Missing old scene or unsupported video-frame transition");_captureKey=nil;}
  else if([_captureKey isEqual:key])useOld=YES;
  else {NSString *oldIssue=nil;if([self drawScene:old command:cmd target:_old issue:&oldIssue particleAck:nil oldScene:YES compositeOld:NO merged:nil]){_captureKey=key;useOld=YES;}else{_captureKey=nil;Note(&issue,oldIssue?:@"Old frame incomplete");}}
 }else{_captureKey=nil;_noiseTransitionKey=nil;_oldNoiseFrames=nil;if(tr&&mode!=1)Note(&issue,@"Unsupported transition mode");}
 BOOL transitionMerged=NO;[self drawScene:state command:cmd target:_current issue:&issue particleAck:&particleAck oldScene:NO compositeOld:useOld merged:&transitionMerged];
 NSMutableSet<NSString *> *liveNoise=[NSMutableSet set];for(NSDictionary *snapshot in (old?@[state,old]:@[state]))for(id item in A(snapshot[@"layers"])){NSString *token=S(D(D(item)[@"noise"]),@"token");if(token.length)[liveNoise addObject:[NSString stringWithFormat:@"%@/%@",S(state,@"runtimeEpoch"),token]];}for(NSString *key in [_noiseFrames.allKeys copy])if(![liveNoise containsObject:key])[_noiseFrames removeObjectForKey:key];
 if(useOld&&!transitionMerged){id<MTLRenderCommandEncoder> enc=[self encoder:cmd target:_current clear:NO];if(enc){[self encodeOldTransition:tr state:state encoder:enc];[enc endEncoding];}else Note(&issue,@"Cannot create transition pass");}
 } // unchanged, completed menu background may be reused
 double finalStart=CACurrentMediaTime();_renderTiming.scene.add(finalStart-sceneStart);if(tr)_transitionEncode.add(finalStart-sceneStart);
 id<MTLRenderCommandEncoder> final=[cmd renderCommandEncoderWithDescriptor:pass];if(!final){Note(&issue,@"Cannot create display pass");}else{[final setRenderPipelineState:_displayPSO];auto fitPixels=woh_ios::gameCanvas(drawable.texture.width,drawable.texture.height);MTLViewport vp={fitPixels.x,fitPixels.y,fitPixels.w,fitPixels.h,0,1};[final setViewport:vp];MetalParams p;p.kind=1;auto q=woh_ios::quad(0,0,W,H,0,.5,.5,0,0,1,1);[self encodeQuad:q params:p image:_current palette:_white encoder:final];[self encodeReadingMode:final state:state];[self encodePCMenu:final];[self encodeFrontend:final];[final endEncoding];[cmd presentDrawable:drawable];}
 _renderTiming.finalPass.add(CACurrentMediaTime()-finalStart);
 if(_frameImages){_sceneImages=_frameImages;_frameImages=nil;}
 BOOL usedCroppedGroup=_croppedGroupDraws>croppedDrawsBefore;
 BOOL didPresent=final!=nil;BOOL backgroundReused=_backgroundHits>backgroundHitsBefore;BOOL usedTileBlend=_tileBlendDraws>tileBefore,usedLegacyTileBlend=_tileBlendLegacyDraws>tileLegacyBefore;BOOL usedPrefix=_prefixHits>prefixBefore,usedWindow=_windowHits>windowBefore;BOOL usedLinearTile=_tileSpecializedLinearDraws>linearTileBefore,usedManualTile=_tileSpecializedManualDraws>manualTileBefore;
 BOOL usedGrayLinear=_grayLinearDraws>grayLinearBefore,usedGrayManual=_grayManualDraws>grayManualBefore,builtGray=_grayStores>grayStoresBefore;
 uint64_t dynamicSegment=_dynamicKind&&!self.hidden?_dynamicSegment:0;
 NSInteger dynamicKind=_dynamicKind;
 BOOL usedTransitionGPU=transitionGPUStart!=_transitionTextOldGPU+_transitionTextNewGPU;
 if(issue||!didPresent)_pipelineFirstEligible=NO;else if(!overlap&&!_pipelineFirstEligible)_pipelineFirstEligible=[self canOverlapReveal:state reason:nil];
 BOOL reducedAnimation=dynamicKind==2&&_renderWidth<woh_ios::animation_render::baseSize((int)_baseRenderPreset).width;
 if(reducedAnimation)++_animationLowFrames;
 unsigned slot=_frameBatch.submit();_pipelinePeak=std::max(_pipelinePeak,(NSUInteger)_frameBatch.pending);_busy=YES;_pending=NO;
 __weak SceneView *weakSelf=self;NSString *ackToSend=[particleAck copy];
 double submitAt=CACurrentMediaTime();_renderTiming.cpuEncode.add(submitAt-frameStart);++_renderTiming.submits;if(dynamicSegment)_renderTiming.submit.record(dynamicSegment,submitAt);
 [cmd addCompletedHandler:^(id<MTLCommandBuffer> completed){
  double completedAt=CACurrentMediaTime();
  NSString *gpuError=completed.status==MTLCommandBufferStatusCompleted?nil:(completed.error.localizedDescription?:@"Metal command failed");
  dispatch_async(dispatch_get_main_queue(),^{
   SceneView *v=weakSelf;if(!v)return;
   if(v->_generation==generation){
    ++v->_renderTiming.completed;v->_renderTiming.errors+=gpuError!=nil;
    v->_renderTiming.callbackHop.add(CACurrentMediaTime()-completedAt);
    v->_renderTiming.submitToComplete.add(completedAt-submitAt);
    if(!gpuError&&completed.GPUStartTime>0&&completed.GPUEndTime>=completed.GPUStartTime){double gpuDuration=completed.GPUEndTime-completed.GPUStartTime;v->_renderTiming.gpu.add(gpuDuration);if(usedCroppedGroup)v->_croppedGroupGPU.add(gpuDuration);if(usedLinearTile)v->_tileLinearFrameGPU.add(gpuDuration);if(usedManualTile)v->_tileManualFrameGPU.add(gpuDuration);if(usedGrayLinear)v->_grayLinearFrameGPU.add(gpuDuration);if(usedGrayManual)v->_grayManualFrameGPU.add(gpuDuration);if(builtGray)v->_grayBuildFrameGPU.add(gpuDuration);if(exactWaitReuse)v->_exactWaitFrameGPU.add(gpuDuration);if(stablePhaseReuse)v->_stablePhaseGPU.add(gpuDuration);if(uncachedOverlap)v->_uncachedOverlapGPU.add(gpuDuration);if(usedPrefix)v->_prefixFrameGPU.add(gpuDuration);if(usedWindow)v->_windowFrameGPU.add(gpuDuration);if(usedTileBlend)v->_tileBlendFrameGPU.add(gpuDuration);if(usedLegacyTileBlend)v->_legacyTileBlendFrameGPU.add(gpuDuration);if(backgroundReused)v->_cachedBackgroundGPU.add(gpuDuration);else v->_uncachedBackgroundGPU.add(gpuDuration);if(!dynamicKind)v->_idleSceneGPU.add(gpuDuration);if(dynamicKind==2){if(reducedAnimation)v->_reducedAnimationGPU.add(gpuDuration);else v->_nativeAnimationGPU.add(gpuDuration);}else if(dynamicKind==1)v->_revealGPU.add(gpuDuration);v->_renderTiming.queue.add(completed.GPUStartTime-submitAt);}
   }
   if(!gpuError){++v->_perfCommands;if(didPresent){++v->_perfFrames;if(!issue&&dynamicSegment&&v->_generation==generation&&v->_dynamicSegment==dynamicSegment){v->_dynamicCadence.record(dynamicSegment,completedAt);if(dynamicKind==1)v->_renderTiming.revealComplete.record(dynamicSegment,completedAt);else if(dynamicKind==2)v->_renderTiming.transitionComplete.record(dynamicSegment,completedAt);}}double dt=completed.GPUEndTime-completed.GPUStartTime;if(completed.GPUStartTime>0&&dt>=0&&std::isfinite(dt)){++v->_perfGPUFrames;v->_perfGPUSeconds+=dt;}}
   if(gpuError){if(usedCroppedGroup)v->_croppedGroupFault=YES;v->_materialPSO=nil;v->_grayMaterialPSO=nil;[v->_grayManualPSOs removeAllObjects];[v->_grayLinearPSOs removeAllObjects];v->_multiply21PSO=nil;v->_multiply21ManualPSO=nil;[v->_tileConstantPSOs removeAllObjects];v->_tileBlendPSO=nil;[v->_tileManualPSOs removeAllObjects];[v->_tileLinearPSOs removeAllObjects];[v->_fixedBlendPSOs removeAllObjects];v->_particlePSO=nil;v->_alternateSurfaces=nil;if(usedTransitionGPU&&v->_generation==generation)v->_transitionTextFault=YES;if(v->_persistentGlyphTexture||v->_persistentGlyphPages){v->_persistentGlyphFault=YES;[v resetPersistentGlyphAtlas];[v->_gpuTextPages removeAllObjects];} [v->_gpuTextGroups removeAllObjects];++v->_gpuTextGroupEpoch;v->_pipelineFailure=gpuError;[v clearStaticBackgrounds];v->_captureKey=nil;v->_hasRenderedFrame=NO;v->_renderedSnapshot=nil;}
   // Completion callbacks need not arrive in submission order. Only the
   // newest submission may publish a snapshot or acknowledge the runtime.
   if(v->_frameBatch.latest(slot)){
    v->_pipelineFinish=^{
     SceneView *owner=weakSelf;if(!owner)return;
     NSString *failure=owner->_pipelineFailure?:issue;
     BOOL same=owner->_generation==generation&&owner->_state==state;
     BOOL current=same&&owner->_renderRevision==renderRevision;
     owner->_hasRenderedFrame=(!failure&&owner->_generation==generation&&owner->_renderRevision==renderRevision);
     if(owner->_hasRenderedFrame){owner->_renderedSnapshot=state;owner->_renderedCursorFrame=cursorFrame;}else owner->_renderedSnapshot=nil;
     BOOL again=owner->_pending||!current;owner->_pending=NO;
     if(current&&!failure&&ackToSend.length&&![ackToSend isEqual:owner->_particleAckSent]){owner->_particleAckSent=ackToSend;if(owner.onAction)owner.onAction(@"particlesReady",ackToSend);}
     if(current&&owner.onFrame)owner.onFrame(state,failure);
     if(again)[owner requestSceneDisplay];
    };
   }
   if(!v->_frameBatch.complete(slot))return;
   BOOL retry=v->_frameBatch.submitted>1&&v->_pipelineFailure.length>0;
   if(retry){v->_pipelineFault=YES;v->_pipelineSpare=nil;v->_pending=YES;}
   void (^finish)(void)=v->_pipelineFinish;v->_pipelineFinish=nil;v->_frameBatch.reset();v->_busy=NO;v->_pipelineFirstEligible=NO;v->_pipelineFirstState=nil;
   if(finish)finish();
  });
 }];double commitStart=CACurrentMediaTime();[cmd commit];_renderTiming.commit.add(CACurrentMediaTime()-commitStart);_framePeakMs=std::max(_framePeakMs,(CACurrentMediaTime()-frameStart)*1000);
}
- (UIImage *)saveThumbnail {return [self thumbnailWithCompletion:nil];}
- (BOOL)captureHistoryThumbnail:(void (^)(UIImage *))completion {if(!completion||_historyCaptureBusy)return NO;[self thumbnailWithCompletion:completion];return _historyCaptureBusy;}
- (UIImage *)thumbnailWithCompletion:(void (^)(UIImage *))completion {
 // A completed surface may belong to an older snapshot after a rapid tap or
 // load. Never write it as the new save's thumbnail. Pausing the same scene
 // changes nonvisual fields, so compare the actual render/identity fields.
 if(!_state||!_renderedSnapshot||!_current||!_queue||!_scenePSO)return nil;
 BOOL same=YES;for(auto key:woh_ios::capture_frame::identityFields){NSString *k=[[NSString alloc] initWithBytes:key.data() length:key.size() encoding:NSUTF8StringEncoding];id a=_state[k],b=_renderedSnapshot[k];if(a!=b&&![a isEqual:b]){same=NO;break;}}
 BOOL story=[@[@"play",@"teatime"] containsObject:S(_state,@"scene")]&&S(_state,@"runtimeEpoch").length;
 BOOL moving=D(_state[@"transition"])||D(_state[@"movie"])||D(_renderedSnapshot[@"transition"])||D(_renderedSnapshot[@"movie"]);
 if(!woh_ios::capture_frame::allowed(_hasRenderedFrame,_busy,story,same,moving))return nil;
 constexpr NSUInteger width=320,height=180,stride=1280;
 MTLTextureDescriptor *d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm width:width height:height mipmapped:NO];d.storageMode=MTLStorageModePrivate;d.usage=MTLTextureUsageRenderTarget;
 id<MTLTexture> target=[self.device newTextureWithDescriptor:d];id<MTLBuffer> pixels=[self.device newBufferWithLength:stride*height options:MTLResourceStorageModeShared];id<MTLCommandBuffer> cmd=[_queue commandBuffer];if(!target||!pixels||!cmd)return nil;
 id<MTLRenderCommandEncoder> enc=[self encoder:cmd target:target clear:YES];if(!enc)return nil;MetalParams p;p.kind=1;auto q=woh_ios::quad(0,0,W,H,0,.5,.5,0,0,1,1);[self encodeQuad:q params:p image:_current palette:_white encoder:enc];[enc endEncoding];
 id<MTLBlitCommandEncoder> blit=[cmd blitCommandEncoder];if(!blit)return nil;[blit copyFromTexture:target sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(0,0,0) sourceSize:MTLSizeMake(width,height,1) toBuffer:pixels destinationOffset:0 destinationBytesPerRow:stride destinationBytesPerImage:stride*height];[blit endEncoding];
 UIImage *(^makeImage)(id<MTLCommandBuffer>)=^UIImage *(id<MTLCommandBuffer> finished){if(finished.status!=MTLCommandBufferStatusCompleted)return nil;
 NSData *bytes=[NSData dataWithBytes:pixels.contents length:stride*height];CGDataProviderRef provider=CGDataProviderCreateWithCFData((__bridge CFDataRef)bytes);CGColorSpaceRef cs=CGColorSpaceCreateDeviceRGB();CGImageRef cg=(provider&&cs)?CGImageCreate(width,height,8,32,stride,cs,kCGImageAlphaNoneSkipLast|kCGBitmapByteOrder32Big,provider,NULL,true,kCGRenderingIntentDefault):NULL;UIImage *result=cg?[UIImage imageWithCGImage:cg scale:1 orientation:UIImageOrientationUp]:nil;if(cg)CGImageRelease(cg);if(cs)CGColorSpaceRelease(cs);if(provider)CGDataProviderRelease(provider);return result;};
 if(completion){_historyCaptureBusy=YES;NSUInteger generation=_generation;__weak SceneView *weakSelf=self;[cmd addCompletedHandler:^(__unused id<MTLCommandBuffer> buffer){UIImage *image=makeImage(buffer);dispatch_async(dispatch_get_main_queue(),^{SceneView *s=weakSelf;if(!s)return;s->_historyCaptureBusy=NO;completion(s->_generation==generation?image:nil);if(s->_requestedRenderWidth)[s requestSceneDisplay];});}];[cmd commit];return nil;}
 [cmd commit];[cmd waitUntilCompleted];return makeImage(cmd);
}
- (NSString *)textPerformanceDiagnostic {
 NSString *base=[NSString stringWithFormat:@"Text builds %lu / hits %lu / background reuse %lu\nText draw avg %.1f ms / upload avg %.1f ms / peak %.1f ms\nCPU frame encode peak %.1f ms (includes image loads)\nGPU text atlas: builds %lu / hits %lu / frames %lu / fallback %lu\nGPU text build avg %.1f ms / peak %.1f ms / encode avg %.1f ms\nGPU text last: %@\nGPU opacity groups: frames %lu / builds %lu / hits %lu / budget 16 MiB\nGPU fallback reasons: %@\nBackground eligible %lu / misses %lu\nBackground block reasons: %@\nFrame pipeline: %@ / overlap %lu / deferred %lu / peak in-flight %lu\n%@",(unsigned long)_textBuilds,(unsigned long)_textHits,(unsigned long)_backgroundHits,_textBuilds?_textDrawMs/_textBuilds:0.,_textBuilds?_textUploadMs/_textBuilds:0.,_textPeakMs,_framePeakMs,(unsigned long)_gpuTextBuilds,(unsigned long)_gpuTextHits,(unsigned long)_gpuTextFrames,(unsigned long)_gpuTextFallbacks,_gpuTextBuilds?_gpuTextBuildMs/_gpuTextBuilds:0.,_gpuTextPeakMs,_gpuTextFrames?_gpuTextEncodeMs/_gpuTextFrames:0.,_gpuTextLast?:@"—",(unsigned long)_gpuTextGroupedFrames,(unsigned long)_gpuTextGroupBuilds,(unsigned long)_gpuTextGroupHits,RenderReasons(_gpuTextReasons),(unsigned long)_backgroundEligible,(unsigned long)_backgroundMisses,RenderReasons(_backgroundReasons),_pipelineFault?@"disabled after Metal error":([NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableFramePipeline"]?@"off":@"on"),(unsigned long)_pipelineOverlaps,(unsigned long)_pipelineDefers,(unsigned long)_pipelinePeak,[_textRenderer rasterCacheDiagnostic]];
 base=[base stringByAppendingFormat:@"\nParticle suffix background reuse: %lu",(unsigned long)_particleBackgroundHits];
 base=[base stringByAppendingFormat:@"\nGPU transition text: %@ / old GPU %lu/%lu / current GPU %lu/%lu",_transitionTextFault?@"disabled after Metal error":([NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableGPUTransitionText"]?@"off":@"on"),(unsigned long)_transitionTextOldGPU,(unsigned long)_transitionTextOldAttempts,(unsigned long)_transitionTextNewGPU,(unsigned long)_transitionTextNewAttempts];
 base=[base stringByAppendingFormat:@"\nGPU glyph draws: %@ / actual %lu / legacy equivalent %lu / buffered batches %lu / allocated %.2f MiB / allocation failures %lu",[NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableGlyphDrawBatch"]?@"off":@"on",(unsigned long)_glyphDrawCalls,(unsigned long)_glyphLegacyDrawCalls,(unsigned long)_glyphBufferedBatches,_glyphBufferBytes/1048576.,(unsigned long)_glyphBufferFailures];
 base=[base stringByAppendingFormat:@"\nGPU vertex pool: %@ / hits %lu / allocations %lu / fallback %lu / allocated %.2f MiB / resident %.2f MiB / busy %lu/%lu",[NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableGlyphVertexPool"]?@"off":@"on",(unsigned long)_glyphPoolHits,(unsigned long)_glyphPoolAllocations,(unsigned long)_glyphPoolFallbacks,_glyphPoolAllocationBytes/1048576.,_glyphPool.bytes()/1048576.,(unsigned long)_glyphPool.busyCount(),(unsigned long)woh_ios::glyph_pool::slots];
 return [base stringByAppendingFormat:@"\nPersistent glyph atlas: %@ / pages %lu / hits %lu / uploads %lu (%.2f MiB) / rotations %lu / fallback %lu / resident slots %lu",_persistentGlyphFault?@"disabled after Metal error":([NSUserDefaults.standardUserDefaults boolForKey:@"woh.disablePersistentGlyphAtlas"]?@"off":@"on"),(unsigned long)_persistentGlyphPages,(unsigned long)_persistentGlyphHits,(unsigned long)_persistentGlyphUploads,_persistentGlyphBytes/1048576.,(unsigned long)_persistentGlyphRotations,(unsigned long)_persistentGlyphFallbacks,(unsigned long)_persistentGlyphSlots.count];
}
- (NSString *)sessionPerformanceDiagnostic {
 const auto& t=_imageTotals;const auto& d=_dynamicCadence;
 NSString *cacheRate=t.count()?[NSString stringWithFormat:@"%.1f%%",t.cachePercent()]:@"—";
 NSString *rescue=t.warm+t.cold?[NSString stringWithFormat:@"%.1f%%",t.warmRescuePercent()]:@"—";
 NSString *cadence=d.intervals?[NSString stringWithFormat:@"%.1f FPS / avg %.2f ms / peak %.2f ms",d.fps(),1000*d.totalSeconds/d.intervals,1000*d.peakSeconds]:@"—";
 return [NSString stringWithFormat:@"Session image lookups: normal %llu / warm %llu / cold %llu / warm produced %llu / total cache %@ / warm rescue %@\nDynamic completion cadence: %@ / frames %llu / intervals %llu / >33.3ms %llu / >50ms %llu",(unsigned long long)t.normal,(unsigned long long)t.warm,(unsigned long long)t.cold,(unsigned long long)t.produced,cacheRate,rescue,cadence,(unsigned long long)d.completed,(unsigned long long)d.intervals,(unsigned long long)d.over33,(unsigned long long)d.over50];
}
- (NSString *)pipelineTimingDiagnostic {
 const auto& p=_renderTiming;
 NSMutableArray<NSString *> *rates=[NSMutableArray array];
 auto rate=[&](NSString *name,const woh_ios::DynamicCadence& c){[rates addObject:[NSString stringWithFormat:@"%@: %@ (%llu intervals)",name,c.intervals?[NSString stringWithFormat:@"%.1f FPS",c.fps()]:@"—",(unsigned long long)c.intervals]];};
 rate(@"DisplayLink",p.display);rate(@"Runtime tick",p.tick);rate(@"request",p.request);rate(@"draw callback",p.draw);rate(@"submit",p.submit);rate(@"completion",_dynamicCadence);rate(@"reveal completion",p.revealComplete);rate(@"transition/animation completion",p.transitionComplete);
 NSMutableArray<NSString *> *timings=[NSMutableArray array];
 auto time=[&](NSString *name,const woh_ios::render_timing::Timing& t){[timings addObject:[NSString stringWithFormat:@"%@: %.2f/%.2f ms (n=%llu, >16.7/>50 %llu/%llu)",name,t.avgMs(),t.peakMs(),(unsigned long long)t.count,(unsigned long long)t.over16,(unsigned long long)t.over50]];};
 time(@"drawable+pass",p.drawable);time(@"scene encode",p.scene);time(@"final pass",p.finalPass);time(@"CPU precommit",p.cpuEncode);time(@"commit call",p.commit);time(@"GPU execution",p.gpu);time(@"submit-to-GPU start",p.queue);time(@"submit-to-complete",p.submitToComplete);time(@"completion-to-main",p.callbackHop);time(@"animation GPU reduced",_reducedAnimationGPU);time(@"animation GPU ordinary",_nativeAnimationGPU);time(@"reveal GPU",_revealGPU);time(@"surface resize",_resizeTiming);time(@"particle CPU encode",_particleEncode);time(@"transition scene CPU",_transitionEncode);time(@"cached-background frame GPU",_cachedBackgroundGPU);time(@"other frame GPU",_uncachedBackgroundGPU);time(@"idle frame GPU",_idleSceneGPU);time(@"cold image main",_coldImageTiming);time(@"tile blend frame GPU",_tileBlendFrameGPU);time(@"legacy 19/21/22 frame GPU",_legacyTileBlendFrameGPU);time(@"prefix cache frame GPU",_prefixFrameGPU);time(@"window cache frame GPU",_windowFrameGPU);time(@"specialized linear tile frame GPU",_tileLinearFrameGPU);time(@"specialized manual tile frame GPU",_tileManualFrameGPU);time(@"exact wait reuse frame GPU",_exactWaitFrameGPU);time(@"stable phase reuse frame GPU",_stablePhaseGPU);time(@"uncached overlap frame GPU",_uncachedOverlapGPU);time(@"gray linear frame GPU",_grayLinearFrameGPU);time(@"gray manual frame GPU",_grayManualFrameGPU);time(@"gray conversion frame GPU",_grayBuildFrameGPU);time(@"cropped text group frame GPU",_croppedGroupGPU);
 NSString *animation=[NSString stringWithFormat:@"Animation render: preset %ld / lock %@ / activity %@ / active %lux%lu / reduced frames %lu / switches %lu / surface reuse %lu / surface allocations %lu / resize failures %lu / alternate sets %d / transition overlaps %lu / transition background hits %lu",(long)_animationRenderPreset,_animationRenderLock?@"on":@"off",_animationActivityReason?:@"idle",(unsigned long)_renderWidth,(unsigned long)_renderHeight,(unsigned long)_animationLowFrames,(unsigned long)_sizeSwitches,(unsigned long)_surfaceReuse,(unsigned long)_surfaceAllocations,(unsigned long)_sizeFailures,_alternateSurfaces.count==4?1:0,(unsigned long)_animationOverlaps,(unsigned long)_transitionBackgroundHits];
 NSString *diagnostic=[[NSString stringWithFormat:@"Dynamic pipeline cadence: %@\nPipeline timings avg/peak (all scene frames): %@\nPipeline counts: requests %llu / draw callbacks %llu / submits %llu / completions %llu / errors %llu / missing drawable %llu / dynamic clock skips %llu\nPipeline defer reasons: %@",[rates componentsJoinedByString:@" / "],[timings componentsJoinedByString:@" / "],(unsigned long long)p.requests,(unsigned long long)p.draws,(unsigned long long)p.submits,(unsigned long long)p.completed,(unsigned long long)p.errors,(unsigned long long)p.noDrawable,(unsigned long long)p.clockSkips,RenderReasons(_pipelineBlockReasons)] stringByAppendingFormat:@"\n%@\nParticle batches: %@ / sprites %lu / draws %lu / instanced sprites %lu\nPlain-layer hardware bilinear draws: %lu",animation,(_particlePSO&&![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableParticleBatch"])?@"on":@"legacy",(unsigned long)_particleSpritesDrawn,(unsigned long)_particleDrawCalls,(unsigned long)_particleBatchedSprites,(unsigned long)_linearFastDraws];
 diagnostic=[diagnostic stringByAppendingFormat:@"\nFixed scene blends: %lu / modes %@ / legacy modes %@\nQuiet scene reuse: %lu\nBackground key changes: %@",(unsigned long)_fixedBlendDraws,RenderReasons(_fixedBlendModes),RenderReasons(_legacyBlendModes),(unsigned long)_quietSceneReuse,RenderReasons(_backgroundChanges)];
 diagnostic=[diagnostic stringByAppendingFormat:@"\nTile material optimization: %@ / compute %@ / constant PSOs %lu / multiply PSO linear %@ manual %@ / constant draws %lu / multiply linear %lu manual %lu / cache hits %lu / stores %lu / evictions %lu / entries %lu / accounted %.2f MiB / manual input reasons %@",_materialEnabled?@"on":@"off",_materialPSO?@"yes":@"no",(unsigned long)_tileConstantPSOs.count,_multiply21PSO?@"yes":@"no",_multiply21ManualPSO?@"yes":@"no",(unsigned long)_materialConstantDraws,(unsigned long)_materialMultiplyDraws,(unsigned long)_materialMultiplyManualDraws,(unsigned long)_materialHits,(unsigned long)_materialStores,(unsigned long)_materialEvictions,(unsigned long)_materialTextures.count,_materialBytes/1048576.,RenderReasons(_materialReasons)];
 diagnostic=[diagnostic stringByAppendingFormat:@"\nRenderer source: 458 / Gray material: %@ / compute %@ / manual PSOs %lu / linear PSOs %lu / manual draws %lu / linear draws %lu / gray stores %lu / gray hits %lu / eager stores %lu / admission %@ / candidate entries %lu / cooldown entries %lu / largest gray source %.2f MP / budget 96 MiB (output only; 128 metadata candidates)",_grayEnabled?@"on":@"off",_grayMaterialPSO?@"yes":@"no",(unsigned long)_grayManualPSOs.count,(unsigned long)_grayLinearPSOs.count,(unsigned long)_grayManualDraws,(unsigned long)_grayLinearDraws,(unsigned long)_grayStores,(unsigned long)_grayHits,(unsigned long)_grayEagerStores,RenderReasons(_materialAdmission),(unsigned long)_materialCandidates.count,(unsigned long)_materialRetryAfter.count,_grayMaxSourcePixels/1000000.];
 diagnostic=[diagnostic stringByAppendingFormat:@"\nTile scene blends: %@ / draws %lu / modes %@ / legacy 19/21/22 %lu / avoided logical copy pixels %llu",(_tileBlendPSO&&![NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableTileSceneBlend"])?@"on":@"legacy",(unsigned long)_tileBlendDraws,RenderReasons(_tileBlendModes),(unsigned long)_tileBlendLegacyDraws,(unsigned long long)_tileBlendCopyPixels];
 diagnostic=[diagnostic stringByAppendingFormat:@"\nSpecialized tile shaders: linear PSOs %lu / manual PSOs %lu / hardware linear draws %lu / specialized manual draws %lu / generic draws %lu\nSpecialized tile modes: hardware %@ / manual %@ / generic %@\nExact frame-wait reuse: %lu",(unsigned long)_tileLinearPSOs.count,(unsigned long)_tileManualPSOs.count,(unsigned long)_tileSpecializedLinearDraws,(unsigned long)_tileSpecializedManualDraws,(unsigned long)_tileGenericDraws,RenderReasons(_tileLinearModes),RenderReasons(_tileManualModes),RenderReasons(_tileGenericModes),(unsigned long)_exactWaitReuse];
 diagnostic=[diagnostic stringByAppendingFormat:@"\nFrame scheduling 457: uncached overlap %@ / submits %lu / stable phase reuse %@ / draws %lu",[NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableUncachedFrameOverlap"]?@"off":@"on",(unsigned long)_uncachedOverlaps,[NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableStablePhaseReuse"]?@"off":@"on",(unsigned long)_stablePhaseReuse];
 diagnostic=[diagnostic stringByAppendingFormat:@"\nScene composition 458: cropped text groups %@ / builds %lu / hits %lu / draws %lu / avoided logical allocation pixels %llu / recurrent background admissions %lu",(_croppedGroupFault||[NSUserDefaults.standardUserDefaults boolForKey:@"woh.disableCroppedTextGroups"])?@"off":@"on",(unsigned long)_croppedGroupBuilds,(unsigned long)_croppedGroupHits,(unsigned long)_croppedGroupDraws,(unsigned long long)_croppedGroupPixelsSaved,(unsigned long)_recurrentBackgroundAdmissions];
 diagnostic=[diagnostic stringByAppendingFormat:@"\nLayered background: %@ / prefix hits %lu / stores %lu / roots skipped %lu / evictions %lu / entries %lu / window hits %lu / stores %lu / evictions %lu / entries %lu",LayeredBackgroundEnabled()?@"on":@"off",(unsigned long)_prefixHits,(unsigned long)_prefixStores,(unsigned long)_prefixRootsSkipped,(unsigned long)_prefixEvictions,(unsigned long)_prefixOrder.count,(unsigned long)_windowHits,(unsigned long)_windowStores,(unsigned long)_windowEvictions,(unsigned long)_windowOrder.count];
 return [diagnostic stringByAppendingFormat:@"\nBackground cache: entries %lu / %.2f MiB / stores %lu / evictions %lu / inline hits %lu\nMerged transition passes: %lu / bounded text groups: %lu\nBlend region copies: %lu / avoided pixels %llu\nTransition warm gate: waits %lu / timeout while decoding %lu",(unsigned long)_backgroundOrder.count,_backgroundBytes/1048576.,(unsigned long)_backgroundStores,(unsigned long)_backgroundEvictions,(unsigned long)_backgroundInlineHits,(unsigned long)_mergedTransitions,(unsigned long)_boundedTextGroups,(unsigned long)_blendRegionCopies,(unsigned long long)_blendCopyPixelsSaved,(unsigned long)_transitionWarmWaits,(unsigned long)_transitionWarmTimeouts];
}
- (NSDictionary<NSString *,NSNumber *> *)takePerformanceSample {NSDictionary *sample=@{@"dynamicFPS":@(_dynamicCadence.fps()),@"dynamicIntervals":@(_dynamicCadence.intervals),@"warmRescuePercent":@(_imageTotals.warmRescuePercent()),@"warmRescueDemand":@(_imageTotals.warm+_imageTotals.cold),@"frames":@(_perfFrames),@"commands":@(_perfCommands),@"loadingImages":@(_warmBusy?1:0),@"failedImages":@(_failedImages.count),@"gpuFrames":@(_perfGPUFrames),@"gpuSeconds":@(_perfGPUSeconds),@"renderWidth":@(_renderWidth),@"renderHeight":@(_renderHeight),@"cacheHits":@(_cacheHits),@"cacheMisses":@(_cacheMisses),@"warmHits":@(_warmCacheHits),@"warmLoads":@(_warmLoads),@"warmBytes":@(_warmBytes),@"warmCandidates":@(_warmCandidateCount),@"warmAttempted":@(_warmAttemptCount),@"warmFailures":@(_warmFailures),@"warmOversize":@(_warmOversizeSkips)};_perfFrames=_perfGPUFrames=_perfCommands=0;_perfGPUSeconds=0;_cacheHits=_cacheMisses=_warmCacheHits=_warmLoads=_warmBytes=0;return sample;}
- (void)retryFrame {++_renderRevision;_renderedSnapshot=nil;[self requestSceneDisplay];}
- (void)retryFailedImages {[self clearStaticBackgrounds];[_failedImages removeAllObjects];_captureKey=nil;_hasRenderedFrame=NO;[self retryFrame];}
- (void)hardwareHover:(UIHoverGestureRecognizer *)g {if(g.state==UIGestureRecognizerStateBegan||g.state==UIGestureRecognizerStateChanged)[self mouseHoverAt:[g locationInView:self] playSound:YES];else if(g.state==UIGestureRecognizerStateEnded||g.state==UIGestureRecognizerStateCancelled)[self mouseLeave];}
- (void)mouseLeave {if(!_titleHoverActive||_titleHoverRow<0)return;_titleHoverRow=-1;++_renderRevision;_renderedSnapshot=nil;[self requestSceneDisplay];}
- (void)mouseHoverAt:(CGPoint)p playSound:(BOOL)playSound {
 if(_titleMenuSuppressed||![S(_state,@"scene") isEqual:@"title"]||D(_state[@"transition"])){[self mouseLeave];return;}
 auto fit=woh_ios::gameCanvas(self.bounds.size.width,self.bounds.size.height);if(!fit.contains(p.x,p.y)){[self mouseLeave];return;}
 std::array<bool,6> enabled{};NSArray *actions=A(_state[@"actions"]);for(NSUInteger i=0;i<actions.count&&i<6;++i){NSDictionary *a=D(actions[i]);enabled[i]=a&&(!a[@"enabled"]||[a[@"enabled"] boolValue]);}
 int row=woh_ios::titleHoverRow(woh_ios::designX(fit,p.x),woh_ios::designY(fit,p.y),enabled);
 if(_titleHoverActive&&_titleHoverRow==row)return;_titleHoverActive=YES;_titleHoverRow=row;if(playSound&&row>=0)WOHPostSystemSound(self,woh_ios::SystemSound::Choose);++_renderRevision;_renderedSnapshot=nil;[self requestSceneDisplay];
}
- (void)tapped:(UITapGestureRecognizer *)g {[self mouseClickAt:[g locationInView:self]];}
- (void)mouseClickAt:(CGPoint)p {if(!self.onAction||!_state)return;auto fit=woh_ios::gameCanvas(self.bounds.size.width,self.bounds.size.height);if(!fit.contains(p.x,p.y))return;p=CGPointMake(woh_ios::designX(fit,p.x),woh_ios::designY(fit,p.y));for(NSDictionary *a in A(_state[@"actions"])){if(CGRectContainsPoint(CGRectMake(N(a,@"x",0),N(a,@"y",0),N(a,@"w",0),N(a,@"h",0)),p)){if(!a[@"enabled"]||[a[@"enabled"] boolValue])self.onAction(@"action",S(a,@"id"));else if(!_titleMenuSuppressed&&[S(_state,@"scene") isEqual:@"title"]&&!D(_state[@"transition"]))WOHPostSystemSound(self,woh_ios::SystemSound::Unable);return;}}if([S(_state,@"scene") isEqual:@"play"]&&![D(_state[@"inputRegion"])[@"active"] boolValue]&&![D(_state[@"inputRegion"])[@"enabled"] boolValue]&&![D(_state[@"inputRegion"])[@"readyPending"] boolValue]&&!D(_state[@"choice"])){if(p.y<104&&!D(_state[@"movie"]))self.onAction(@"readingPanel",@"");else self.onAction(@"advance",@"");}}
@end
