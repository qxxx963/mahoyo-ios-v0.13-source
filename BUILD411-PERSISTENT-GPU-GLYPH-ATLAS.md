# Build 411 — persistent GPU glyph atlas (experimental)

Based on Build 410. Ordinary eligible pages reuse an append-only 2048×2048 RGBA8 Metal texture (16 MiB per generation). Glyph keys retain the Build 410 font, style, color and exact local pixel phase; cached slots supply the ink bounds without re-rasterizing or copying the tile. Only new slots are uploaded. There is no full-page RGBA allocation on a successful persistent build.

- The shared texture is written on the main thread only with no rendering frame in flight. A new page encountered during overlap uses the existing independent-page builder. Existing cached pages can still render during overlap.
- Full atlas: abandon the attempted persistent page, rotate the active generation and use the existing per-page builder for that page. Previously published slots are never overwritten. Retained page/group cache entries and Metal commands may keep older generations alive. The active generation is 16 MiB, not a hard cap on all text memory.
- Memory warnings, root changes and font/renderer setting changes reset the active atlas. After a Metal failure following persistent use, the path is disabled for the current root/session and the page/group caches are cleared.
- `常驻 GPU 字形图集（试验）` in the tools window enables the feature by default and can be disabled independently. Disabling cross-page raster caching also disables this path.
- Diagnostic `Persistent glyph atlas` reports successful pages, cross-page slot hits, new tile uploads and bytes, rotations, fallbacks and resident slots. Existing atlas build timings include all paths.
- No changes to transition acknowledgements, opacity group math, image lookahead, runtime scheduling or VM/JIT.

Host tests run: PersistentGlyphAtlas, GPUTextAtlas, GlyphRaster, FramePipeline, RenderReusePolicy, NativeText, ToolsDrawer. These validate portable logic only. Xcode/Metal compilation, actual font rendering, memory footprint and frame-rate measurements remain unverified.
