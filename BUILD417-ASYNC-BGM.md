# Build 417 — experimental asynchronous BGM preparation

Based on Build 416. The measured title-screen media stage peaked at 169.15 ms; background music setup and play peaked at 54.43 and 114.62 ms respectively (separate counters).

* Only BGM's Vorbis open, loop configuration and first four 8192-frame PCM buffers move to a serial background queue. The copied AssetRange owns its path; the stream is exclusively accessed on the worker until handoff. AVAudioEngine attachment, buffer scheduling, engine start and subsequent refills remain on the main thread. Voice, SE and history playback keep their existing synchronous path.
* Each BGM request owns a cancellation token. Replacement/stop/close cancels outstanding preparation; the worker checks between buffers and before the main-thread attach. Main completion validates the session generation, track identity and token. During suspension/interruption a completed track stays paused until playback is allowed. Current gain and pan are applied on completion.
* Existing fade timing is unchanged, so a slow new preparation can create a short silence or delayed onset. No real-time audio timing guarantee. No change to script, save format, rendering, or image cache.
* Tools drawer: BGM 异步准备（试验）, on by default. Applies to subsequent BGM requests; switching off restores synchronous preparation for new tracks. Restart to compare cold title loading.
* Diagnostics: queued/ready/cancelled/failed/pending, worker duration, main attach duration, request-to-ready latency, main initial start duration (immediate allowed completions only). Main attach/start are asynchronous callbacks and are outside the original Frontend stage measurements. Compare them separately, not just the new Frontend peak.

Host tests: 29 simulated PCM cases (mono/stereo, continuity, EOF, cancellation before/during work and stale token); FrontendUpdatePolicy, SettingsMath, FramePipeline, GPUTextAtlas, GlyphRaster, PersistentGlyphAtlas, ImageTexturePolicy passed. Actual Vorbis fixture, full runtime suite, Xcode/AVFoundation and device playback not run in this build.
