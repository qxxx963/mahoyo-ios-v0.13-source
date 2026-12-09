# Build 400 — Gesture-only tools drawer

- Remove the gray edge handle, including its transparent button and mouse click target.
- Open the runner tools by holding one finger still for 0.55 seconds on the title/game surface or the virtual mouse touchpad. Movement beyond 10 pt fails the long press.
- Scene and virtual mouse taps wait for long-press failure; ordinary taps remain release-triggered. Two-finger menu tap is unchanged except that it no longer waits for the old two-finger long press.
- Do not start a tools long press on HUD, menu, slider, choice, or story-specific input surfaces; recheck availability at recognition. Tools remain accessible during transitionReady for diagnostics when no other modal is blocking.
- Preserve Build 399 drawer and HUD dragging, both adjustable prefetch budgets, memory entitlement, and synchronous fallback.
- Version 400 in Info.plist and diagnostic. Host tests cover geometry and availability, not UIKit gesture arbitration; Xcode and device validation required.
