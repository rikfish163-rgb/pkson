# Stage 1 Art & Chinese Realism Supervision Audit

## 1. Identity

- Audit ID: `S1-ART-2026-12-26-01`
- Stage: Stage 1B foundation audit (pre-Stage-2 image/shader gate)
- Department: Art / Scene
- Auditor: Stage 1 Anti-Slacking Supervisor (DeepSeek-V4.1-Flash)
- Scope audited:
  - `docs/reboot_v9/art/00_ASSET_AUDIT_AND_REBOOT_DIRECTION.md`
  - `docs/reboot_v9/art/01_cn_night_dusk_spaces.md`
  - `docs/reboot_v9/art/02_cn_day_home_spaces.md`
  - `docs/reboot_v9/art/03_godot_visual_pipeline.md`
- Cross-checked authority: `docs/reboot_v9/supervision/01_anti_slacking_audit_rubric.md`, `docs/reboot_v9/00_MASTER_REBOOT_CHARTER.md`, `docs/reboot_v9/qa/00_AUTOMATED_QA_HARNESS_SPEC.md`
- Source commit SHA: `3e2a449f7cb72942b5f827595b4107ae89036b56` (working tree **dirty**: `docs/reboot_v9/`, `assets/`, `scenes/`, `scripts/`, `shaders/`, `tools/` are untracked — no commit-bound PASS is yet possible)
- Audit timestamp UTC: `2026-12-26T15:02:42Z`
- Environment verified: Godot `4.8.stable.official.6b1d9928d`; Blender `4.5.18 LTS`; GPU `NVIDIA GeForce RTX 3070`; `gflow`, `gltfpack`, `gltf-transform` all on PATH; Pillow `10.4.0`; numpy `1.26.4`
- Renderer verified in both `project.godot` files: `config/features=PackedStringArray("4.8", "GL Compatibility")`, `1280x720`, `canvas_items`/`expand`

## 2. Verdict Summary

**Binary Verdict: `PASS_WITH_FIXES`**

The art direction is genuinely grounded, warm, non-cliché, non-void, and buildable on Godot 4.8 `gl_compatibility`; the forensic diagnosis of v8 is factually accurate against retained captures and `audit_report.json`. However, Stage 2 cannot start batch scene/shader generation until the 8 concrete fixes in Section 7 are applied. Under the strict rubric PASS/FAIL binary, the current submission is **FAIL** on S1B-01, S1B-02, S1B-03, A-03 (scene denominator), and A-04 (defined luminance/contrast gates) because unresolved contradictions and unclassified assets remain. The visual direction itself is approved.

Rubric gate snapshot:

| Gate | Result | Evidence |
| --- | --- | --- |
| A-01 Real Contemporary Chinese Warmth | **PASS** | Specific lived-in details from ≥3 categories per scene; explicit ban on lanterns/qipao/scrolls/cyber-neon; 2-second recognition test stated. |
| A-02 Layered Atmosphere & Lighting | **PASS** | Motivated practical lights + time-of-day phases in all 4 night/dusk and 4 day/home scenes; fg/mid/bg separation specified. |
| A-03 Complete Scene & Asset Coverage | **FAIL** | Scene denominator conflicts across master/art docs (Section 5); 7 unclassified asset groups/paths (Section 3). |
| A-04 Live GPU Verification & Readability | **FAIL (contract level)** | Luminance/contrast thresholds contradict master/QA/rubric and are not computable without a single metric definition (Section 4). No live v9 captures yet (expected at Stage 1B, must be recorded on first slice). |
| A-05 Anti-Pastiche | **PASS on direction** | Grounded material life, no stock Chinese symbols, no word-tile core, 5-act progression distinct; A-05 scorecard still required per scene at Stage 2. |
| IR-02 generic chicken soup / IR-08 dark void / IR-09 word-tile core | **PASS at doc level** | Explicit bans present; v8 defects verified as fixed in direction (not yet in built scenes). |
| S1B-01/02/03 | **FAIL** | Denominators and asset classification not yet single-source or complete. |

## 3. Concrete Asset KEEP/RETIRE Verification (actual disk)

All paths checked under `/home/dianrobot/pkson/assets/` and `/home/dianrobot/pkson/unruly_words/assets/`.

### 3.1 Verified accurate

| Claim in `00_...md` | Disk reality | Result |
| --- | --- | --- |
| 532 real-voice WAVs, `assets/audio/voices/{01_child..07_cantonese}` | Exactly **532** WAVs: child 7, teen 96, young_adult 226, adult 90, middle_aged 79, elderly 9, cantonese 25; `file` confirms RIFF PCM 16-bit mono 24000 Hz; `manifest.json` `total_voices: 532` | **PASS** |
| `assets/textures/route1/portrait.jpg` + `journal_{spread,left,right}.jpg` | All 4 exist; `portrait.jpg` visually inspected — warm watercolor/painterly Chinese woman, knit sweater, rainy window, desk lamp; is a valid Style Anchor | **PASS** |
| `polaroid_0{1..4}`, `paper_cotton_tile.png`, `journal_endpaper_art.png`, `note_doodle_{noodles,plant,soup,umbrella}_alpha.png`, `postmark_stamp_alpha.png`, `wax_seal_emblem{_alpha,_height}.png` | All exist in `unruly_words/assets/textures/editorial_2d/`; `polaroid_01_noodles.png` visually inspected — warm watercolor noodles/broth with steam, valid material anchor | **PASS** |
| `unruly_words/assets/fonts/PaperDesk.ttf` + `OFL.txt` | Both exist | **PASS** |
| `unruly_words/assets/audio/music/L0..L3.ogg` | `L0_breath.ogg`, `L1_felt_piano.ogg`, `L2_warm_cello.ogg`, `L3_morning_strings.ogg` exist | **PASS** |
| `unruly_words/assets/audio/ambient/{rain_night,room_warm,morning_breeze,overcast,dusk}_loop.ogg` | All 5 exist (+ 3 SFX) | **PASS** |
| `unruly_words/assets/audio/sfx_ogg/` life Foley (~26) | 40 OGGs total; 12 match retired patterns; remaining 28 are life Foley (soup, pour, rain, fog-wipe, page-turn, chopsticks, phone, microwave, key jingle, fridge magnet, paper, etc.) | **PASS (~28 not ~26; acceptable "约")** |
| `unruly_words/assets/models/{noodle_bowl,mug_warm,potted_plant,paper_note,phone_facedown,strawberry_box,book_stack,cardboard_box}.glb` | All 8 exist | **PASS** |
| RETIRE `models/{desk,type_block,sentence_rail,cursor_red,enter_key,printer,stamp}.glb` | All 7 exist | **PASS** |
| RETIRE `models/{ornate_mirror,mini_fridge,window_frame,keepsake_shelf,lamp,alarm_clock,cat_figurine,takeout_bag}.glb` | All 8 exist | **PASS** |
| RETIRE `assets/models/{ornate_mirror_01,desk_lamp_arm_01,alarm_clock_01,wooden_table_02,decorative_book_set_01}` | All 5 exist | **PASS** |
| RETIRE `textures/{wood_table_001,brown_leather}` + KEEP `{beige_wall_001,rough_linen}` | All 4 material dirs exist under `assets/textures/` | **PASS** |
| RETIRE `external/polyhaven/dark_wood_diff_1k.jpg`, `external/ui_selected/*.png` | Both exist under `unruly_words/assets/external/` (note path prefix ambiguity) | **PASS (qualify path)** |
| RETIRE `hdris/dikhololo_night_1k.hdr` | Exists at `assets/hdris/dikhololo_night_1k.hdr` and `unruly_words/assets/hdris/` | **PASS** |
| RETIRE `sfx/{boing,crack,key_slam,screech,slam_confetti,thud,unlock}.wav`, retired `sfx_ogg/foley_*` patterns, `curated_voices/rain_forecast.ogg` | All listed files exist | **PASS** |
| 5 shaders `warm_steam`, `rain_window`, `light_shaft`, `mirror_fog`, `film_vignette_grain` in `unruly_words/shaders/` | All 5 exist; `film_vignette_grain.gdshader` default `vignette_strength = 0.22`, tint `vec4(0.07, 0.04, 0.03, 1.0)` matches the audit claim | **PASS on existence** (see 3.2 on reusability) |
| `tools/{img2pbr.py,blender_normalize_glb.py,optimize_glb.sh,fetch_polyhaven.py}` + Godot/Blender/gflow/gltfpack/gltf-transform | All 4 scripts exist; all 5 binaries resolve and report expected versions | **PASS** |
| v8 forensic claims (F1–F7) | Direct visual inspection of `live_03_lvl01_board.png`, `06_phase_morning.png`, `title_hero_art.png`, `art_bible_moodboard_5acts.png` and `audit_report.json` confirms: 02_phase_night `lum_mean=0.0491`, `dark=72.7%`, `p50=0.0023`; 06_morning `oversat=28.1%`; 03–06 oversat 6.6→20.1→25.9→28.1%; white word blocks, red cursor, dark red wood, banker's lamp, wood blocks/pink keycap, generic 5-act moodboard all as described | **PASS** |

### 3.2 Discrepancies and unclassified assets (must fix for S1B-03)

1. **HDRI KEEP paths are wrong for 2 of 3.** `00_...md:57` names `assets/hdris/belfast_sunset_1k.hdr` and `kloofendal_misty_morning_1k.hdr`; actual files are `belfast_sunset_puresky_1k.hdr` and `kloofendal_misty_morning_puresky_1k.hdr` (only `cayley_interior_1k.hdr` matches).
2. **Unclassified model `soul_journal.glb`.** `unruly_words/assets/models/` contains **24** `.glb` files; KEEP 8 + RETIRE 15 = 23. `soul_journal.glb` (+ its 3 generated textures) has no KEEP/RETIRE disposition.
3. **Unclassified root models:** `assets/models/cardboard_box_01`, `potted_plant_02`, `tea_set_01` (gltf + textures) are not listed in either KEEP or RETIRE.
4. **Unclassified SFX:** `unruly_words/assets/sfx/{click,page_flip,printer,scratch}.wav` are neither kept nor retired.
5. **Unclassified shader:** `unruly_words/shaders/wax_seal_imprint.gdshader` (`shader_type spatial`) is not in KEEP/RETIRE.
6. **Duplicate/unmentioned asset trees:** `unruly_words/assets/textures/pbr/{beige_wall_001,brown_leather,rough_linen,wood_table_001}` duplicates the root `assets/textures` materials; `unruly_words/assets/textures/editorial_2d/_raw/` contains 30 duplicate source files; root `assets/audio/ambient/` has 3 loops + 3 SFX not enumerated in the KEEP row. The inventory claims full-repo coverage; these holes violate S1B-03 "every item claimed as delivered exists and validates; future items are marked as future."
7. **Shader reusability misstatement.** `00_...md:55` presents all 5 shaders as "保留并调参升级" (keep and retune). Actual types: `warm_steam`, `rain_window`, `light_shaft`, `mirror_fog` are `shader_type spatial` and use `NORMAL`/`VIEW` (3D); only `film_vignette_grain` is `canvas_item`. They cannot be dropped onto the 2.5D CanvasItem stage without rewriting. `03_...md:131–143,213–215` correctly says rewrite/port, so the two docs need an explicit "00 is algorithm-only, doc 03 is normative" correction.

## 4. Palette / Luminance Contradictions (measured)

Metric baseline used by the repository's own auditor (`unruly_words/tools/audit_screenshots_wcag.py:173–199`): linearized WCAG relative luminance `L = 0.2126 R_lin + 0.7152 G_lin + 0.0722 B_lin`; `dark_px = L < 0.005`; `oversat_px = (HSV S > 0.85 & maxc >= 0.25)`.

| # | Contradiction | Exact evidence / measured value | Required fix |
| --- | --- | --- | --- |
| C1 | Night scene shadow swatches violate the art bible's own dark floor `RGB >= (32,42,54)` (`00_...md:102`) | `01_...md:47` `#101E2E`=(16,30,46); `:111` `#17232B`=(23,35,43); `:175` `#15242D`=(21,36,45) — all below floor on every channel (L = 0.0124 / 0.0156 / 0.0161). `:239` `#23383B`=(35,56,59) passes (L=0.0350). Even doc 00's own Slate `#263445` only barely passes (38,52,69; L=0.0330). | Replace the 3 shadow hexes with ≥(32,42,54) values such as `#23333D` / `#22323C` (L≈0.030) and state that the floor applies to *every* painted shadow swatch, not just the frame mean. |
| C2 | `lum_mean` targets are mutually contradictory and mathematically fail with the stated 60/30/10 night ratio | Master `00_MASTER_REBOOT_CHARTER.md:26`: `lum_mean ∈ [0.22, 0.65]`. Art `00_...md:154–160`: Stage 0 target `0.20–0.30` (below master floor), and `:303`: any frame `lum_mean < 0.16` FAIL. QA spec `00_AUTOMATED_QA_HARNESS_SPEC.md:294`: hard fail `< 0.012`, concern `< 0.025`. Rubric IR-08: hard fail `< 0.008`. Using doc 01's stated 60% cool (`#263445`, L=0.033) + 30% mid (`#858878`, L=0.2395) + 10% warm (`#F2BE72`, L=0.5692) gives **L≈0.145** — below art's own 0.16 hard fail and master's 0.22 floor. Even with S1's own darkest shadow `#101E2E` it is 0.136. Reaching 0.22 at 60% `#263445` requires the other 40% to average L≈0.501 (near-white), which destroys a rainy-night read. | Pick **one** authoritative table. Minimum: align Stage 0 with master ≥0.22 (or explicitly lower the night floor in master with a documented rationale), replace 60/30/10 with a phase-specific area ratio that is checked on generated plates (e.g. cool ≤45%, mid 40–45%, warm 10–15%), and update QA G4.2 hard-fail thresholds to match the chosen art limits. |
| C3 | Saturation gate contradiction | Doc 01 `:11` uses 60% `#101E2E` with S=0.65, V=0.18; area math 0.6×0.65 + 0.3×0.12 (`#858878`) + 0.1×0.55 (`#F2BE72`) gives `lit_sat_mean ≈ 0.479` > doc 00 Stage 0 cap `0.45` (`00_...md:154–160`). Doc 02 reds `#B8422F` (S=0.74), `#B23E32` (S=0.72), `#C13B2E` (S=0.76), and deep amber `#C97A2D` (S=0.78) are below the QA `S>0.85` oversat threshold but above "high-saturation red only tiny accent, Persimmon ≤6%". | Define the exact saturation metric and per-scene caps in one table. Cap high-sat reds (S>0.70) at ≤6% of frame area and never as large contiguous surfaces (thermos, stool, bags must be muted or area-limited). |
| C4 | Subtitle line/length contradiction | Art `00_...md:225`: `<=26 汉字、最多 2 行`; `:303`: "单拍屏幕文字不超过 2 行". Master `00_MASTER_REBOOT_CHARTER.md:33`: 1 line, ≤22 (hard 28). Rubric IR-03: **one rendered line**, ≤24 CJK at 100%, ≤16 at 125%+, ≥1.0 s, ≤9 CJK/s. | Art bible must adopt IR-03: **one line, ≤22 target / 24 hard at 100%, ≤16 at 125%**, no 2-line allowance. Remove the "最多 2 行" wording from doc 00. |
| C5 | Text contrast contradiction + adaptive scrim under-specified | Art `00_...md:236` sets WCAG AA ≥4.5:1 for *all* text; rubric A-04 requires body/dialogue ≥7.0:1, UI ≥4.5:1, large ≥3.0:1. Art `:244` lets alpha drop to 0.62 in dark scenes; against a bright Stage-4 highlight (L≈0.85–0.90) `#F8F3E8` over `rgba(24,30,38,0.62)` computes to ≈4.7–5.2:1 — below the 7.0:1 dialogue floor. At scene-mean L=0.65 it is 7.11:1 (just barely). | Set body/dialogue ≥7.0:1 worst-case pixel (not mean), UI ≥4.5:1; require local scrim or fixed minimum alpha ≥0.80 on bright plates; specify sRGB vs linear alpha blending and measure inside actual text boxes (QA G4.5). |
| C6 | Performance/VRAM/layer budgets contradict between art docs | Doc 00 `:265–271`: 4 layers, ≤24 MB VRAM, draw calls ≤25, particles ≤120, 1920×1080 / 2200×1080. Doc 03 `:228–245`: 4–8 layers (Android 3–6), ≤80 MiB Android scene texture / ≤160 MiB desktop, draw calls ≤80/≤50 Android, particles ≤96/≤48, 1920×1080 runtime with 2112×1188 for drift. | Make doc 03 Section 7 the single budget table and amend doc 00 §8.2 to reference it. No dual numbers in staged docs. |
| C7 | Scene/layer bleed sizes conflict | Doc 00 `:265` 2200×1080 (horizontal only) and max 2048×1152; doc 03 `:62,154` 3% bleed and 2112×1188 at 10% drift. | One rule: design space 1280×720; opaque runtime 1920×1080; every moving/parallax alpha plate 2112×1188 (5% bleed per edge = 64 logical px horizontal / 36 logical px vertical, covering max 8 px foreground drift), master 2560×1440. |

## 5. Scene Denominator Contradiction (blocking S1B-01/02, A-03)

The same "5 spaces" are defined four different ways:

- `00_MASTER_REBOOT_CHARTER.md:25`: ① bus + 24h convenience store; ② old residential stairwell + rental desk rain window; ③ **power-outage night balcony + downstairs Aunt Zhen porridge stall awning**; ④ morning market / old-home kitchen; ⑤ bright morning open-window desk.
- `art/00...md:13,206–210`: ① rain balcony; ② bus stop/metro exit; ③ convenience store window; 04 old kitchen; 05 warm dining table.
- `art/01...md`: 4 scenes — stairwell+rental window; convenience store; last bus interior; **hospital corridor + vending machine**.
- `art/02...md`: 4 scenes — afternoon sunny balcony; old-home kitchen+breakfast table; community market + sycamore bench; bright morning desk.
- `art/03...md:275`: vertical slice is **"23:47 rainy desk"** (matches master ②, absent from doc 00's 5-space list and doc 01's 4-scene list).

The master's space ③ (power-outage balcony + porridge stall) is missing from all scene docs; doc 01's hospital corridor and doc 02's afternoon balcony are not in the master's list. No canonical scene ID table exists, so Stage 2 cannot know the denominator.

Required canonical lock (proposed for chief sign-off; do not generate until written into one manifest):

| scene_id | Content | Source | Phases |
| --- | --- | --- | --- |
| `env_stairwell_rain` | Old residential stairwell + rental window | doc 01 §1 / master ② | Night rain |
| `env_rental_desk_rain` | 23:47 rental desk rain window (**vertical slice**) | doc 03 / master ② | Stage 0–4 (5 phases) |
| `env_convstore_night` | 24h convenience store hot-food window | doc 01 §2 / master ① | Night rain; overcast dusk |
| `env_bus_night` | Last bus window seat | doc 01 §3 / master ① | Night rain |
| `env_balcony_rain` | Old balcony | doc 02 §1 (afternoon) + master ③ | Afternoon sun; power-outage night |
| `env_porridge_stall_night` | Aunt Zhen porridge stall awning (only if master ③ is retained) | master ③ | Night rain |
| `env_kitchen_morning` | Old kitchen + breakfast table (absorbs doc 00's kitchen/dining split) | doc 02 §2 / master ④ | Overcast morning; dusk |
| `env_market_morning` | Community market + sycamore bench | doc 02 §3 / master ④ | Morning |
| `env_desk_morning` | Bright morning open-window desk | doc 02 §4 / master ⑤ | Morning |
| `env_hospital_vending` | Hospital corridor + vending machine (optional; not in master) | doc 01 §4 | Night |

Chief decision needed: keep or cut `env_hospital_vending` and `env_porridge_stall_night`; merge or split `env_balcony_rain` phases. The denominator must be frozen in `scene_manifest_v9.json` before Stage 2.

## 6. Chinese-Realism Direction Review (A-01/A-05 substance)

Strengths confirmed:

- Every scene is anchored in concrete lived-in Chinese detail, not symbol pastiche: 铝合金推拉窗/防盗网, 灰绿墙裙, 声控白炽灯, 电表箱, 蓝色塑料拖把桶, 桶装面+水煮蛋, 关东煮+蒸笼+红塑料方凳, 公交硬塑座椅/黄吊环/折叠伞+保温杯, 医院防撞护板+贩卖机+玉米汤, 水磨石阳台+晾衣杆, 老厨房煤气灶+花边保温瓶+挂历, 梧桐树+早点摊+扫码立牌, 2026 笔记本/倒扣手机.
- Explicit anti-cliché bans: 红灯笼、旗袍、书法卷轴、赛博霓虹、明代品牌、欧美雕花镜、Playmobil 塑料感、纯黑虚空、整屏橙色滤镜、无来源轮廓光.
- Warmth comes from practical light + material life, not beige filters or dark-blue sorrow; skin/ceramic/steam/paper texture anchored on verified `portrait.jpg` and `polaroid_01_noodles.png`.
- v8 defects are accurately diagnosed and targeted: dark 72.7% void, 28.1% red oversat, white word blocks, red cursor, European mirror, plastic fridge, stacked HUD, 5 identical moods — all verified from artifacts.

Risk to monitor at Stage 2:

- Doc 01's `#101E2E`-class shadows and doc 02's saturated reds can recreate a "moody dark" or "red-accent overload" look if generated without the corrected palette/metric lock.
- Doc 03's "rainy desk" vertical slice is close to the retired v8 desk composition. If not re-architected (no word blocks, no dark red walnut, no white chips, no banker's lamp/European mirror, real Chinese 2026 desk items, layered practical light), it risks looking like a polished version of the rejected v8 stage. Add a hard rejection test on the desk slice.

## 7. Mandatory Fixes Before Stage 2 Generation

1. **Freeze the scene denominator** (Section 5) into one manifest with scene IDs, phases, and variants; delete/merge conflicting lists in art docs and charter. Cite master or amend master in one place.
2. **Fix night shadow hexes** in `01_...md:47,111,175` to satisfy `RGB >= (32,42,54)` and re-verify against `lit_sat_mean` caps (C1/C3).
3. **Publish one luminance/metric table**: linearized WCAG L definition; `dark_px = L<0.005` (plus rubric central-region L<0.04 check); per-stage `lum_mean`/`dark_px`/`oversat_px`/`lit_sat_mean`; reconcile master ≥0.22, art Stage-0, QA G4.2, and rubric IR-08; correct the 60/30/10 night ratio math (C2/C3/C6).
4. **Align subtitles and contrast** to rubric: single line ≤22/24 CJK (≤16 at 125%), body contrast ≥7.0:1 worst-case, UI ≥4.5:1, no adaptive alpha below worst-case compliance (C4/C5).
5. **Correct asset audit classifications**: fix 2 HDRI paths; classify `soul_journal.glb`, 3 root model dirs, 4 SFX wavs, `wax_seal_imprint.gdshader`; mark duplicate `textures/pbr` and `_raw` trees; state KEEP/RETIRE for every item (Section 3.2).
6. **Mark 4 spatial shaders as algorithm-only** in `00_...md:55`, deferring to doc 03's CanvasItem rewrites; set one canonical performance budget (doc 03 §7) and one resolution/bleed rule (C6/C7).
7. **Resolve the rainy-desk slice risk**: explicitly list what is removed from v8 (word blocks, red walnut table, banker's lamp, European mirror, white chips, red cursor) and the replacement anchors (Chinese aluminum window, 2026 items, warm practical light, soft midtone shadows).
8. **Commit the docs** so Stage 1B evidence is bound to a clean commit SHA; current dirty/untracked state cannot support a PASS.

## 8. Exact Stage 2 Scene Image & Shader Generation Requirements

These are the concrete build contract for Stage 2. If a plate or shader violates any line below, reject it and regenerate/paint over; do not average, filter, or weaken the gate.

### 8.1 Image production (hard requirements)

1. **Frame/export sizes (single rule):**
   - Design space: `1280×720` (all manifest coordinates in this space).
   - Master art: `2560×1440` sRGB.
   - Opaque static runtime plate (sky/room): `1920×1080` RGB PNG.
   - Every moving/parallax alpha plate: `2112×1188` straight-alpha RGBA PNG, 5% bleed per edge (64 logical px horizontal / 36 vertical), registered with origin `(-64,-36)` in 1280×720 design space. This covers max 8 px foreground drift with no exposed edges.
   - Masks: R8 PNG (linear/non-color), `960×540` or `512×288` for condensation wipe; hero normal maps optional, OpenGL Y+.
2. **Alpha & edges:** straight alpha (never premultiplied); decontaminated edges; inspect cutouts against both `#D8CFC2` warm plaster and `#263445` slate; no white/dark halos; no erasing steam/glass/foliage into opaque cutouts.
3. **Separation:** 3–6 depth groups typical, hard max 8 desktop / 6 Android; opaque far/room backing always present. Every interactive/animated prop is a separate sprite with: painted-out underlay on the room plate (extend 16–24 runtime px around silhouette), no baked contact shadow left behind, separate soft contact shadow that moves with it, state variants at identical canvas anchor/size/pivot, hit polygon inside authored silhouette.
4. **Composition/depth:** one primary warm/cool relationship, one narrative object, one quiet text/gesture area; readable fg/mid/bg; no flat or untextured geometry >25% of central 80% viewport except authored paper/sky/modal; no empty dark stage; no 6 equally strong parallax layers.
5. **Chinese-realism content (A-01):** every hero scene must list ≥3 concrete life markers from ≥3 of the four categories (material/furniture/climate; food/household/wear; time/weather/light; region/class/generation cue). Blind read test: reviewer must name time, room function, occupant activity, and emotional pressure with no dialogue. No lanterns, dragons, calligraphy scrolls, qipao, Ming-brand props, cyber/purple neon, stock beige AI room, floating gold particles, or stock Chinese stickers.
6. **Lighting (A-02):** every scene names ≥2 motivated light contributors with direction + Kelvin + relative intensity; painted shadows agree with light direction; at least one practical warm source; visible warm/cool relational beat; five phases distinct at 25% thumbnail; warmth and median luminance (`lum_p50`) rise monotonically Stage 0→4; no light tied to player performance/morality. Exact phase palettes come from one locked table (after Fix 2/3).
7. **Texture/material:** no plastic sheen; wood/ceramic/fabric/metal/plastic/paper have distinct roughness/specular; painterly soft edges for distance, crisp edges for interaction contours; no uniform airbrush softness or outline strokes; no PBR photo texture as main wall/table.
8. **Text:** zero baked text, zero UI, zero malformed pseudo-Chinese in generated art; all Chinese rendered at runtime after compositing (PaperDesk.ttf for titles/letters; chosen humanist sans for subtitles/UI). Background signage abstracted.
9. **Palette per plate:** each delivered plate/state records its own measured `lum_mean`, `dark_px (L<0.005)`, `oversat_px (S>0.85 & V≥0.25)`, `lit_sat_mean`, texture memory, and palette check against manifest swatches. Reject any plate exceeding the locked stage caps; reject any pure `#000000` / `#FFFFFF` fill; enforce shadow floor `RGB >= (32,42,54)` & L ≥ 0.02 on every shadow swatch.
10. **Human art-direction gate (A-05):** primary + adversarial score 1–5 on contemporary specificity, material warmth without beige sameness, layered light/atmosphere, composition/depth, tactile/narrative coherence; mean ≥4.0, no dimension <3; zero word-tile lookalike core, zero IR-02/IR-08/IR-09. Failed plate is regenerated/painted over, not accepted.
11. **Rainy-desk slice anti-regression:** explicitly exclude word blocks, sentence rails, red cursor, white chips, dark red walnut desk, banker's lamp, European mirror, pipe-white curtain, plastic mini-fridge, and stacked word-board UI; use aluminum sliding window, Chinese household 2026 objects, warm practical lamp + rain cool light, midtone shadows, separated interactive props.

### 8.2 Shader and rendering contract (Godot 4.8 `gl_compatibility`)

1. **Do not reuse the 4 spatial shaders as-is.** `warm_steam`, `rain_window`, `light_shaft`, `mirror_fog` are `shader_type spatial` with `NORMAL`/`VIEW`; Stage 2 must implement the CanvasItem 2D set below. `film_vignette_grain.gdshader` is the only existing `canvas_item` shader.
2. **Exact shader set and caps:**
   - `film_vignette_grain_2d`: full-frame ColorRect; vignette strength `<= 0.08` (never >0.16), grain amplitude `<= 0.012`, 24 fps stepped hash, zero neighbor/screen samples, warm gray-brown tint (not dark brown), above art, below UI (`mouse_filter = IGNORE`).
   - `rain_glass_2d`: local glass rect only; one `hint_screen_texture` sample at LOD 1–2 + 1–2 drop samples; distortion 2–4 px at 720p; fade outside glass; no multi-tap Gaussian blur.
   - `condensation_2d`: R8 `512×288` wipe mask; 24–32 px soft brush at 720p; sample background behind cleared areas; re-fog only while gameplay drives it; combine with rain so there is one glass consumer.
   - `warm_steam_2d`: ≤2 active sprites/scene, each ≤`160×256` logical px; 2–3 noise octaves desktop / 2 Android; two scrolling noise fields; soft UV envelope; no `NORMAL`/`VIEW`.
   - `light_shaft_2d`: authored beam mask; 3–5% slow modulation; clamped alpha; max one beam; switch off when it adds no readable form; no Fresnel.
   - `prop_response_2d`: local rim/warmth from authored mask; only hovered/pressed prop; never pulse all objects.
   - `paper_fiber_2d`: reuse `paper_cotton_tile.png` static multiply; ink above; no screen read.
   - `cloth_breath_2d`: vertex deformation on small mesh (`8×12` max); fixed attachment points; disable in reduced motion.
3. **Screen-read discipline:** exactly one `BackBufferCopy` (`copy_mode = RECT`) tightly covering the glass, placed **before** the glass node; no other node reads screen texture; no full-screen blur, chromatic aberration, DOF, CRT, bloom imitation, or animated grain over text; no compute, 2D HDR, SDFGI, FogVolume, or screen-space GI.
4. **Parallax/motion:** 1280×720 defaults far 0–1 px, architecture 1–2 px, hero 2–4 px, foreground 4–8 px; exponential smoothing `lerp(value, target, 1 - exp(-8.0 * delta))`; freeze parallax during drag/close inspection; reduced-motion sets parallax/idle deformation to 0, stops grain time variation, preserves local state transitions; no shared sinusoidal motion.
5. **Budgets (doc 03 §7 is authoritative):** desktop 60 fps @1920×1080, ≤80 scene draw calls (≤120 with UI), ≤96 particles, ≤8 full-frame textures, ≤16 cropped props, ≤160 MiB texture allocation; Android 60 fps at 1280×720-class (+30 fps tier), ≤50 scene draw calls (≤80 UI), ≤48 particles, ≤5 full-frame textures, ≤10 cropped props, ≤80 MiB scene texture allocation, ≤180 MiB working-set growth; 0 runtime SubViewports for normal scene; ≤1 grain/vignette full-frame pass.
6. **Scene contract:** `SceneCinema → DioramaRig → ArtRoot (FarPlate, RoomPlate, Architecture, HeroObjects, MidOccluders, LocalAtmosphere, Foreground, InteractionFx) → LightRig → GlassAndWeather → CinemaGrade (layer 10) → DiegeticPaper (layer 20) → CinemaUI (layer 30)`; `DioramaRig` owns visual transforms + hit polygons share the same transforms; `SceneLook` owns time-of-day look only; interaction scripts own state; `scene_layers.json` owns all coordinates, pivots, hit polygons, state variants, sockets, and masks; no second coordinate set in scene code.
7. **Verification evidence:** shader compile check with zero warnings under `gl_compatibility`; live RTX 3070 capture at 1280×720 and 1920×1080 for every declared scene/phase (no headless/editor/software render); pointer-extreme parallax captures; reduced-motion capture; one named Android handset capture before calling the look shippable; retained full logs, command, commit/build SHA, renderer/GPU strings, and SHA-256 per capture.

### 8.3 Frame / UX rejection checklist (zero ugly slips)

Reject a frame/state if any one is true:

- mean luminance < locked stage floor (master ≥0.22 unless amended), `dark_px > 15%`, `oversat_px > 3%`, or stage `lit_sat_mean` exceeded;
- more than 30% of central 80% is contiguous near-black (L<0.04) without texture/depth/focal object; any flat monochrome / pure black / pure white / transparent frame;
- no readable focal subject, no fg/mid/bg separation, or a dark empty room;
- >25% of central viewport is flat untextured geometry (except authored paper/sky/shadow/modal);
- any baked Chinese text, malformed pseudo-Chinese, placeholder/TODO/dummy asset, or Kenney-style button;
- any word-bank/tile-grid core, white character chip, or red cursor;
- subtitle >1 line, >22/24 CJK (≤16 at 125%), <1.0 s, reading rate >9 CJK/s, duplicate within 10 s, overflow/clipping, or box-accurate contrast <7.0:1 body / <4.5:1 UI;
- HUD occlusion >12% (art target) / >26% (QA hard) on cinematic beats, >42% modal, or any control clipped/overlapping;
- parallax exposes holes, props float like cardboard, baked shadow remains, hit areas diverge from visuals, or reduced-motion still moves;
- identical capture hash reused for distinct states; re-used v8 asset/screenshot presented as new; editor-only or software-rendered (llvmpipe/lavapipe/swiftshader) capture passed as live GPU;
- scene or asset missing from `scene_manifest_v9.json` / `scene_layers.json`, or any unclassified asset from Section 3.2 still in the runtime dependency graph.

## 9. Declaration

- Evidence inspected directly: YES (all 4 art docs, rubric, master charter, QA harness spec, actual asset trees, shader sources, v8 audit JSON, style anchors and v8 captures via direct image inspection).
- Commands reproduced/inspected: YES (`find`/`ls`/`wc` counts, `file`, shader headers, `project.godot`, tool `--version`, Python palette/luminance calculations using the repo auditor's formulas).
- Commit/build/capture hashes matched: NO — working tree is dirty and `docs/reboot_v9/` is untracked; commit-bound proof is not yet possible.
- No uninspected PASS claims: YES — all pass claims are limited to what was inspected; Stage 2 visual PASS is not claimed.

## 10. Final Verdict

Direction passes; production contract does not lock until fixes 1–8 in Section 7 are applied. Stage 2 may begin only on a clean commit after the scene denominator, palette/luminance metric, subtitle/contrast rules, and asset classifications are reconciled. No batch scene/shader generation on the current contradictory docs.

Audit file: `/home/dianrobot/pkson/docs/reboot_v9/supervision/audit_s1_art.md`

**Binary Verdict: `PASS_WITH_FIXES`**
