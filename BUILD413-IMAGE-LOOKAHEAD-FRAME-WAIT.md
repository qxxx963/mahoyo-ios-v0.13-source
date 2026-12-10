# Build 413 — image lookahead during yielded frame waits

Based on Build 412. This release fixes the specific zero-scan condition seen in the Build 412 device diagnostic (`waiting: frame`, `stop: not-manual-input`).

- Runtime lookahead is now allowed during either a manual `input` wait or a yielded `frame` wait. The VM must still be in play mode, yielded, not skipping, not automatic, and free of runtime errors.
- The iOS warm-candidate collector now accepts the same two safe wait states (`input` and `frame`). This is important: exposing `imageLookahead` in the Runtime snapshot alone was insufficient while the frontend rejected candidates outside manual input.
- Transition, transition-ready, voice, movie, history, budget and other wait states remain excluded. The scan remains advisory and read-only: it does not execute CHS, change the VM PC/stack, or alter save data.
- The scanner's existing bounds and inventory allow-list remain unchanged: at most 768 instructions, 16 KiB and 8 distinct image names; only names present in the prepared dimensions inventory are accepted.
- Diagnostic stop reasons are now more specific (`no-machine`, `not-play-scene`, `not-safe-wait`, `auto-or-skip`, `runtime-error`) rather than collapsing all excluded states into `not-manual-input`.
- Added a Runtime API regression fixture that yields on opcode `0x111`, verifies the next image candidate is exposed during `waiting: frame`, and confirms repeated snapshots do not advance the VM or execute the image command.

Validation: Linux Debug build completed; all 60 CTest targets passed. The Runtime API suite includes the new frame-wait lookahead test. Xcode/Apple SDK compilation, Metal/device behavior, actual background decode completion and iPhone prefetch effectiveness remain unverified.
