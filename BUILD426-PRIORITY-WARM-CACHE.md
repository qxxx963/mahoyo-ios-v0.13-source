# Build 426 (combined 425/426): priority-aware warm image cache

Base: Build 424. Normal visible texture cache, scene/frame pins, VM, audio,
Metal text rendering, and synchronous visible fallback are unchanged.

- Replace only the speculative NSCache with a main-thread dictionary and
  oldest-first insertion order. Admission enforces the configured logical
  RGBA budget and at most 256 entries. Current ordered candidate ranks
  protect more urgent images; stale entries go first (oldest on a tie), then
  lower-ranked candidates. Late completions may use spare capacity only.
- Before launching a serial warm decode, compute its admissible capacity
  (free budget plus strictly lower-priority entries), the configured
  per-image cap, and half of memory headroom above a 256 MiB reserve.
  The existing real decoder header check rejects oversized RGBA before
  allocating pixels. This headroom heuristic is not an RSS guarantee;
  compressed bytes, scratch space, and in-flight GPU resources are separate.
- Keep required byte counts for capacity-blocked candidates. Retry only when
  the available decode limit is large enough. Recheck priority and capacity
  when the worker completes; root/budget/memory-warning epochs still reject
  stale work. No speculative texture is removed until a complete admission
  plan succeeds. On low headroom during active prefetch, clear warm entries;
  the existing memory warning handler also clears the cache.
- Optionally read the existing bounded image dimensions inventory at root
  open. Explicit hints retain their existing precedence. Among the first
  three speculative lookahead names, promote a known >=32 MiB sampled
  image if it is at least twice the first image's estimated size. Unknown
  size hints preserve the original order (if the first estimate is unknown,
  there is no promotion). Estimates influence ordering only; actual decoder
  checks are authoritative. A malformed or absent inventory is nonfatal.
- `Warm resident` reports logical resident count/bytes, evictions/bytes,
  admission and capacity deferrals, pressure clears, blocked candidates and
  promoted-list changes. The existing `Warm total` remains cumulative.

Host verification: WarmCachePolicyTests (100110 checks), SettingsMath,
ImageTexturePolicy, PerformanceHUDPolicy, FramePipeline, GPUTextAtlas,
GlyphDrawBatch, GlyphVertexPool and AudioPreparation. No Xcode, iOS Metal,
full Runtime regression or device test was performed. The heuristic can
prioritize a larger speculative asset ahead of a smaller imminent asset;
compare session warm rescue and dynamic completion cadence on-device.
