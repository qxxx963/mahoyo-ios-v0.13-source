# Stage 20 / Build 351 — font pipeline and locale consistency

## Production changes
- A shared language-aware CoreText/UIKit fallback is used for save details, textual menu labels, confirmation windows and history/ruby. Original menu artwork is unchanged. Locale and font revision are included in raster-label cache keys; overlay language follows the settings/game locale. A locale change invalidates history text. Imported-font refresh requests scene/menu redraw. Invalid or absent language defaults to zh-Hans within the four supported iOS locales.
- Reject a font registration failure if CoreText is resolving a different font with the same PostScript name. A repeated registration is accepted only when the registered font URL matches the requested local file. A TTC still uses its first descriptor. No new in-game UI.
- Nonfinite audio gain envelopes now return zero instead of forwarding NaN/infinity to audio gain. No system-sound or alternate-BGM controls have been falsely enabled.
- Build number 351. Runtime core sources byte-identical to Build 350; save format unchanged. Simplified Chinese remains the first-launch default. Previously removed Apply and Cancel settings buttons remain absent.

## Original bitmap font research (host-side foundation, not live renderer)
- `NativeFontIndex.h` parses the decoded CCIT index with UTF-8 scalar validation, glyph-index uniqueness, bounded record counts, optional 20-byte page/x/y/w/h rectangles, and bounds checks. `cell` and `outline` support the reference normal grid (14x7 cells of 73px per 1024px page, second layer at y+512). These are validated on the available Simplified Chinese reference assets, not a claim about all engine font modes.
- `NativeFontAtlas.h` implements an isolated palette normalization for the observed PC reference font pages (MZP kind 1/depth 1, 1024x1024 single tile). Existing generic MZP decoder does not swizzle depth 1, resulting in incorrect opaque backgrounds in these font samples. Reorder 8-entry groups within each 32-entry palette block in a private copy before using the existing decoder. Other game artwork and the runtime codec remain untouched.
- Reference source is the locally supplied WoH_CHS reverse-engineering tree, `unpack/data00100`; its CCIT files and font pages were inspected, but the user's complete Steam data00100.hfa is not available here for independent provenance verification. The standalone game data00000.hfa contains 1094 image assets (571 MZP, 523 CBG), no audio files or font tables. No font files, game archives or executable included in source package.
- Original live font size, baseline, letter advances, punctuation/line breaks, style selection, and CoreText/Metal composition still need engine verification. Current gameplay continues using the existing CoreText path, with the locale/fallback fixes above. No claim that the original bitmap font is active in Build 351.

## Reproduce host checks
From source root, with the locally owned unpacked reference data directory supplied separately:

```
g++ -std=c++17 -O2 -Iruntime ios/NativeFontIndexTests.cpp runtime/asset_codecs.cpp -o /tmp/font-index-test
/tmp/font-index-test /path/to/unpacked/data00100
g++ -std=c++17 -O2 -Iios -Iruntime ios/reference/font_sample.cpp runtime/asset_codecs.cpp -o /tmp/font-sample
/tmp/font-sample /path/to/unpacked/data00100 /private/sample-output
```

- 16 decoded CCIT files, 14,203 character mappings, 4,793 explicit rectangles across four language sets. Synthetic truncated/invalid records rejected.
- 53 Chinese pages decoded with the new targeted palette correction; 4,976 Chinese glyph fill/outline bounds, 1,625 explicit Chinese rects and 5 title glyphs checked. Sample alpha pixels in the corrected fill/outline crops exactly match 53,290 alpha pixels in the local reference PNGs. First nonempty-only probe exposed the opaque-mask bug, so tests now require both transparent and nonzero alpha and outline coverage no smaller than the fill.
- 12 portable frontend test programs rebuilt and run, including native text parser/reveal reference (12 cases, 78 tokens, 540 ruby samples), audio settings math, and prior frontend modules. Existing Build 350 real-atlas binary rerun: 295 actual decoded images, 2597 nonempty bounded crops. Existing Build 350 runtime regression and language tests rerun (95 runtime files verified byte-identical). Logs in validation-v033-stage20.
- UIKit/CoreText/Metal code not compiled in this Linux environment: no Xcode/iOS SDK or real iPhone. The font sample is host-generated visual evidence, not a gameplay screenshot. The previously generated title and UI comparisons are historical and unchanged.
- Reference visual search: Steam simplified-Chinese store page confirms game release/language, but no independently confirmed Simplified Chinese PC text screenshot suitable for exact metrics was obtained. PS4 official review text screenshot is only a cross-platform style reference: https://blog.ja.playstation.com/2022/11/03/20221103-mahoyo/ . System audio, alternate BGM, actual historical thumbnails, exact original baseline/advance/rendering, and iOS integration remain open.
