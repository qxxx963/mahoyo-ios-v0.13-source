# Build 387 — fixed render presets and expanded resource prefetch

Based on Build 386. No dynamic resolution policy is present: the selected internal render target remains fixed until the user manually changes the preset.

## Fixed render presets

- Original: 1920x1080 (100% pixels)
- Balanced: 1440x810 (56.25% pixels)
- Performance: 1280x720 (44.44% pixels)
- Power-saving: 960x540 (25% pixels)

The game logic canvas remains 1920x1080. Scene geometry, touch coordinates, menu hit boxes, original UI atlases and final display layout stay in logical coordinates. Metal offscreen targets use the selected physical size and the fragment shader maps target pixels back to logical coordinates for native window masks, global/local waves, noise, and blend rules. The final drawable is still fitted to the same 16:9 canvas. Frontend overlays are composed in the final display pass.

Changing presets allocates a complete replacement target set first, then swaps it after any in-flight command buffer completes. If allocation fails, the prior target set is retained. The choice is stored in `NSUserDefaults` as `woh.renderPreset`; default is original quality. No automatic switching or background quality adaptation.

Approximate memory for four full-screen RGBA8 offscreen surfaces (actual Metal allocation may include implementation-specific overhead):

| Preset | Four surfaces |
|---|---:|
| 1920x1080 | 31.64 MiB |
| 1440x810 | 17.80 MiB |
| 1280x720 | 14.06 MiB |
| 960x540 | 7.91 MiB |

The optional fifth group surface is allocated only when a window-composition path needs it.

## Prefetch changes

- Advisory warm-image window expanded from 8 to 16 resource names.
- Warm texture cache budget increased from 24 MiB to 48 MiB; per-resource decoded image cap remains 16 MiB.
- Small bounded resource ranges may include up to 16 images.
- HFA decode and Metal shared-texture upload are performed on the serial utility queue; cache publication and state/epoch validation remain on the main queue.
- Current visible resources retain the existing synchronous fallback on cache miss. A cancelled/stale prefetch never acknowledges a transition.
- Memory warnings still clear the warm cache. The prefetcher only consumes Runtime-provided preload hints and transparent preload layers; it does not guess future story branches or load arbitrary archives.

## Performance diagnostics

The draggable HUD now reports fixed render resolution, FPS, process memory, process CPU, Metal command-buffer GPU time, image-cache hit rate, warm-cache hits, completed warm loads and bytes warmed. GPU remains an application command-buffer estimate, not whole-device GPU utilization.

## Validation

- Fresh Clang Debug CMake/Ninja host build completed.
- 52/52 CTest suites passed, including the new fixed-resolution model test and expanded 16-image warm-range tests.
- This host validation does not compile Objective-C++ or Metal with Apple SDKs. No Xcode build, IPA, iPhone GPU test, memory-pressure test or device frame-time measurement was performed.
- Manual flower/petal hover art is not changed in this build pending confirmation of the exact reference marker. The archive unread marker `archive_unread_ja.cbg` and gallery focus cursor `cg_cursol.cbg` are distinct assets and must not be conflated.
