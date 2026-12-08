# Build 382 — virtual mouse hotspot and menu input refinements

Based on Build 381. Runtime, saves, scene-navigation feature flags and bitmap-font feature flags are unchanged. No commercial game assets or new dependencies are bundled.

## Original cursor evidence

On the supplied unpacked PC PE (SHA-256 in validation-build382/pc-cursor.log), RVA 0x1211AC loads EDX with 0x7F00; RVA 0x1211B5 clears ECX; RVA 0x1211BB calls the LoadCursorW import at RVA 0x1F4710. The initialization thus requests the Windows standard IDC_ARROW with a null module. This does not establish every later in-game cursor state. The 1,094-entry UI HFA includes eight cursor-like CBG names, but names are not evidence of their use as the system pointer. The local vector is an approximation, not extracted Windows cursor pixels. Reproduce with `python tools/verify_pc_cursor.py /path/to/WoH.exe.unpacked.exe /path/to/data00000.hfa` (GNU objdump required for this optional research utility).

## Changes

- Virtual arrow tip and click hotspot now coincide exactly at (0,0); cursor size stays 24 UIKit points for usability. Reject non-finite/degenerate canvases without modifying the stored game-space position.
- Recompute hover even for a stationary pointer when a menu opens, changes pages, becomes ready or changes geometry. Passive refresh is silent; pointer movement can trigger the existing hover sound only on a changed enabled target.
- Topmost hit traversal skips only the virtual input surface, without temporarily disabling that surface during an active pan. Never search through a covered view. Explicitly route only SceneView, WOHGameOverlay, PCChoiceView and the enabled runner handle. Keep the direct runner handle above the input surface. Hide virtual input on error/launcher chrome as well as existing modal/transition gates. History, full-screen CG, reading bar, movie and special input-region direct-touch behavior retained.
- WIK picture choices now track the actual initiating touch and cancel on multi-touch, rather than selecting from any ending touch. Mouse click and hover avoid interfering with an active direct press. WIK layout, alpha hit testing and runtime selection gates are unchanged.

## Validation and limitations

Fresh Clang Debug CMake/Ninja build: six selected CTest suites pass (runtime API, history, settings, mouse, menu interaction, rewind hold). Eight additional standalone C++ suites pass: WIK geometry/press, system menu, menu motion, frontend layout, menu layout, frontend sprites, tools drawer and CG viewer. See validation-build382. Mouse model covers 4,000 pointer moves, 16 mode gates, 16 adapter classifications, seven cursor vertices, six invalid canvases and 14 cancelled selection cases. These are host models, not UIKit/Metal execution. No Xcode, device or full game run was performed; gesture routing, multi-touch cancellation and passive hover must still be verified on iOS. No claim of exact Windows bitmap or every cursor state. On device: switch direct/virtual modes; hold pan through display refresh; tap at the arrow tip; leave pointer over a menu while entering and changing page; confirm sound plays only on actual motion; click disabled and covered controls; try two-finger gestures on WIK; test launcher/error states and rotation, and verify direct history/CG/movie paths.
