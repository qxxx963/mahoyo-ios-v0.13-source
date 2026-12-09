# Build 398 — Adjustable prefetch cache

- Adds a launcher-tools slider for the warm/prefetch cache budget.
- Range: 64–512 MiB in 8 MiB steps; default remains 256 MiB.
- The chosen value is saved in `NSUserDefaults` (`woh.warmCacheBudgetMiB`) and restored when `SceneView` is created.
- Applies to `NSCache.totalCostLimit`; this is an advisory cache budget, not a hard process-memory cap. iOS may evict entries earlier under memory pressure.
- The single-image prefetch decode limit remains 64 MiB. Ordinary visible-image synchronous fallback and the existing scene-transition path are unchanged.
- The slider refreshes prefetch candidates when the user releases it; changes are also applied live while dragging.
