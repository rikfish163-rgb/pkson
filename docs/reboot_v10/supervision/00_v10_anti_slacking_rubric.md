# 《给明天留一份》 v10.0 Director's Cut — Chief Anti-Slacking Ship Rubric

**Owner:** SUP-V10-1, Chief Anti-Slacking Rubric Architect  
**Status:** Normative v10.0 ship bar  
**Effective:** 2026-12-27  
**Applies to:** The single v10.0 Director's Cut release, including every reachable route, packaged asset, live capture, demo recording, and offline build

This is the complete binary Pass/Fail bar for v10.0. It converts every mandatory product claim into an exact count, runtime observation, pixel measurement, decoded-audio fact, or build artifact. There is no weighted score, confidence level, partial pass, conditional pass, waiver, or majority vote.

## 0. Verdict Protocol

### 0.1 Only two verdicts exist

| Verdict | Exact meaning |
|---|---|
| `PASS` | All nine hard regression bans have `0` hits and all five quantitative ship gates pass at one frozen release identity. Every required denominator, artifact, live observation, and hash is present, directly inspected, current, and consistent. |
| `FAIL` | Any hard regression ban has at least one hit; any quantitative bar is missed; any denominator is incomplete; any required artifact or evidence is missing, unreadable, stale, unreproducible, or belongs to another build; or any contradiction remains unresolved. |

`WARN`, `PARTIAL`, `CONDITIONAL`, `NOT ASSESSED`, `UNKNOWN`, `SKIPPED`, and `N/A` are invalid final statuses. A missing proof is `FAIL — UNPROVEN`. No department may be averaged against another department.

### 0.2 Release identity

A `PASS` record must bind all evidence to one release identity containing:

- source commit SHA and clean-working-tree status;
- the three final package hashes and their common content-pack/build identifier;
- the exact `SHA256SUMS.txt` and its verification log;
- the 24-frame gallery manifest and every frame hash;
- the demo-video hash and capture log;
- Godot `4.8`, OS, display server, `NVIDIA GeForce RTX 3070`, Vulkan renderer string, and UTC execution time;
- every evidence file's path, SHA-256, command, full stdout/stderr log, and exit code.

Evidence from a different commit, build, asset pack, scene state, or capture route is stale and fails the gate it was meant to prove. A summary, contact sheet, edited log, or agent statement never replaces the retained full artifact and log.

### 0.3 No-inflation rule

Every count must come from an authoritative manifest and report `passed / expected`. Counts may include only delivered, authored, player-reachable content. Metadata, schema keys, headings, labels, empty containers, repeated text without a distinct action/consequence, unreachable objects, and test-only fixtures do not count.

---

## 1. Hard Regression Bans — Any Hit Is Instant `FAIL`

### HR-01 — Any Word-Card Or Strikethrough Puzzle

**Instant reject:** Any player-visible word-card, detached word bank, tile grid, tap-to-complete sentence, drag-to-slot word puzzle, strikethrough-driven progression/choice, score attached to words, or equivalent system appears in delivered production code, data, scenes, or the packaged build. Any `FusionWordCard` or `FusionActDirector` symbol or behavior, including a renamed or reimplemented equivalent, is rejected.

A diegetic note, journal, letter, receipt, WeChat message, or radio lyric is not a word card when it is a physically or contextually authored story object and not a detached tile-selection mechanic.

**Required clear proof:** zero denylist hits in production source/data/build, inspected UI scene trees and live input traces, and visual confirmation that no word-card or strikethrough interaction is reachable.

### HR-02 — Any Forced Muting Of Real Character Voices

**Instant reject:** Any `ambient_beds_only` mode, flag, branch, fallback, mix setting, or equivalent behavior suppresses real character voices. Ambient beds may support dialogue but may never replace or silence it on a forced product path.

An explicit player-selected mute setting is permitted. A default, story, route, accessibility, low-audio, or “ambient” mode that silently removes the character-voice contract is not permitted.

**Required clear proof:** zero forced ambient-only paths in production code/data; live cue-trigger traces showing real character voice playback on every authored voiced beat outside an explicit player mute; mute-off/on behavior inspected separately.

### HR-03 — Any Mic Removal Or Zero-Mic Parity Break

**Instant reject:** Any removal or disabling of the consented optional microphone path, or any difference in story outcome, choice availability, tactile interaction, reward, route result, save state, or ending between the permitted/used-mic path and the absent/denied/zero-mic path. Players must never be forced to grant microphone permission.

**Required clear proof:** live public-input runs for both paths, with matching semantic outcomes and interaction availability; microphone permission, refusal, no-device, and mute cases all handled without crash, dead end, or outcome divergence.

### HR-04 — Any Tutorial Text Wall

**Instant reject:** The main flow pauses to explain itself with an auto-opened tutorial/modal containing more than two short sentences, more than 80 CJK-equivalent glyphs, or more than two instruction groups; a control screen requiring more than one distinct dismiss action; opening control/rules narration longer than 6 seconds; stacked banners/callouts/subtitles narrating the same action; or a mandatory “how to play” card.

One short, non-blocking, just-in-time sentence is allowed only when it teaches the immediate authored object/action and does not duplicate another instruction.

**Required clear proof:** inspected first-run route and every new-system introduction, with live timing, rendered text, dismiss input, and subtitle/HUD trace showing zero walls.

### HR-05 — Any Generic AI Chicken Soup Or Therapeutic Moralizing

**Instant reject:** Any unironic player-facing copy that delivers generic advice, psych jargon, a universal lesson, tidy moral closure, a demand to forgive/reconcile, or a sentence that could move unchanged to any character, age, relationship, or project.

Automatic examples and close paraphrases include:

- `爱自己才是终身浪漫的开始`
- `学会接纳不完美的自己`
- `愿你被这世界温柔以待`
- `一切都会好起来的`
- `你值得被爱`
- `成长就是学会和解`
- `先学会爱自己，才能被爱`
- `原来，我一直在等自己原谅自己`
- `治愈自己` / `疗愈内在小孩`
- `你肯定可以的，加油`
- `love yourself first`, `you deserve to be loved`, `everything will be okay`, `heal your inner child`, `accept your imperfect self`

An unlisted line also fails when it states an abstract lesson instead of a concrete action, object, time, memory, or relational consequence; tells the player what to feel; or closes conflict with an aphorism instead of an event.

**Required clear proof:** zero lexicon hits plus direct review of 100% of player-facing narrative/UI/radio/WeChat copy and packaged strings.

### HR-06 — Any Forced Parent Reconciliation Under `family_boundary_locked`

**Instant reject:** While `family_boundary_locked == true`, any parent-reconciliation prompt, ending, recommendation, warmth source, home-return call, forgive/understand closure, `home_voice_f`/`home_voice_m` playback, or path that clears the lock. Forbidden examples include `父母`, `回家`, `和解`, `原谅`, `家里`, `打电话`, and `他们其实` when used to push reconciliation.

The locked state must remain irreversible across save/load and must preserve a real silent, refusal, boundary, or non-reconciliation path.

**Required clear proof:** static/data scan under every locked condition plus full public-route execution for locked and unlocked saves, confirming zero forbidden prompts, speakers, voices, UI, journal entries, endings, or lock-clearing transitions.

### HR-07 — Any HUD Overlap Greater Than `0 px²`

**Instant reject:** Any two simultaneously visible leaf HUD surfaces, controls, or readable HUD blocks have an on-screen rectangle intersection area greater than `0 px²` in any captured runtime state. `G4_HUD_OVERLAP != 0` is an instant failure.

**Required clear proof:** runtime UI layout dump and retained frames for all 24 gallery states and every other required capture, with pairwise intersection calculation producing `0 px²` and visual confirmation that no text/control is clipped or occluded.

### HR-08 — Any Floating Or Duplicate Cutout Sticker Over A Painted Scene

**Instant reject:** Any detached prop cutout floats without a physical/contact anchor over a painted scene, duplicates an object already painted into the scene plate, is stacked twice, or reads as a sticker layer rather than an authored world object.

**Required clear proof:** scene-plate/prop layer inventory, runtime node/transform audit, and direct inspection of every required live frame showing zero floating or duplicate cutouts.

### HR-09 — Any ObjectDB Or Resource Leak At Exit

**Instant reject:** Any `ObjectDB instances leaked at exit`, `resources still in use at exit`, orphan-node leak, RID leak, retained audio player, or equivalent resource/object leak appears on any required clean-exit path.

**Required clear proof:** full unsuppressed exit logs from boot/route/3D workbench/audio/save-load/restart/quit runs for the final build, each showing zero ObjectDB/resource/orphan/leak diagnostics.

---

## 2. Quantitative v10.0 Ship Gates

All five gates are mandatory and binary. A gate passes only at `100%` of its stated denominator.

### SR-01 — Narrative Richness And Copy Contract

**Scope:** all JSON and player-facing strings under `game/data/story/` and `game/data/v10/`, plus the matching strings in the packaged build.

| Measurement | Required v10.0 result |
|---|---|
| Authored narrative units | `>= 1,000` total authored beats + exploration tiers + chat turns + radio segments |
| JSON validity | `100%` valid UTF-8 JSON across every `.json` file in both scopes; `0` parse failures |
| Subtitles | `100%` are `<= 22` visible Unicode characters, contain no line break, and render as exactly one line at every supported viewport/text scale |
| Choice pills | `100%` of visible choice labels are `3–8` visible Unicode characters |
| Legacy contamination | `0` hits in player-facing data, runtime strings, or packaged strings |

**Counting rules:**

- one beat = one authored narrative beat with a stable ID and player-observable content or consequence;
- one exploration tier = one authored inspection tier under one hotspot; tiers 1, 2, and 3 count separately;
- one chat turn = one authored player-visible conversational turn with a stable turn ID, including its visible message/prompt/choice exchange;
- one radio segment = one authored, playable broadcast segment with a stable ID;
- each unit counts once, must be referenced by a delivered reachable route/component, and must not repeat another unit's normalized player-facing content without a distinct branch/action/consequence;
- schema definitions, manifests, labels, headings, empty containers, comments, and test-only content count as zero.

**Legacy contamination** includes `FusionWordCard`, `FusionActDirector`, `WordBoard`, strikethrough/tile-slot puzzle semantics, the 20→54 heart counter, superseded v8/v9 story/route copy, old demo/placeholder strings, and any production placeholder such as `TODO`, `TBD`, `FIXME`, `WIP`, `待补`, `待定`, or `占位`.

**Pass condition:** every row passes simultaneously; a count of `999`, one malformed JSON file, one 23-character subtitle, one two-line rendered subtitle, one 2- or 9-character choice pill, or one legacy string is `FAIL`.

### SR-02 — Autonomous Interaction Space

| Component | Required v10.0 result |
|---|---|
| Free-roam scenes | `10/10` scenes are reachable and each has `>= 10` authored free-roam hotspots |
| Three-tier hotspots | Every hotspot has exactly `3` non-empty tiers; `>= 300` authored tiers total |
| Hotspot placement | Every hotspot anchor uses normalized coordinates with `y <= 0.78` |
| WeChat drawer | Fully interactive drawer with a true silent exit at every conversation and `family_boundary_locked` enforcement |
| FM radio | `4/4` tuneable stations, all playing real authored audio; their union covers all six numbered age bands plus Cantonese |
| Keepsake workbench | Real-time interactive 3D workbench using real GLBs, with live inspection/movement and save/reload persistence |
| Gesture ribbon | `GestureMemoryRibbon` replays only an actual recorded gesture; with no eligible gesture it shows the authored neutral morning-light beat |

**Component rules:**

- free-roam scenes must be the ten delivered scenes `scene_00` through `scene_09`, reachable through the public game route, not isolated test scenes;
- a hotspot must offer a real player inspection action; a decorative hit area or duplicated text does not count;
- the WeChat drawer must open and close through real input, must not trap focus, and must expose a no-reply/silent exit with zero penalty and persisted state; when the family boundary is locked, it must contain zero parent/home/reconciliation prompts or parent voices;
- all four radio stations must tune and play in the live build; `real multi-age/Cantonese audio` means at least one decoded, non-silent human recording from each of `01_child`, `02_teen`, `03_young_adult`, `04_adult`, `05_middle_aged`, `06_elderly`, and `07_cantonese`;
- the keepsake workbench must be an actual real-time 3D view, not a pre-rendered image or fake 2D rotation; it must accept the supported input routes, persist the result, and provide an equivalent path when pointer input is unavailable;
- the gesture ribbon must read canonical interaction history, must not create a second story-state store, and must not alter route/profile selection.

**Pass condition:** all rows pass in the live build. Any missing scene, ninth hotspot, missing tier, `y > 0.78`, forced WeChat reply, broken boundary lock, silent station, missing age/Cantonese band, static 2D workbench, or fabricated/route-mutating gesture replay is `FAIL`.

### SR-03 — 3D And 2D Art Assets

| Measurement | Required v10.0 result |
|---|---|
| Blender GLBs | `18/18` manifest GLBs exist, are unique, and load cleanly in Godot `4.8` |
| PBR materials | `18/18` use valid PBR materials; `0` unshaded/default fallback materials |
| 3D lifecycle | `0` ObjectDB, resource, node, RID, or material leaks on load/unload |
| Calibrated scenes | `10/10` scenes are `1280×720` Chinese-realism scenes with `dark = 0%` and `oversat <= 1%` |
| Transparent props | `37/37` manifest props are genuine transparent RGBA assets |
| Fake or duplicate props | `0` baked-background cutouts, fake checkerboard transparencies, or duplicate floating cutouts |

**Exact measurements:**

- GLBs must have a reproducible Blender `4.5.18` source/export record and a real `.glb` artifact. Each must import, instantiate, render, and unload without error or leak.
- A PBR material must use a metallic-roughness surface with authored base-color and roughness/metallic values or textures. An unshaded material, default white fallback, or flat untextured stand-in fails.
- Scene calibration is measured on final `1280×720` frames from the live hardware-GPU build. With linearized sRGB luminance `L = 0.2126R + 0.7152G + 0.0722B`, a dark pixel has `L < 0.005`; `dark = 0%` means zero such pixels. With HSV saturation `S` and value `V`, an oversaturated pixel has `S > 0.85` and `V >= 0.25`; `oversat <= 1%` means its pixel fraction is `<= 0.01`.
- Each prop must be RGBA with a non-trivial alpha channel: at least one fully transparent pixel and at least one opaque subject pixel, with no opaque rectangular backdrop, baked checkerboard, or painted scene background.

**Pass condition:** every denominator is exact and every measurement passes. `17/18` GLBs, one default material, one leaked resource, one wrong-resolution scene, one dark pixel, `oversat > 1%`, or `36/37` genuine props is `FAIL`.

### SR-04 — Voice And Audio

| Measurement | Required v10.0 result |
|---|---|
| Packaged OGGs | `>= 250` unique, decodable OGG files in the final runtime package |
| Raw WAVs | `0` `.wav` files in the final runtime package/release payload |
| Silent audio | `0` silent or all-zero OGG files |
| Clipped audio | `0` clipped OGG files |
| Provenance | `100%` of shipped audio has CC0-1.0 or Apache-2.0 provenance |
| AI disclosure | `100%` of AI/TTS-derived audio is explicitly disclosed in the manifest and shipped release disclosure |

**Exact measurements:**

- Original voice-corpus WAV files outside the final runtime/release payload do not count as a violation; the zero-WAV rule applies to what is shipped or loaded by the final builds.
- Silent means zero duration, all-zero PCM, or a decoded file with RMS `<= -50 dBFS` and peak `<= -30 dBFS`.
- Clipped means a decoded true peak above `-0.3 dBTP` or a full-scale flat-topped sample run. Each of the `>= 250` packaged OGGs must be decoded in full.
- Every OGG needs a manifest row with packaged path, SHA-256, source ID/path, source hash where derived, transformation chain, and license. Every row's license must be exactly `CC0-1.0` or `Apache-2.0`; missing, unknown, or unverifiable provenance fails.
- Every AI/TTS-derived clip must be marked as such with its generation method and must be covered by the packaged `AI_DISCLOSURE.md`; counts and categories in the manifest, disclosure, and credits must agree.

**Pass condition:** `249` packaged OGGs, one WAV in the package, one silent or clipped file, one unlicensed source, or one undisclosed AI clip is `FAIL`.

### SR-05 — Hardware GPU And Release Verification

| Artifact | Required v10.0 result |
|---|---|
| RTX 3070 Vulkan gallery | `>= 24` distinct live `1280×720` frames from the final build on `NVIDIA GeForce RTX 3070` with Vulkan; `0` software-rendered frames |
| HUD verification | `G4_HUD_OVERLAP = 0` in all gallery frames and all other required captures |
| Gallery integrity | `0` duplicate frame hashes across distinct states; metadata and hashes complete |
| Demo video | Runtime `>= 120.0 s`, fully decodable, with `0` capture/runtime/decoder errors |
| Offline builds | Fresh builds from clean checkout and clean import cache for Linux x86_64, Windows x86_64, and Android arm64-v8a |
| Release checksums | Each build directory's `SHA256SUMS.txt` covers every shipped file and `sha256sum -c` returns `0` with every entry `OK` |

**Artifact rules:**

- gallery frames must come from a non-headless RTX 3070 Vulkan run of the exact final package/build, not from Blender, editor, headless rendering, `llvmpipe`, `lavapipe`, or `swiftshader`;
- the 24-frame minimum is a real golden set of distinct scene/state captures; a contact sheet does not replace the individual frames or their metadata;
- the two-minute demo must be a real final-build recording of at least `120.0` seconds, and its full capture plus decode logs must contain zero errors;
- all three offline packages must be freshly built at the same release identity, launch without network access, reach the main experience, and exit cleanly;
- the Android offline package must have no network permission; every shipped binary, pack, sidecar, disclosure, license, and checksum target must be included in `SHA256SUMS.txt`;
- a package built from cached editor state, a developer-global path, an earlier commit, or a network-dependent resource does not satisfy “fresh offline build.”

**Pass condition:** fewer than 24 frames, one non-RTX/software frame, one reused state hash, one non-zero HUD intersection, a demo under 120 seconds or with one error, a missing/network-dependent target, or one `SHA256SUMS.txt` failure is `FAIL`.

---

## 3. Final Decision Matrix

| Block | Required result |
|---|---|
| Hard regression bans HR-01 through HR-09 | `0` hits |
| SR-01 Narrative richness and copy | `PASS` at `>= 1,000 / 1,000`; all JSON, subtitle, pill, and legacy checks `100%` |
| SR-02 Autonomous interaction space | `PASS` at `10/10`, `>= 10` hotspots per scene, `3` tiers each, `y <= 0.78`, WeChat/FM/workbench/ribbon all live |
| SR-03 3D and 2D art | `PASS` at `18/18`, `10/10`, `37/37`; zero leaks, `dark = 0%`, `oversat <= 1%` |
| SR-04 Voice and audio | `PASS` at `>= 250` OGGs, `0` WAVs, `0` silent/clipped, `100%` provenance/disclosure |
| SR-05 GPU and release | `PASS` at `>= 24` RTX 3070 Vulkan frames, `G4_HUD_OVERLAP = 0`, `>= 120 s` clean demo, `3/3` fresh offline builds with `SHA256SUMS.txt` OK |
| Evidence identity | One release identity; `0` missing, stale, filtered, or contradictory proofs |

The only acceptable final line is:

`V10.0 DIRECTOR'S CUT SHIP VERDICT: PASS`

It may be emitted only when every row above passes. Otherwise the final line is:

`V10.0 DIRECTOR'S CUT SHIP VERDICT: FAIL`

and it must list every failed `HR-*` or `SR-*` ID with the exact count, file/capture/log evidence, and unmet threshold.

---

## 4. Required Binary Audit Record

Copy this structure into the v10 supervision audit. Do not replace missing proof with a narrative claim.

```markdown
# v10.0 Director's Cut Anti-Slacking Verdict

## Identity
- Auditor: SUP-V10-1
- Release commit SHA:
- Working tree clean:
- Linux package SHA-256:
- Windows package SHA-256:
- Android package SHA-256:
- Gallery manifest SHA-256:
- Demo video SHA-256:
- Godot version:
- GPU / renderer / display server:
- Evidence root:
- Audit timestamp UTC:

## Hard Regression Bans
| Ban | Hits | Evidence | Result |
|---|---|---|---|
| HR-01 Word-card/strikethrough puzzle | REQUIRED | REQUIRED | REQUIRED [PASS / FAIL] |
| HR-02 Forced ambient-only/character-voice muting | REQUIRED | REQUIRED | REQUIRED [PASS / FAIL] |
| HR-03 Mic removal or zero-mic parity break | REQUIRED | REQUIRED | REQUIRED [PASS / FAIL] |
| HR-04 Tutorial text wall | REQUIRED | REQUIRED | REQUIRED [PASS / FAIL] |
| HR-05 AI chicken soup/moralizing | REQUIRED | REQUIRED | REQUIRED [PASS / FAIL] |
| HR-06 Forced parent reconciliation while locked | REQUIRED | REQUIRED | REQUIRED [PASS / FAIL] |
| HR-07 HUD overlap > 0 px² | REQUIRED | REQUIRED | REQUIRED [PASS / FAIL] |
| HR-08 Floating/duplicate cutout sticker | REQUIRED | REQUIRED | REQUIRED [PASS / FAIL] |
| HR-09 ObjectDB/resource leak at exit | REQUIRED | REQUIRED | REQUIRED [PASS / FAIL] |

## Quantitative Ship Gates
| Gate | Observed / required | Evidence | Result |
|---|---|---|---|
| SR-01 Narrative richness and copy | REQUIRED | REQUIRED | REQUIRED [PASS / FAIL] |
| SR-02 Autonomous interaction space | REQUIRED | REQUIRED | REQUIRED [PASS / FAIL] |
| SR-03 3D and 2D art | REQUIRED | REQUIRED | REQUIRED [PASS / FAIL] |
| SR-04 Voice and audio | REQUIRED | REQUIRED | REQUIRED [PASS / FAIL] |
| SR-05 Hardware GPU and release | REQUIRED | REQUIRED | REQUIRED [PASS / FAIL] |

## Exact Totals
| Metric | Expected | Observed | Passed | Missing | Evidence |
|---|---|---|---|---|---|
| Authored units | >= 1,000 | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| Valid JSON files | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| Subtitles <= 22 chars / one line | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| Choice pills 3–8 chars | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| Legacy contamination | 0 | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| Free-roam scenes | 10/10 | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| Hotspots | >= 100 | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| Exploration tiers | >= 300 | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| GLBs / PBR / clean load | 18/18 | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| Calibrated scenes | 10/10 | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| Genuine RGBA props | 37/37 | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| Packaged OGGs | >= 250 | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| Raw WAVs in package | 0 | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| Silent / clipped OGGs | 0 | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| Provenance / AI disclosure | 100% | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| RTX 3070 Vulkan frames | >= 24 | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| G4_HUD_OVERLAP | 0 px² | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| Demo duration / errors | >= 120.0 s / 0 | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| Fresh offline builds | 3/3 | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| SHA256SUMS.txt verification | 100% OK | REQUIRED | REQUIRED | REQUIRED | REQUIRED |

## Final Verdict
- Instant-reject hits: REQUIRED
- Failed ship gates: REQUIRED
- Missing/stale/contradictory evidence: REQUIRED
- Final verdict: REQUIRED [PASS / FAIL]
```

Any blank `REQUIRED` cell is `FAIL — UNPROVEN`.
