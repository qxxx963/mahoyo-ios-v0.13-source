#!/usr/bin/env bash
# Build an unsigned iOS preview on a Mac without GitHub-hosted runner minutes.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"
if [[ "$(uname -s)" != Darwin ]]; then
  echo 'This build requires macOS, full Xcode, the iPhoneOS SDK and CMake.' >&2
  exit 2
fi
command -v cmake >/dev/null
xcodebuild -version
xcrun --sdk iphoneos --show-sdk-version
xcrun --sdk iphoneos --find metal
xcrun --sdk iphoneos --find metallib
build="$root/ios-local-build"
cmake -S ios -B "$build" -G Xcode \
  -DWOH_UPSTREAM="$root" -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_SYSROOT=iphoneos \
  -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET=18.0 \
  -DWOH_DISABLE_PARTICLE_SHADER="${WOH_DISABLE_PARTICLE_SHADER:-OFF}" \
  -DWOH_DISABLE_TILE_BLEND="${WOH_DISABLE_TILE_BLEND:-OFF}" \
  -DWOH_DISABLE_LAYERED_CACHE="${WOH_DISABLE_LAYERED_CACHE:-OFF}" \
  -DWOH_DISABLE_SPECIALIZED_TILE_SHADER="${WOH_DISABLE_SPECIALIZED_TILE_SHADER:-OFF}" \
  -DWOH_DISABLE_MATERIAL_SHADER="${WOH_DISABLE_MATERIAL_SHADER:-OFF}" \
  -DWOH_EXPERIMENTAL_JIT=OFF -DWOH_SCENE_HISTORY_DIAGNOSTICS="${WOH_SCENE_HISTORY_DIAGNOSTICS:-OFF}" \
  -DCMAKE_XCODE_ATTRIBUTE_CODE_SIGNING_ALLOWED=NO
cmake --build "$build" --config Release --target MahoyoIOS
app=$(find "$build" -type d -name MahoyoIOS.app -print -quit)
test -n "$app"
test -f "$app/MahoyoIOS"
test -s "$app/SceneShaders.metallib"
test -s "$app/steam11-source-profile.json"
test -s "$app/capstone-LICENSE.txt"
test -s "$app/capstone-LLVM-LICENSE.txt"
# Reject stale or incorrectly stamped app bundles before creating the IPA.
if [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$app/Info.plist")" != 453 ]]; then
  echo 'Unexpected app build number (expected 453)' >&2
  exit 1
fi
# Verify the display name and compiled primary icon before packaging.
if [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleDisplayName' "$app/Info.plist")" != '魔法使いの夜' ]]; then
  echo 'Unexpected app display name' >&2
  exit 1
fi
if [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIcons:CFBundlePrimaryIcon:CFBundleIconName' "$app/Info.plist")" != AppIcon ]]; then
  echo 'Compiled AppIcon metadata missing' >&2
  exit 1
fi
# Verify the built bundle, not just the source plist.
for key in GCSupportsGameMode LSSupportsGameMode; do
  value=$(/usr/bin/plutil -extract "$key" raw -expect bool -o - "$app/Info.plist") || exit 1
  if [[ "$value" != true ]]; then
    echo "Game Mode configuration missing or disabled: $key" >&2
    exit 1
  fi
done
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/Payload"
ditto "$app" "$work/Payload/MahoyoIOS.app"
cp LICENSE "$work/Payload/MahoyoIOS.app/UPSTREAM-LICENSE.txt"
cp THIRD_PARTY_NOTICES.md "$work/Payload/MahoyoIOS.app/UPSTREAM-THIRD-PARTY-NOTICES.md"
cp licenses/knife-MPL-2.0.txt "$work/Payload/MahoyoIOS.app/knife-MPL-2.0.txt"
(cd "$work" && /usr/bin/zip -qry MahoyoIOS-preview-unsigned.ipa Payload)
mkdir -p "$root/dist-ios"
mv "$work/MahoyoIOS-preview-unsigned.ipa" "$root/dist-ios/"
unzip -tq "$root/dist-ios/MahoyoIOS-preview-unsigned.ipa"
printf 'Unsigned IPA: %s\n' "$root/dist-ios/MahoyoIOS-preview-unsigned.ipa"
