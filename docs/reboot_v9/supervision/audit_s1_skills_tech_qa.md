# Stage 1 Anti-Slacking Audit — Skills Deployment, Godot 4.8 Architecture & QA Harness

## 1. Identity

| Field | Value |
|---|---|
| Audit ID | `AUDIT-S1-SKILLS-TECH-QA-20261226` |
| Stage | Stage 1 (pre-Stage 2 gate; assessed against `01_anti_slacking_audit_rubric.md` Stage 1B Foundation Lock) |
| Auditor | `workbuddy/deepseek-v4.1-flash` (review sub-agent) |
| Scope | `.agents/skills/`, `.claude/skills/`, `.claude/agents/`, `docs/reboot_v9/skills/00_INSTALLED_SKILLS_INDEX.md`, `01_godogen_rules.md`, `02_ccgs_studio_sop.md`, `03_awesome_gamedev_extract.md`, `docs/reboot_v9/tech/00_GODOT_DATA_SCHEMAS_AND_ARCH.md`, `docs/reboot_v9/qa/00_AUTOMATED_QA_HARNESS_SPEC.md` |
| Authoritative scope/rubric | `docs/reboot_v9/supervision/01_anti_slacking_audit_rubric.md` |
| Source commit SHA | `3e2a449f7cb72942b5f827595b4107ae89036b56` |
| Working tree clean | **NO** — `.gitignore` modified; `.agents/`, `.claude/`, `assets/`, `docs/reboot_v9/`, `project.godot`, `scenes/`, `scripts/`, `shaders/`, `tools/` untracked (deployment artifacts are uncommitted) |
| Audit timestamp UTC | `2026-12-26T15:03:41Z` |
| Godot version | `4.8.stable.official.6b1d9928d` (`/home/dianrobot/.local/bin/godot`) |
| OS | Linux (host desktop/workstation) |
| Display server | `X11` under `xvfb-run` for GPU capture; `headless` for logic/compile probes |
| Renderer | Vulkan `1.4.312` on RTX 3070 under Xvfb (probe: `Forward+`); target project spec: desktop `mobile`, Android `gl_compatibility` |
| GPU | `NVIDIA GeForce RTX 3070` (driver `580.196.07`) |

## 2. Binary Verdict

**`PASS_WITH_FIXES`**

The three upstream skill repositories are **really deployed and runnable on disk** (41 skills, 41 valid YAML front matters, 41 valid symlinks, 19 role agents, multiple skill scripts executed with real output). The Godot 4.8 data-schema architecture is **empirically valid**: all 10 schema classes in the tech spec compile under Godot 4.8 with the claimed warning settings and pass a JSON round-trip / hard-delete rollback smoke test; every claimed 4.8 API in §1.1 probed `true`.

However, this audit is **not a clean Stage 1B Foundation Lock pass**. Under the supervision rubric, the following hard gates are currently `FAIL — UNPROVEN`:

- **S1B-04** — there is no clean `game/` baseline project; the repo root still points at the legacy 3D desk/action proto and contains the nested legacy `unruly_words/` project, which breaks the skill compile/bus gates and emits import/boot warnings and exit leaks.
- **S1B-05** — the QA harness (`tools/reboot_v9/qa/`, `tests/qa/`, live capture / subtitle / audio / negative probes) is only a planned design spec; no harness files or baseline outputs exist on disk.
- **S1B-06** — no six-department Stage 1B audit records exist yet (`docs/reboot_v9/supervision/` contains only the autopsy/rubric plus this audit).

Cross-document contradictions (subtitle caps, verdict vocabulary, audio bus names, renderer/tonemapper, uninstalled skills/agents) also must be fixed before Stage 2 begins. **Stage 2 is BLOCKED until the blockers in §5 and fixes in §6 are closed and re-audited.**

## 3. What Was Verified Real (Anti-Fake Evidence)

### 3.1 Three-repo skill deployment

| Check | Observed result |
|---|---|
| Skill directories in `.agents/skills/` | `41` physical directories (`0` symlinks inside `.agents/skills/`) |
| `SKILL.md` files | `41` found; `41/41` valid YAML front matter with `name` and `description` (`BAD 0`) |
| `.claude/skills/` mirror | `41` symlinks; `broken=0`; all resolve to `../../.agents/skills/<name>/SKILL.md` |
| `.claude/agents/` role agents | `19` `.md` files; `19/19` valid YAML front matter (`bad: 0`) |
| Byte-level provenance vs `.skills_ref/` | `40/41` deployed `SKILL.md` byte-identical to an upstream file; `1` legitimately curated (`engine-guide/SKILL.md` pruned non-Godot guides, its `godot-gdscript.md`/`godot.md`/`setup.md` are byte-identical to upstream) |
| Source distribution | `awesome-gamedev-agent-skills`: 24, `Claude-Code-Game-Studios`: 15, `godogen`: 2 = 41 (matches `00_INSTALLED_SKILLS_INDEX.md`) |
| Agents provenance | `19/19` `.claude/agents/*.md` byte-identical to `Claude-Code-Game-Studios` upstream copies (`0` modified, `0` not found) |
| Indexed script assets | All 9 script paths listed in `00_INSTALLED_SKILLS_INDEX.md` exist on disk |

### 3.2 Script executability (real runs)

At least six installed skill scripts/checkers were executed; four returned `rc=0` and produced real output:

- `check_godot_project.py . --json` → `rc=0`, `files_checked=758`, `error_count=0`, `warning_count=0`.
- `check_godot_project.py unruly_words --json` → `rc=0`, `files_checked=345`, `error_count=0`.
- `check_scripts_compile.gd` on a clean extracted schema project → `scripts checked: 10, broken: 0`, `rc=0`.
- `asset_report.py <real 1024x1024 PNG> --json` → `rc=0`, `"ok": true`, `width=1024`, `height=1024`, `mode="L"`.
- `build_preview_sheet.py` on three captured PNGs → `rc=0`, `Wrote /tmp/pkson_preview_sheet.png (3 assets, 3 columns)`.
- `check_audio_buses.gd` and `check_3d_scene.gd` also ran and returned real diagnostics (see §4.3/§4.4); their failures are truthful detector output on the legacy root, not script crashes.

### 3.3 Godot 4.8 schema + API verification

Extracted all 10 `class_name` GDScript blocks from `docs/reboot_v9/tech/00_GODOT_DATA_SCHEMAS_AND_ARCH.md` §2 into a temp project with:

```ini
[debug]
gdscript/warnings/untyped_declaration=2
gdscript/warnings/unsafe_property_access=1
gdscript/warnings/unsafe_method_access=1
gdscript/warnings/unsafe_cast=1
gdscript/warnings/unsafe_call_argument=1
```

- `godot --headless --path . --import` → `rc=0`
- `godot --headless --path . --script .../check_scripts_compile.gd` → `scripts checked: 10, broken: 0`, `rc=0`
- Independent smoke test (`JSON.stringify` → `JSON.parse_string` → `WarmthLedgerState.from_dict`, hard-delete rollback, `duplicate_deep`) → `SMOKE PASS: JSON round-trip + hard-delete prop rollback + duplicate_deep`, `rc=0`

Godot 4.8 API probe results (all `true`, matching tech §1.1):

```text
AreaLight3D=true
AudioStreamMicrophone=true
AudioEffectCapture=true
AudioStreamWAV.load_from_file=true
AudioStreamOggVorbis.load_from_file=true
Resource.duplicate_deep=true
AudioStreamWAV.load_from_buffer=true
tonemap_agx=4
```

Project-setting names from tech §7.1 / §5.3 / §4.1 verified present in 4.8:

```text
audio/driver/enable_input exists=true
audio/buses/default_bus_layout exists=true
physics/3d/physics_engine exists=true (valid hints include Jolt Physics)
input_devices/pointing/emulate_mouse_from_touch exists=true
rendering/renderer/rendering_method exists=true
rendering/renderer/rendering_method.mobile exists=true
```

Command-path check for tech §6.2 (`--path game -s res://../.agents/skills/...`): verified Godot 4.8 accepts `res://../outside_probe.gd` and ran `OUTSIDE SCRIPT RAN` with `rc=0` (valid when `game/` is one level below repo root).

### 3.4 QA host / GPU / corpus environment verification

- `godot --version` → `4.8.stable.official.6b1d9928d`.
- `nvidia-smi` → `NVIDIA GeForce RTX 3070, 580.196.07`; `/usr/share/vulkan/icd.d/nvidia_icd.json` present; `/usr/bin/xvfb-run` present.
- Path A probe: `VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/nvidia_icd.json xvfb-run -a -s "-screen 0 1280x720x24" godot --audio-driver Dummy --rendering-driver vulkan ...` →
  `Vulkan 1.4.312 - Forward+ - Using Device #0: NVIDIA - NVIDIA GeForce RTX 3070`, `display_server=X11`, `adapter=NVIDIA GeForce RTX 3070`, `vendor=NVIDIA`, `api=1.4.312`, readback `1280x720` when `window_set_mode`/`window_set_size` are called (otherwise default `1152x648`, matching QA spec §1.3 caution).
- Export templates installed under `~/.local/share/godot/export_templates/4.8.stable/` (Linux + Android binaries present).
- Audio drivers listed by Godot: `["PulseAudio", "ALSA", "Dummy"]`; `--write-movie` supported.
- Android toolchain paths in QA spec exist: `~/Android/Sdk/build-tools/36.1.0/apksigner`, `aapt2`, `~/.local/share/jdk-17/bin/java`; `ffmpeg`/`ffprobe` present.
- Voice corpus on disk: **532** WAV files, `123.57 MiB`, all `(24000 Hz, 16-bit, mono)`, group counts `01_child=7`, `02_teen=96`, `03_young_adult=226`, `04_adult=90`, `05_middle_aged=79`, `06_elderly=9`, `07_cantonese=25` — matches QA spec §1.1.
- `docs/reboot_v9/audio/voice_cast_index.json`: `421` audio `rel_path` references, `0` missing on disk; verification report states 532/532 valid WAVs.

## 4. Real Command Verification Outputs

### 4.1 Deployment / YAML / symlinks / agents

```text
$ find .agents/skills -mindepth 1 -maxdepth 1 -type d | wc -l
41
$ find .agents/skills -name SKILL.md | wc -l
41
$ python3 <YAML frontmatter check>
TOTAL 41 BAD 0
$ ls -1 .claude/skills | wc -l
41
$ <symlink resolution check>
symlinks: 41, broken=0
$ python3 <agents YAML check>
agents: 19 bad: 0
$ python3 <upstream checksum comparison>
deployed SKILL.md: 41; byte-identical to upstream: 40; name-found-but-modified: 1; not-found-in-.skills_ref: 0
mismatched: ['engine-guide']
source distribution (byte-identical): {'ccgs': 15, 'godogen': 1, 'awesome': 24}
agents: 19 identical=19 modified=0 notfound=0
```

`engine-guide/SKILL.md` diff vs upstream is a real curation edit: it prunes non-Godot engine guides and keeps `godot-gdscript.md`, `godot.md`, `setup.md` (all three byte-identical to upstream).

### 4.2 Skill scripts

```text
$ python3 .agents/skills/godot-nodes-scenes/scripts/check_godot_project.py . --json
{"tool":"check_godot_project","schema":1,"root":"/home/dianrobot/pkson","files_checked":758,"error_count":0,"warning_count":0,"errors":[],"warnings":[],"truncated":false}
rc=0

$ python3 .agents/skills/create-game-assets/scripts/asset_report.py assets/models/decorative_book_set_01/textures/book_hardcover_01_mask01_1k.png --json
{"ok": true, ... "width": 1024, "height": 1024, "mode": "L" ...}
rc=0

$ python3 .agents/skills/create-game-assets/scripts/build_preview_sheet.py <3 PNGs> --out /tmp/pkson_preview_sheet.png --columns 3 --cell-size 384
Wrote /tmp/pkson_preview_sheet.png (3 assets, 3 columns)
rc=0

$ <clean schema probe> godot --headless --path . --script .../check_scripts_compile.gd
scripts checked: 10, broken: 0
rc=0

$ <schema probe> godot --headless --path . --script run_smoke.gd
SMOKE PASS: JSON round-trip + hard-delete prop rollback + duplicate_deep
rc=0
```

### 4.3 Root project — legacy tree pollution (real failures)

```text
$ godot --headless --path . --import
rc=0
WARNING: Detected another project.godot at res://unruly_words. The folder will be ignored.

$ godot --headless --path . --script .agents/skills/godot-gdscript/assets/check_scripts_compile.gd
... SCRIPT ERROR / Parse Error for res://unruly_words/scripts/... and res://unruly_words/tests/...
scripts checked: 71, broken: 20
rc=1

$ godot --headless --path . --script .agents/skills/godot-audio/assets/check_audio_buses.gd
... unknown audio bus "Ambience"/"SFX"/"Voice" in res://unruly_words/...
buses in layout: Master; unknown bus references: 11
rc=1

$ godot --headless --path . --script .agents/skills/godot-3d-essentials/assets/check_3d_scene.gd -- res://scenes/desk_showcase.tscn
ERROR: RoomShell/Ceiling is behind the camera
3D scene problems: 1 (current camera: ShowcaseCamera, visible lights: 5, ambient: true)
rc=1
```

### 4.4 Root project — headless and live GPU baseline probes

```text
$ timeout 60 godot --headless --path . --fixed-fps 60 --quit-after 5
rc=0
WARNING: 4 ObjectDB instances were leaked at exit
ERROR: 2 resources still in use at exit

$ VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/nvidia_icd.json xvfb-run -a -s "-screen 0 1280x720x24" \
  timeout 120 godot --audio-driver Dummy --rendering-driver vulkan --path . --capture-route1=/tmp/pkson_gpu_capture
Vulkan 1.4.312 - Forward+ - Using Device #0: NVIDIA - NVIDIA GeForce RTX 3070
[ROUTE1 CAPTURE] Done!
rc=0
WARNING: 4 ObjectDB instances were leaked at exit
ERROR: 2 resources still in use at exit

Captured: 3 PNGs, all 1280x720:
route1_overview.png  lum_mean=0.182  dark<0.04=0.180  std=0.208
route1_mirror.png    lum_mean=0.255  dark<0.04=0.078  std=0.197
route1_journal.png   lum_mean=0.641  dark<0.04=0.003  std=0.241
```

### 4.5 Missing Stage 1B artifacts (on disk)

```text
$ ls -la game
ls: cannot access 'game': No such file or directory
$ find . -maxdepth 3 -name project.godot
./project.godot
./unruly_words/project.godot
./tools/voice_probe/project.godot
$ ls tools/reboot_v9/qa
ls: cannot access 'tools/reboot_v9/qa': No such file or directory
$ ls tests
ls: cannot access 'tests': No such file or directory
```

## 5. Findings / Fixes Required Before Stage 2

### BLOCKER — Stage 1B hard gates currently unproven

**B1. No clean `game/` baseline; root project and nested `unruly_words/` violate S1B-04.**

- `docs/reboot_v9/tech/00_GODOT_DATA_SCHEMAS_AND_ARCH.md:25` mandates a brand-new project at `/home/dianrobot/pkson/game/`; that directory does not exist.
- The only runnable root project is the legacy proto (`project.godot:14` → `run/main_scene="res://scenes/desk_showcase.tscn"`; `scripts/main.gd` references `TrainingDummy`/`ActionPlayer`/`ArenaBuilder`, and `scripts/desk_showcase.gd` is the old desk showcase).
- Root import emits `WARNING: Detected another project.godot at res://unruly_words`; `check_scripts_compile.gd` reports 20 broken scripts and `check_audio_buses.gd` reports 11 unknown bus references — all under `res://unruly_words/`. Headless boot and live GPU capture both exit with `WARNING: 4 ObjectDB instances were leaked at exit` + `ERROR: 2 resources still in use at exit`.
- Real impact: a Stage 2 engineer booting the root project gets a non-v9 scene/tree, noisy/failed skill gates, and leak errors — or may accidentally reuse retired arena/word-tile code.
- Required fix: create `game/` per tech §1.2 (3 autoloads, `default_bus_layout.tres`, `scenes/main.tscn`, typed schema/domain dirs), leave `unruly_words/` untouched, and make the four mandatory CLI gates (§6.2) pass `rc=0` with zero warnings/errors/leaks from `game/`.

**B2. QA harness is a plan, not an implemented Stage 1B artifact (S1B-05).**

- `docs/reboot_v9/qa/00_AUTOMATED_QA_HARNESS_SPEC.md:337` explicitly states: “No files in `tools/reboot_v9/qa/` or game code are created in Stage 1; this map defines ownership for Stage 2–3 implementation.”
- On disk, `tools/reboot_v9/qa/`, `tests/qa/`, `verify_branch_graph.py`, `audit_visual_polish.py`, `verify_clean_exports.sh`, and `playtest_v9_live_gpu.gd` do not exist.
- Real impact: no real baseline evidence exists yet for capture, subtitle, audio, or negative-corruption probes; the Stage 1B “working audit harness with real baseline output” gate cannot be claimed.
- Required fix (minimum before Stage 2): implement at least the probe skeleton with real baseline output in `game/` — hardware-GPU capture probe with manifest + adapter assertion, subtitle/copy cap probe, voice/audio decode probe, and at least one red-before-green negative test (e.g., corrupt PNG / silent WAV / 29-char subtitle / missing ref returns non-zero and records the failure).

**B3. Six-department Stage 1B audit records missing (S1B-06).**

- `docs/reboot_v9/supervision/` currently contains only `00_baseline_defect_autopsy.md`, `01_anti_slacking_audit_rubric.md`, and this audit.
- Real impact: the stage exit matrix cannot be closed; no row exists for Product, Narrative/Script, Art/Scene, Voice/Audio, Godot Engineering, QA at the same stage identity.

### RISK — Fix before any Stage 2 agent loads these docs

**R1. `03_awesome_gamedev_extract.md` is stale v8 content wearing a v9 filename.**

- `docs/reboot_v9/skills/03_awesome_gamedev_extract.md:6` targets `《字不听话》`, `GL Compatibility`, `3D physical desk`, `45–75 min V1.0` — contradicts the v9 charter (`《给明天留一份》`, 2.5D/3D Chinese-realism, `game/`, mobile Vulkan + Android compatibility, 12–18 min full run).
- `:36` and `:57` still describe `physical word blocks` and `3D word tiles`; `:376` recommends `Ink strike / reversible trace for word blocks`.
- `:24`, `:36`, `:57`, `:706`, `:708` instruct loading `level-design`, `godot-physics`, `physics-tuning` from `.skills_ref/` — none are installed in `.agents/skills/` (only 41 deployed; `godot-physics` was explicitly skipped per `00_INSTALLED_SKILLS_INDEX.md:24`).
- `:629` still runs `cd unruly_words`; `:731` frames guidance “For 《字不听话》 Stage 2–4”.
- Real impact: Stage 2 agents following this extract will search non-existent skill paths, target the wrong renderer/name, and risk reintroducing forbidden word-tile concepts.
- Required fix: rewrite/retire `03` against v9 charter + deployed 41-skill tree (or mark stale sections historical and point canonical references to `.agents/skills/`), removing `unruly_words` and word-tile instructions.

**R2. `02_ccgs_studio_sop.md` maps departments to agents/skills that are not deployed.**

- `:416-445` and `:552-575` list `technical-director`, `lead-programmer`, `accessibility-specialist`, `localization-lead`, `level-designer`, `sprint-plan`, `dev-story`, `create-architecture`, `team-ui`, `team-polish`, `regression-suite`, etc. — none are installed in `.claude/agents/` or `.agents/skills/` (deployed: 19 agents, 41 skills, no `.claude/commands/`).
- `:6` sets reference root to `.skills_ref/Claude-Code-Game-Studios/`, which is gitignored and absent in a clean checkout.
- Real impact: Stage 2 wave conductors will try to load non-existent agents/skills or assume commands exist; deployment enforcement breaks.
- Required fix: mark the 75-skill CCGS library as upstream reference-only, and add a strict v9 runtime roster mapping only to the 19 deployed agents + 41 deployed skills (or install the missing ones before claiming availability).

**R3. Verdict vocabulary conflicts with the normative rubric.**

- `docs/reboot_v9/qa/00_AUTOMATED_QA_HARNESS_SPEC.md:17,86,114,137` and `docs/reboot_v9/skills/02_ccgs_studio_sop.md:209-213` allow `CONCERNS` to advance with operator acknowledgement.
- `docs/reboot_v9/supervision/01_anti_slacking_audit_rubric.md` §1.1 defines only `PASS` / `FAIL`, and states “No `WARN` state exists. A warning in a required verifier is a `FAIL`.”
- Real impact: QA could mark a required gate `CONCERNS` and advance to the next stage even though the supervision rubric requires `FAIL`.
- Required fix: make Stage 2–4 required gates binary `PASS`/`FAIL` (optional observations listed separately), and remove “CONCERNS may advance” from operational Stage 2–4 paths.

**R4. Subtitle / choice character caps contradict each other and the rubric.**

- Charter: `docs/reboot_v9/00_MASTER_REBOOT_CHARTER.md:33` — ≤22 CJK chars preferred, hard cap 28, choice labels 3–8 chars.
- Tech spec: `docs/reboot_v9/tech/00_GODOT_DATA_SCHEMAS_AND_ARCH.md:381` — `MAX_SUBTITLE_CHARS = 28`; `BeatChoice.MAX_CHOICE_CHARS = 12` (`:351`).
- QA spec: `docs/reboot_v9/qa/00_AUTOMATED_QA_HARNESS_SPEC.md:139` — hard FAIL `>36` chars (CONCERNS 29–36); choice cap 12.
- Audit rubric: IR-03 / Q-03 — hard FAIL `>24` CJK-equivalent glyphs at 100% text scale, `>16` at 125%+ scale; choice items should remain concise.
- Real impact: a 28–36 char subtitle would pass the QA spec but violate the supervision rubric and potentially clip at 1.25x+ scale.
- Required fix: choose one authoritative cap in `docs/reboot_v9/qa/...` and `DialogueBeat/BeatChoice` constants that satisfies the strictest applicable rule: ≤22 preferred / ≤24 hard cap at 1.0x, ≤16 at ≥1.25x; align choice cap with charter (3–8) or explicitly document override.

**R5. Audio bus-name conflict between the deployed-skills index and the tech spec.**

- `docs/reboot_v9/skills/00_INSTALLED_SKILLS_INDEX.md:209,211` says `Master ← Music ← MusicDuck`, `Ambience`, `SFX`, `UI`, `Voice`.
- `docs/reboot_v9/tech/00_GODOT_DATA_SCHEMAS_AND_ARCH.md:805-829` specifies `BGM`, `Ambience`, `Foley`, `VoiceClose`, `VoiceRoom`, `VoiceStreet`, `UI`, `MicCapture` (+ `Master`).
- Real impact: whichever layout Stage 2 implements, `check_audio_buses.gd` will fail against the other doc's script bus references; `MusicDuck`/`SFX`/`Voice` vs `BGM`/`Foley`/`VoiceClose` are not interchangeable.
- Required fix: freeze one bus table (recommend tech §5.1, with `MicCapture` permanently muted and `voice-or-hold` parity) and update `00_INSTALLED_SKILLS_INDEX.md` and `audio-design`/`godot-audio` examples to match.

**R6. Renderer / tonemapper details are inconsistent.**

- `docs/reboot_v9/skills/00_INSTALLED_SKILLS_INDEX.md:206` says `WorldEnvironment (AgX tonemapper)`; `docs/reboot_v9/tech/00_GODOT_DATA_SCHEMAS_AND_ARCH.md:769` says `Filmic/ACES tonemap`.
- Tech spec chooses desktop `renderer/rendering_method="mobile"` (`:759,945`), while the QA spec Path A example reports `Forward+` and §9.2 (`:363`) still asks for an explicit decision.
- Real impact: QA adapter/visual baselines may compare against the wrong expected renderer/tonemap; art direction loses a fixed target.
- Required fix: state the single choice in both docs (recommend `AgX` + desktop `mobile` Vulkan, Android `gl_compatibility`) and update QA capture manifest expectations accordingly.

**R7. QA spec G1.4 regex has an unescaped character class.**

- `docs/reboot_v9/qa/00_AUTOMATED_QA_HARNESS_SPEC.md:143` contains `...[To be designed]` in a regex alternation. In regex syntax `[To be designed]` matches any single character in `T,o,b,e,s,i,g,n,d`, not the literal string `[To be designed]`.
- Real impact: if implemented literally, the legacy/dev-leak scan flags almost any English text (false FAILs) and obscures real leaks.
- Required fix: escape it as `\[To be designed\]` and add a red-before-green negative test for each banned pattern.

**R8. Docs point authoritative gates at gitignored `.skills_ref/`.**

- `.gitignore` excludes `.skills_ref/`; `01_godogen_rules.md:4,514-519`, `02_ccgs_studio_sop.md:6`, `03_awesome_gamedev_extract.md:24,36,57` treat `.skills_ref/...` as the authority.
- Real impact: clean checkouts / future agents cannot read the referenced rule files; the deployed `.agents/skills/` copies are the only reproducible source.
- Required fix: canonical Stage 2 pointers must target `.agents/skills/<name>/...`; treat `.skills_ref/` as research provenance only.

**R9. Do not reuse root legacy proto copy/state as v9 baseline (IR-02 / IR-09 risk).**

- `scripts/desk_showcase.gd:614` contains the generic affirmation `"雾散开了一角，不必把整块镜子擦净，此刻的你已经够好了。"` (borderline IR-02 “you're already good enough” closure), and root `scripts/main.gd`/`dummy_enemy.gd`/`player.gd` are arena template code.
- Real impact: if root proto is treated as the v9 baseline, forbidden generic closure/legacy concepts leak into player-facing copy and `TrainingDummy`/arena code pollutes the narrative build.
- Required fix: do not carry root proto copy or scripts into `game/`; only reuse the verified `PaperDesk.ttf` (renamed `lxgw_wenkai.ttf`) and clean patterns explicitly marked REUSE in tech §1.3.

**R10. Stage naming mismatch (S1–S6 vs Stage 1B/2/3/4).**

- QA spec §8 (`:326-331`) uses S1–S6 (`S2 Technical Setup`, `S3 Vertical Slice`, ...), while the supervision rubric and charter use Stage 1B/2/3/4.
- Real impact: `stage_verdict.json`/gate matrix rows can be mapped to the wrong stage; a pass in QA “S2” is not automatically rubric Stage 2.
- Required fix: add an explicit mapping table (QA S1 → Stage 1A/1B, S2 → Stage 1B, S3 → Stage 3 slice, S4 → Stage 2/3, S5 → Stage 3/4, S6 → Stage 4) or rename QA stages to the rubric IDs.

**R11. Skill-gate enforcement hook gap for nested projects.**

- `check_scripts_compile.gd` and `check_audio_buses.gd` recursively scan all `.gd` under `res://` and do not skip a subdirectory containing its own `project.godot` (unlike Godot’s importer, which logs “Detected another project.godot ... will be ignored”).
- Real impact: whenever a project is placed at repo root (or contains archive projects), the installed skill gates produce false failures from unrelated nested code (observed: 20 broken scripts + 11 unknown buses here).
- Required fix: enforce `game/` as the only `--path` for all gates, add a CI guard that fails if `game/` is missing or if any nested `project.godot` exists under `res://` (or harden the skill scripts to skip nested projects), and re-run all gates from `game/`.

## 6. Stage 1B Gate Assessment (Rubric §6)

| Gate | Result | Evidence / reason |
|---|---|---|
| S1B-01 Scope, P0/P1 acceptance + branch/content denominators | **NOT AUDITED IN THIS SCOPE** | Product/narrative denominators not re-verified here; no PASS claim made. |
| S1B-02 Contracts linked, zero orphan owners | **FAIL** | Cross-doc contradictions R3/R4/R5/R6/R10; `03` stale v8 targets; `02` uninstalled roster. |
| S1B-03 Art/voice inventories provenance; delivered items exist | **PARTIAL** | Voice side verified: 532 WAVs, 421/421 `voice_cast_index.json` paths exist. Art inventory not in this audit scope. |
| S1B-04 Clean Godot baseline headless + live GPU, zero errors/warnings, manifest | **FAIL** | `game/` absent; root import warning, 20 broken nested scripts, boot + GPU capture leak `4 ObjectDB` + `2 resources`. |
| S1B-05 Public-interface QA harness + capture/subtitle/audio probes + negative tests with real baseline output | **FAIL — UNPROVEN** | Harness files absent (`tools/reboot_v9/qa/`, `tests/`); spec explicitly says no files created in Stage 1 (`qa/...:337`). |
| S1B-06 Six department audit records present, complete, free of instant rejects | **FAIL — UNPROVEN** | No six department audit records in `docs/reboot_v9/supervision/`. |

## 7. Minimum Clearance Checklist Before Stage 2

1. **Create `/home/dianrobot/pkson/game/`** from tech §7.1 baseline (3 autoloads, `default_bus_layout.tres` per tech §5.1, `scenes/main.tscn`) and make `godot --headless --path game --import`, `check_scripts_compile.gd`, `check_audio_buses.gd`, and a live RTX 3070 Vulkan capture pass with `0` errors / `0` warnings / `0` leaks.
2. **Implement the Stage 1B QA probe skeleton** in `tools/reboot_v9/qa/` + `game/tests/qa/` with real baseline output: GPU adapter assertion + screenshot/manifest, copy/subtitle cap probe, voice decode probe, and at least one deliberate-failure negative test per gate.
3. **Reconcile docs**: rewrite/retire `03_awesome_gamedev_extract.md`; mark uninstalled CCGS agents/skills reference-only in `02`; adopt binary PASS/FAIL for required gates; align subtitle caps (≤24/≤16 strict rubric floor), choice caps, audio bus table, renderer/tonemapper, and stage IDs.
4. **Remove operational dependence on `.skills_ref/`** from Stage 2 instructions; point to deployed `.agents/skills/` and record provenance separately.
5. **Commit the deployment + docs** (or explicitly pin working-tree evidence) so Stage 1B evidence carries a real commit/build identity rather than only untracked files.
6. **Produce six department Stage 1B audit records** under `docs/reboot_v9/supervision/audits/` and re-run this audit.

## 8. Declaration

- I inspected the listed evidence directly: **YES**
- I executed or independently reproduced the required commands: **YES** (41-skill/YAML/symlink/agent checks, upstream byte comparison, 6+ skill scripts, 10-schema compile + smoke test, Godot 4.8 API/settings probes, RTX 3070 Xvfb/Vulkan capture, root import/boot/compile/audio-bus/3D checks, voice corpus/index validation)
- I verified commit/build/capture hashes match: **NO — working tree is uncommitted/untracked; no clean build identity exists for Stage 1B yet** (recorded above)
- I found no uninspected PASS claims: **YES** — no PASS claim was accepted without a command or on-disk inspection; the QA harness is recorded as FAIL — UNPROVEN, not passed
- Auditor declaration: `workbuddy/deepseek-v4.1-flash` — `2026-12-26T15:03:41Z`
- Final audit verdict: **`PASS_WITH_FIXES`** (real deployment + empirically valid Godot 4.8 schemas; **Stage 2 entry BLOCKED** on the §5 blockers and §7 checklist)

---

`/home/dianrobot/pkson/docs/reboot_v9/supervision/audit_s1_skills_tech_qa.md` — **Binary Verdict: PASS_WITH_FIXES** (Stage 1B hard gates S1B-04/S1B-05/S1B-06 blocked; do not start Stage 2 until §7 is cleared)
