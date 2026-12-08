# Build 384 — CHS corpus entry probes and bounded resource I/O

Build 383 and 384 are combined. This release is based on Build 382, and does not change script opcode semantics, save formats, or enable experimental scene navigation or bitmap fonts by default.

## Actual changes
- `runtime/vm/execution_bitmap.h`: combine completed-range updates into byte masks; count newly set bits only, including imports. The range/entry/byte budget and existing serialized bit representation are unchanged.
- `runtime/bounded_file.h` and `runtime/runtime_api.cpp`: bulk read prepared regular files; reject oversized resources before allocation, incomplete reads and observed growth. CHS cap is 16 MiB (same upper bound as the VM arena); CTD cap is 64 MiB, a new port-specific defensive limit, not a PC format constraint. This is not protection against all concurrent in-place modifications. Prepared files should remain immutable during play.
- `tools/chs_corpus_probe.cpp`: optional native C++ audit tool, reads original HFA archives with PackedAssets and native LenZu decoder, parses code ranges using existing verified Steam 1.1 prefix table, loads each module into the real VM, executes up to 20,000 instructions or the first host call. The probe host returns Yield without handling the opcode and **never resumes**. No actual game graphics, audio, choices or full chapter progression are simulated. It reports only module names, opcode IDs and counts, not game text or script bytes.
- `tools/check_chs_dispatch.py`: checks syntactic dispatch coverage against current source; no claim of argument or effect semantic coverage.
- `tests/bitmap_file_tests.cpp`: exhaustive small bitmap interval/reference tests, randomized overlap and import tests, file size/cap/empty/missing/non-file cases.

## Reproduce
```
cmake -S . -B build-host -G Ninja -DCMAKE_BUILD_TYPE=Debug -DCMAKE_CXX_COMPILER=clang++
cmake --build build-host -j6
ctest --test-dir build-host -j4 --output-on-failure
# Put only user-owned data01000, data01100, data01200, data01300,
# data01400 HFA files in SCRIPT_HFA_DIR. No original archives bundled here.
build-host/mahoyo_chs_corpus_probe "$SCRIPT_HFA_DIR" > corpus.txt
python3 tools/check_chs_dispatch.py corpus.txt
cmake -S . -B build-diag -G Ninja -DCMAKE_BUILD_TYPE=Debug -DCMAKE_CXX_COMPILER=clang++ -DWOH_SCENE_HISTORY_DIAGNOSTICS=ON -DWOH_EXECUTION_BITMAP_DIAGNOSTICS=ON
cmake --build build-diag -j6 --target mahoyo_runtime_api_tests mahoyo_vm_tests mahoyo_bitmap_file_tests mahoyo_scene_history_tests
ctest --test-dir build-diag -R 'mahoyo_(runtime_api_tests|vm_behavior|bitmap_file_tests|scene_history_tests)$' -j4 --output-on-failure
```

## Recorded results
- Original five archive hashes in `validation-build384/corpus-sha256.txt`.
- 250/250 CHS loaded, 249 reached first host dispatch, one (`sp2.chs`) halted, zero errors or budget exhaustion. 20,260,387 decoded bytes, 2,497,914 statically decoded instructions, 106 distinct opcodes (20 VM, 86 Host syntactic dispatch matches). No unmatched opcode IDs; conditional unsupported variants remain.
- 50/50 default CTest cases, 4/4 selected combined-diagnostic CTest cases, 2,367,345 reference comparisons in bitmap test. All logs in `validation-build384/`.

## Unresolved / release gates
No full-game run, branch traversal, Xcode build, actual Metal execution, device memory/GPU/thermal profiling or IPA signing was done. No numeric device speedup is asserted. Real script entry probes stop before the first host operation, so cannot prove supported visuals, audio, saves, transitions, or all branches. Existing unverified native effect contexts, original scene boundaries, font placement and experimental flags remain open. Build 385 should prioritize a real Xcode build and incremental device playthrough with reproducible error logs, then fix failures before release.
