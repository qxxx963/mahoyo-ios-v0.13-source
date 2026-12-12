# Build 434 — native iOS Game Mode

Based on Build 433. The main iOS target uses `ios/Info.plist` through `MACOSX_BUNDLE_INFO_PLIST` in `ios/CMakeLists.txt`.

- Set `GCSupportsGameMode` to Boolean `true`, the explicit iOS 18 opt-in documented at WWDC24.
- Set `LSSupportsGameMode` to Boolean `true`, the replacement key in current Apple documentation. Both keys agree; no private APIs, additional entitlements, Game Center capability, or runtime polling are used.
- Retain version 0.33, minimum iOS 18.0, bundle identifier, signing settings and existing render/audio/input behavior. Update the bundle build number and diagnostic fallbacks to 434.
- The GitHub Actions and local macOS packaging paths check both Boolean values in the built app's Info.plist before creating the unsigned IPA. Historical source copies under `android/` and `runtime/` are unchanged.

Game Mode is managed by iOS/iPadOS; the app opts in but cannot force the user's setting or guarantee frame-rate improvements.

## Build and device verification

Build with the existing `.github/workflows/ios.yml` or `bash scripts/build-ios-local.sh` on macOS with Xcode. Sign/install the resulting IPA as before. Launch on iOS/iPadOS 18 or later, check the system Game Mode notification or Control Center, and ensure the user has not disabled Game Mode for this app. The exact UI can vary by OS version.

Static plist parsing, archive integrity, shell syntax and workflow parsing can be checked on Linux. Actual Xcode build, signing, and on-device activation/performance require macOS and an iPhone/iPad and were not tested in this environment.

## Apple references

- https://developer.apple.com/videos/play/wwdc2024/10089/
- https://developer.apple.com/documentation/bundleresources/information-property-list/gcsupportsgamemode
- https://developer.apple.com/documentation/bundleresources/information-property-list/lssupportsgamemode
- https://support.apple.com/105118
