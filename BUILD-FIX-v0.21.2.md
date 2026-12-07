# v0.21.2 — Apple SDK compilation fix

Source: user supplied GitHub Actions log archive logs_129055036333.zip, build/19_Build.txt. Xcode 16.4, iPhoneOS 18.5 SDK.

The earlier duplicate CMake target issue is resolved. The build reached the iOS app compilation and failed in GameOverlay.mm at lines 13–14. The global helper Rect(CanvasRect) conflicts with Apple's MacTypes.h Rect type, causing three compiler diagnostics. Remove the helper and pass CGRectMake(r.x,r.y,r.w,r.h) directly to CGImageCreateWithImageInRect. Crop bounds, UI state and behavior are unchanged. No tests disabled.

Linux checks: four freshly built portable C++ menu/canvas tests passed; version plist and source check passed. Apple SDK/Xcode compilation is not available locally. Rerun a new workflow on the new commit to confirm full build and linking. See ios/v0.21.2-validation.txt. Existing UI assets, saves, bundle ID and resource formats remain unchanged.
