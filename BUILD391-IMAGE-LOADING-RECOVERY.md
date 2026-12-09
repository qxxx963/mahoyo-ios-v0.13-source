# Build 391 — oversized image loading and transition recovery

Based on the supplied Build 390 source archive and preserving the gray right-edge tools handle.

## Confirmed source issue

The supplied `image-dimensions.tsv` contains 24,280 image records. Eleven records exceed the previous iOS Metal uploader limits (8192 pixels on either side or 32 Mi pixels total). The reported `img1242_01_01.mzp` is 6632x5102 (33,836,464 pixels), above the 33,554,432-pixel cap. Other flagged resources include `img1800.mzp` (5102x8672), three 13772x1532 panoramas, and `fallnote0.mzp` (13512x187).

The previous visible-image path decoded HFA resources and uploaded their textures synchronously from the render/UI path. Build 387 prefetch also capped each decoded image at 16 MiB, so the large images in this report could not be retained by the warm cache and fell through to synchronous loading.

## Changes

- Added `ImageTexturePolicy.h`: central 8192-side / 32 Mi-pixel limits and a tested integer box-sampling factor.
- Added `PackedAssets::imageForTexture()`: uses the existing streaming `decodeComposed` sampler to decode oversized MZP/CBG images into a texture-safe image without allocating the complete full-resolution RGBA canvas. The original-to-texture scale is retained and applied to layer crops, particle atlas rectangles, frontend atlas cells, and wave mesh geometry so sampling does not invalidate source coordinates.
- All cache-miss scene images now decode and upload on a dedicated serial user-initiated queue. A frame waits without presenting while a required image is pending; successful completion caches the texture and requests a fresh frame.
- Loose PNGs are resized proportionally to the same texture limits using CoreGraphics high-quality interpolation. Original source dimensions and scale ratios are retained so layer crops, particle atlas rectangles, window children, and wave geometry continue to use the right coordinates after sampling.
- Permanent image failures use a small checker placeholder and are recorded as `Assets: Image fallback...` in copied runtime diagnostics. Missing particle sprites are skipped; missing transition masks fall back to a direct scene transition; missing alpha-rule layers are skipped. These fallbacks allow the VM to receive a completed render acknowledgement instead of waiting forever on an unavailable image.
- Warm prefetch now uses bounded image decoding and retains the same source-coordinate scale metadata; it permits up to 48 MiB per prepared image / 64 MiB warm cache.
- Added host tests for image-size policy and updated copied diagnostic label to Build 391.

## Validation and limitations

- Host CMake tests cover the size policy and shared asset decoder path.
- The source archive does not include the user's original HFA archives, so the eleven actual game resources could not be decoded end-to-end here.
- This environment has no Apple iOS SDK, Xcode, Metal runtime, or iPhone device. Objective-C++/Metal compilation, memory pressure, visual quality, and real-device CPU/FPS must still be checked in Xcode on the target device.
- Oversized HFA images use the existing integer box-sampling decoder. For the reported 6632x5102 image this chooses 2x sampling (3316x2551), still above the 1920x1080 logical canvas in both dimensions. Very wide resources are likewise reduced to fit the single-texture path; this build does not implement multi-texture tiling.
- This is an asset-loading and failure-recovery change. It does not change VM instruction budgets, JIT policy, save data, or game script behavior.
