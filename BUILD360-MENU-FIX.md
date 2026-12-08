# v0.33 Build 360 — iOS menu hotfix (based on Build 359)

- Suppress the six runtime title buttons while Extra is open, and request a new Metal frame even if an older command buffer was in flight.
- Extra and Archive use the existing Core Graphics frontend path consistently rather than switching between it and an asynchronous Metal frontend while independent textures arrive. An opaque background covers the old drawable. Extra uses plain text fallback until its original atlas is available; the title background/logo remain visible during the foreground fade once decoded.
- Returning from Archive/Gallery/Music to Extra opens the overlay within the same state update rather than posting a later main-queue callback.
- Two-finger tap: open/close the in-game menu; close Extra; close a full CG to its grid; close a selected archive group to the shelf; close the shelf/gallery/music room to Extra; close history; return from in-game settings. Existing back buttons in Extra/Archive/Gallery/Music share the same exit handling. Repeated taps during exit are consumed. CG single/double taps wait for the two-finger gesture to fail. Two-finger hold still opens runner tools in eligible scenes.
- No changes to game data, saves, Runtime, or bundle identifier. Build number 360, version 0.33. The Stage 28 notes and validation-v033-stage28 logs are historical Build 359 records.

## Validation
Linux host CTest: 42 passed, 1 not run (mahoyo_runtime_api_tests executable unavailable). Relevant host tests for Extra, CG viewer, history and settings passed. These tests exercise C++ helpers, not UIKit gesture recognizers or the changed Objective-C++ code. No Xcode/iOS SDK or device was available; no IPA produced, and device verification is required. The CPU frontend choice may affect rendering performance on older devices; check it on hardware.

## Device acceptance checklist
1. Title -> Extra: no overlapping title buttons or gray fallback button stack; original atlas appears once loaded.
2. Extra -> Archive: wait for assets; no repeating switch between fallback and original art. Empty shelf is expected if no chapters are unlocked.
3. Archive group -> shelf -> Extra -> title using two-finger taps; each tap returns exactly one level. Repeat with on-screen back buttons.
4. Extra -> CG gallery -> unlocked CG: two-finger tap returns to grid, then Extra. Single tap advances CG, double tap resets zoom, pinch/drag remain available.
5. Extra -> Music: two-finger tap returns to Extra. Repeat rapidly; no duplicate back action or stuck screen.
6. During gameplay, two-finger tap toggles system menu without advancing text; settings/history return works. Two-finger long press still opens runner tools where supported.
