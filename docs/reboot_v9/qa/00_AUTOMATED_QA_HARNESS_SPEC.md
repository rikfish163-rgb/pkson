# Reboot v9 Automated QA Harness & Anti-Slacking Specification

**Document ID**: `docs/reboot_v9/qa/00_AUTOMATED_QA_HARNESS_SPEC.md`  
**Owner**: `qa-director`  
**Target Engine**: Godot `4.8.stable.official.6b1d9928d` (`/home/dianrobot/.local/bin/godot`)  
**Target Product**: Contemporary Chinese-Realism Emotional Narrative Reboot (4-pillar progression: 爱自己 / 理解爱 / 被人爱 / 爱别人; multi-demographic implicit branching; real multi-age Chinese/Cantonese human voices)  
**Status**: Specification Baseline (Stage 1 — zero game code modified)

---

## 0. Purpose & Core Anti-Slacking Mandate

Every development stage in Reboot v9 MUST prove correctness on the **real runnable artifact** — never on mock fallback stages, headless dummy frames, stubbed audio booleans, or unchecked exit codes.

This specification defines:
1. The **empirically verified RTX 3070 Linux GPU rendering & display contract** for deterministic hardware visual capture.
2. **Eight non-negotiable Anti-Slacking Laws** and formal verdict semantics (`PASS` / `CONCERNS` / `NOT ASSESSED` / `FAIL`) synthesized from `qa-lead.md`, `gate-check/SKILL.md`, `test-standards.md`, and `godot-gdscript-headless-testing/SKILL.md`.
3. **Five concrete automated gates (`G1`–`G5`)** covering subtitle restraint & UI anti-clutter, real multi-age voice audio integrity & live playback, implicit-profiling branch reachability & distinctness, RTX 3070 GPU warm-realism visual polish, and clean Linux/Android exports.
4. The **stage-by-stage phase gate matrix** and cross-department instrumentation contracts.

> **Evidence Labeling Convention** (per engineering rules): Every host capability below is explicitly marked as **[实测]** (empirically executed on this host during spec authoring), **[文档确认]** (verified from Godot CLI `--help` or repo files), or **[设计契约]** (target requirement for v9 implementation).

---

## 1. Verified Host Environment & RTX 3070 GPU Rendering Contract

### 1.1 Host Hardware & Toolchain Inventory **[实测]**

| Component | Verified Value / Path | Status |
|---|---|---|
| GPU | `NVIDIA GeForce RTX 3070` (8192 MiB VRAM, driver `580.196.07`, `display_active=Enabled`) | Ready |
| Vulkan ICD | `/usr/share/vulkan/icd.d/nvidia_icd.json` (`Vulkan 1.4.312`); software `lvp_icd.x86_64.json` also present | Pin NVIDIA ICD |
| EGL / DRM | `/dev/dri/card1`, `/dev/dri/renderD128`, `/usr/share/glvnd/egl_vendor.d/10_nvidia.json` (`libEGL_nvidia.so.0`) | Ready |
| Live Xorg Display | `DISPLAY=:0` (`Xorg vt2`, `HDMI-0 1920x1080@60Hz`, `XAUTHORITY=/run/user/1000/gdm/Xauthority`) | Active |
| Virtual X Server | `/usr/bin/xvfb-run` (`Xvfb`) | Ready |
| Godot Binary | `/home/dianrobot/.local/bin/godot` (`4.8.stable.official.6b1d9928d`) | Ready |
| Export Templates | `~/.local/share/godot/export_templates/4.8.stable/` (`linux_release.x86_64`, `android_release.apk`, `windows_release_x86_64.exe`, etc.) | Ready |
| Android Toolchain | JDK 17 (`~/.local/share/jdk-17`, Temurin `17.0.21.1`), Android SDK (`~/Android/Sdk`, `build-tools/35.0.0` & `36.1.0` with `aapt2` + `apksigner`), `~/.android/debug.keystore` | Ready |
| Audio Stack | `PulseAudio 15.99.1` (`/run/user/1000/pulse/native`), Godot drivers `["PulseAudio", "ALSA", "Dummy"]`, `--write-movie` supported | Ready |
| Media & Python | `~/.local/bin/ffmpeg`, `/usr/bin/ffprobe`, Python `PIL`, `numpy`, `scipy`, `wave` | Ready |
| Voice Corpus | `/home/dianrobot/pkson/assets/audio/voices/manifest.json`: 532 real voices (`123.57 MiB`, 24 kHz 16-bit mono PCM WAV, ~`-18.5 dBFS RMS`, peak `<= -1.5 dBFS`, 7 groups: `01_child` 7, `02_teen` 96, `03_young_adult` 226, `04_adult` 90, `05_middle_aged` 79, `06_elderly` 9, `07_cantonese` 25; male 238 / female 294; CC0 1.0 / Apache-2.0) | Ready |

### 1.2 Empirical 5-Path GPU / Display Matrix **[实测]**

All five display/rendering paths were directly probed on this machine with a real Godot `4.8.stable` 3D scene (`Camera3D` + `DirectionalLight3D` + `MeshInstance3D`) reading back `root.get_texture().get_image()`:

| Path | Command Pattern | `DisplayServer` | Reported GPU Adapter & API | Viewport Readback | QA Verdict & Role |
|---|---|---|---|---|---|
| **A (Xvfb + Vulkan + NVIDIA ICD)** | `VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/nvidia_icd.json xvfb-run -a -s "-screen 0 1280x720x24" godot --audio-driver Dummy --rendering-driver vulkan ...` | `X11` | `NVIDIA GeForce RTX 3070` (`Vulkan 1.4.312 - Forward+`) | Valid real pixels (`mean_rgb=[0.35,0.317,0.293]`) | **PRIMARY CI / AUTOMATED GPU CAPTURE** — real RTX 3070 hardware, zero popup on desktop, no `XAUTHORITY` needed |
| **B (Live Xorg `:0` + Vulkan)** | `DISPLAY=:0 XAUTHORITY=/run/user/1000/gdm/Xauthority godot --audio-driver Dummy --rendering-driver vulkan ...` | `X11` | `NVIDIA GeForce RTX 3070` (`Vulkan 1.4.312 - Forward+`) | Valid real pixels (identical RGB mean to Path A) | **SECONDARY / INTERACTIVE DESKTOP CAPTURE** — use for desktop windowing or live human playtest |
| **C (Live Xorg `:0` + OpenGL3)** | `DISPLAY=:0 XAUTHORITY=/run/user/1000/gdm/Xauthority godot --audio-driver Dummy --rendering-driver opengl3 ...` | `X11` | `NVIDIA GeForce RTX 3070` (`OpenGL 3.3.0 NVIDIA 580.196.07 - Compatibility`) | Valid real pixels (`mean_rgb=[0.348,0.315,0.291]`) | **REQUIRED ONLY FOR GL_COMPATIBILITY HARDWARE CHECK** (flashes desktop window) |
| **D (Xvfb + OpenGL3)** | `xvfb-run -a -s "-screen 0 1280x720x24" godot --audio-driver Dummy --rendering-driver opengl3 ...` | `X11` | **`Mesa - llvmpipe (LLVM 15.0.7, 256 bits)` (CPU software!)** | Software pixels + VSync warning | **FORBIDDEN FOR G4 GPU POLISH** — Xvfb lacks NVIDIA GLX and silently degrades to CPU `llvmpipe` |
| **E (Headless)** | `godot --headless --audio-driver Dummy ...` | `headless` | `""` (Dummy rasterizer) | **`0x0` NULL (`ERROR: Parameter "t" is null.`)** | **FORBIDDEN FOR G4 VISUALS** — strictly for L1/L2/G3 headless logic, graph, and export runs |

### 1.3 Canonical Hardware GPU Assertion Contract **[设计契约]**

Every GPU capture script (`playtest_v9_live_gpu.gd` and showcase recorder) MUST execute this hardware check before frame 1 and write the result into `gpu_capture_manifest.json`:

1. Always set `VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/nvidia_icd.json` when running under `xvfb-run` so Vulkan never silently binds Mesa `lvp_icd.x86_64.json` (lavapipe).
2. Always force exact viewport dimensions (`root.content_scale_size = Vector2i(1280, 720)`, `root.size = Vector2i(1280, 720)`, `DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)`, `DisplayServer.window_set_size(Vector2i(1280, 720))`). *Empirical note **[实测]***: without explicit `window/size/viewport_width=1280` or `window_set_size`, Godot 4.8 defaults to `1152x648` under `xvfb-run`.
3. Hard-fail with exit code `2` if:
   - `DisplayServer.get_name() == "headless"`
   - `RenderingServer.get_video_adapter_name()` is empty or matches case-insensitively `llvmpipe|lavapipe|swiftshader|software|dummy`
   - `RenderingServer.get_video_adapter_vendor()` does not contain `NVIDIA` (unless an explicit `--allow-non-nvidia` flag is set on a different GPU workstation; never in local RTX 3070 gates).

---

## 2. Anti-Slacking Governance & Verdict Model

### 2.1 The Eight Anti-Slacking Laws **[设计契约]**

| # | Anti-Slacking Law | Concrete Enforcement Mechanism |
|---|---|---|
| **L1** | **No Fallback Stages in Acceptance Captures** | Unlike `unruly_words/tools/capture_v8_gallery.gd` (which built `_fallback_quads_root`, `_fallback_board_root`, and `_fallback_overlay`), Reboot v9 visual gates MUST boot the actual shipped `res://scenes/main.tscn` with ZERO synthetic fallback meshes, lights, or UI overlays. Any fallback code path in a QA runner is a **Blocker**. |
| **L2** | **Exit Code `0` Alone Proves Nothing** | Per `godot-gdscript-headless-testing/SKILL.md`, Godot exits `0` despite `SCRIPT ERROR:`, `Parse Error:`, `push_error()`, or leaked resources. Every Godot invocation MUST be wrapped in `timeout`, capture stdout+stderr to a log file, grep-fail on `SCRIPT ERROR:\|Parse Error:\|Compile Error:\|^ERROR:\|ObjectDB instances leaked at exit\|resources still in use at exit\|RID allocations of type .* were leaked`, AND assert a JSON pass marker with `assertions_passed >= 1` and `assertions_failed == 0`. |
| **L3** | **A Gate You Have Not Watched Fail Is Not a Gate** | Per `test-standards.md`, every newly added QA gate script or regression test MUST be verified red-before-green at least once (inject a deliberate violation—e.g. a 50-char bloated subtitle, a zeroed silent WAV, a dead branch, a black frame, or a magenta pixel—and record its non-zero exit code in the PR/gate setup note). |
| **L4** | **No Stubbed Audio Proofs** | Setting `AudioDirector.has_output = false` or asserting a mock `play_called == true` flag is **FORBIDDEN** for Gate G2. G2 requires both real decoded waveform checks on disk AND live Godot audio output verification (`--write-movie` mixed PCM `frame.wav` and/or `AudioServer` live bus peak + advancing `get_playback_position()`). |
| **L5** | **No Headless or Software-Rasterizer Visual Claims** | `--headless` screenshots and `llvmpipe`/`lavapipe` renders are rejected automatically by Gate G4's GPU adapter assertion. |
| **L6** | **No Stale Evidence** | Every gate JSON report MUST record `git_head_sha`, `git_dirty`, and `generated_at_utc`. Any report whose `git_head_sha` predates the latest commit touching `scenes/`, `scripts/`, `data/`, `assets/`, or `shaders/` is marked **`FAIL (stale_evidence)`**. |
| **L7** | **`NO_CHECK` / `NOT ASSESSED` Is Never `PASS`** | Per `gate-check/SKILL.md`, skipped checks (e.g. no Android device attached for `adb` test, missing test runner, or unrun sub-gate) MUST report `NOT ASSESSED` with reason. Never coerce `SKIP` into `PASS`. |
| **L8** | **Never Auto-Manufacture Green Reports** | Per `gate-check/SKILL.md` Collaborative Protocol, a failing gate reports exact blockers and failing artifact paths. QA scripts never silently relax thresholds, skip broken tests, or fabricate missing artifacts to force `PASS`. |

### 2.2 Formal Gate Verdicts (Aligned with Canonical Reconciliation Lock)

- **`PASS`**: All required blocking checks executed cleanly against current `HEAD`, zero hard failures, zero unexplained `NOT_ASSESSED` on blocking items.
- **`PASS_WITH_FIXES`**: Zero blocking failures, but advisory target deviations exist (e.g. subtitle length `23–28` chars above preferred `22`-char target, or non-blocking sub-gate not yet applicable). Required Stage 2–4 gates operate in binary mode (`--strict` promotes any warning to `REJECT`).
- **`NOT_ASSESSED`**: One or more required inputs/runners/devices were absent or not run. Cannot satisfy a blocking gate.
- **`REJECT`**: Any blocking threshold breached, script/compile error, resource leak, GPU software fallback, missing artifact, or stale evidence.

### 2.3 Story-Type → Required Automated Evidence Matrix

Extends `.skills_ref/Claude-Code-Game-Studios/.claude/agents/qa-lead.md` for Reboot v9:

| Story Type | Mandatory Automated Gates | Retained Evidence Path | Gate Level |
|---|---|---|---|
| **Logic** (profiling math, state machine, ledger, save/load) | `G3` headless unit tests (`tests/unit/<sys>/`) + leak scan | `build/reboot_v9/qa/g3_unit.json` | BLOCKING |
| **Narrative / Script** (scenes, beats, branching dialogue) | `G1` copy/bloat check + `G3` graph reachability & distinctness | `build/reboot_v9/qa/g1_copy.json`, `g3_branches.json` | BLOCKING |
| **Audio / Voice** (voice casting, SFX, ambience, mic/no-mic) | `G2-A` waveform & multi-age cast audit + `G2-B` live audio mix check | `build/reboot_v9/qa/g2_audio.json` | BLOCKING |
| **Visual / Feel** (3D/2.5D spaces, warm lighting, shaders, props) | `G4` RTX 3070 live screenshots + warmth/luminance audit + contact sheet | `build/reboot_v9/qa/gallery/contact_sheet.png`, `g4_visual.json` | BLOCKING |
| **UI** (subtitles, choices, ledger, elder `1.35x` mode, title/finale) | `G1` runtime UI anti-clutter + `G4` layout dump + WCAG 2.1 audit + screenshots | `build/reboot_v9/qa/gallery/`, `g4_visual.json` | BLOCKING |
| **Integration** (end-to-end act flow, save→reload→finale) | `G3` full persona E2E + `G4` RTX 3070 live playthrough | `build/reboot_v9/qa/g3_e2e.json`, `g4_visual.json` | BLOCKING |
| **Config / Data** (tables, tuning, export presets) | `G1` schema check + `G5.1` `--import` clean check | `build/reboot_v9/qa/g5_import.json` | BLOCKING |
| **Export / Release** (Linux binary, Android APK) | `G5` full export + Linux RTX 3070 binary boot + APK `apksigner`/`aapt2` | `build/reboot_v9/qa/g5_export.json`, `SHA256SUMS.txt` | BLOCKING |

### 2.4 Unified Gate Report Schema (`qa_gate_report.v9.json`) **[设计契约]**

Every gate script (`G1`–`G5`) writes an atomic JSON report conforming to this envelope so the master runner can aggregate verdicts cleanly without regex scraping:

```json
{
  "schema": "pkson.reboot_v9.qa_gate_report.v1",
  "gate_id": "G1 | G2 | G3 | G4 | G5",
  "stage": "S1 | S2 | S3 | S4 | S5 | S6",
  "verdict": "PASS | CONCERNS | NOT_ASSESSED | FAIL",
  "generated_at_utc": "2026-12-26T15:00:00Z",
  "git_head_sha": "<40-char-sha>",
  "git_dirty": false,
  "runner_command": "<exact command>",
  "assertions": { "passed": 42, "warned": 0, "failed": 0, "not_assessed": 0 },
  "blockers": [],
  "warnings": [],
  "artifacts": [],
  "metrics": {}
}
```

---

## 3. Gate G1 — Subtitle Restraint, Copy Hygiene & Anti-Clutter UI Gate

**Failure Mode Prevented**: Wall-of-text visual novel dumps, redundant narration repeating voice lines or UI prompts verbatim, loud/cluttered tutorial banners ("提示：点击屏幕继续"), leaked debug/v8 tokens (`字不听话`, `LVL_01`, `#e_`), therapy-speak/preachy chicken soup, missing CJK glyphs (tofu `□`), or clipped/overlapping UI at `1.0x` and `1.35x` elder font scales.

### 3.1 Static Data & Script Audit (`tools/reboot_v9/qa/check_narrative_copy.py`) **[设计契约]**

Scans all narrative scene/beat JSON/Tres data files (`data/scenes/**`, `data/beats/**`, `data/ui_strings/**`):

| Check ID | Rule & Metric | Hard `FAIL` Threshold | `CONCERNS` Threshold |
|---|---|---|---|
| **G1.1 Beat & Choice Char Cap** | Visible CJK/printable character count per single `DialogueBeat` subtitle (excluding BBCode tags & trailing whitespace) AND per interactive choice button | Subtitle `> 28 chars` OR `> 1 rendered line`; Choice label `> 12 CJK chars` | Subtitle `23–28 chars` (preferred target `<= 22 chars`); Choice label `9–12 chars` (preferred target `<= 8 chars`) |
| **G1.1b Text-Free Silence Ratio** | Fraction of authored scene beats/holds intentionally text-free (`25%–35%` visual breathing space across cinema establish/aftertaste holds) | `< 15%` text-free beats across a full act (wall-to-wall chatter) | `15%–24%` (below `25%–35%` narrative pacing target) |
| **G1.2 Zero Redundant Subtitles** | Consecutive beat comparison within same scene (window = 2 beats) AND comparison between `subtitle_text` and any simultaneous `ui_prompt`/`narration_text` | Exact duplicate OR 2-gram Jaccard similarity `>= 0.70` (unless beat explicitly sets `deliberate_echo: true`, capped at `<= 1` per scene); OR `>= 2` simultaneous text channels describing the same action | Jaccard `0.55–0.69` |
| **G1.3 Zero Cluttered Tutorial Banners** | Inspects UI/beat metadata & strings for persistent tutorial banners (`tutorial_banner`, `hint_box`, `guide_modal`, strings matching `新手引导\|操作指南\|提示：点击\|按住此处以\|教程`) | Any persistent tutorial banner node/config; OR any tutorial/affordance text after Scene 1; OR any Scene 1 micro-affordance `> 8 CJK chars` or lacking `auto_dismiss_on_first_action: true` | More than 2 micro-affordances across entire Scene 1 |
| **G1.4 Zero Legacy & Dev-Leak Strings** | Regex scan across all player-facing text fields (`title`, `subtitle`, `choice`, `ledger`, `ending`, `ui`) | Any match of `字不听话\|WordBoard\|WordTile\|词块\|LVL_\d+\|#e_\|TODO\|FIXME\|TBD\|PLACEHOLDER\|Lorem\|DEBUG\|\[To be designed\]` | Unlocalized raw English key (`snake_case` with `_` in Chinese copy) |
| **G1.5 Anti-Preachy / Anti-Therapy-Speak Guard** | Configurable blacklist of didactic chicken-soup & clinical therapy clichés (co-owned with `@narrative-lead`: e.g. `要学会爱自己`, `原生家庭创伤`, `自我接纳练习`, `正能量`, `治愈系`, `你必须原谅`) | Any direct match in dialogue/narration/ending copy (unless explicitly whitelisted as an ironic NPC line with `ironic_quote: true`) | — |
| **G1.6 Voice-Subtitle Pacing Sync** | For every voice-backed beat with real audio duration `D` sec and char count `C` | `C / D > 8.5 chars/sec` (too fast to read) OR `display_hold_sec < max(1.5, D)` (subtitle vanishes before speaker finishes) | `C / D > 6.5` or `< 1.5 chars/sec` |
| **G1.7 Zero Missing Font Glyphs** | Extracts the exact Unicode codepoint set of ALL player-facing strings and checks against the shipped CJK font `cmap` table (`fontTools` / `PIL` glyph check) | `missing_glyphs > 0` | Font file size `> 6.0 MiB` (mobile budget alert) |

### 3.2 Runtime UI Anti-Clutter Audit (Executed inside `playtest_v9_live_gpu.gd`) **[设计契约]**

At every captured keyframe (both `1.0x` standard scale and `1.35x` elder large-font scale), the harness traverses the live `SceneTree` `CanvasLayer`/`Control` hierarchy and writes `ui_layout_dump.json`:

1. **`visible_subtitle_nodes <= 1`** at all times (zero stacked/ghost subtitles from previous beats).
2. **`visible_tutorial_banner_nodes == 0`** (hard assertion against any node named/grouped `TutorialBanner`, `GuideBanner`, `HintOverlay` after first interaction).
3. **Viewport Bounds & Zero Clipping**: Every visible `Control` with non-empty text has `global_rect` completely inside `[0, 1280] x [0, 720]` (1 px tolerance), `size.x > 0`, `size.y > 0`, and for `Label`/`RichTextLabel`: `get_visible_line_count() == get_line_count()` (no silent bottom clipping at `1.35x` font scale!).
4. **Zero Sibling Overlap**: Pairwise intersection area of visible interactive `Button`/`ChoiceItem` controls and subtitle boxes MUST be `0 px²`.
5. **Active-Story HUD Character Ceiling**: During non-modal storytelling frames, total visible text across all HUD/subtitle nodes `<= 42 CJK chars` (prevents subtitle + top-left mission tracker + bottom-right keybind legend bloat).

---

## 4. Gate G2 — Multi-Age Real Voice Audio & Non-Silent WAV/OGG Integrity Gate

**Failure Mode Prevented**: Shipping a 532-voice corpus while only wiring 1 audio clip (the v8 failure mode); silent, truncated, clipped, or corrupt WAV/OGG files; missing Godot `.import` metadata; silent bus misrouting masked by `has_output = false` in tests; broken experience for players without a microphone.

### 4.1 G2-A: Static Asset, Acoustic & Multi-Age Casting Audit (`tools/reboot_v9/qa/check_audio_integrity.py`) **[设计契约]**

Validates EVERY audio file referenced by `docs/reboot_v9/audio/voice_cast_index.json`, narrative data (`VoiceCue` refs), and scene/script audio tables:

1. **Existence, Import & License Integrity (Hard `FAIL`)**:
   - File exists on disk under `res://assets/audio/` and is non-empty (`> 1024 bytes`).
   - Corresponding `.import` sidecar exists after `godot --headless --import` (or matches explicit `AudioStreamWAV.load_from_file` runtime policy), with zero broken `res://` path references.
   - Source license in manifest is verified commercial-safe (`CC0 1.0`, `Apache-2.0`, `MIT`, or original studio recording).

2. **Decoded Waveform Acoustic Integrity (Hard `FAIL`)**:
   - Decodes actual audio samples (Python `wave` + `numpy` for `.wav`; `ffprobe` + `ffmpeg -v error -i <file> -f s16le -ac 1 -ar 24000 -` for `.ogg`/`.mp3`) — NEVER relies solely on metadata fields in `manifest.json`:

| Acoustic Metric | Voice Cues (`.wav` / `.ogg`) | Ambience & Music Stems | UI / Tactile Foley |
|---|---|---|---|
| **Duration** | `0.40s <= dur <= 18.0s` | `dur >= 4.0s` | `0.05s <= dur <= 4.0s` |
| **Non-Silent RMS** | `-34.0 dBFS <= RMS <= -10.0 dBFS` (target `-18.5 ± 4 dB`) | `-44.0 dBFS <= RMS <= -14.0 dBFS` | `-40.0 dBFS <= RMS <= -8.0 dBFS` |
| **Active Signal Ratio** (`20ms` frames `> -50 dBFS`) | `>= 30%` of file duration (blocks dead-air padding) | `>= 75%` of file duration | `>= 15%` of file duration |
| **Anti-Clipping Peak** | `peak <= -0.5 dBFS`, zero runs of `>= 4` consecutive samples at `|x| >= 0.999` | `peak <= -0.5 dBFS`, `0` clip runs | `peak <= -0.3 dBFS`, `0` clip runs |
| **DC Offset & Sanity** | `|mean(x)| < 0.01`, `0` NaN/Inf, valid sample rate (`24000`/`44100`/`48000 Hz`) | Same | Same |

3. **Multi-Age Real Human Voice Casting Quota (Hard `FAIL`)**:
   Cross-references all reachable `VoiceCue` entries in the game's narrative graph against the verified casting index (`01_child`, `02_teen`, `03_young_adult`, `04_adult`, `05_middle_aged`, `06_elderly`, `07_cantonese`):
   - **Unique Wired Voices**: `>= 12` distinct real voice files actively bound in reachable beats for **Stage 3 (Vertical Slice)**; `>= 30` distinct real voice files for **Stage 4–6 (Production/Release)**.
   - **Multi-Age Tier Breadth**: Reachable cast MUST span `>= 4` distinct age tiers (including at least one youth tier `01_child|02_teen`, one young-adult tier `03_young_adult`, one mature tier `04_adult|05_middle_aged`, and one elder/dialect tier `06_elderly|07_cantonese`).
   - **Gender Balance**: Both `male` and `female` real voices actively wired (`>= 25%` each in Stage 4–6).
   - **No Lazy Single-Clip Reuse**: No single voice WAV/OGG file may be assigned to two distinct speaking characters (`character_id` sets per voice file MUST have cardinality `1`, excluding radio/crowd ambient bed).

### 4.2 G2-B: Live Runtime Playback & Mixed PCM Verification (`tools/reboot_v9/qa/verify_live_audio.gd` + `audit_live_audio_mix.py`) **[设计契约]**

Proves that voices actually play audibly through Godot's live `AudioServer` during real scene execution (defeating the `has_output = false` slacking trap):

1. **Deterministic Mixed-Audio Movie-Writer Capture** (**[文档确认]** Godot `4.8.stable` `--write-movie` writes synchronized `frame.wav` alongside frames):
   ```bash
   VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/nvidia_icd.json \
   xvfb-run -a -s "-screen 0 1280x720x24" \
   timeout 120s godot --rendering-driver vulkan \
     --write-movie build/reboot_v9/qa/audio_probe/frame.png \
     --fixed-fps 30 --quit-after 900 \
     --path <v9_project_dir> --script res://tests/qa/verify_live_audio.gd
   ```
   - `verify_live_audio.gd` boots the real game audio bus layout (`Master`, `Voice`, `Ambience`, `SFX`), triggers `>= 4` real multi-age `VoiceCue` moments across real scenes (not muted, not stubbed), and logs exact frame-indexed JSON lines:
     `AUDIO_CUE_EVENT:{"frame_start":60,"frame_end":165,"cue_id":"...","age_group":"06_elderly","file":"...","bus":"Voice"}`
   - During playback, the GDScript runner ALSO asserts per active cue:
     - `player.stream != null`
     - `player.playing == true`
     - `player.get_playback_position()` advances monotonically by `>= 0.15s` across ticks
     - `not AudioServer.is_bus_mute(voice_bus_idx)` and `AudioServer.get_bus_volume_db(voice_bus_idx) > -24.0`
   - Post-run, `audit_live_audio_mix.py` reads the actual mixed `build/reboot_v9/qa/audio_probe/frame.wav` produced by Godot and verifies for **every logged `AUDIO_CUE_EVENT` window `[frame_start/30, frame_end/30]`**:
     - Window RMS `>= -38.0 dBFS` and peak `>= -24.0 dBFS` (proving non-silent audio actually reached the Master mix!).
     - Window energy rises `>= +4.0 dB` over preceding quiet baseline (or shows non-stationary speech modulation variance if ambient bed is active).
     - Zero full-scale clipping (`peak <= -0.3 dBFS`, `0` clip runs) and zero buffer-underrun NaN/silence dropouts (`> 150ms` exact-zero flatline inside an active voice window = `FAIL`).
2. **Zero-Mic Parity Verification (Hard `FAIL` if broken)**:
   - Runs every voice/microphone interactive beat with `force_mic_unavailable = true` (simulating desktops/phones without mic permission) and asserts the tactile/gentle-choice parity path completes cleanly, emits the same emotional progression signals, and never deadlocks or prompts an OS permission crash.

---

## 5. Gate G3 — Implicit-Profiling Branch Reachability & Distinctness Gate

**Failure Mode Prevented**: Dead or unreachable narrative branches; "illusion of choice" where distinct implicit demographic profiles converge onto nearly identical text/voices; regression back into explicit onboarding questionnaires ("请选择您的年龄/身份"); soft-locked choice predicates; forced toxic family reconciliation; or broken save/reload state divergence.

### 5.1 Static Narrative Graph Verification (`tools/reboot_v9/qa/verify_branch_graph.py`) **[设计契约]**

Parses the authored scene/event graph (`SceneEventDef` / `DialogueBeat` / `ImplicitProfile` transition rules) and enforces:

| Check ID | Graph Invariant | Hard `FAIL` Condition |
|---|---|---|
| **G3.1 100% Reachability** | Forward reachability (BFS/DFS) from initial state across valid choice/prop edges | Any authored `scene_id`, `branch_id`, or `ending_id` unreachable (`unreachable_count > 0`) |
| **G3.2 Zero Dead-Ends & Traps** | Every non-ending node has `>= 1` satisfiable outgoing transition; every reachable cycle has a guaranteed exit edge | Any non-ending state with `out_degree == 0`, or strongly connected component without exit |
| **G3.3 Schema & Predicate Validity** | Every condition expression referencing `ImplicitProfile` or `WarmthLedgerState` keys matches the typed GDScript schema defined by `@godot-lead` | Unknown profile key, invalid enum value, or unsatisfiable predicate (e.g., mutually exclusive flags required simultaneously) |
| **G3.4 Four-Pillar Spine Integrity** | Every path from Start to any Finale visits all 4 emotional pillars in monotonic order (`爱自己` → `理解爱` → `被人爱` → `爱别人`) | Any complete path skipping a pillar or reversing pillar progression without explicit flashback tag |
| **G3.5 Zero Questionnaire & `family_boundary_locked` Safety Valve** | Scans opening profiling micro-events (`S1–S3`) for explicit demographic form prompts; tests `family_boundary_locked` irreversibility and 6 equal-dignity exits (`EXIT_BOUNDARY_SELF`, `EXIT_QUIET_KEEP`, etc.) | Any explicit age/gender/job questionnaire widget in `S1–S3`; any path that clears `family_boundary_locked` once set or routes into forced toxic family reconciliation; OR any ending penalizing boundary-setting |

### 5.2 Headless Combinatorial Persona Simulator (`tests/qa/verify_branch_reachability.gd`) **[设计契约]**

Runs inside real Godot `4.8.stable` (`godot --headless --path <v9_project_dir> --script res://tests/qa/verify_branch_reachability.gd`) driving the actual narrative engine and `ImplicitProfile` accumulator (NO re-implemented Python shadow logic!):

1. **Canonical Synthetic Persona Matrix** (aligned with `narrative/00_EMOTIONAL_ARCHITECTURE.md`, driven purely by **organic rain-evening opening micro-events `S1–S3`**, never by injecting raw profile structs!):
   - `P1_TRACK_U_CAMPUS`: Campus / youth / exam & dorm cues (`U` track)
   - `P2_TRACK_W_WORKPLACE`: Workplace / AI-squeeze / late-night overtime cues (`W` track + `ai_fatigue_lens`)
   - `P3_TRACK_S_URBAN_SOLO`: Urban solo / migrant solitude & quiet-room cues (`S` track)
   - `P4_TRACK_FA_INTIMACY`: Intimacy / close-bond vulnerability cues (`F-A` track + `intimacy_lens`)
   - `P5_TRACK_FB_SAFE_FAMILY`: Safe/warm family & elder care cues (`F-B` track, also tested at `1.35x` elder font scale)
   - `P6_TRACK_FC_BOUNDARY`: Boundary-protected family path triggering irreversible `family_boundary_locked` + hesitant/retreat actions (proves zero forced reconciliation, zero punishment, and clean completion via `EXIT_BOUNDARY_SELF` / `EXIT_QUIET_KEEP`)
2. **Branch Distinctness Metric (Anti-Fake-Branching — Hard `FAIL`)**:
   For each persona run, records full ordered sets: `visited_scenes`, `displayed_beat_ids`, `rendered_dialogue_texts`, `played_voice_ids`, `tactile_props`, and `ending_variant`.
   - Computes pairwise **Content Jaccard Distance** `D(A, B) = 1 - |S_A ∩ S_B| / |S_A ∪ S_B|` over `(beat_id, rendered_dialogue_text)` and over `played_voice_ids` across distinct demographic personas (`P1..P5`):
     - **Hard `FAIL`** if any distinct demographic pair has dialogue distance `D_text < 0.30` (meaning `> 70%` copy-paste identical dialogue) OR voice distance `D_voice < 0.25` (meaning distinct life paths aren't hearing distinct people/voices).
     - **Target (`PASS`)**: `D_text >= 0.35`, `D_voice >= 0.35`, and `>= 3` distinct ending/post-finale reflection variants reachable across the persona matrix.
3. **Save/Reload & Ledger Mutation Determinism (Hard `FAIL`)**:
   - Mid-run at Act 2 (after implicit profiling has locked/converged), saves state to an isolated temporary `XDG_DATA_HOME`, tears down the session, reloads from disk, continues to Finale, and asserts **byte-identical** downstream `beat_ids`, `ImplicitProfile`, and `ending_variant` compared to an uninterrupted run.
   - Exercises ledger memory deletion/editing (if supported) and confirms zero orphan references, zero crashes, and immediate downstream reflection update.

---

## 6. Gate G4 — RTX 3070 Hardware GPU Visual Polish & Anti-Broken-UI Gate

**Failure Mode Prevented**: Regression to v8's cold, dark-void wooden-desk toy aesthetic; black/white/transparent dead screens; pink/magenta missing-shader frames; illegible low-contrast subtitles; giant UI clutter blocking real Chinese-realism scenes; broken `1.35x` elder typography; or fake visuals captured on `--headless` / `llvmpipe`.

### 6.1 Mandatory Live-Scene RTX 3070 Playthrough Capture (`tools/reboot_v9/qa/playtest_v9_live_gpu.gd`) **[设计契约]**

Replaces both `capture_v8_gallery.gd` (retired because of fallback staging) and `playtest_v8_live_gpu.gd` with a single **zero-fallback live playthrough capture harness**:

- **Canonical Invocation**:
  ```bash
  VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/nvidia_icd.json \
  xvfb-run -a -s "-screen 0 1280x720x24" \
  timeout 180s godot --audio-driver Dummy --rendering-driver vulkan \
    --path <v9_project_dir> --script res://tests/qa/playtest_v9_live_gpu.gd \
    -- --out-dir /home/dianrobot/pkson/build/reboot_v9/qa/gallery
  ```
- **Required Minimum Keyframe Gallery** (all `1280x720`, PNG, paired with `ui_layout_dump.json` + `gpu_capture_manifest.json`):
  1. `01_title.png` — Title screen (real warm Chinese-realism scene live in background, zero dev jargon, zero SaaS box).
  2. `02_opening_implicit_sense.png` — Opening scene with organic implicit-sensing interaction (zero questionnaire form).
  3. `03_pillar1_self_love_branchA.png` — Pillar 1 (`爱自己`) real scene (Persona A, e.g., rain-washed balcony / late-night noodle kitchen).
  4. `04_pillar1_self_love_branchB.png` — Pillar 1 (`爱自己`) distinct demographic scene (Persona B, proves visual/copy divergence).
  5. `05_pillar2_understand_love.png` — Pillar 2 (`理解爱`) tactile prop interaction + active subtitle.
  6. `06_pillar3_being_loved.png` — Pillar 3 (`被人爱`) warm lighting shift + real voice beat active.
  7. `07_pillar4_loving_others.png` — Pillar 4 (`爱别人`) active choice / gentle outreach moment.
  8. `08_elder_font_135x.png` — `1.35x` elder large-font accessibility layout on a dense beat (proves zero clipping/overlap).
  9. `09_warmth_ledger_modal.png` — Warmth ledger / keepsake memory view (real committed session entries, zero raw `#e_` IDs).
  10. `10_finale_warm_room.png` — Finale & post-finale warm room reflection (noticeably warmer/brighter than opening).
- **Per-Frame Capture Discipline**: Wait `>= 6` `process_frame` ticks + `RenderingServer.force_draw(false)` before `root.get_texture().get_image()`, flush teardown cleanly so `0` ObjectDB/Resource/RID leaks occur at `quit()`.

### 6.2 Automated Visual Polish & Warm-Realism Auditor (`tools/reboot_v9/qa/audit_visual_polish.py`) **[设计契约]**

Evolves `unruly_words/tools/audit_screenshots_wcag.py` with **five v9 upgrades** tailored to contemporary Chinese realism:

| Sub-Gate | Metric & Computation | Hard `FAIL` | `CONCERNS` |
|---|---|---|---|
| **G4.1 Hardware & Resolution** | Reads `gpu_capture_manifest.json` + PNG header | Non-NVIDIA / `llvmpipe` / `headless` capture; corrupt PNG; resolution `!= 1280x720`; fewer than expected shots | — |
| **G4.2 Zero Dead / Void / Broken-Shader Frames** | Linear sRGB luminance (`0.2126 R + 0.7152 G + 0.0722 B`) + magenta error-shader detector (`R>0.85 & G<0.15 & B>0.85`) | `alpha_max == 0`; `lum_mean < 0.012`; `dark_px(lum<0.005) > 0.92`; `bright_px(lum>0.96) > 0.92`; `lum_std < 0.008`; `p99 - p1 < 0.025`; **magenta broken-shader ratio `> 0.0005`**; OR **dark-void framing** (upper 50% + outer 20% perimeter `> 78%` near-black `< 0.015`, blocking v8's dark-void look!) | `lum_mean < 0.025` (too dim); `p95 - p5 < 0.10` (flat lighting); `oversat_px(S>0.85 & V>=0.25) > 0.10` or `sat_mean_lit > 0.65` (plastic/neon oversaturation) |
| **G4.3 Warm Chinese-Realism Color & Arc Progression** | Warmth index `W = mean(R_lin - B_lin)` on lit pixels (`maxc >= 0.15`) + warm-pixel ratio (`R - B > 0.04`) + cross-shot emotional arc delta | Warm-tagged scenes (`06_pillar3`, `07_pillar4`, `10_finale`) with cold blue cast (`W < 0.00`); OR `lum_mean(10_finale) <= lum_mean(02_opening)` when lighting script specifies dusk/night-to-warm-light progression | `W < 0.025` on warm interior scenes; `lum_mean(10_finale) - lum_mean(02_opening) < 0.04` |
| **G4.4 Exact UI Layout & HUD Occlusion** | Cross-checks `ui_layout_dump.json` + 16×16 tile perimeter/core HUD estimator | Any visible clipped text, zero-area control, out-of-viewport control, overlapping buttons, `visible_subtitle_nodes > 1`, or `visible_tutorial_banner_nodes > 0`; HUD occupancy `> 26%` on cinematic story beats or `> 36%` on interactive beats | HUD occupancy `17%–26%` on cinematic beats (`25%–36%` interactive, `> 42%` modal) |
| **G4.5 Box-Accurate WCAG 2.1 Contrast** | Computes exact WCAG 2.1 contrast `(L_hi + 0.05) / (L_lo + 0.05)` inside every subtitle & button bounding box from `ui_layout_dump.json` PLUS global bimodal glyph fallback | Any visible subtitle or primary choice button `< 3.0:1` (fails AA Large) OR `rep_p75 < 3.0:1` | Body subtitle `3.0:1–4.49:1` (target `>= 4.5:1` WCAG AA; `>= 7.0:1` AAA) |
| **G4.6 Dual Artifacts** | Generates HD `contact_sheet.png` (showing thumbnail, GPU tag, `lum`, `W` warmth index, `WCAG`, `HUD%`, `PASS/WARN/FAIL` badge) + `g4_visual.json` | Missing contact sheet or JSON | — |

---

## 7. Gate G5 — Clean Linux & Android Export, Packaging & Bootable Artifact Gate

**Failure Mode Prevented**: Broken export presets; leaked dev/test/raw `.blend` or `.skills_ref` files bloating packages; Android `INTERNET` permission regressions; unbootable standalone binaries that only worked in the editor; unsigned or broken-ABI APKs; stale unverified checksums.

### 7.1 Automated Pipeline (`tools/reboot_v9/qa/verify_clean_exports.sh`) **[设计契约]**

Evolves `unruly_words/tools/build_all_v8.sh` into five strict sub-gates:

| Sub-Gate | Exact Command / Check | Hard `FAIL` Condition |
|---|---|---|
| **G5.1 Clean Headless Import & Script Compile** | Isolated `XDG_DATA_HOME=$(mktemp -d)` → `timeout 120s godot --headless --path <v9_proj> --import` + full script load pass | Non-zero exit OR any `SCRIPT ERROR:\|Parse Error:\|Compile Error:\|Failed to load resource\|Cannot open file` in import log |
| **G5.2 Export Preset Hygiene Audit** | Python parser checks `export_presets.cfg` for `Linux` and `Android` presets | Missing `Linux` or `Android` preset; `exclude_filter` omits `tests/*`, `tools/*`, `docs/*`, `*.blend`, `.skills_ref/*`; Android `permissions/internet != false`; Android `architectures/arm64-v8a != true`; legacy `com.pkson.unrulywords` or `字不听话` still present |
| **G5.3 Clean Reproducible Export** | `godot --headless --path <v9_proj> --export-release "Linux" <out>/<Game>.x86_64` AND `env JAVA_HOME=~/.local/share/jdk-17 ANDROID_HOME=~/Android/Sdk ... godot --headless --path <v9_proj> --export-release "Android" <out>/<Game>.apk` | Non-zero exit, `0`-byte output, missing template in `~/.local/share/godot/export_templates/4.8.stable/`, or unsigned APK (note: local `~/.android/debug.keystore` allowed for Stage 3–4 with `signing_mode=debug`; Stage 6 Release requires configured release keystore or explicit operator waiver) |
| **G5.4 Exported Artifact Live Verification** | **Linux standalone binary boot on RTX 3070**: `VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/nvidia_icd.json xvfb-run -a -s "-screen 0 1280x720x24" timeout 45s <out>/<Game>.x86_64 --audio-driver Dummy --rendering-driver vulkan -- --smoke-test --smoke-shot <tmp>/exported_linux_boot.png` (then runs `audit_visual_polish.py` dead-screen check on that screenshot!)<br>**Android APK verification**: `~/Android/Sdk/build-tools/36.1.0/apksigner verify --verbose <out>/<Game>.apk`, `~/Android/Sdk/build-tools/36.1.0/aapt2 dump badging <out>/<Game>.apk`, `unzip -l <out>/<Game>.apk` | **Linux**: binary fails to launch, exits non-zero, logs Godot errors, omits `"ok": true`, or produces a black/dead frame.<br>**Android**: `apksigner verify` fails; `uses-permission:'android.permission.INTERNET'` appears in `aapt2 dump badging`; `lib/arm64-v8a/libgodot_android.so` absent; any `tests/`, `tools/`, `.blend`, `.skills_ref/` entry found inside APK zip; required font/data/voice assets absent. (If `adb devices` shows an attached device/emulator, optional `adb install` + launch logcat smoke runs; if no device is attached, that optional sub-item records `NOT_ASSESSED (no_adb_device)`.) |
| **G5.5 Size Budgets & SHA-256** | Measures binary sizes, writes `SHA256SUMS.txt` (including `LICENSE` & `AI_DISCLOSURE.md`), runs `sha256sum -c SHA256SUMS.txt` | Checksum verification fails; size exceeds hard budget (initial baseline: Linux `<= 160 MiB`, Android APK `<= 120 MiB`; finalized once `@voice-audio-lead` locks WAV vs OGG packaging) |

---

## 8. Stage-by-Stage Phase Gate Matrix

Aligned with `gate-check/SKILL.md` stages and the Reboot v9 roadmap:

| Stage | Milestone Goal | Blocking Gates Required for `PASS` | Required Retained Artifacts |
|---|---|---|---|
| **S1 — Concept & Architecture** | Reboot specs locked across all 6 departments | Cross-doc schema alignment (no contradictory data shapes/paths across `docs/reboot_v9/*`) | All 6 `00_*.md` specs + `voice_cast_index.json` |
| **S2 — Technical Setup** | Clean Godot 4.8 project boots on RTX 3070 with typed schemas & voice loader | `G5.1` clean import/compile + `G4.1/G4.2` RTX 3070 single-frame boot proof + `G2-A` casting pool check | `g4_visual.json`, `g2_audio.json`, `g5_import.json` |
| **S3 — Vertical Slice (Pre-Prod)** | 1 full playable emotional arc (2+ demographic branches, ≥12 real voices, real Chinese-realism space) | `G1` + `G2-A` (≥12 voices, ≥4 age tiers) + `G2-B` (live mixed WAV) + `G3` (slice branches distinct) + `G4` (RTX 3070 live frames + contact sheet) + `G5` (Linux binary boot + Android debug APK) | `contact_sheet.png`, `audio_probe/frame.wav`, `stage_verdict.json`, `SHA256SUMS.txt` |
| **S4 — Production** | Full 4-pillar story, full implicit-profiling persona matrix, ≥30 real voices | All `G1`–`G5` on full content (`D_text >= 0.35`, `D_voice >= 0.35`, 100% graph reachability, save/reload determinism) | Full 10+ shot gallery, full `g1`–`g5` JSON reports |
| **S5 — Polish & Accessibility** | Warmth arc tuned, `1.35x` elder font verified, zero-mic parity, zero warnings | All `G1`–`G5` with `--strict-warn` (`WARN == 0`), regression suite red-before-green log | Zero-warn `contact_sheet.png` + `stage_verdict.json` |
| **S6 — Release Candidate** | Final shippable Linux + Android builds + 1–3 min RTX 3070 showcase video | All `G1`–`G5` strict `PASS` on clean non-dirty `HEAD` + standalone Linux binary GPU boot + signed Android APK + showcase MP4 audio/video sync audit | Release binaries, `SHA256SUMS.txt`, showcase `.mp4`, signed `stage_verdict.json` |

---

## 9. Planned QA Harness Directory Map & Cross-Department Contracts

*(No files in `tools/reboot_v9/qa/` or game code are created in Stage 1; this map defines ownership for Stage 2–3 implementation.)*

### 9.1 Planned Harness Files (Owned by QA / Engineering)

```text
tools/reboot_v9/qa/
├── run_qa_gates.sh              # Master stage runner (--stage S2..S6, emits stage_verdict.json)
├── check_narrative_copy.py      # Gate G1 static copy, bloat, redundancy, tutorial-ban, glyph audit
├── check_audio_integrity.py     # Gate G2-A real WAV/OGG PCM acoustic + multi-age cast audit
├── audit_live_audio_mix.py      # Gate G2-B mixed frame.wav energy/sync/anti-clip verifier
├── verify_branch_graph.py       # Gate G3 static graph reachability, dead-end & 4-pillar audit
├── audit_visual_polish.py       # Gate G4 GPU/warmth/void/magenta/layout/WCAG + contact_sheet.png
└── verify_clean_exports.sh      # Gate G5 clean import, Linux binary GPU boot, APK apksigner/aapt2

<v9_project_dir>/tests/qa/
├── verify_branch_reachability.gd # Gate G3 headless Godot combinatorial persona & save/reload runner
├── verify_live_audio.gd          # Gate G2-B live AudioServer + --write-movie cue emitter
└── playtest_v9_live_gpu.gd       # Gate G4+G1 live main.tscn RTX 3070 playthrough + ui_layout_dump.json
```

### 9.2 Required Contracts from Peer Leads

1. **From `@godot-lead` (`docs/reboot_v9/tech/00_GODOT_DATA_SCHEMAS_AND_ARCH.md`)**:
   - Deterministic CLI flags on `main.tscn`: `--smoke-test`, `--smoke-shot <path>`, `--memory-only`, `--force-mic-unavailable`, `--font-scale <float>`.
   - Runtime UI layout introspector helper (or stable node group tags: `qa_subtitle`, `qa_choice`, `qa_modal`, `qa_hud`) so `playtest_v9_live_gpu.gd` dumps exact pixel rects, line counts, and active text without fragile node-path guessing.
   - Clean `prepare_shutdown()` on autoloads so Godot exits with zero `ObjectDB` / `Resource` / `RID` leaks.
   - Explicit decision on rendering method (`forward_plus` vs `mobile` vs `gl_compatibility`): note that **`forward_plus` and `mobile` both run hardware Vulkan on RTX 3070 under `xvfb-run`**, whereas `gl_compatibility` requires `DISPLAY=:0` for RTX 3070 hardware testing (never `xvfb-run`!).
2. **From `@narrative-lead` (`docs/reboot_v9/narrative/00_EMOTIONAL_ARCHITECTURE.md`)**:
   - Canonical persona archetypes and organic opening action sequences for Gate G3's synthetic persona sweep.
   - Explicit pillar tags (`pillar: 1..4`), optional `deliberate_echo: true`, and finalized anti-preachy / therapy-speak blacklist for Gate G1.
3. **From `@voice-audio-lead` (`docs/reboot_v9/audio/voice_cast_index.json`)**:
   - Confirmed runtime voice format (24 kHz PCM WAV vs OGG Vorbis) and target mobile APK audio size budget so Gate G2-A and Gate G5.5 thresholds match the shipped compression pipeline.
4. **From `@art-lead` (`docs/reboot_v9/art/00_ASSET_AUDIT_AND_REBOOT_DIRECTION.md`)**:
   - Target per-mood luminance (`lum_mean`) and warmth (`W`) reference envelopes for each Chinese-realism space so Gate G4.3 flags cold/dark regressions without false-positiving intentionally moody rain-night openings.
