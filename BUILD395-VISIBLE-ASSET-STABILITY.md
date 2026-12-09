# Build 395 — visible asset stability

Based on Build 394 (lower-centered Extra menu). A Build 392 device report stopped at `C_7.chs`, PC 3860, `transitionReady`, with three pending images, zero failed images and no completed display frames. This is consistent with the new visible-image asynchronous wait path; the report does not prove which resource or cache eviction caused it.

## Changes
- Restore synchronous visible image cache misses, including when the advisory prefetch worker happens to be decoding the same file. The visible path no longer waits on a background callback.
- Keep bounded HFA image sampling and original-source coordinates. Ordinary in-bounds assets keep sample 1; oversized assets still use a safe sample. Existing missing-asset fallback remains.
- Hold strong references for images used by the current encoded scene and the previous encoded scene during construction of the next frame. Release obsolete pins after encoding and clear pins on root change or memory warning. This avoids depending on NSCache retention for a visible resource.
- Keep advisory asynchronous warming, but do not start another warm job during `transitionReady`; an already-started job may finish and may duplicate a visible load. Warm completion does not trigger redraw loops.
- Remove the old pending-image render branch and the silent diagnostic suppression. Do not forge a Runtime transition acknowledgment; successful Metal completion still uses the existing acknowledgment path. Other rendering failures can still block progression and are reported.
- Add last/peak visible image load name, wall-clock duration, texture dimensions, sample, and outcome to copied diagnostics, plus pinned image count/estimated bytes and prefetch busy state. The manual retry button also clears memoized image failures.
- Update Info.plist and copied diagnostic to Build 395. Preserve Build 392 HUD, gray drawer handle, Build 394 menu position, and VM/JIT settings.

## Validation and limits
Seven host C++ test programs built and passed from this tree: ImageTexturePolicyTests, PerformanceHUDPolicyTests (167 checks), ToolsDrawerTests (99 combinations/layouts), PCFrontendLayoutTests, PCMenuMotionTests, asset_sampling_tests (50 checks), and PackedAssetsTests. Source integration guards passed (12 checks). No Xcode/iOS SDK, original game HFA files, or physical iPhone available. This does not establish iOS compile success, actual C_7/C_8 progression, memory use or FPS. Synchronous cache misses can temporarily block the main thread; scene pins can increase peak memory. Test both previously failing script positions on device before further optimization.
