# v0.33 Stage 28 / Build 359

## Delivered
- Original four-language eight-button reading panel, opened by a top tap; UIKit overlay uses real PC atlas and Switch-reference geometry. Auto, hold-to-skip-read, quick save/load and current voice replay wired. Previous scene, rewind hold, next scene intentionally disabled: native state reconstruction is not proven. PC exact positions and transition time are not proven.
- PC Chinese artwork calls quick save/load 插入书签 / 打开书签. Switch `witch_panel_press` uses `save::quick_slot()` (cases 5/6); the port uses `quick.whs` (separate from the previous port's ordinary slots and `bookmark.whs`). Save cooldown 3 seconds is UI-only; original F025 and duplicate position check not fully reproduced. Quick load asks original `SYSMES_COMM_002` confirmation. The existing bookmark commands and continue behavior remain independent.
- Conservative session-only read tracking (module/PC/raw line identity), hold-to-skip-read stops at unknown text; prior unrestricted skip command unchanged. Not the original persistent read flag format. Old saves do not establish read history. No translation or font changes.
- Volatile history capture IDs, current frame verification, bounded NSCache (24 entries, 6 MiB cost limit), actual completed-frame capture. A matching history group can show the localized `qload_frame` asset plus the cached thumbnail in the confirm overlay. Placement is provisional; no fabrication if missing or evicted. Old loaded history and app restart have no persisted thumbnails. GPU/device behavior not tested.
- Capture identity includes actions, modal, input region; reading-mode clock ignores backwards timestamps. Added local unsigned IPA build script and portable CI checks.

## Verification
See validation-v033-stage28. Final host regression passed after adjusting the position of new JSON fields to preserve existing snapshot fixture expectations. Current runtime_api.cpp, runtime API test object and text implementation linked with prior unchanged host VM/runtime library objects. Language test recompiled against current runtime. Nine portable frontend suites passed, 305 actual PC HFA image decodes and 2845 bounded nonempty cuts; corpus 24,134 official and 24,134 Chengkong reference rows passed. Source archive contains no game assets or translations. Corpus files are local inputs, not included. Earlier failed regression logs retained for transparency; final3 is the successful run. No Apple SDK in this environment; Objective-C++/Xcode/device and actual IPA build remain unverified.

## Build on Mac
Run `bash scripts/build-ios-local.sh` with full Xcode including Metal tools and CMake. Deployment target iOS 18.0, arm64. Output `dist-ios/MahoyoIOS-preview-unsigned.ipa`. Unsigned: requires appropriate signing before installation. GitHub-hosted workflow is still available. A billing/usage block must be resolved at GitHub account/organization level, not by changing source or retrying. Script syntax checked only on Linux.

## Not completed
Original persistent read flags, scene-boundary jumps / continuous rewind, persistent history thumbnails and exact preview flow, system sound mapping/independent audio, new special effects and exact original font metrics; no full game completion or real-device verification. Original source assets and PC screenshot reference do not establish Switch-derived coordinates as exact PC values.
