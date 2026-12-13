#!/usr/bin/env bash
# Only for the unsigned Release preview; never relabel an older executable.
set -euo pipefail
app="${1:?usage: verify-ios-build-version.sh app-path expected-build}"
expected="${2:?missing expected build}"
root="$(cd "$(dirname "$0")/.." && pwd)"
fail() { printf 'Version check failed: %s\n' "$*" >&2; exit 1; }
[[ "$expected" =~ ^[0-9]+$ ]] || fail "invalid expected build $expected"
plist="$app/Info.plist"
[[ -f "$plist" && -f "$app/MahoyoIOS" ]] || fail "missing Release app executable or Info.plist: $app"
read_build() { /usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$1"; }
source_build=$(read_build "$root/ios/Info.plist") || fail 'cannot read source Info.plist'
actual=$(read_build "$plist" 2>/dev/null) || actual='<missing>'
printf 'Bundle version: source=%s built=%s expected=%s\n' "$source_build" "$actual" "$expected"
[[ "$source_build" == "$expected" ]] || fail 'source Info.plist has the wrong build number'
# The renderer diagnostic literal is compiled into SceneView.mm; inspect the
# executable itself, not a separately copied resource that could be stale.
LC_ALL=C grep -aFq "Renderer source: $expected / Gray material:" "$app/MahoyoIOS" || fail 'compiled renderer build marker missing or stale'
if [[ "$actual" != "$expected" ]]; then
  printf 'Normalizing unsigned bundle CFBundleVersion from %s to %s\n' "$actual" "$expected"
  if [[ "$actual" == '<missing>' ]]; then
    /usr/libexec/PlistBuddy -c "Add :CFBundleVersion string $expected" "$plist" || fail 'cannot add bundle version'
  else
    # Recreate as a string even if Xcode generated an integer value.
    /usr/libexec/PlistBuddy -c 'Delete :CFBundleVersion' -c "Add :CFBundleVersion string $expected" "$plist" || fail 'cannot normalize bundle version'
  fi
fi
actual=$(read_build "$plist") || fail 'cannot read final bundle version'
[[ "$actual" == "$expected" ]] || fail "final bundle version is $actual, expected $expected"
printf 'Verified compiled renderer and final CFBundleVersion: %s\n' "$actual"
