# Stage 4 Story JSON Anti-Slacking Re-Audit — SUP-S4-STORY

## 1. Identity

- Audit ID: `SUP-S4-STORY`
- Stage: `Stage 4`
- Department: `Narrative/Script (Story JSON)`
- Auditor: `DeepSeek-V4.1-Flash (SUP-S4-STORY)`
- Adversarial verifier: `SUP-S4-STORY independent Python cross-check + manifest transcript/hash audit + manual copy review`
- Scope: all 8 shipped JSON files under `/home/dianrobot/pkson/game/data/story/`, plus the referenced audio manifests used to verify OGG bindings:
  - `game/data/story/chapters.json`
  - `game/data/story/strings_zh.json`
  - `game/data/story/story_schema_contract.json`
  - `game/data/story/beats_prologue.json`
  - `game/data/story/beats_act1.json`
  - `game/data/story/beats_act2.json`
  - `game/data/story/beats_act3.json`
  - `game/data/story/beats_act4.json`
  - referenced: `game/data/audio/voice_manifest.json`, `game/data/audio/hero_lines_manifest.json`, `game/data/audio/story_voice_bindings.json`, `game/data/audio/foley_bgm_manifest.json`
- Authoritative scope/release record: `docs/reboot_v9/supervision/01_anti_slacking_audit_rubric.md`; prior `docs/reboot_v9/supervision/audit_s2_story_json.md`; `docs/reboot_v9/01_CANONICAL_RECONCILIATION_LOCK.md`
- Source commit SHA: `7e908ee830b3852db28ad92a75ac9b67140f7a6b` (all four commands were executed on the identical story JSON content at `3e2a449f7cb72942b5f827595b4107ae89036b56`, re-executed at `732de496d7682384c10b96e2a3aa6ecc699904db`, and confirmed unchanged at `7e908ee830b3852db28ad92a75ac9b67140f7a6b`)
- Working tree clean: `NO — 2 modified non-story docs (this audit record and 05_STAGE4_FINAL_SKILLS_COMPLIANCE.md); all 8 audited story JSON files are clean at HEAD`
- Build/package/artifact SHA-256: no single release build applies to this story-only audit; per-file SHA-256 values are recorded in §5.7
- Audit timestamp UTC: `2026-12-26T16:00:57Z`
- Godot version: `4.8.stable.official.6b1d9928d` (recorded; Godot was not launched for this static JSON audit)
- OS: `Linux 6.8.0-163-generic x86_64 GNU/Linux`
- Display server: `N/A — static story JSON audit; no Godot process launched`
- Renderer: `N/A — static story JSON audit`
- GPU: `N/A — static story JSON audit`
- Evidence root: inline evidence transcripts in this record (the exclusive deliverable is this file; no separate log files were created)
- Prior audit ID (if rerun): `docs/reboot_v9/supervision/audit_s2_story_json.md`

## 2. Verdict Summary

- Instant-reject scan result: `IR-03, IR-05`
- Applicable hard gates: `10` (`B1`, `B2`, `B3`, `N-01`, `N-02`, `N-03`, `N-04`, `N-05`, `S4-01`, `S4-05`)
- Hard gates passed: `5` (`B2`, `B3`, `N-01` static text review, `N-02`, `N-03`)
- Hard gates failed: `5` (`B1`, `N-04`, `N-05`, `S4-01`, `S4-05`)
- Gate IDs failed: `B1, N-04, N-05, S4-01, S4-05`
- N/A gates with scope proof: `IR-07, IR-08, S4-02, S4-03, S4-04, S4-06, S4-07` — live Godot scene import/GPU capture/package/lifecycle/full-regression gates are owned by the Art, Engineering, and QA department audits; this record does not claim them.
- Missing required evidence: `2` non-scope live gaps — (1) real voice listening/read-aloud against the actual OGGs, (2) rendered subtitle/GPU layout and live runtime capture. Neither gap is used to mask the story-data failures below.
- Stale evidence found: `0` — story JSON hashes were stable before, during, and after the checks, including the `732de496...` re-execution and the `7e908ee...` no-diff confirmation.
- Unresolved primary/adversarial contradictions: `1` — Act IV scene ownership disagrees across `chapters.json`, `beats_act4.json`, and the showcase node/focus-beat pair.
- Audit verdict: `REJECT`

## 3. Instant-Reject Scan

| IR ID | Scope scanned | Command / inspection method | Hits | Evidence ID | Result |
|---|---|---|---:|---|---|
| IR-01 | all 8 story JSON files | Independent placeholder regex scan over player-facing text; `strings_zh.json` empty/multiline/parity check | 0 | E-05 | PASS |
| IR-02 | all 136 subtitles and 161 choices | Contract blacklist scan + manual read of all player-facing lines | 0 | E-05, E-08 | PASS |
| IR-03 | all subtitles/static-preview cues | `check_subtitles_and_scripts.py --strict` + independent static-screen duplicate check + runtime subtitle path inspection | 1 (`A2_S07`) | E-01, E-05 | FAIL |
| IR-04 | all story JSON copy | Independent tutorial/modal/control-screen scan + manual review | 0 | E-05, E-08 | PASS |
| IR-05 | 74 beat `stream_path` refs, 64 `voice_cue` assignments, 10 voice notes | OGG validity check + SHA-256/transcript comparison against `hero_lines_manifest.json` and `voice_manifest.json` | 12 reused hashes for multiple lines; 22 low-overlap assignments; 1 Cantonese note on Mandarin OGG | E-04, E-06 | FAIL |
| IR-06 | story data and referenced runtime playback path | No stubs/empty bodies in audited data; inspected `AudioStage.play_voice` and `MainSceneController._on_story_beat_started` | 0 in-scope stubs | E-06 | PASS |
| IR-07 | N/A | Live Godot scene import/instantiate/capture not run in this story-only audit | N/A | Scope | N/A |
| IR-08 | N/A | No live GPU frames in this story-only audit | N/A | Scope | N/A |
| IR-09 | all 8 story JSON files | `check_localization_and_props.py --json` legacy contamination scan + manual copy review | 0 | E-04 | PASS |
| IR-10 | evidence and commands | All four mandated commands executed directly with exit codes retained; no filtering, `|| true`, skips, or fabricated totals | 0 | E-01–E-04 | PASS |

### IR-03 finding

`beats_act2.json:567-595` still ships `A2_1_06_T6` (`line_key: A2_S07`, `line_text: "周末回来吗。"`, `delivery_mode: PROP_NOTE`, `stage_cue_id: lockscreen_family_preview`, `voice_cue: null`, `silence_beat: true`). The authored script (`docs/reboot_v9/scripts/02_act2_understand_love.md:205`) explicitly shows the same text as a lockscreen preview and as subtitle `A2_S07`. The prior S1B audit already classified this as blocker F-04 and required deleting the subtitle exit (`docs/reboot_v9/supervision/audit_s1b_scripts.md:140-149`).

The runtime displays `beat.line_text` unconditionally in `MinimalSubtitleBar` (`game/scripts/core/main_scene_controller.gd:896-901`) after emitting `beat_started`, and the silence handling only starts after the beat has been presented (`game/scripts/core/story_runtime.gd:633-636`). All `14/14` simulated runs visit `A2_1_06_T6`. If the lockscreen text is rendered, this is a verbatim duplicate subtitle; if it is not rendered, the intended lockscreen text is missing while the subtitle is the only text. Either way the shipped story contract is not a single-layer cue.

### IR-05 finding

All 74 beat `stream_path` values exist and are valid OGG containers (`check_localization_and_props.py`: `beats_missing_files=0`, `beats_invalid_ogg=0`). File validity is not content correctness. Comparing the 64 `voice_cue` assignments against the manifest transcripts/subtitles for the referenced OGGs gives:

- `64` `voice_cue` assignments; `31` unique OGG hashes.
- `12` hashes are assigned to multiple distinct spoken lines (`42` assignments on reused hashes).
- `22` assignments have `<0.34` character-bigram overlap with the manifest transcript/subtitles for their OGG (`12` hashes); `21/22` are visited in the 14 simulated runs.
- `2` hashes are assigned to multiple speaker labels: `direct/teen_female_014.ogg` (`direct_teen_female_014` and `night_radio_host`) and `direct/yue_female_003.ogg` (`direct_yue_female_003`, `cantonese_auntie`, `cantonese_elder`).
- `A3_VO_ZHEN_YUE` declares Cantonese subtitles/spoken text (`beats_act3.json:368-412, 1888-1896`) but its `stream_path` is the Mandarin `a3_vo_zhen.ogg` (`hero_lines_manifest.json:659-684`).

Representative mismatches:

| Beat | Subtitle shown | OGG assigned | Manifest spoken text | Result |
|---|---|---|---|---|
| `A1_1_03_T3` (`beats_act1.json:224`) | `窗关严实点。` | `anchors/zhoushu.ogg` | `黄光山玄德古寺的历史年代为宋代。` | unrelated speech |
| `A2_1_05b` (`beats_act2.json:288`) | `谁家还有蜡烛？` | `anchors/zhoushu.ogg` | `黄光山玄德古寺的历史年代为宋代。` | unrelated speech |
| `A2_1_05c` (`beats_act2.json:332`) | `慢点，扶着墙。` | `anchors/chen_apo.ogg` | `早已知道必有相似之處。早已知道必有相似之處。` | unrelated speech |
| `A2_3_06` (`beats_act2.json:1952`) | `他们寄的，先不拆。` | `lines/a2_chen_garlic.ogg` | `帮我看看这袋蒜，坏了就扔。蒜你拿两瓣。` | line absent from recording |
| `A2_7_02` (`beats_act2.json:4001`) | `青菜半价，买了两把。` | `lines/a2_chen_garlic.ogg` | `帮我看看这袋蒜，坏了就扔。蒜你拿两瓣。` | line absent from recording |
| `a4_2_chen_01` (`beats_act4.json:1206`) | `谁啊？` | `lines/a2_chen_garlic.ogg` | `帮我看看这袋蒜，坏了就扔。蒜你拿两瓣。` | line absent from recording |
| `a4_2_chen_07` (`beats_act4.json:1453`) | `多放一瓣。` | `lines/a3_vo_chen.ogg` | `保温桶先放你那儿。……别急着洗。楼道灯我叫人看了，你慢慢走。` | line absent from recording |
| `a4_2_zhen_02` (`beats_act4.json:1571`) | `凳子别坐湿的。` | `lines/a3_vo_zhen.ogg` | `门口那个馒头是甜的。……今天不用回我。明早想吃，我再留。` | line absent from recording |
| `a4_2_qiao_03` (`beats_act4.json:1871`) | `明早我放你门口。` | `lines/a3_vo_qiao.ogg` | `碗还热着，你先喝。……今天不用下来。奶粉彭哥送过了。` | line absent from recording |
| `a3_2_04_zhen_yue_a` (`beats_act3.json:1896`) | `门口嗰个馒头系甜嘅。` | `lines/a3_vo_zhen.ogg` | Mandarin `门口那个馒头是甜的。……` | wrong language |

`MainSceneController._on_story_beat_started` passes `beat.voice_cue` to `AudioStage.play_voice` (`game/scripts/core/main_scene_controller.gd:884`), and `AudioStage.play_voice` plays the resolved stream (`game/scripts/audio/audio_stage.gd:318-344`). `VoiceCue` has no start/end segment fields (`game/scripts/domain/voice_cue.gd`), so a multi-line recording assigned to several beats replays the entire recording on each beat rather than playing only the matching segment.

## 4. Department Gate Results

| Gate ID | Requirement | Command / inspection | Evidence IDs | Observed result | Status |
|---|---|---|---|---|---|
| B1 | BLOCKER-1 closure: zero cross-file `scene_id` conflicts | Independent Python exact-ID + alias-resolved + showcase focus-beat scene comparison | E-05 | `direct_event_conflicts=0`; `alias_event_conflicts=2`; `showcase_scene_conflicts=2` | FAIL |
| B2 | BLOCKER-2 closure: 100% showcase `focus_beats` resolve; manifest refs declared | Independent Python resolution + file existence checks | E-05 | `29/29` focus beats resolve, `6/6` dynamic route events resolve, `3/3` refs declared and files exist | PASS |
| B3 | BLOCKER-3 closure: Draft 2020-12 schema yields 0 errors across 5 beat bundles | `jsonschema.Draft202012Validator` against `story_schema_contract.json` | E-05 | `beats_prologue=0`, `beats_act1=0`, `beats_act2=0`, `beats_act3=0`, `beats_act4=0`; total `0` | PASS |
| N-01 | Lived-in dialogue, concrete detail, speakable rhythm, subtext | Static blind-read of all 136 subtitles / 161 choices; scorecard §8 | E-08 | Mean 4.0–4.2 by act; no dimension below 4; live voice listening not performed | PASS (static; listening gap) |
| N-02 | Zero cringe, therapy-speak, aphorism, forced reconciliation | Contract blacklist scan + manual read | E-05, E-08 | `0` blacklist hits across `297` player-facing line/choice strings | PASS (static) |
| N-03 | Real branching consequences; no dead ends; refusal/silence paths | `validate_full_story_graph.py --strict-upstream` + `simulate_all_6_routes.py` | E-02, E-03 | `19/19` events; `12/12` graph trajectories; `14/14` simulated runs reach Finale; `0` dead ends; `0` lock violations | PASS |
| N-04 | Subtitle/copy budget; zero static-UI duplication | `check_subtitles_and_scripts.py --strict` + independent static-preview duplicate check | E-01, E-05 | Length/choice caps pass (`max subtitle=12`, `max choice=8`, `0` multiline); `A2_S07` static-preview duplicate fails | FAIL |
| N-05 | Demographic/cultural accuracy; every line retains scene/speaker/branch/subtitle/voice IDs | Independent copy scan + cross-file scene/voice checks | E-05, E-06, E-08 | Copy is specific and avoids unconfirmed player pronouns; A4 showcase scene IDs conflict; `A3_VO_ZHEN_YUE` points to a Mandarin OGG | FAIL |
| S4-01 | Release identity: scene data and story artifacts share one frozen truth | Independent cross-file scene check | E-05 | A4 chapter/showcase scene IDs disagree with `beats_act4.json` | FAIL |
| S4-05 | Final audio/subtitle story-data portion: real aligned voice/subtitle bindings | OGG validity + manifest transcript/hash comparison | E-04, E-06 | OGG files valid (`0` broken), but `12` hashes reused for multiple lines, `22` low-overlap assignments, `1` Cantonese note on Mandarin OGG | FAIL |

### BLOCKER-1 residual detail

The three prior exact-ID conflicts are fixed:

- `P0_DOOR`: `chapters.json` and `beats_prologue.json` both use `scene_03_hallway_outage_awning`.
- `A2_BLACKOUT`: both use `scene_02_apt_night_desk`.
- `A2_RETURN`: both use `scene_02_apt_night_desk`.
- Direct chapter-event to beat-event conflicts: `0`.
- Child-beat to parent-event conflicts: `0`.

However, two Act IV narrative events and the showcase index still disagree with `beats_act4.json`:

- `chapters.json:424-436` assigns `A4_REMEMBER_SOMEONE` and `A4_SMALL_GESTURE` to `scene_04_dusk_doorway_kitchen`, while the chapter's own `primary_scene_id` is `scene_05_morning_open_window` (`chapters.json:409-410`), `event_aliases` maps both to `act4_love_others`, and `beats_act4.json:9-10` plus all `41/41` beats use `scene_05_morning_open_window`.
- `chapters.json:769-774` sets showcase node `A4_SMALL_GESTURE` to `scene_04_dusk_doorway_kitchen` but selects `focus_beats` `a4_2_chen_01` and `a4_2_zhen_02`; both beats are `scene_05_morning_open_window` (`beats_act4.json:1196-1197` and `:1561-1562`).
- The mandated validator does not catch this because `tools/reboot_v9/validate_full_story_graph.py:468-491` compares exact chapter/beat event IDs and checks focus-beat existence, but does not resolve `event_aliases` for scene comparison or compare showcase node `scene_id` to focus-beat `scene_id`.

Real harm: a chapter/showcase consumer following `chapters.json` pairs the late-night door/awning beats with the wrong scene plate, while the runtime resolves `act4_love_others` to `scene_05_morning_open_window`; the scene index and runtime no longer share one source of truth.

## 5. Mandated Commands and Independent Verification

All commands were run from `/home/dianrobot/pkson`.

### 5.1 Strict subtitle/script checker — PASS (exit 0)

```bash
python3 /home/dianrobot/pkson/tools/reboot_v9/qa/check_subtitles_and_scripts.py /home/dianrobot/pkson/game/data/story --strict
```

```text
[G1/G3 PASS] files=8 subtitles=136 choices=161 blockers=0 warnings=0
  - game/data/story/beats_act1.json: subs=15 (max=12), choices=22 (max=4)
  - game/data/story/beats_act2.json: subs=36 (max=11), choices=63 (max=4)
  - game/data/story/beats_act3.json: subs=44 (max=12), choices=17 (max=8)
  - game/data/story/beats_act4.json: subs=27 (max=10), choices=47 (max=5)
  - game/data/story/beats_prologue.json: subs=14 (max=8), choices=12 (max=5)

[EXIT_CODE]=0
```

### 5.2 Full story graph — PASS (exit 0)

```bash
python3 /home/dianrobot/pkson/tools/reboot_v9/validate_full_story_graph.py --strict-upstream
```

```text
[STORY_GRAPH PASS] files=8+voice_manifest events=19/19 trajectories=12/12 (6 routes x boundary_locked) anchors=14/14 strings=437 (max=14) beats=259 subs=136 (max=12) choices=161 (max=8) blockers=0 warnings=0

[EXIT_CODE]=0
```

### 5.3 Six-route simulation — PASS (exit 0)

```bash
python3 /home/dianrobot/pkson/tools/reboot_v9/qa/simulate_all_6_routes.py
```

```text
[G3 PASS] runs=14/14 reached Finale | dead_ends=0 | lock_violations=0 | events=17/17
  Distinctness (15 pairs): text_full min=0.4035 avg=0.4642 | voice_full min=0.4167 avg=0.5732 | branch_acts(A2-A4) text_min=0.4857 voice_min=0.5000
  Simulated runs:
    - chen                : finale=True events=14 beats=131 texts=51 voices=25 dead=0 lock_err=0
    - chen_locked         : finale=True events=15 beats=140 texts=55 voices=29 dead=0 lock_err=0
    - zhen                : finale=True events=14 beats=125 texts=42 voices=17 dead=0 lock_err=0
    - zhen_locked         : finale=True events=15 beats=134 texts=46 voices=21 dead=0 lock_err=0
    - zhou                : finale=True events=14 beats=125 texts=44 voices=17 dead=0 lock_err=0
    - zhou_locked         : finale=True events=15 beats=134 texts=48 voices=21 dead=0 lock_err=0
    - qiao                : finale=True events=14 beats=129 texts=46 voices=20 dead=0 lock_err=0
    - qiao_locked         : finale=True events=15 beats=138 texts=50 voices=24 dead=0 lock_err=0
    - gu                  : finale=True events=14 beats=128 texts=47 voices=21 dead=0 lock_err=0
    - gu_locked           : finale=True events=15 beats=137 texts=51 voices=25 dead=0 lock_err=0
    - self                : finale=True events=15 beats=122 texts=41 voices=16 dead=0 lock_err=0
    - self_locked         : finale=True events=15 beats=122 texts=41 voices=16 dead=0 lock_err=0
    - pure_silence_zhen   : finale=True events=14 beats=111 texts=35 voices=13 dead=0 lock_err=0
    - pure_silence_locked : finale=True events=15 beats=107 texts=33 voices=10 dead=0 lock_err=0
  Pairwise Jaccard distinctness (6 primary routes):
    [PASS] chen vs zhen   text_full=0.5000 voice_full=0.6452 | A2-A4 text=0.6087 voice=0.7391
    [PASS] chen vs zhou   text_full=0.4677 voice_full=0.5517 | A2-A4 text=0.5714 voice=0.6667
    [PASS] chen vs qiao   text_full=0.4844 voice_full=0.5938 | A2-A4 text=0.6170 voice=0.7391
    [PASS] chen vs gu     text_full=0.4923 voice_full=0.6061 | A2-A4 text=0.6000 voice=0.7273
    [PASS] chen vs self   text_full=0.5161 voice_full=0.6774 | A2-A4 text=0.6000 voice=0.7273
    [PASS] zhen vs zhou   text_full=0.4643 voice_full=0.5833 | A2-A4 text=0.5000 voice=0.5385
    [PASS] zhen vs qiao   text_full=0.4828 voice_full=0.6296 | A2-A4 text=0.5610 voice=0.6667
    [PASS] zhen vs gu     text_full=0.4915 voice_full=0.6429 | A2-A4 text=0.5385 voice=0.6471
    [PASS] zhen vs self   text_full=0.4340 voice_full=0.5652 | A2-A4 text=0.5385 voice=0.6471
    [PASS] zhou vs qiao   text_full=0.4211 voice_full=0.4583 | A2-A4 text=0.5135 voice=0.5385
    [PASS] zhou vs gu     text_full=0.4035 voice_full=0.4167 | A2-A4 text=0.4857 voice=0.5000
    [PASS] zhou vs self   text_full=0.4259 voice_full=0.5000 | A2-A4 text=0.4857 voice=0.5000
    [PASS] qiao vs gu     text_full=0.4500 voice_full=0.5357 | A2-A4 text=0.5500 voice=0.6471
    [PASS] qiao vs self   text_full=0.4737 voice_full=0.6154 | A2-A4 text=0.5500 voice=0.6471
    [PASS] gu vs self     text_full=0.4561 voice_full=0.5769 | A2-A4 text=0.5263 voice=0.6250

[EXIT_CODE]=0
```

### 5.4 Localization/props/audio container check — PASS (exit 0)

```bash
python3 /home/dianrobot/pkson/tools/reboot_v9/qa/check_localization_and_props.py --json
```

```json
{
  "schema_version": "reboot_v9.qa.localization_and_props.v1",
  "generated_at_utc": "2026-12-26T15:48:56Z",
  "game_dir": "/home/dianrobot/pkson/game",
  "verdict": "PASS",
  "summary": {
    "blockers": 0,
    "warnings": 0,
    "checks_passed": 5,
    "checks_total": 5,
    "per_check_blockers": {
      "story_parse": 0,
      "localization_single_source": 0,
      "prop_canonical_alignment": 0,
      "audio_stream_binding": 0,
      "legacy_contamination": 0
    },
    "per_check_warnings": {
      "story_parse": 0,
      "localization_single_source": 0,
      "prop_canonical_alignment": 0,
      "audio_stream_binding": 0,
      "legacy_contamination": 0
    }
  },
  "checks": {
    "story_parse": {
      "passed": true,
      "metrics": {
        "beats_files_found": 5,
        "beats_files_parsed": 5,
        "chapters_parsed": true,
        "strings_zh_parsed": true,
        "strings_zh_total_entries": 437
      },
      "blockers": [],
      "warnings": []
    },
    "localization_single_source": {
      "passed": true,
      "metrics": {
        "total_beats_scanned": 259,
        "beat_line_keys_checked": 136,
        "choice_keys_checked": 161,
        "chapter_keys_checked": 13,
        "missing_keys": 0,
        "empty_values": 0,
        "multiline_values": 0,
        "over_22_target_warnings": 0,
        "over_28_hard_cap_blockers": 0,
        "unkeyed_inline_blockers": 0,
        "inline_drift_warnings": 0,
        "max_checked_line_chars": 12
      },
      "blockers": [],
      "warnings": []
    },
    "prop_canonical_alignment": {
      "passed": true,
      "metrics": {
        "canonical_prop_ids_parsed": 16,
        "prop_aliases_parsed": 63,
        "landed_prop_png_entries_parsed": 21,
        "prop_refs_checked_in_beats": 136,
        "prop_refs_resolved_direct": 84,
        "prop_refs_resolved_via_alias": 52,
        "prop_refs_unresolved_blockers": 0,
        "prop_refs_unresolved_unique": [],
        "prop_node_vs_canonical_conflicts_warnings": 0,
        "prop_pngs_valid": 21,
        "landed_prop_pngs_missing": 0,
        "scene_pngs_valid": 6,
        "chapter_scene_plates_checked": 6
      },
      "blockers": [],
      "warnings": []
    },
    "audio_stream_binding": {
      "passed": true,
      "metrics": {
        "beats_stream_paths_checked": 74,
        "beats_wav_paths": 0,
        "beats_non_ogg_paths": 0,
        "beats_missing_files": 0,
        "beats_invalid_ogg": 0,
        "audio_manifests_checked": 4,
        "audio_manifest_paths_checked": 652,
        "audio_manifest_broken_paths": 0,
        "audio_manifest_wav_runtime_paths": 0,
        "per_manifest": {
          "story_voice_bindings.json": {
            "paths_checked": 326,
            "broken": 0
          },
          "hero_lines_manifest.json": {
            "paths_checked": 78,
            "broken": 0
          },
          "voice_manifest.json": {
            "paths_checked": 220,
            "broken": 0
          },
          "foley_bgm_manifest.json": {
            "paths_checked": 28,
            "broken": 0
          }
        }
      },
      "blockers": [],
      "warnings": []
    },
    "legacy_contamination": {
      "passed": true,
      "metrics": {
        "files_scanned": 62,
        "banned_tokens_checked": [
          "字不听话",
          "unruly_words",
          "WordBoard",
          "三笔短笺",
          "六关旧稿"
        ],
        "contamination_blockers": 0,
        "excluded_policy_hits": 3
      },
      "blockers": [],
      "warnings": []
    }
  }
}

[EXIT_CODE]=0
```

### 5.5 Independent Python closure checks

```text
[PARSE] files=8/8
[SCENE_NAMESPACE] values=393 invalid=0
[BLOCKER1] direct_event_conflicts=0 alias_event_conflicts=2 child_beat_conflicts=0 showcase_scene_conflicts=2
  ALIAS ('A4_REMEMBER_SOMEONE', 'act4_love_others', 'scene_04_dusk_doorway_kitchen', 'beats_act4.json', 'scene_05_morning_open_window')
  ALIAS ('A4_SMALL_GESTURE', 'act4_love_others', 'scene_04_dusk_doorway_kitchen', 'beats_act4.json', 'scene_05_morning_open_window')
  SHOWCASE ('A4_SMALL_GESTURE', 'showcase', 'scene_04_dusk_doorway_kitchen', 'beat:a4_2_chen_01', 'scene_05_morning_open_window')
  SHOWCASE ('A4_SMALL_GESTURE', 'showcase', 'scene_04_dusk_doorway_kitchen', 'beat:a4_2_zhen_02', 'scene_05_morning_open_window')
  P0_DOOR: chapters=scene_03_hallway_outage_awning beats=scene_03_hallway_outage_awning
  A2_BLACKOUT: chapters=scene_02_apt_night_desk beats=scene_02_apt_night_desk
  A2_RETURN: chapters=scene_02_apt_night_desk beats=scene_02_apt_night_desk
[BLOCKER2] focus_beats=29 missing=0 dynamic_route_events=6 missing=0
  refs= {"hero_lines_manifest_ref": {"declared": true, "exists": true, "value": "res://data/audio/hero_lines_manifest.json"}, "story_voice_bindings_ref": {"declared": true, "exists": true, "value": "res://data/audio/story_voice_bindings.json"}, "voice_manifest_ref": {"declared": true, "exists": true, "value": "res://data/audio/voice_manifest.json"}}
[BLOCKER3] beats_prologue.json: errors=0
[BLOCKER3] beats_act1.json: errors=0
[BLOCKER3] beats_act2.json: errors=0
[BLOCKER3] beats_act3.json: errors=0
[BLOCKER3] beats_act4.json: errors=0
[BLOCKER3] total_errors=0
[LOCALIZATION] refs=319 unique=303 missing=0 strings_total=437
[PROPS] canonical=16 aliases=63 refs=136 unmapped=0
[OGG_BEATS] refs=74 broken=0
[OGG_MANIFESTS] refs=301 broken=0
[FAMILY_LOCK] locked_required_beats=12 player_facing_forbidden_leaks=0 boundary_blocked_beats=1 reconcile_prompt_events=0
[ANTI_CRINGE] player_strings=297 blacklist_hits=0
[COUNTS] chapters=5 events=19 beats=259 subtitles=136 choices=161
```

Notes:

- `strings_zh.json` has `437` `strings` keys and `437` `entries` keys, `key_diff=0`, `value_mismatch=0`, `empty=0`, `multiline=0`.
- The family-lock scan checked all 12 beats carrying a lock-required flag (`require_family_boundary_locked`, `required_flags`, or `route_filter.require_family_boundary_locked`) against the contract's forbidden substrings and forbidden speakers in player-facing text; it found `0` leaks. The `P0_3_04_HOME` beat is boundary-blocked (`1`), not a leak.
- Hidden trap: `route_filter.require_family_boundary_locked` is not handled by `StoryRuntime`/`BranchRouter` and is not in the beat `route_filter` contract; the simulator likewise ignores it. `A2_1_06_T6` is therefore visited in all `14/14` simulated runs, including unlocked runs. The content itself has no forbidden term, but the intended lock gate is inert.

### 5.6 Voice transcript/hash reuse audit

```text
[VOICE_REUSE] assignments=64 unique_hashes=31 reused_hashes_multi_line=12
  assignments_on_reused_hashes=42
  line_not_in_manifest_transcript_assignments=33
  clearly_low_overlap_assignments=22 (hashes=12; visited_in_14_runs=21/22)
  hashes_assigned_to_multiple_speakers=2
```

The `33` simple-substring mismatches include Traditional/Simplified equivalents and Cantonese/Mandarin gloss pairs; the conservative character-bigram check (`<0.34` overlap) still confirms `22` clearly unrelated assignments across `12` hashes, `21` of which are visited in the 14 simulated runs.

### 5.7 Story JSON SHA-256 snapshot

Post-commit re-verification at `732de496d7682384c10b96e2a3aa6ecc699904db` (2026-12-26T16:00:35Z) matched every hash below exactly; `git diff 732de496..7e908ee -- game/data/story` is empty, confirming the story JSON content is unchanged at current HEAD `7e908ee830b3852db28ad92a75ac9b67140f7a6b`.

```text
863a6046abc1645b857c69e273dc3002f9a0ca98ae499f65149f292c38eb870c  game/data/story/beats_act1.json
ab7fa3a065abf9b4d7be60428a35cd24179557ef24cd58ef565bd77da0577ce8  game/data/story/beats_act2.json
98bef8b8598e5ed1839076e0e31a86a8e8c7ac24b8c268bada5d84a28897b15e  game/data/story/beats_act3.json
0c5d780e3efcba498aab30b0db918c57f756183a8ad77e3e9bf2352a04a1e54f  game/data/story/beats_act4.json
edcd4d023b1c8b99666299306a0cdfab387548f5a283577567d429f37cfbc422  game/data/story/beats_prologue.json
0b2ca3af44f43a2acde17c435ff3ae3e4bd320a61f24a1391abbf8c3a9a18cf2  game/data/story/chapters.json
5e53560bd0296abdd69f5a8965307f609e65c9448e24dffe4301b7074dec937b  game/data/story/story_schema_contract.json
6cb19f0d0d29cfb1ce755980c552d564783d5859b1b6d45fe2ff22e230777826  game/data/story/strings_zh.json
```

## 6. Failures

### FAIL-REQUIRED — IR-05 / V-02: voice recordings are reused for unrelated lines and languages

- Gate / IR ID: `IR-05`, `V-02`, `S4-05`, `N-05`
- Exact evidence:
  - `beats_act2.json:1952` (`A2_3_06`, subtitle `他们寄的，先不拆。`) and `beats_act2.json:4001` (`A2_7_02`, subtitle `青菜半价，买了两把。`) both assign `res://assets/audio/voices/lines/a2_chen_garlic.ogg`, whose manifest spoken text is `帮我看看这袋蒜，坏了就扔。蒜你拿两瓣。` (`hero_lines_manifest.json:1120-1144`).
  - `beats_act1.json:224` (`A1_1_03_T3`, subtitle `窗关严实点。`) and `beats_act2.json:288` (`A2_1_05b`, subtitle `谁家还有蜡烛？`) assign `res://assets/audio/voices/anchors/zhoushu.ogg`, whose manifest transcript is `黄光山玄德古寺的历史年代为宋代。` (`voice_manifest.json` anchor entry).
  - `beats_act2.json:332` (`A2_1_05c`, subtitle `慢点，扶着墙。`) assigns `anchors/chen_apo.ogg`, whose manifest transcript is `早已知道必有相似之處。早已知道必有相似之處。`.
  - `beats_act3.json:368-412` and `:1888-1896` declare `A3_VO_ZHEN_YUE` with Cantonese subtitles/spoken text but point to `res://assets/audio/voices/lines/a3_vo_zhen.ogg`, whose manifest `spoken_text` is Mandarin (`hero_lines_manifest.json:659-684`).
- Trigger and reproduction path: enter `A2_R1_CHEN` / `A2_R5_PENG` / `A2_BLACKOUT` / `A4_SMALL_GESTURE` on the affected routes; `MainSceneController._on_story_beat_started` calls `AudioStage.play_voice(beat.voice_cue)` (`game/scripts/core/main_scene_controller.gd:884`), and `AudioStage.play_voice` plays the entire OGG (`game/scripts/audio/audio_stage.gd:318-344`). The subtitle bar shows the beat's `line_text` while the audio plays unrelated speech.
- Real player/system damage in one sentence: the player hears a different sentence or the wrong language than the subtitle they are reading, and multi-line recordings replay in full on every segment because `VoiceCue` has no segment offsets.
- Minimum acceptance condition to clear: every distinct spoken line binds to an OGG whose manifest transcript/subtitles match that line (or an explicitly segmented clip with segment timing supported by the runtime); no hash is reused for different lines, speakers, or languages; the Cantonese `A3_VO_ZHEN_YUE` note uses a Cantonese recording; regenerate `story_voice_bindings.json` and the manifests after fixing.
- Evidence required after the fix: rerun the four mandated commands plus the independent hash/transcript check showing `0` broken OGGs, `0` reused hashes for distinct lines, `0` transcript mismatches, and `0` language mismatches.

### FAIL-REQUIRED — IR-03 / N-04: static lockscreen preview is still shipped as a duplicate subtitle

- Gate / IR ID: `IR-03`, `N-04`
- Exact evidence: `beats_act2.json:567-595` (`A2_1_06_T6`, `line_key A2_S07`, `line_text 周末回来吗。`, `delivery_mode PROP_NOTE`, `stage_cue_id lockscreen_family_preview`, `voice_cue null`, `silence_beat true`); `docs/reboot_v9/scripts/02_act2_understand_love.md:205`; prior blocker `docs/reboot_v9/supervision/audit_s1b_scripts.md:140-149`; runtime subtitle path `game/scripts/core/main_scene_controller.gd:896-901`; silence transition `game/scripts/core/story_runtime.gd:633-636`.
- Trigger and reproduction path: any route entering `A2_BLACKOUT` visits `A2_1_06_T6` (all `14/14` simulated runs); the runtime emits `beat_started` and shows `line_text` in `MinimalSubtitleBar` for the 3.5 s post-hold with no voice cue.
- Real player/system damage in one sentence: the player sees the lockscreen preview and the subtitle bar repeat the same line with no spoken-audio event, violating the one-layer accessibility/caption rule; the S1B F-04 blocker remains unclosed.
- Minimum acceptance condition to clear: remove the subtitle exit (`line_text`/`line_key` or the beat) and render the preview only in the phone/screen layer, or implement the screen text and keep a single accessible path; do not stack both.
- Evidence required after the fix: rerun `check_subtitles_and_scripts.py --strict`, a static-screen duplicate scan, and a route trace showing no static-preview text in the subtitle layer.

### FAIL-REQUIRED — BLOCKER-1 residual / S4-01: Act IV scene ownership conflicts across story JSON files

- Gate / IR ID: `BLOCKER-1`, `S4-01`, `N-05`
- Exact evidence:
  - `chapters.json:409-413` declares `primary_scene_id: scene_05_morning_open_window` and `entry_event_alias: A4_REMEMBER_SOMEONE`, but `chapters.json:424-436` assigns `A4_REMEMBER_SOMEONE` and `A4_SMALL_GESTURE` to `scene_04_dusk_doorway_kitchen`.
  - `chapters.json:769-774` sets showcase node `A4_SMALL_GESTURE` to `scene_04_dusk_doorway_kitchen` with `focus_beats` `a4_2_chen_01` and `a4_2_zhen_02`.
  - `beats_act4.json:9-10` sets event `act4_love_others` to `scene_05_morning_open_window`; all `41/41` beats use `scene_05_morning_open_window`, including `a4_2_chen_01` (`beats_act4.json:1196-1197`) and `a4_2_zhen_02` (`:1561-1562`).
  - `docs/reboot_v9/01_CANONICAL_RECONCILIATION_LOCK.md:175` assigns `04_act4` and Finale to `scene_05_morning_open_window`.
- Trigger and reproduction path: any chapter/showcase consumer resolves `A4_REMEMBER_SOMEONE` or `A4_SMALL_GESTURE` through `event_aliases`, or assembles showcase node `A4_SMALL_GESTURE` with its focus beats; it gets `scene_04_dusk_doorway_kitchen` for the node/event but `scene_05_morning_open_window` for the focus beats and runtime event.
- Real player/system damage in one sentence: the late-night door/awning sequence is paired with the wrong scene plate/lighting by a chapter/showcase consumer, while the runtime renders `scene_05`, so the scene index cannot be trusted as a single source of truth.
- Minimum acceptance condition to clear: choose one canonical scene per Act IV sub-event and align `chapters.json` events, the showcase node, and `beats_act4.json` (recommended: align chapters/showcase to `scene_05_morning_open_window` because the beat bundle and canonical lock use it; if `scene_04` is intended, change the beat bundle and canonical lock together). Extend `validate_full_story_graph.py` to resolve `event_aliases` for scene comparison and to compare showcase node `scene_id` against each focus beat's `scene_id`.
- Evidence required after the fix: independent Python check showing `0` direct, `0` alias-resolved, and `0` showcase scene conflicts; `validate_full_story_graph.py --strict-upstream` passes.

## 7. Evidence Index

| Evidence ID | Artifact path | SHA-256 / identity | Commit/build | Created UTC | Producer | Full log path | Exit code | Inspected by |
|---|---|---|---|---|---|---|---|---|
| E-01 | `check_subtitles_and_scripts.py --strict` output | inline §5.1 | `7e908ee...` clean story JSON | `2026-12-26T15:53:16Z` (re-executed `16:00:35Z`) | SUP-S4-STORY | inline in this record | `0` | SUP-S4-STORY |
| E-02 | `validate_full_story_graph.py --strict-upstream` output | inline §5.2 | `7e908ee...` clean story JSON | `2026-12-26T15:53:16Z` (re-executed `16:00:35Z`) | SUP-S4-STORY | inline in this record | `0` | SUP-S4-STORY |
| E-03 | `simulate_all_6_routes.py` output | inline §5.3 | `7e908ee...` clean story JSON | `2026-12-26T15:53:16Z` (re-executed `16:00:35Z`) | SUP-S4-STORY | inline in this record | `0` | SUP-S4-STORY |
| E-04 | `check_localization_and_props.py --json` output | inline §5.4 | `7e908ee...` clean story JSON | `2026-12-26T15:48:56Z` (re-executed `16:00:35Z`) | SUP-S4-STORY | inline in this record | `0` | SUP-S4-STORY |
| E-05 | Independent Python closure checks | inline §5.5 | `7e908ee...` clean story JSON | `2026-12-26T15:53:16Z` (re-verified `16:00:35Z`) | SUP-S4-STORY | inline in this record | `0` (script completed) | SUP-S4-STORY |
| E-06 | Independent voice transcript/hash audit | inline §5.6 | `7e908ee...` clean story JSON | `2026-12-26T15:53:16Z` (re-verified `16:00:35Z`) | SUP-S4-STORY | inline in this record | `0` (script completed) | SUP-S4-STORY |
| E-07 | Story JSON SHA-256 snapshot | inline §5.7 | `7e908ee...` clean story JSON | `2026-12-26T16:00:57Z` | SUP-S4-STORY | inline in this record | `0` | SUP-S4-STORY |
| E-08 | Manual static copy/scorecard review | this record §8 | `7e908ee...` clean story JSON | `2026-12-26T16:00:57Z` | SUP-S4-STORY | inline in this record | N/A | SUP-S4-STORY |

## 8. Measured Totals and Qualitative Review

### 8.1 Measured totals

| Metric | Expected | Executed/observed | Passed | Missing | Evidence ID |
|---|---:|---:|---:|---:|---|
| Story JSON files | 8 | 8 | 8 | 0 | E-05 |
| Chapters | 5 | 5 | 5 | 0 | E-05 |
| Beat bundles | 5 | 5 | 5 | 0 | E-05 |
| Beat events | 19 | 19 | 19 | 0 | E-02, E-05 |
| Beats | 259 | 259 | 259 | 0 | E-02, E-05 |
| Subtitles | 136 | 136 | 136 static | 0 | E-01, E-04 |
| Choices | 161 | 161 | 161 static | 0 | E-01, E-04 |
| Showcase `focus_beats` | 29 | 29 | 29 resolved | 0 | E-05 |
| Showcase dynamic route events | 6 | 6 | 6 resolved | 0 | E-05 |
| `chapters.json` manifest refs | 3 | 3 | 3 declared + files exist | 0 | E-05 |
| Scene values | 393 | 393 | 393 canonical namespace | 0 invalid | E-05 |
| Cross-file scene conflicts | 0 | 2 alias + 2 showcase | 0 direct, 4 residual | 4 | E-05 |
| Schema-validated beat bundles | 5 | 5 | 5 with 0 errors | 0 | E-05 |
| `strings_zh.json` entries | 437 | 437 | 437 parity / non-empty / single-line | 0 | E-04, E-05 |
| Localization key refs | 319 | 319 | 319 resolved (`303` unique) | 0 | E-05 |
| Prop refs | 136 | 136 | 136 mapped (`16` canonical, `63` aliases) | 0 | E-04, E-05 |
| Beat OGG `stream_path` refs | 74 | 74 | 74 valid OGG containers | 0 | E-04, E-05 |
| Audio manifest paths | 301 | 301 | 301 existing | 0 | E-05 |
| `voice_cue` assignments | 64 | 64 | 64 bound | 0 missing | E-06 |
| Unique `voice_cue` OGG hashes | — | 31 | — | — | E-06 |
| Hashes reused for multiple lines | 0 | 12 (`42` assignments) | — | 12 | E-06 |
| Clearly unrelated transcript assignments | 0 | 22 (`12` hashes; `21/22` visited) | — | 22 | E-06 |
| Multi-speaker hashes | 0 | 2 | — | 2 | E-06 |
| Cantonese voice note on Mandarin OGG | 0 | 1 | — | 1 | E-06 |
| Family-lock player-facing leaks | 0 | 0 (`12` locked-required beats) | 12 | 0 | E-05 |
| Anti-cringe blacklist hits | 0 | 0 (`297` player-facing strings) | 297 | 0 | E-05 |
| Simulated runs reaching Finale | 14 | 14 | 14 | 0 | E-03 |
| Graph trajectories | 12 | 12 | 12 | 0 | E-02 |
| Dead ends / lock violations | 0 | 0 / 0 | — | 0 | E-03 |

### 8.2 Narrative static scorecard

This is a static text review of all player-facing copy; it is not a substitute for listening to the actual voice cues. The scorecard passes the static threshold (mean ≥4.0, no dimension below 3), while the live voice-listening gap remains recorded.

| Act / scene | Concrete detail | Spoken rhythm | Subtext | Demographic / relationship specificity | Anti-cringe | Mean | Evidence |
|---|---:|---:|---:|---:|---:|---:|---|
| Prologue (`P0_*`) | 4 | 4 | 4 | 4 | 5 | 4.2 | E-08 |
| Act I (`A1_*`) | 4 | 4 | 4 | 4 | 5 | 4.2 | E-08 |
| Act II (`A2_*`) | 4 | 4 | 4 | 5 | 4 | 4.2 | E-08 |
| Act III (`act3_being_loved`) | 4 | 4 | 4 | 4 | 5 | 4.2 | E-08 |
| Act IV (`act4_love_others`) | 4 | 4 | 4 | 4 | 4 | 4.0 | E-08 |

Qualitative observations:

- Copy is anchored to concrete objects and actions (wet seat, cold rice ball, hot drink, pressure watch, tangerine peel, blackout candle, garlic, congee lid, wind chime, elevator, folded note, morning cup). No generic chicken-soup or therapy labels appear in player-facing copy.
- The refusal/silence paths are materially represented and the six-route simulator reaches the finale with `0` dead ends and `0` lock violations.
- The two player-facing third-person pronouns (`他们寄的，先不拆。`, `她不吃香菜。`) refer to specific in-context people rather than an unconfirmed player identity; they are not counted as N-05 pronoun defaults.
- The copy quality does not cure the binding defects: a good subtitle paired with the wrong OGG is still a hard IR-05 failure.

### 8.3 Adversarial findings

- Exact-ID scene checks pass, but resolving `chapters.json` `event_aliases` and comparing showcase focus beats exposes two Act IV scene conflicts that the mandated graph validator does not inspect.
- `showcase_slice.focus_beats` resolve `29/29`, but two resolve to beats whose `scene_id` disagrees with the showcase node's `scene_id`.
- `story_schema_contract.json` validation yields `0` errors, but the schema does not validate `chapters.json`, `story_voice_bindings.json`, or transcript/OGG content alignment; the green schema result cannot certify IR-05.
- All `74` beat `stream_path` files are valid OGGs (`0` broken), but OGG container validity does not prove that the recording speaks the subtitle line; the manifest transcript comparison finds `12` reused hashes for multiple lines and `22` clearly unrelated assignments.
- `check_localization_and_props.py` reports `0` missing keys and `0` broken OGGs; it does not detect `A2_S07` static-UI duplication or wrong voice content, so those gaps were checked independently.
- The family-lock scan finds `0` forbidden player-facing terms/speakers, but `route_filter.require_family_boundary_locked` is not handled by the runtime/schema, so `A2_1_06_T6` is visited in all `14/14` simulated runs including unlocked runs. This is a hidden contract/gating trap, not a forbidden-term leak.

## 9. Declaration

- I inspected the listed evidence directly: `YES`
- I executed or independently reproduced the required commands: `YES`
- I verified the story JSON hashes match the recorded snapshot: `YES` (stable before/after; no game data or scripts were edited by this audit)
- I found no uninspected PASS claims: `YES`
- Auditor declaration: `SUP-S4-STORY (DeepSeek-V4.1-Flash), 2026-12-26T16:00:57Z`
- Adversarial declaration: `SUP-S4-STORY independent Python + manifest transcript/hash audit + manual copy review, 2026-12-26T16:00:57Z`
- Final audit verdict: `REJECT`

**Audit file:** `/home/dianrobot/pkson/docs/reboot_v9/supervision/audit_s4_story_json.md`  
**Binary Verdict:** `REJECT`
