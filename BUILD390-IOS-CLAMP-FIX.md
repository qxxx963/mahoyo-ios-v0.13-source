# Build 390 — iOS compile fix

GitHub Actions log `logs_130387524054.zip`, Xcode 16.4 / iPhoneOS SDK 18.5, commit 4949380f043f00636e20449907a91c1b777dab1e: `ios/main.mm:568` and `:599` fail template deduction for `std::clamp` (NSInteger/long versus int bounds). Explicitly instantiate `std::clamp<NSInteger>` at both sites. Keep the existing 0–3 bounds and all render presets, prefetch, HUD and menu behavior. Increment CFBundleVersion to 390. No changes to flower removal, gameplay or save formats.

Host Clang Objective-C++ regression compiled the exact corrected expressions with a 64-bit NSInteger alias and tested 16 boundary cases. RenderResolutionTests and MenuInteractionTests also compiled and passed. Logs in validation-build390. Apple SDK/Xcode and device execution are unavailable on this host; the complete iOS build must be rerun in CI. Other compiler warnings are not modified in this targeted fix.
