# Build 376 — volatile scene checkpoint diagnostics

## Implementation

* `WOH_SCENE_HISTORY_DIAGNOSTICS` is OFF by default. When enabled, Runtime observes existing `0x10E` input waits for arguments 1 and 2 only; argument 8 and other values are excluded from capture, without changing their existing gameplay behavior. A candidate is captured once on a stable snapshot, after VM yield, if safe to save, text fully revealed, no active transition/choice/movie, no deferred voice, no pause/auto/skip/hidden or pending language change. Resuming the VM discards the candidate. A wait that never reaches a safe snapshot is intentionally missed.
* Independent newest-first checkpoint ring (`runtime/scene_history.h`): maximum 300 records, additional port-policy budget of 32 MiB of serialized payloads, oldest eviction. The byte budget is not a bound on transient encoding/decoding or total process memory. CRC-checked `WOHSAVE2` bytes from the existing save document encoder. Neither original PC save format nor the native staging/suppression flag is implemented. Existing 512 dialogue rows remain independent.
* Existing manual/quick/bookmark save paths reuse the same document producer and loader. No change to disk schema. Diagnostic capture never writes a save slot. Title, new game, successful slot load and language change clear the volatile records; replacing the runtime via ordinary dialogue rewind also loses them. No persistence across app restarts.
* Diagnostic-only JSON fields `sceneCheckpointCount`, `sceneCheckpointBytes`, `sceneCheckpointRevision`. Diagnostic-only `woh_command(handle,"diagnosticSceneRestore","<revision> <newest-first-index>")`. This is an explicit indexed restore for developer tests, NOT native previous-scene selection. On stable play only, decode and restore in an isolated candidate, preserve current common flags/variables and progress, refresh runtime/transition/audio callback identities, swap only after successful validation, consume the selected and newer records. Reject stale or invalid requests without swapping runtime. Audio descriptors restart, rather than restoring platform playheads. Existing save limitations apply; diagnostic VM bitmap is reset on state load. No UI wiring; both previous/next scene buttons remain disabled.

## Evidence and limits

Previous static research (`scene-boundary-research` and `scene-navigation-research` packages) supports a 300-entry PC container and an argument-8 bypass in the native 0x10E commit path. It does NOT establish that every 1/2 wait is a true scene boundary, the exact one-shot suppression/staging semantics, the 0x57E944 selection field, or next-scene stop conditions. The above capture heuristic is only an experiment for the port, not a claim of native parity. No game assets are added. No new dependencies. No PC dynamic traces, full commercial script execution, Xcode build or device validation in this release.

## Reproduce host checks

```
cmake -S . -B /tmp/woh376-default -G Ninja -DCMAKE_BUILD_TYPE=Debug -DCMAKE_CXX_COMPILER=clang++
cmake -S . -B /tmp/woh376-diag -G Ninja -DCMAKE_BUILD_TYPE=Debug -DCMAKE_CXX_COMPILER=clang++ -DWOH_SCENE_HISTORY_DIAGNOSTICS=ON -DWOH_EXECUTION_BITMAP_DIAGNOSTICS=ON
# For each configured build directory:
cmake --build <build> --target mahoyo_runtime_api_tests mahoyo_scene_history_tests mahoyo_vm_tests mahoyo_save_store_tests mahoyo_ios_history_frontend_tests mahoyo_ios_rewind_hold_tests
ctest --test-dir <build> -R 'mahoyo_(runtime_api_tests|scene_history_tests|vm_behavior|save_store_tests|ios_history_frontend_tests|ios_rewind_hold_tests)$' --output-on-failure
```

Synthetic tests include ring capacity/byte eviction, prefix consumption, memory codec CRC rejection, stable capture and argument-8 exclusion, duplicate snapshots, ordinary dialogue exclusion, stale/invalid/paused restore, isolated constructor failure, file preservation, geometry/text/audio restoration, resume, and volatile reset. See `validation-build376` logs for actual results.
