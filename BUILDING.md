# Building the iOS preview

See [README](README.md) and [iOS setup](IOS-START-HERE.md).

- GitHub Actions: run `iOS runtime preview` manually on the desired commit.
- Local macOS: full Xcode with iPhoneOS SDK and Metal tools, CMake 3.22+, network access; run `bash scripts/build-ios-local.sh`.
- Output: `dist-ios/MahoyoIOS-preview-unsigned.ipa`. Sign separately before installation.
- Host C++ checks (not an iOS build):

```bash
cmake -S . -B host-build -DCMAKE_BUILD_TYPE=Release -DWOH_EXPERIMENTAL_JIT=ON
cmake --build host-build --target mahoyo_jit_tests mahoyo_runtime_api_tests --parallel 2
ctest --test-dir host-build -R 'mahoyo_(jit|runtime_api)_tests' --output-on-failure
```

Keep the root CMakeLists.txt and runtime/CMakeLists.txt distinct. The iOS app and host tests share the same runtime sources. Desktop preparation and Java reference regeneration use the selected upstream sources under `ios/upstream-java/`; no Android application is included. Third-party notices preserve original attribution.
