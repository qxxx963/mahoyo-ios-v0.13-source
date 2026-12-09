# Build 396 — bounded image prefetch refinement

- Increased the advisory prefetch single-image RGBA limit from 48 MiB to 64 MiB. The measured 5612×2288 image (`img1838.mzp`) decodes to 51,361,024 bytes (48.98 MiB), so it was previously rejected by the 48 MiB gate even though it fits the existing 64 MiB warm cache.
- Kept the prefetch worker serial and bounded; this avoids decoding multiple large images concurrently. Visible-image synchronous fallback and `transitionReady` acknowledgement behavior are unchanged.
- Kept decode and Metal texture upload on the background prefetch queue; only publication into the Objective-C caches and counters occurs on the main queue.
- Added warm candidate/attempt/success/failure/oversize diagnostics, including the last warm result. The performance HUD now distinguishes candidate count from completed preloads.
- Updated the app build number and copied diagnostic version to 396.

This is a targeted improvement for explicitly hinted preload assets. If the runtime supplies no preload hints for a future image, the renderer still uses the Build 395 synchronous fallback; it does not guess future script assets. iOS/Xcode/Metal device behavior and actual frame-time improvement still require an iPhone build and test.

## Validation

- Linux host CMake build completed for all host targets.
- CTest: 54/54 passed, including the new 48.98 MiB warm-image acceptance case and invalid-size/byte-count cases.
- This host build does not compile Objective-C++ `SceneView.mm`, UIKit, Metal, or the iOS bundle. A macOS/Xcode iOS build and on-device performance test are still required.
