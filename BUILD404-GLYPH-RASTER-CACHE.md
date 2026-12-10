# Build 404 — Cross-page glyph raster reuse (experimental)

Based on Build 403. Retains the GPU text atlas switch, legacy CoreText fallback, scene acknowledgement, single in-flight Metal command buffer, Runtime scheduling, image sampling, and prefetch settings.

- Cache premultiplied RGBA glyph tiles across page builds (NSCache target 24 MiB, 1024 entries). Exact tile-local baseline/ruby positions, dimensions, font faces/revision, language and resolved inks are included in the cache key. No subpixel-position quantization.
- Identical raster keys within a page share one atlas slot. Page atlas still uploaded at page build, and CoreText still lays out each new page. Tile ink bounds and one-pixel padding are retained; clipped tiles trigger fallback. No claim of persistent GPU atlas across pages.
- New tools switch: 跨页字形缓存（试验）, defaults on. Disable it to use the original Build 403 page atlas builder. If the cached builder returns nil, try the old builder; existing CPU renderer remains the ultimate fallback.
- Clear raster caches with font refresh, renderer reset and memory warnings. Diagnostics report tile raster builds, cache hits, and same-page slot reuse since clear. Cache budget is a target, not a hard memory guarantee.
- Linux host tests passed: GlyphRaster (92,565), GPUTextAtlas (41,077), NativeText (17,100 fractional/ruby plus parser), ReadingCursor (8,000), FrontendUpdatePolicy (65,536), PerformanceHUDPolicy (167), ToolsDrawer, ImageTexturePolicy. Tests do not exercise CoreGraphics/CoreText/Metal execution or prove visual equivalence or improved FPS. Cold page construction may be slower because it creates individual bitmap contexts; compare with the independent switch. Xcode/iOS build and device profiling are still required.
- Multi-buffering and speculative script resource lookahead intentionally deferred. No VM, JIT or transition state changes.
