# Build 433 — animation resolution lock and movie-path diagnostics

Based on Build 432 and the uploaded Build 432 screen recording/diagnostic.

## Findings

* The screen recording shows the SceneView HUD changing between 1280x720 and 1920x1080 while the flower/petal sequence continues.
* Source inspection shows the in-game movie is rendered by a separate `AVPlayerLayer` in `MediaSession`, layered above `SceneView`. `SceneView` intentionally excludes states with a non-null `movie` from its animation-resolution reduction. The HUD's `active` size therefore reports the Metal scene surface, not the AVPlayer movie's decoded presentation size.
* The prior diagnostic did not include AVPlayer item status, presentation size, video rect, or buffering state, so the exact state of the flower sequence cannot be proven from that TXT alone. Build 433 records those values.

## Changes

* Add a persisted, default-on `woh.animationRenderLock` switch: “手动锁定所选动画分辨率”.
* With the lock enabled, classify active `screenWave`, active particle sprites/resource preparation, and visible layer `wave`/`noise` effects as animation activity, in addition to explicit transitions and `waiting=animation`.
* Hold the selected reduced resolution for up to 450 ms after the last recognized effect state to bridge brief state hand-offs. Reset the hold on runtime-epoch changes. Never apply the SceneView reduced-resolution path while an AVPlayer movie, native frontend texture overlay, or non-play scene is active.
* With the lock disabled, retain the legacy explicit transition/animation-wait classification.
* Add AVPlayer diagnostics: item/player status, ready-for-display, presentation size, video rect, view bounds, current/duration, rate, buffer flags, seek and failure state. This is observational only; no playback timing, audio synchronization, video gravity, or decoder behavior is changed.
* Include lock state and the current activity reason in `Animation render` diagnostics. Rename the floating HUD cadence labels to `Metal FPS` / `动态 Metal FPS` so they are not mistaken for AVPlayer presentation FPS. Existing one-tap TXT export automatically includes the movie line.

## Validation

* `AnimationRenderPolicyTests`: 408 cases and boundary checks passed with host `g++ -std=c++17 -Wall -Wextra -Werror -UNDEBUG`.
* This container cannot run Xcode, compile Apple Objective-C/Metal frameworks, or validate AVPlayer behavior on an iPhone. No real-device FPS improvement is claimed.
* The movie path remains AVPlayer-backed. The selected 720p/540p SceneView preset does not downscale the movie file; an optional pre-generated lower-resolution MP4 variant would require a separate asset-preparation workflow and synchronization validation.
