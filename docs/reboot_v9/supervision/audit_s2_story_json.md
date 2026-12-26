# Stage 2/3 Anti-Slacking Story JSON Supervision Audit

**Role:** Stage 2/3 Story JSON Supervisor  
**Audit date:** 2026-12-26 (Asia/Shanghai)  
**Repository:** `/home/dianrobot/pkson`  
**Commit:** `3e2a449f7cb72942b5f827595b4107ae89036b56`  
**Workspace state:** dirty/untracked; all audited story JSON is outside the commit  
**Scope:** all 8 JSON files under `game/data/story/` plus the referenced audio manifests:

- `game/data/story/chapters.json`
- `game/data/story/strings_zh.json`
- `game/data/story/story_schema_contract.json`
- `game/data/story/beats_prologue.json`
- `game/data/story/beats_act1.json`
- `game/data/story/beats_act2.json`
- `game/data/story/beats_act3.json`
- `game/data/story/beats_act4.json`
- `game/data/audio/voice_manifest.json`
- `game/data/audio/hero_lines_manifest.json`

## [VERDICT]

**`REJECT`**

The mandated G1/G3 strict checker exits `0`, and the canonical scene namespace, voice references, family-boundary lock scan, event graph, subtitle budget, and choice budget all pass. However, an independent cross-file audit found hard contradictions that the file-local checker cannot see:

1. **3 event-to-scene assignments disagree** between `chapters.json` (and its showcase index) and the beat bundles.
2. **25 of 27 `showcase_slice.focus_beats` references do not resolve** to any beat ID in the beat bundles.
3. **The normative `story_schema_contract.json` rejects 11 fields** in `beats_act2.json` (10) and `beats_act4.json` (1).

## [DIAGNOSIS]

The story data has two incompatible graph layers for the same events:

- `chapters.json` is the intended chapter/showcase index and declares `P0_DOOR`, `A2_BLACKOUT`, and `A2_RETURN` with their narrative scene IDs.
- `beats_*.json` is the runtime beat-bundle source and gives those same events different scene IDs.

Because both layers are shipped under `game/data/story/`, the result depends on which consumer resolves the event. A chapter-driven consumer renders one scene; a beat-bundle-driven consumer renders another. This is a structural source-of-truth split, not a cosmetic copy difference.

The file-local strict checker passes because it validates copy and counts rather than comparing chapter event IDs, beat IDs, or the declared schema. The independent checks below close that gap.

## [FINDINGS / CHANGES]

No story JSON was modified by this audit.

### BLOCKER-1 — Three events have contradictory `scene_id` assignments across the shipped JSON

The canonical namespace itself is valid: all 393 scanned `scene_id`/`stage_id` values belong to the six canonical IDs, and `chapters.json` declares `scene_00` through `scene_05`. The failure is cross-file ownership of the same event.

1. **`P0_DOOR`**
   - `chapters.json:126-128` assigns `scene_03_hallway_outage_awning`.
   - `chapters.json:592-594` repeats `scene_03_hallway_outage_awning` in the showcase sequence.
   - `beats_prologue.json:1470-1476` and its first beat at `:1490-1491` assign `scene_01_rain_commute_store`.
   - **Real harm:** a beat-bundle consumer renders the stairwell/doorstep event with the bus/convenience-store plate and commute ambience, while the chapter index expects the hallway/awning plate.

2. **`A2_BLACKOUT`**
   - `chapters.json:218-220` assigns `scene_02_apt_night_desk`.
   - `chapters.json:617-619` repeats `scene_02_apt_night_desk` in the showcase sequence.
   - `beats_act2.json:86-92` and its first beat at `:106-107` assign `scene_03_hallway_outage_awning`.
   - **Real harm:** the apartment blackout sequence opens with the hallway/awning scene; the authored desk/window cues and the chapter index disagree with the beat bundle.

3. **`A2_RETURN`**
   - `chapters.json:303-305` assigns `scene_02_apt_night_desk`.
   - `chapters.json:639-641` repeats `scene_02_apt_night_desk` in the showcase sequence.
   - `beats_act2.json:5060-5066` and its first beat at `:5080-5081` assign `scene_03_hallway_outage_awning`.
   - **Real harm:** the return-to-apartment/end-of-blackout sequence renders the hallway/awning plate instead of the apartment plate.

**Required resolution:** align the three event scene IDs in the beat bundles to the chapter/script canon (`P0_DOOR` → `scene_03_hallway_outage_awning`; `A2_BLACKOUT` and `A2_RETURN` → `scene_02_apt_night_desk`), and align every child beat inside those events.

### BLOCKER-2 — `showcase_slice` has 25 dangling `focus_beats` references

`chapters.json:571-672` declares 27 `focus_beats` references. Only `a3_2_03` and `a3_3_04` resolve exactly. The other 25 do not exist in any beat bundle:

| `chapters.json` line | Event | Missing `focus_beats` |
|---:|---|---|
| 579 | `P0_BUS` | `p0_bus_01`, `p0_bus_choice` |
| 584 | `P0_STORE` | `p0_store_wipe`, `p0_store_choice` |
| 589 | `P0_VOICE` | `p0_voice_12s` |
| 594 | `P0_DOOR` | `p0_door_bag`, `p0_door_silence_5s` |
| 599 | `A1_LIGHT_PHONE` | `a1_1_05` |
| 604 | `A1_HOT_MEAL` | `a1_2_06` |
| 609 | `A1_TANGERINE` | `a1_3_03`, `a1_3_04` |
| 614 | `A1_SAVE_TOMORROW` | `a1_4_04`, `a1_4_06` |
| 619 | `A2_BLACKOUT` | `a2_1_03`, `a2_1_07` |
| 624 | `A2_HANDS` | `a2_2_03`, `a2_2_05` |
| 641 | `A2_RETURN` | `a2_9_02` |
| 646 | `A3_DOORSTEP` | `a3_1_02`, `a3_1_03` |
| 651 | `A3_VOICE_NOTE` | `a3_2_04` |
| 661 | `A4_SMALL_GESTURE` | `a4_gesture_active` |
| 666 | `A4_VOICE_OR_FOLD` | `a4_voice_or_fold` |
| 671 | `A4_FINALE_KEEPSAKE` | `a4_montage_22s`, `a4_keepsake_exits` |

Representative proof of the naming drift:

- `P0_BUS` requests `p0_bus_01` at `chapters.json:579`; the actual prologue beat ID is `P0_1_01` at `beats_prologue.json:85`.
- `A1_LIGHT_PHONE` requests `a1_1_05` at `chapters.json:599`; the actual beat ID is case-sensitive `A1_1_05` at `beats_act1.json:424`.
- `A3_DOORSTEP` requests `a3_1_02` at `chapters.json:646`; the actual route-specific IDs are `a3_1_02_chen` / `a3_1_02_zhen` / etc., e.g. `beats_act3.json:677`.
- `A4_*` references such as `a4_gesture_active` at `chapters.json:661` do not exist as beat IDs; the actual finale beat IDs are the `a4_1_*`, `a4_2_*`, and `a4_4_*` series, e.g. `beats_act4.json:593`.

**Real harm:** any showcase consumer that resolves `focus_beats` against the beat bundles will fail lookup or skip 25 of 27 authored showcase selections; the 3.5–4.5 minute `SHOWCASE_SLICE` cannot be assembled from this file as written.

**Required resolution:** either replace these IDs with exact existing beat IDs (including correct case and route-specific IDs where needed), or add an explicit, consumable alias map and validate every `focus_beats` entry through it.

### BLOCKER-3 — The normative schema contract rejects two shipped beat files

`story_schema_contract.json` is part of the audited 8-file contract and fails to validate the shipped data:

1. **`match_routes` enum mismatch**
   - `story_schema_contract.json:293-295` defines `RouteId` as only `chen`, `zhen`, `zhou`, `qiao`, `gu`, `self`.
   - `story_schema_contract.json:446-453` types `BranchRule.match_routes` items as `RouteId`.
   - `beats_act2.json:1552-1553`, `:1564-1565`, `:1576-1577`, `:1588-1589`, and `:1600-1601` use posture IDs `T1_HARD_CARRY` through `T5_SUNDAY_EMPTY`.
   - The same mismatch recurs at `beats_act2.json:4990-4991`, `:5002-5003`, `:5014-5015`, `:5026-5027`, and `:5038-5039`.
   - `jsonschema` reports **10 errors** for `beats_act2.json`.
   - **Real harm:** any schema-validating loader, CI gate, or contract-based exporter rejects Act II before playback; the current Godot router's alias support masks the contract violation but does not make the data contract valid.

2. **Empty terminal `next_event_id`**
   - `beats_act4.json:2854` contains `"next_event_id": ""` in the finale's `next_rules`.
   - `story_schema_contract.json:450` requires `next_event_id` to have `minLength: 1`.
   - `jsonschema` reports **1 error** for `beats_act4.json`.
   - **Real harm:** strict contract validation rejects the finale beat file; the runtime ignores the empty rule and finishes the journey, so the invalid contract is currently masked.

**Required resolution:** decide one canonical representation and align both sides:

- either widen `BranchRule.match_routes` in the schema to admit the runtime-supported route/posture aliases, or rewrite all affected `next_rules` values to the canonical `RouteId` values;
- remove or explicitly model the terminal finale rule so `story_schema_contract.json` and `beats_act4.json` agree.

## [VERIFIED / GAPS]

### 1. Mandated strict checker — PASS (exit 0)

Command (working directory `/home/dianrobot/pkson`):

```bash
python3 /home/dianrobot/pkson/tools/reboot_v9/qa/check_subtitles_and_scripts.py /home/dianrobot/pkson/game/data/story --strict
```

Exact output:

```text
[G1/G3 PASS] files=8 subtitles=136 choices=161 blockers=0 warnings=0
  - game/data/story/beats_act1.json: subs=15 (max=12), choices=22 (max=4)
  - game/data/story/beats_act2.json: subs=36 (max=11), choices=63 (max=4)
  - game/data/story/beats_act3.json: subs=44 (max=12), choices=17 (max=8)
  - game/data/story/beats_act4.json: subs=27 (max=10), choices=47 (max=5)
  - game/data/story/beats_prologue.json: subs=14 (max=8), choices=12 (max=5)

[CHECKER_EXIT_CODE]=0
```

The checker is green for its file-local rules. It does not compare chapter event scenes to beat event scenes, resolve `showcase_slice.focus_beats` against beat IDs, or validate the beat files against `story_schema_contract.json`.

### 2. Independent Python cross-check

The inline Python cross-check loaded all 8 story JSON files plus `voice_manifest.json` and `hero_lines_manifest.json`, scanned all `scene_id` / `stage_id` values, resolved the event graph with the 7 beat-level `act_scene` aliases, checked beat-level and choice-jump pointers, scanned player-facing copy under the family lock, and measured subtitle/choice candidates.

Exact output:

```text
[PY CROSS-CHECK]
files_parsed=8/8
scene_id_values=393 invalid_namespace=0 chapter_scene_keys_ok=True
cross_file_scene_conflicts=3
  SCENE_CONFLICT event=P0_DOOR chapters=scene_03_hallway_outage_awning beats_prologue.json=scene_01_rain_commute_store
  SCENE_CONFLICT event=A2_BLACKOUT chapters=scene_02_apt_night_desk beats_act2.json=scene_03_hallway_outage_awning
  SCENE_CONFLICT event=A2_RETURN chapters=scene_02_apt_night_desk beats_act2.json=scene_03_hallway_outage_awning
voice_ref_id_checked=39 missing_voice_ids=0
voice_source_paths_checked=20 missing_source_paths=0
voice_stream_paths_checked=64 missing_manifest_paths=0 missing_files_on_disk=0
family_lock_strings_scanned=1664 exempt_locked_blocks=5 family_lock_leaks=0
event_nodes=19 event_aliases=7 explicit_event_edges=30 unresolved_next=0 nonfinal_dead_ends=0 unreachable_events=0
beat_pointer_refs=116 unresolved_beat_refs=0
subtitles_checked=954 max_subtitle_chars=22 subtitles_over_22=0
choices_checked=227 max_choice_chars=8 choices_over_8=0
showcase_focus_beat_refs=27 missing_showcase_focus_beats=25
```

Notes on the voice check:

- All 39 explicit `ref_id` values exist as `voice_id` entries in `voice_manifest.json`.
- All 20 `voice_notes` / `route_table` source-path references resolve across `voice_manifest.json` and the current `hero_lines_manifest.json`.
- All 64 runtime `stream_path` values resolve across `voice_manifest.json` (11) and `hero_lines_manifest.json` (53), and all 64 target OGG files exist on disk.
- `chapters.json:5` still declares only `voice_manifest_ref`; a consumer that assumes every runtime `stream_path` must appear literally in `voice_manifest.json` would not find the 53 hero-line paths there. Runtime code currently loads `story_voice_bindings.json` / `hero_lines_manifest.json` alongside it, so this is recorded as a manifest-split integration note, not a missing-file failure.

Notes on the family-boundary check:

- 5 explicitly locked/exempt blocks were skipped as intended, including `P0_3_04_HOME` (`beats_prologue.json:1222`, blocked at `:1258-1259`).
- 0 forbidden terms were found in the 1,664 scanned player-facing strings reachable under lock.

Notes on the graph check:

- 19 canonical event nodes plus 7 beat-level `act_scene` aliases resolve 30 explicit event edges; `A3_DOORSTEP` and `A4_*` aliases resolve through the beat `act_scene` metadata.
- 0 unresolved next targets, 0 non-final dead ends, 0 unreachable events, and 0 unresolved explicit beat pointers.
- The finale's empty rule is a schema-contract failure (BLOCKER-3), not a live graph dead end because the runtime ignores the empty rule and ends the journey.

### 3. Normative JSON Schema validation

Using the definitions in `game/data/story/story_schema_contract.json` with `Draft202012Validator`:

Exact output:

```text
[SCHEMA CHECK]
beats_act1.json: schema=ActBundleFile errors=0
beats_act2.json: schema=ActBundleFile errors=10
  events/1/next_rules/1/match_routes/0: 'T1_HARD_CARRY' is not one of ['chen', 'zhen', 'zhou', 'qiao', 'gu', 'self']
  events/1/next_rules/2/match_routes/0: 'T2_SOCIAL_LOW' is not one of ['chen', 'zhen', 'zhou', 'qiao', 'gu', 'self']
  events/1/next_rules/3/match_routes/0: 'T3_SLOW_SPEAK' is not one of ['chen', 'zhen', 'zhou', 'qiao', 'gu', 'self']
  events/1/next_rules/4/match_routes/0: 'T4_CAREGIVER' is not one of ['chen', 'zhen', 'zhou', 'qiao', 'gu', 'self']
  events/1/next_rules/5/match_routes/0: 'T5_SUNDAY_EMPTY' is not one of ['chen', 'zhen', 'zhou', 'qiao', 'gu', 'self']
  events/7/next_rules/0/match_routes/0: 'T1_HARD_CARRY' is not one of ['chen', 'zhen', 'zhou', 'qiao', 'gu', 'self']
  events/7/next_rules/1/match_routes/0: 'T2_SOCIAL_LOW' is not one of ['chen', 'zhen', 'zhou', 'qiao', 'gu', 'self']
  events/7/next_rules/2/match_routes/0: 'T3_SLOW_SPEAK' is not one of ['chen', 'zhen', 'zhou', 'qiao', 'gu', 'self']
  events/7/next_rules/3/match_routes/0: 'T4_CAREGIVER' is not one of ['chen', 'zhen', 'zhou', 'qiao', 'gu', 'self']
  events/7/next_rules/4/match_routes/0: 'T5_SUNDAY_EMPTY' is not one of ['chen', 'zhen', 'zhou', 'qiao', 'gu', 'self']
beats_act3.json: schema=SingleEventActFile errors=0
beats_act4.json: schema=SingleEventActFile errors=1
  next_rules/0/next_event_id: '' should be non-empty
beats_prologue.json: schema=ActBundleFile errors=0
```

### Check matrix

| Check | Result | Evidence |
|---|---|---|
| 8 story JSON files parse | **PASS** | `files_parsed=8/8` |
| `scene_id` / `stage_id` namespace matches `scene_00..scene_05` | **PASS** | `scene_id_values=393`, `invalid_namespace=0`, six canonical scenes declared |
| Event scene assignments agree across `chapters.json` and beat bundles | **FAIL** | `cross_file_scene_conflicts=3` (BLOCKER-1) |
| Voice refs exist (`voice_manifest` source IDs + resolvable streams) | **PASS** | 39 `ref_id` checks + 20 source-path checks + 64 stream-path checks, 0 missing; see manifest-split note |
| Family-boundary lock leaks | **PASS** | 1,664 strings scanned, 5 explicitly exempt blocks, 0 leaks |
| Event/beat next pointers and dead ends | **PASS** | 19 nodes, 7 aliases, 30 edges, 0 unresolved, 0 non-final dead ends, 0 unreachable; 116 beat refs resolve |
| Showcase `focus_beats` resolve | **FAIL** | 25 of 27 missing (BLOCKER-2) |
| Subtitles ≤ 22 chars | **PASS** | 954 candidates checked, `max_subtitle_chars=22`, over-limit=0 |
| Choices ≤ 8 chars | **PASS** | 227 candidates checked, `max_choice_chars=8`, over-limit=0 |
| Beat bundles validate against `story_schema_contract.json` | **FAIL** | 10 errors in `beats_act2.json` + 1 error in `beats_act4.json` (BLOCKER-3) |

### Input snapshot

The final verification pass verified that these hashes were unchanged before and after the checks (`[SNAPSHOT_STABLE]=true`):

| File | SHA-256 |
|---|---|
| `chapters.json` | `fb33ecfac7922c7da06f31e1301ec25d7ce78eab9e351b5278eef6c623e1f9a4` |
| `strings_zh.json` | `a195acafda78dd75eb293ac5883f9464364ea2b45c9638552328f7283ab16892` |
| `story_schema_contract.json` | `b8ece348ba2f78dea4e9c2b8dcae281224aef78c7f092beb68f3705ee771aaf0` |
| `beats_prologue.json` | `4f6853e9bbe1b667837584eae573e58dd2ed15f108ca98a92f1bbe4308abca85` |
| `beats_act1.json` | `863a6046abc1645b857c69e273dc3002f9a0ca98ae499f65149f292c38eb870c` |
| `beats_act2.json` | `5b96bc98bcca7430dd76dc12527d9d17e1816f29f243c3c1a45256cd5264bdd9` |
| `beats_act3.json` | `98bef8b8598e5ed1839076e0e31a86a8e8c7ac24b8c268bada5d84a28897b15e` |
| `beats_act4.json` | `97ba57478ef160dd678f7bde710f64043380564752b23aedbb51636c9649503a` |
| `voice_manifest.json` | `b952df3aaa5b3c369815eb717c572f54df5c8da2ece61cd3e82bbcae44a84ac9` |
| `hero_lines_manifest.json` | `4779eb3cb157a3fbb4cf56b684c46c5918e11b731d003f00d8a190428408fa73` |

Concurrency note: the workspace changed repeatedly during this audit (`chapters.json` and `strings_zh.json` at 23:31 CST; beat files and line manifests at 23:34–23:36 CST; `beats_act1.json` at 23:35:51 CST; `strings_zh.json` at 23:36:09 CST). The results above are pinned to the hashes in this table; rerun the cross-check if any of those files changes before Stage 2 lock.

### Gaps

- This is a story-data audit, not a Godot render/playback capture. It does not prove live scene rendering, audio playback, or UI subtitle layout.
- `strings_zh.json` now has 436 keys; `strings` and `entries` were checked as 436/436 with 0 value mismatches.
- The strict checker does not inspect `showcase_slice.focus_beats`, chapter-to-beat scene consistency, or JSON Schema conformance; those gaps are the source of the blockers above.

**Audit file:** `/home/dianrobot/pkson/docs/reboot_v9/supervision/audit_s2_story_json.md`  
**Binary Verdict:** `REJECT`
