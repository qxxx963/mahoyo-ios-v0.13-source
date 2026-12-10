# Build 403 — Frontend update and Runtime bridge overhead

Based on Build 402. The GPU text atlas, CoreText fallback, render resolution, scene acknowledgement, VM/JIT, input scheduling, and stable visible-image loading are unchanged.

- Clear inactive choice/history panels only once per inactive interval; reopen or runtime reset re-arms cleanup. Avoid repeated hidden history viewport/scrollbar redraws and choice generation resets.
- Avoid redundant button title, input progress/visibility and HUD interaction/visibility writes. Do not skip actual runtime snapshots or renderer acknowledgements.
- Runtime bridge copies UTF-8 JSON bytes directly into NSData instead of NSString-to-NSData conversion. Runtime serialization is unchanged. Native time includes command execution and snapshot serialization; parse time includes the data copy and Foundation JSON parsing.
- Diagnostics: cumulative Runtime bridge count/average native and parse times/parse peak, frontend display callback count/average/peak and skipped inactive cleanup counts. Frontend timing excludes later asynchronous Metal rendering and may include nested callbacks.
- Version 403 in Info.plist and copied diagnostics.

Host validation: FrontendUpdatePolicyTests (65,536 sequences), GPUTextAtlasTests, NativeTextTests, ReadingCursorTests, PerformanceHUDPolicyTests, ToolsDrawerTests, ImageTexturePolicyTests passed. New cleanup test registered in CMake and iOS CI. UIKit/Objective-C++ compilation and real-device FPS remain unverified on Linux. No claim of 60 FPS or full Runtime JSON serialization replacement is made.
