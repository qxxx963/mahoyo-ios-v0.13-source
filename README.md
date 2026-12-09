![WITCH ON THE HOLY NIGHT on phones, tablets and foldables](assets/various.png)

# WITCH ON THE HOLY NIGHT — Unofficial Android Port

English · [한국어](README.ko.md) · [日本語](README.ja.md)

A native Android port designed for phones, tablets and foldables across different screen sizes and aspect ratios. **Install your Steam copy directly on your phone, then play completely offline. No PC is required.**

This repository and the distributed APK contain none of the original game's image, audio, video, or dialogue data. Game data is downloaded directly through the Steam account of a user who has legitimately purchased the game.

**[Download the latest APK](https://github.com/david419kr/mahoyo-steam-android-port/releases/latest/download/mahoyo-unofficial.apk)**

## iOS v0.33 Stage 28 / Build 371 — current source package

This cleaned source archive contains the current iOS port and its shared runtime, plus the upstream Android project. Current: Build 391 adds bounded oversized-image decoding, background visible-image loading, and non-blocking missing-image recovery; see [Build 391 notes](BUILD391-IMAGE-LOADING-RECOVERY.md). Build 387 fixed manual render presets and expanded resource prefetch; see [Build 387 notes](BUILD387-STATIC-RENDER-PREFETCH.md). See [Build 385 optional story unlock](BUILD385-STORY-UNLOCK.md), [Build 384 CHS corpus probes and performance](BUILD384-CORPUS-PERFORMANCE.md), [Build 382 mouse and menu refinements](BUILD382-MOUSE-MENU.md), [Build 381 original bitmap fonts and rule rendering](BUILD381-FONTS-RULES.md), [Build 379 next scene and persistent read progress](BUILD379-SCENE-NAVIGATION-READ-PROGRESS.md), [Build 377 previous checkpoint preview](BUILD377-PREVIOUS-SCENE.md), [Build 376 scene checkpoint diagnostics](BUILD376-SCENE-CHECKPOINTS.md), [Build 375 VM bitmap diagnostics](BUILD375-VM-BITMAP-DIAGNOSTICS.md), [Build 374 continuous rewind notes](BUILD374-CONTINUOUS-REWIND.md), [Build 373 system sound notes](BUILD373-SYSTEM-SOUND.md), [Build 372 rewind notes](BUILD372-READING-REWIND.md), and [Build 371 menu interaction notes](BUILD371-MENU-INTERACTION.md) and [Build 370 virtual mouse notes](BUILD370-VIRTUAL-MOUSE.md) and [Build 369 tea/reading/dialog notes](BUILD369-PC-TEA-READING-DIALOG.md) and [Build 368 history and CG motion notes](BUILD368-PC-HISTORY-CG-MOTION.md). Start with [iOS setup and build instructions (Chinese)](IOS-START-HERE.md) and [Build 367 save/load motion notes](BUILD367-PC-SAVE-MOTION.md) and [Build 366 archive motion notes](BUILD366-ARCHIVE-MOTION.md) and [Build 365 tools drawer notes](BUILD365-TOOLS-DRAWER.md) and [Build 364 PC menu calibration notes](BUILD364-PC-MENU-CALIBRATION.md). [Stage 28 release notes](V033-STAGE28.md) describe the historical base version. The iOS target is ARM64, iOS 18+, and does not include Steam sign-in or downloading. Use your own game resources. Xcode build and device behavior remain unverified.

## What you need

- A Steam account that owns **WITCH ON THE HOLY NIGHT**.
- A 64-bit ARM Android device running Android 9 or later, with OpenGL ES 3.0.
- Internet access for sign-in and installation, and about **20 GB of free space** for a direct Steam installation. The app shows the required space.

### Tested performance

- Runs smoothly at 60 FPS on a Snapdragon 7 Gen 1 device with 8 GB of RAM.
- Also confirmed to run on a Dimensity 720 device with 2.5 GB of RAM, but significant frame drops occur on hardware at this level.

These are observations from tested devices, not minimum requirements. Performance may vary by device and scene.

## Install from Steam

1. Install the APK on your Android device. Allow installation from the app you opened it with if Android asks.
2. Open the app and sign in to Steam using **Sign in with QR**, or your account name and password with Steam Guard approval.
3. After ownership verification, choose **Download from Steam**.
4. Wait for downloading and game-data preparation to finish.
5. Tap **Play**.

Once installed, the game works **fully offline**, with no periodic Steam sign-in. If a download is interrupted, sign in again and choose **Download from Steam** to resume.

### Using Steam Mobile on the same phone?

You can display the login QR on another screen:

1. Tap **Show QR on another device** and open the displayed address in a browser on a PC, tablet or another phone.
2. Keep both devices on the same local network: the same Wi-Fi, or a wired connection to the same router.
3. On your phone, tap **Open Steam authenticator**, scan the QR on the other screen and approve the sign-in.

The QR refreshes automatically. The **?** button next to QR sharing explains the steps in the app.

## Controls

| Gesture | Action |
| --- | --- |
| Tap | Advance text |
| Two-finger tap | Show or hide the menu |
| Swipe down | History |
| Swipe up | Settings |
| Swipe right | Save |
| Swipe left | Load |
| Hold for one second | Skip until you release |

Swipe in the opposite direction to close a menu. If dialogue or a menu can scroll, reach the scroll edge before swiping farther. You can reverse a menu-opening swipe to cancel it.

In **Settings → Display**, choose the original 16:9 view (fit the complete image) or an adaptive layout (fill and crop), and full-screen or bottom-panel dialogue. **Automatic** dialogue layout adapts to the available screen space. Text size and margins are adjustable.

In History, use the rewind button and confirm to return to that dialogue scene. History stored in existing saves is supported too. Save files are not overwritten. Restoration may take a moment; if the destination cannot be verified, your current progress is kept.

## Updates and save backups

Update checks are enabled by default and run once at launch. Offline checks are silently skipped. You can skip one version or turn notifications off, and use **Settings → Game** to check manually or reset those preferences. Updates come from GitHub releases; the app verifies the APK package and signing certificate before opening Android’s installation confirmation.

Use **Export ZIP** and **Import ZIP** in the Save/Load header to back up manual slots, thumbnails and shared progress. Import uses empty slots first and shows the exact slots to be overwritten if there is not enough room. Image, clear and achievement unlocks are merged; existing settings and navigation state are preserved. Export a ZIP before uninstalling or clearing app storage. Hold an occupied slot to delete only that save and its thumbnail; two irreversible-deletion confirmations are required. Shared progress is kept.

Saves are kept on this device. Uninstalling the app or clearing its storage removes its installed data and saves.

This is an unofficial project, not affiliated with the game’s publisher or Valve. Game files are downloaded using your own Steam account.

## License

Original project source code is [MIT licensed](LICENSE). [Third-party components](THIRD_PARTY_NOTICES.md) retain their own licenses. Game content, translations and the demonstration screenshot are not covered by the project license.

