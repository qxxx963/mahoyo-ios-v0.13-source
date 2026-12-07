# v0.33 Stage 9 (Build 340) — audio config and retrospective review

## Changes
- Removed port-only master control from the settings UI, normalization defaults, reset list and media gain path. Legacy master percentage is folded into BGM/voice/SE/movie values on normalization (round-to-nearest percentage point). Normalized settings do not contain `master`, so it is not applied twice. Existing actor volumes, mute and BGM ducking remain. A downgraded build may no longer show the old master value after a new save.
- PC `panel1_*.cbg` includes eight native labels. Display these in their atlas order. Four working volume rows use original small/large endpoints, native unfilled rail/focus state, the bounded knob range and consistent hit bounds; no custom percent text. Radio controls and row separators use the existing native assets. Both Metal and CoreGraphics branches changed. Rows 3 and 7 (system SE and BGM source) only display their native labels, no fake working controls. Audio resources beyond the supplied image HFA, exact PC playback mapping and an independent UI audio path are not yet verified. Do not interpret this build as complete PC audio settings.
- Eight-row screen positions are provisional port choices using the existing text-page row spacing. The PC label order is an asset fact, not proof of the exact PC screen geometry. The original restore-defaults control stays centered, and the iOS back hint stays top-right; Apply/Cancel remain removed.

## Earlier UI audit
- Title: public PC player screenshot at https://i.imgur.com/2QGjs03.jpg (https://www.vogons.org/viewtopic.php?t=97856) supports Continue/Start/Search for bookmark/Config/Extra/Exit ordering with an existing resume save. No new evidence for exact logo/menu coordinates or empty-state layout. Keep stage 8 order fix; do not infer exact placement from the port preview.
- Save/load: previous 20-cell grid and six ordinary pages retained. Re-ran shared signature tests (14 checks including music grid and save cell/detail parameters); no newly verified complete PC frame. Detail panel placement, custom confirmation and bookmark page remain provisional.
- Music: re-ran fourteen transport and pagination signature checks, plus the shared grid checks. Keep 24/24/8 display distribution. Page art, current title/artist, glow and touch return still need original comparison.
- Text: compare against Famitsu PS4/Switch screenshot https://www.famitsu.com/images/000/280/805/y_635a9c3e44c69.jpg; not a Steam screenshot. No Apply/Cancel, native sliders and language art. Read-color option disabled; PC absolute positions not confirmed.
- Voice: stage 4/6 native portraits and rail retained; original unlock policy, actor mapping and PC coordinates unresolved. Manual uses PC artwork but the physical controls displayed are not all implemented on iOS.
- Operation page, CG, history, system menu, archive, tea and fonts were not reimplemented in this stage. The available screenshots are insufficient to certify these modules. PCGamingWiki has an audio section but its screenshots were not accessible during this check.
- The comparison gallery is separate from the source archive, using the user's own extracted native game art. Prior preview pairs are static approximations, not screenshots of an executed port or PC. New audio preview shows demonstration values folded from the prior master slider example.

## Validation
- Fresh C++ builds with assertions enabled: PCFrontendLayout, PCFrontendSprites, SettingsMath passed, including all 10,201 master/channel combinations and audio slider roundtrips and hit bounds.
- Re-ran 14 shared PC signatures, 14 music control signatures, 120 config asset pointers against the uploaded unpacked EXE: passed.
- Re-ran stage 8 real-atlas executable (test source and crop parameters unchanged): 192 decoded images, 1142 nonempty bounded crops. Re-ran stage 8 runtime integration executable; passed; runtime tree unchanged. These are host tests, not Objective-C++ or GPU build verification.
- No Xcode or iOS device available. Actual audio output, Objective-C++ compilation, and touch behavior not verified. Source archive does not include original game EXE/HFA or IPA.
