# v0.33 Stage 15 / Build 346

PC Steam remaster fidelity first. Search for platform-identified actual screenshots and use original assets and executable evidence; Switch knife is explicitly a secondary reference. Do not add replacement controls absent from the original. Earlier comparison images are historical, not newly captured device screenshots.

## Music
- MusicNative.h: 56 title/composer table rows at PC unpacked EXE RVA 0x57f620, stride 56. Native title/composer position constants (952,972), (832,932), title height 70, composer 500x56; see validation-v033-stage15/verify_music_native.py for exact binary checks. Anchors are not independently verified texture alignment or device measurements.
- Original state atlases replace invented track outline; display title/composer when playing, localized guide and touch return at top right replace self-drawn Back footer. Both drawing paths updated. Page counts 24/24/8 preserved. Third atlas group 536x656, first two 1072x1024. Missing assets retain fallback; locked tracks blank. Native animation and exact page atlas selection remain pending. Full-atlas caching may increase memory; profile on device.

## Tea time and archive
- Tea time uses original four-state assets and right-hand placement, from Switch knife reference rather than proven PC anchors: x1528, y526/638/750/872; right-edge clip, both themes. Save opens picker directly, no extra save/back panel; return transition still requires UIKit device testing.
- Archive scrolling now measures through last unlocked book index, not unlocked count, so gaps do not make later books unreachable. Existing Switch-derived geometry remains; no assertion of exact PC layout.

## Validation
Six portable C++ frontend tests rebuilt and passed (layout, sprites, archive shelf, extra frontend, history frontend, settings math). Tea time test: 109 checks. Real HFA: 279 actual decode operations, 2530 nonempty bounded crops across languages; repetitions included. Archive asset test: 69 images, 80 book-state crops. PC music verification: 56 rows, 4 position constants, 3 crop dimensions. Runtime directory unchanged vs Build 345; existing runtime regression executable rerun, not rebuilt. See validation-v033-stage15 logs. Xcode, Metal/UIKit runtime, memory profiling and iPhone testing not available. PC screenshots for music/archive/tea could not be independently identified; static preview compositions are not PC or device captures. Tea uses demo backgrounds; music sample unlock/play state. Old music comparison is Stage 3 historical preview. Historical title/save/settings/gallery/history/dialogs are unchanged this round.

No commercial HFA or EXE bundled. Prior source remains untouched.
