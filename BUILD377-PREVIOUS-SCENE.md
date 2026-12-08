# Build 377 — previous checkpoint preview

Build 376 introduced an independent, volatile 300-entry / 32 MiB scene checkpoint store. Build 377 exposes an optional previous checkpoint action to the reading panel. This is not native scene boundary parity. It is a port preview under the existing `WOH_SCENE_HISTORY_DIAGNOSTICS` switch (OFF by default). Normal releases and next-scene remain unchanged/disabled. No new dependencies or game assets.

## Target selection and UI

- At a stable captured checkpoint, index 0 is the current checkpoint; select index 1 only if a second record exists. Between recorded checkpoints select index 0. After restoring and consuming the selected/newer records, the remaining newest record is older than the restored state, so subsequent requests select index 0. Do not use the 512-row dialogue history or chapter names to select checkpoints.
- The PC static research verified an unsigned field threshold at RVA 0x57E944 and record indices 0/1, with prefix consumption after successful restoration. The exact meaning of that PC field, staging and suppression flags are unresolved. The port's `sceneAtNewest` is an explicit approximation based on successful capture and VM resume, not a recovered PC field. Build 376's candidate 0x10E arguments 1/2 are not proven complete native scene boundaries.
- The Runtime exposes `canPreviousScene` and uses `sceneCheckpointRevision` for the `previousScene` command, with no caller-supplied index. Each VM pump invalidates prior requests when records exist, including movement without a new capture. Existing stable-save guards reject pause, automatic/skip, hidden/revealing text, choice/input-region/transition, pending language and other unsafe scene state. The restore remains isolated, with prefix consumption only after validation. The same `historyRewindError` result channel is used for failures.
- iOS button 0 uses the Runtime availability field; the same exclusive worker, UI blocking, audio re-open and deferred event pipeline as dialogue rewind is reused. Button 4 remains disabled. If the feature is compiled out, the availability field is absent and UIKit leaves button 0 disabled. The local build script accepts `WOH_SCENE_HISTORY_DIAGNOSTICS=ON` explicitly and defaults to OFF on every configure. Save schema unchanged; captures are not persistent. Audio descriptors restart; no exact audio playhead restoration. Existing diagnostic bitmap is reset on restore.

## Validation

Use the same six host test groups as Build 376, in separate default and diagnostic builds:

```
cmake -S . -B /tmp/woh377-default -G Ninja -DCMAKE_BUILD_TYPE=Debug -DCMAKE_CXX_COMPILER=clang++
cmake -S . -B /tmp/woh377-diag -G Ninja -DCMAKE_BUILD_TYPE=Debug -DCMAKE_CXX_COMPILER=clang++ -DWOH_SCENE_HISTORY_DIAGNOSTICS=ON -DWOH_EXECUTION_BITMAP_DIAGNOSTICS=ON
cmake --build <build> --target mahoyo_runtime_api_tests mahoyo_scene_history_tests mahoyo_vm_tests mahoyo_save_store_tests mahoyo_ios_history_frontend_tests mahoyo_ios_rewind_hold_tests
ctest --test-dir <build> -R 'mahoyo_(runtime_api_tests|scene_history_tests|vm_behavior|save_store_tests|ios_history_frontend_tests|ios_rewind_hold_tests)$' --output-on-failure
```

New Runtime cases cover unavailable self-only checkpoint, selecting index 0 between checkpoints and index 1 at a captured point, stale cursor revision without new capture, pause, invalid isolated candidate, prefix consumption, new runtime epoch and replay. Tests use synthetic scripts, not original game execution. Logs in `validation-build377/` are actual host results. Xcode/UIKit compilation, on-device interaction and PC dynamic comparison have not been performed. No IPA.
