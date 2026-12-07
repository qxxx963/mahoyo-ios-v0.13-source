# v0.33 Stage 11 — Build 342

## CG gallery focus and viewer behavior
- Preserve the Stage 10 PC-confirmed 401 groups, 21 pages, grid anchors and BG_load background. Re-ran the PC EXE checker against the supplied unpacked executable.
- Use original cg_cursol.cbg (336x189) for persistent focus, including locked tiles, on both Metal and CPU paths. Center inside the existing 344x197 card (provisional placement; not independently verified in PC drawing code). Black backing behind seen thumbnails follows the knife reference.
- Switch knife `knife/src/ui/witch/cg.rs` (wcg_grid_draw, wcg_variant, wcg_order and grid input): tap another valid tile to move focus; tap the focused unlocked tile to open. Locked tiles can receive focus but cannot open or change progress. Previous/next page wraps. Advancing beyond the final seen variant or before the first returns to the focused grid rather than wrapping within the viewer. These behavior changes are Switch-derived, not independently verified against PC input code.
- Add runtime `galleryAction focus` with generation, valid catalog ID and closed-viewer checks. Restore the focused page on re-entry if a focus is retained. On other pages select the first valid position visually. Bounds tightened from 420 to 401 in the catalog and frontend payload. Fixed async thumbnail indexing to use the actual item index rather than the potentially sparse cell index.
- Save format and unlock rules unchanged. No new buttons. Previous stages retained.

## Verification
- Fresh host C++ layout, sprite and extra frontend tests passed (assertions enabled).
- Fresh Release runtime static library built. The optimized runtime test translation unit build was interrupted by the environment (see runtime.txt). Recompiled test translation unit at -O0 against that newly built runtime; full regression suite passed, including new focus and variant-boundary checks (runtime_O0.txt).
- Re-ran Stage 10 atlas executable against local original HFA: 192 decode checks, 1146 bounded nonempty crops; unchanged asset list. Counts include repeated assets.
- No Xcode, Objective-C++ compilation, Metal/device or real PC input behavior testing. No IPA.

## Visual evidence
- New static comparison previews use existing Stage 10 composites plus the original cursor at the current code offset. They are not screenshots. Steam community screenshots (https://steamcommunity.com/app/2052410/screenshots/) and image search did not yield a verified PC CG menu capture. Exact cursor position, page control layout, return hint, crossfade, zoom/pan, decorations and guides remain unverified/not implemented. Do not infer PC fidelity from the Switch behavior.
- Earlier title/save/music/text/audio/voice comparisons are carried forward unchanged; not fresh screenshots or newly modified this stage. Original reference pages previously identified: https://www.vogons.org/viewtopic.php?t=97856 (PC title); https://www.famitsu.com/images/000/280/805/y_635a9c3e44c69.jpg (console settings, not Steam).
