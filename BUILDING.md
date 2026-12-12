# Building v0.33 Build 440 (lean source)

See [README](README.md) and [iOS setup](IOS-START-HERE.md).

- GitHub Actions: run `iOS runtime preview` manually; download `ios-build-preview`.
- Local macOS: full Xcode with iPhoneOS SDK and Metal tools, CMake 3.22+, network access; run `bash scripts/build-ios-local.sh`.
- Output: `dist-ios/MahoyoIOS-preview-unsigned.ipa`. Sign separately before installation.
- The lean package omits development tests, fixtures and old build reports. CI retains the iOS compile, packaging, and app metadata checks. To compile just the shared host runtime library: `cmake -S . -B host-build && cmake --build host-build --parallel 2`.
