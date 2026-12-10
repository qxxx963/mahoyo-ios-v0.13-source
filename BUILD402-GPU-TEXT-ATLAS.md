# Build 402 — experimental GPU text atlas

Based directly on Build 401. The normal single-item play text path can now use a bounded immutable 2048×2048 page atlas, with original CoreText layout, fill and outline drawn once when the text content changes. Metal draws visible glyph quads and applies the current reveal/read opacity. Consecutive same-opacity quads are batched; no new shader or VM execution behavior is required. The dialogue window is cached separately. Atlas cache target is 32 MiB, up to four pages; memory warnings, asset changes and font changes clear it.

The GPU path is enabled by default; toggle **GPU 文字渲染（试验）** in the runtime tools to immediately return to the Build 401 path. Settings persist. Unsupported text (including multi-character ruby bases, complex glyphs, scroll, overlapping translucent groups, experimental bitmap fonts and transition frames) falls back. Single-base ruby uses the same CoreText run and reveal timing. First atlas creation still costs CPU time, and content changes can rebuild the atlas; no cross-page glyph cache or future-script lookahead is implemented. No claim of pixel-exact iOS behavior or improved device FPS is made until tested.

Background reuse: allow deterministic ordinary blend modes while continuing to exclude wave, noise, windows, particles, transitions and other special states. Invalidate the background cache on Metal command failure. Track eligibility and misses separately.

Diagnostic additions: GPU atlas builds, hits, frames, fallback, average and peak build time, average frame encode time (including preparation outside atlas build), most recent path, background eligibility and misses. Existing Text builds/hits still count the old texture path, including separately cached dialogue-window textures.

Host tests run on Linux with g++ -std=c++17 -O2: GPUTextAtlasTests (41077 cases + opacity checks), NativeTextTests (17100 reveal cases and reference corpus), DialogueFrameTests, ReadingCursorTests, ReadingModeTests, ImageTexturePolicyTests, ToolsDrawerTests. These do not exercise UIKit/CoreText/Metal on iOS. Xcode/iPhone build and visual/performance comparison remain required.
