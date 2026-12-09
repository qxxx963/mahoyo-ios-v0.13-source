# Build 389 — remove incorrect title hover flower

The Build 388 title decoration was not the desired effect. Restore SceneView.mm, MenuInteraction.h and MenuInteractionTests.cpp byte-for-byte from the distributed Build 387 ZIP. This removes the added title flower lookup, rendering quad, state and tests, restoring the previous blue hover behavior. The original archive unread badges remain untouched. Fixed render presets, prefetch, performance monitoring and other Build 387 behavior are preserved; no dynamic resolution is introduced. Increment CFBundleVersion to 389. Build 388 documentation and logs are historical only.

Targeted MenuInteractionTests rebuilt and run on host; see validation-build389/menu-interaction.log. No Apple SDK build, IPA or device verification performed. No replacement effect introduced.
