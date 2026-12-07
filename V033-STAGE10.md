# v0.33 Stage 10 — Build 341

## CG gallery correction
- 21 pages, 401 valid group cells (20 per page on pages 1–20, one on page 21), not 420. Verified from the supplied unpacked PC EXE, RVA 0x20D628; count uses at 0x1FA4B/0x1FA60.
- Grid coordinates from PC initializer RVA 0x4240 and offset animation paths 0x22DCB, 0x2314B, 0x2379B: x=50+360*column, y=170+216*row. Drawing anchors treated provisionally as upper-left. 344x197 card size and locked atlas crop (8,8,344,197) based on knife, not independently confirmed PC crop.
- PC CG initialization references BG_load.cbg, rather than bg_backlog.cbg. Corrected both Metal and CPU fallback. Only valid cells draw and accept taps. Existing page controls moved above grid to avoid overlap, provisional touch layout, not PC placement evidence. Existing custom return retained pending original mapping.
- Identified kusa1/kusa2, cg_cursol and guide assets but did not guess their placement or animation. CG unlock semantics and full-screen transitions not reworked. Runtime unchanged. Earlier modifications retained. System SE and BGM source still unresolved.

## Evidence and tests
See validation-v033-stage10/verify_pc_gallery.py and pc_gallery.txt (supplied unpacked PC executable SHA256 recorded). Fresh host PCFrontendLayout, PCFrontendSprites and ExtraFrontend tests passed. RealUIAtlas: 192 decode checks (including reused assets), 1146 bounded nonempty crops. Existing Runtime API test executable rerun successfully; runtime source unchanged. No Apple SDK/Xcode or device validation.

## Visual review
Searched PC Steam community/store and web image references; no verified PC CG menu capture located this round. Static comparison previews use real HFA assets and approximate rendering. Locked demo state. Not game screenshots. Prior title/save/music/text/audio/voice comparisons carried forward unchanged from Stage 9, not newly rendered or revalidated against PC captures. Title reference: https://www.vogons.org/viewtopic.php?t=97856 ; settings reference (console remaster): https://www.famitsu.com/images/000/280/805/y_635a9c3e44c69.jpg . Prior previews do not establish full original fidelity.
