# Build 388 — title hover flower marker

Based on the distributed Build 387 source ZIP, with all fixed manual render presets and expanded prefetch preserved. No dynamic resolution, new bundled art, save-format changes, or JIT changes.

The user confirmed the orange-red archive flower/unread badge as the desired title hover decoration. The implementation reuses `archive_unread_ja.cbg` through the existing language resolver; its original 45x48 logical size is unchanged. This is a user-requested reuse of existing artwork, not an independently recovered PC title hover animation. The localized badge may include its original unread lettering.

The marker is drawn to the right of the current enabled title row, 12 logical pixels beyond its 480px action rectangle, with vertical centering. It moves immediately with hover selection and disappears on leaving the target, suppressed title menus, transitions, disabled rows, or non-title scenes. No input hit boxes change; the original blue focus crop remains. Both hardware hover and the virtual mouse use the existing SceneView input path. The decoration is one additional textured quad; successful or missing-art lookup is cached by language until root reset or memory warning. The optional marker never creates a fatal rendering error if unavailable.

## Validation

`c++ -std=c++17 -UNDEBUG ios/MenuInteractionTests.cpp -o /tmp/mahoyo388-menu-test` followed by execution passed 512 marker visibility combinations, six marker rectangles, and the existing 1,536 title hit boundary samples, plus system-menu cancel/disabled and tea focus tests. See `validation-build388/menu-interaction.log`.

Only this targeted C++ suite was rerun for Build 388. Build 387 full-suite results are historical, not rerun here. No Apple SDK, Xcode/IPA, original HFA resource test or iPhone visual/performance measurement was performed. Confirm badge placement, language art and hover behavior on a device. The earlier source ZIP's Info.plist incorrectly retained 386; the new CFBundleVersion is 388.
