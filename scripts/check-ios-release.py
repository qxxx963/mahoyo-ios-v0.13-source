#!/usr/bin/env python3
"""Check exact release-critical sources before starting an iOS build."""
import hashlib
import json
import pathlib
import plistlib
import sys

root = pathlib.Path(__file__).resolve().parent.parent
manifest_path = root / "scripts" / "ios-release-manifest.json"

def fail(message):
    print("Version check failed: " + message, file=sys.stderr)
    raise SystemExit(1)

if len(sys.argv) != 2:
    fail("usage: check-ios-release.py expected-build")
expected = sys.argv[1]
try:
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
except (OSError, ValueError) as exc:
    fail(f"cannot read release manifest: {exc}")
if str(manifest["build"]) != expected:
    fail(f"manifest build={manifest['build']}, expected={expected}")

try:
    with (root / "ios/Info.plist").open("rb") as f:
        source_build = str(plistlib.load(f).get("CFBundleVersion", "<missing>"))
except (OSError, ValueError) as exc:
    fail(f"cannot read ios/Info.plist: {exc}")
print(f"Source build={source_build}, expected={expected}", flush=True)

errors = []
if source_build != expected:
    errors.append(f"ios/Info.plist: build={source_build}, expected={expected}")
for relative, digest in sorted(manifest["sha256"].items()):
    path = root / relative
    if not path.is_file():
        errors.append(f"{relative}: missing")
        continue
    # Match Git's LF normalization for the text files listed in this manifest.
    data = path.read_bytes().replace(b"\\r\\n", b"\\n")
    actual = hashlib.sha256(data).hexdigest()
    if actual != digest:
        errors.append(f"{relative}: source hash mismatch (expected {digest[:12]}, got {actual[:12]})")

if errors:
    for error in errors:
        print("Version check failed: " + error, file=sys.stderr)
    fail("mixed or modified release sources; replace repository files with the complete matching release ZIP before rebuilding")
print(f"Verified Build {expected}: {len(manifest['sha256'])} release-critical source files")
