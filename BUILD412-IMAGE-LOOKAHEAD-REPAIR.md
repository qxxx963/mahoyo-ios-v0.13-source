# Build 412 — image lookahead repair and diagnostics

Based on Build 411. This release addresses the persistent `Warm candidates 0` diagnostic without changing visible image loading, transition acknowledgements, VM execution order, save data or JIT behavior.

- Fixed the lexical image scanner's `0x242` clone-call layout: clone calls carry 19 literal arguments, while ordinary `0x240` image calls carry 18. The scanner now uses the correct name, layer and variant positions for each call.
- Preserved explicit variant selection from the two literal variant operands. Dynamic or inherited variant values remain excluded rather than guessed.
- The bounded scan now continues linearly across jump, conditional-branch, call, return and module-switch opcodes, instead of stopping at the first control-flow boundary. It still does not follow branches, execute bytecode, or change the VM stack/PC. Scanning remains limited to 768 instructions, 16 KiB and 8 unique names; terminal module halt and invalid instruction spans stop the scan.
- Added `imageLookaheadStats` to runtime snapshots and the copied diagnostics: instructions scanned, image opcodes, malformed calls, control-flow boundaries, distinct recognized names, names missing from the prepared dimensions inventory, accepted candidates and stop reason.
- The iOS image-loading diagnostic now prints the scanner statistics next to the candidate list, so a zero-candidate result can be attributed to no image opcode, malformed/dynamic arguments, inventory mismatch, or scan boundary.
- Kept the prepared image-dimensions inventory as the allow-list. The scan performs no filesystem probes or image decoding. Candidate queue size, serial prefetch worker, memory gates, texture budget and visible synchronous fallback are unchanged.

Host validation: Linux Debug build completed and CTest passed 60/60, including new VM tests for direct `0x240`, 19-argument `0x242`, scanning past an unconditional jump, terminal halt, and read-only VM state; runtime API tests also validate the new scanner diagnostics. Xcode/Apple SDK compilation, Metal compilation, original CHS/HFA coverage, device prefetch behavior and FPS remain unverified.
