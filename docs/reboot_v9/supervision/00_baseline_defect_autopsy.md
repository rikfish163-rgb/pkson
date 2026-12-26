# Reboot v9 Baseline Defect Autopsy

**Verdict:** `BLOCKED` — the v8 baseline is not a weak first draft of the intended experience; it is a different product wearing a warm palette. It fails the reboot's own instant-reject rules `IR-02`, `IR-03`, `IR-04`, `IR-05`, `IR-08`, and `IR-09` (`docs/reboot_v9/supervision/01_anti_slacking_audit_rubric.md:122-224`).

**Evidence read directly:** the 11 UI scripts under `unruly_words/scripts/ui/`, all 8 JSON data files, `unruly_words/scripts/audio/audio_director.gd`, `build/v8_gallery/audit_report.json`, all 10 live captures in `build/v8_live_playtest/`, and the 532-recording manifest in `assets/audio/voices/manifest.json`.

---

## 1. Title & Identity Failure

The baseline identifies itself as a mischievous word game, not as a game about love surviving in ordinary care.

- The shipped title is hard-coded as `字不听话` and the subtitle as `有些话，要划掉几个字才说得出口。` (`unruly_words/scripts/ui/title_and_slots_ui.gd:69-70`, rendered at `:744-756`).
- The menu immediately reinforces the toy framing with `三笔短笺` and `六关旧稿` (`unruly_words/scripts/ui/title_and_slots_ui.gd:798-805`), while chapter headers teach the thesis directly: `第一幕 · 自己爱自己`, `第二幕 · 有人爱自己`, `第三幕 · 自己爱别人`, `终章 · 落笔成我` (`unruly_words/scripts/ui/title_and_slots_ui.gd:74-78`).
- This is not a neutral naming choice. The approved reboot vision permanently deletes `《字不听话》`, its “文字叛逆、字在闹、字会说话” direction, and didactic/classroom framing (`docs/reboot_v9/product/01_title_and_vision.md:101-116`). The final recommended title is `给明天留一份` (`docs/reboot_v9/product/01_title_and_vision.md:175-179`).
- The intended first response is “我好像也有过这样的晚上,” produced by concrete evidence—23:47, a sixth draft, an unfinished meal, rain, paper, and a human voice (`docs/reboot_v9/product/01_title_and_vision.md:56-72`). The baseline title instead asks the player to think about unruly characters. It advertises a mechanic before it earns recognition.

**Root cause:** the title, menu, chapter labels, and central interaction all describe the same unapproved product—a game whose subject is manipulating words. Renaming alone cannot fix that; the entire identity contract is coupled to word-tile gameplay.

## 2. Toy-Like Gameplay Failure

The emotional decision is still implemented as a wooden-block puzzle with obstacles and answer keys.

- Every text token is constructed as a physical tile stack: `TilePlinth`, `TileBase`, walnut mesh, `FacePlate`, and `Label3D` (`unruly_words/scripts/mechanics/word_board.gd:2003-2037`). Tokens are laid out as rows/columns with widths and depths (`:386-485`).
- The board adds puzzle hardware around those tiles: bolts, regenerating rails, elastic seams, magnetic links, peel tabs, origami folds, and imprint frames (`unruly_words/scripts/mechanics/word_board.gd:2039-2092`).
- The data confirms a full puzzle curriculum: 18 scenes, 70 initial tokens, 25 obstacle-bearing tokens, 6 verbs (`VERB_STRIKE`, `VERB_REORDER`, `VERB_WEDGE`, `VERB_MARQUEE`, `VERB_CORRAL`, `VERB_IMPRINT`), and 8 obstacle types (`unruly_words/data/levels.json:110-164`, `:306-312`, `:400-512`; counts computed across the file).
- More damningly, the 18 scenes contain 54 enumerated solutions and 31 insert chips. Each scene normally lists `FULL_STRIKE`, `HALF_STRIKE`, and `FULL_KEEP` with an exact `expected_text` (`unruly_words/data/phrases_algebra.json:53-133`). `_evaluate_current_draft()` normalizes the player's text and matches it against those solutions (`unruly_words/scripts/mechanics/word_board.gd:1458-1478`); a configured scene is only commit-valid when `matched` is true (`:602-613`).
- The live capture `build/v8_live_playtest/live_03_lvl01_board.png` shows three white rectangular word blocks on a dark red mat, a dotted rectangular work area, a floating red cursor, and control buttons. The sentence is subordinate to the puzzle apparatus. `live_04_lvl01_struck_insert.png` adds another rectangular chip and a larger selection/strike state.

**User harm:** a tired player who should be deciding whether to eat is instead decoding which rectangle can be struck, magnetized, wedged, corralled, or imprinted. The interface makes care feel like a level to solve. This directly violates `IR-09` (`01_anti_slacking_audit_rubric.md:215-226`) and the vision's explicit deletion of 字块、字牌、字格, collision, and “答对” paths (`01_title_and_vision.md:110-116`).

## 3. Massive Subtitle & Hint Redundancy

### Measured baseline

- `levels.json` contains **66 hint lines / 1,995 characters** across 22 nodes: exactly 3 hints per node, 22–39 characters each. They are not optional rare help; hint 0 is promoted to the always-visible narrative line on 18 of 22 nodes because `_resolve_life_context()` returns `hints[0]` (`unruly_words/scripts/core/app_root_v8.gd:1259-1288`). Pressing tier-1 help resolves the same `hints[0]` string again (`unruly_words/scripts/ui/hud_shell.gd:423-447`, `:1638-1645`).
- All 48 SFX cues and all 5 ambience cues carry captions (`unruly_words/data/audio_cues.json:1-839`; counted from the file). Subtitles are enabled by default (`unruly_words/scripts/domain/settings_domain.gd:13-14`), so routine foley becomes narrated UI. The caption system permits **2 simultaneously visible captions and 6 queued captions** (`unruly_words/scripts/ui/hud_shell.gd:79-80`, `:525-558`), already violating the one-active-caption rule.
- The top narrative block alone builds four labels: date/title, “life sentence,” live draft, and control cue (`unruly_words/scripts/ui/gameplay_stage_ui.gd:731-771`). The live draft is fed `built_text` from the board (`unruly_words/scripts/core/app_root_v8.gd:1296-1300`; `unruly_words/scripts/ui/gameplay_stage_ui.gd:1113-1155`), duplicating the sentence already shown as tiles.

### Exact `LVL_01` text load

The default state contains **22 visibly rendered text widgets/labels in the capture**, plus one code-created `LiveDraftWhisper`, for **23 text-bearing elements**:

| Surface | Count | Exact copy / duplication |
| --- | ---: | --- |
| Day badge | 2 lines | `第 1 天`; `夜雨 · 序幕 · 第六版，又退回来了` (`hud_shell.gd:380-392`) |
| Stage header | 1 | `23:47 · 序幕 · 深夜退稿 · 第六版，又退回来了` (`gameplay_stage_ui.gd:1092-1102`) |
| Persistent life sentence | 1 | `中间那截字块正微微上下浮动，桌角的凉面碗也还盖着。` — identical to `hints[0]` (`levels.json:27-30`; `app_root_v8.gd:1280-1284`) |
| Live draft whisper | 1 | Mirrors `先改完第七版，再吃饭。` from the tiles (`gameplay_stage_ui.gd:1113-1155`) |
| Control cue | 1 | `按住横划词块删去苛责 · 拖回可收回 · 点落笔收进手账` (`gameplay_stage_ui.gd:1158-1179`) |
| Top-right toolbar | 4 | `手账`, `提示`, `静音`, `设置` (`hud_shell.gd:795-820`) |
| Audio captions | 2 | Ambience plus foley, e.g. `窗外正下著細雨` and `筆尖在紙上輕劃` (`audio_cues.json:11`, `:716`; screenshot `live_03_lvl01_board.png`) |
| Bottom controls | 6 | `桌边细节`, `+热好面再`, `撤回`, `重置`, `先留着`, `落笔 · 回车` (`gameplay_stage_ui.gd:952-978`) |
| Quadrant bar | 4 | `书桌`, `窗边`, `餐角`, `书架` (`hud_shell.gd:21-26`) |
| Back link | 1 | `← 返回` (`gameplay_stage_ui.gd:981-983`) |

Additional layers stack without removing earlier ones: tier-1 hint adds two more labels and repeats hint 0; `SecondPenWhisper` adds three labels (`gameplay_stage_ui.gd:774-804`); `EvidencePaperSlip` adds two (`:822-855`); `FeedbackWhisper` adds one (`:807-819`). The code therefore permits **31 text-bearing elements** in one main-puzzle interaction state.

Exact duplication is systemic:

- **22/22 nodes:** the node title appears once in the HUD badge and again in the stage header.
- **18/22 nodes:** `hints[0]` is already on screen as narration, then repeats verbatim when the player presses tier-1 `提示`.
- **18/18 main puzzles:** the draft sentence exists as board tokens and again in `LiveDraftWhisper`.
- **Every SFX/ambience cue:** audio is duplicated as a text caption while action feedback, control cue, and buttons describe the same act again.
- **Quality failure inside the hints:** `INT_01` tells the player `点击任意一张生活便签，或者长按桌边的温水杯停一会儿` and `不用填任何表，挑一张顺眼的日常小事`, but its actual ritual is wiping the window or waiting (`unruly_words/data/levels.json:74-77`; `unruly_words/scripts/core/app_root_v8.gd:18`). This is stale copy from onboarding, not contextual help.

**User harm:** the player cannot experience quiet, a pause, or an unspoken action because the game continually narrates what is visible, what was just heard, what the controls do, what the scene means, and what the scene means again. This is a direct `IR-03`/`IR-04` failure and contradicts `01_title_and_vision.md:118-124`, `:159-173`.

## 4. Voice & Audio Neglect

- The repository contains a **532-clip real human corpus** across seven age/region groups and 100% open licenses (`assets/audio/voices/manifest.json:1-24`; 532 audio files verified under `assets/audio/voices/`).
- The playable game uses **one** of them: `curated_voices/rain_forecast.ogg`. The curated voice directory contains no other audio file; the game source references no `assets/audio/voices/` path at all.
- That single weather sentence is the only semantic real voice cue (`unruly_words/data/audio_cues.json:667-679`; `unruly_words/scripts/audio/audio_director.gd:48-53`) and is attached to only two nodes, `LVL_01` and `INT_01` (`unruly_words/data/levels.json:38-46`, `:85-91`). Utilization is **1/532 = 0.19%**.
- The second “voice” cue, `VOICE_NEIGHBOR_MURMUR`, is filtered synthetic noise, not speech (`unruly_words/docs/AUDIO_CONTRACT_V8.md:6-11`), and has no runtime call site. The remaining foley, ambience, and four music stems are Python/FFmpeg synthesis (`unruly_words/assets/external/SOURCES.md:22`).
- The settings copy openly reduces the human-voice feature to one weather sentence (`unruly_words/scripts/ui/settings_a11y_ui.gd:162`). Meanwhile the reboot contract requires real voices to carry relationship, age, region, memory, hesitation, and everyday care (`docs/reboot_v9/product/01_title_and_vision.md:159-165`; `docs/reboot_v9/product/04_voice_interaction_prd.md:5-29`).

**User harm:** the room has no family member, neighbor, past self, elder, child, or regional speaker—only one weather broadcast repeated twice over synthetic cues. The human relationship layer promised by the product is absent. This is `IR-05`.

## 5. Visual Coldness & Missing Chinese-Realism Details

- The automated audit is not a pass: **14 captures, 6 PASS, 8 WARN, 0 FAIL**, with gate status `WARN` (`build/v8_gallery/audit_report.json:10-14`). The audit checks pixels, not life.
- The title, window quadrant, and co-play captures each warn that **41–43% of high-frequency text patches fall below 3.0:1** (`audit_report.json:18-24`, `:443-449`, and `14_coplay_wax_seal.png` result). The night phase is **72.7% dark pixels** with mean luminance **0.0491** (`audit_report.json:79-98`). Lamp, overcast, dusk, morning, and desk phases all trigger saturation overexposure, ranging from **6.6% to 28.1%** of pixels (`audit_report.json:138-144`, `:233`, `:294`, `:355`, `:381-388`).
- The live board captures show why metrics miss the problem: a large maroon/red tabletop occupies most of the frame, the surrounding room falls into empty black, and small detached notes, a tiny bowl, and generic book/lamp shapes sit at the edges. The image is dark and saturated, not materially warm or inhabited.
- The main study desk is initially populated with only five generic props—lamp, Enter key, stamp, face-down phone, paper note (`unruly_words/scripts/world/room_quadrants.gd:197-220`). The room is built from box-mesh slabs, walls, and simple placed slots (`:163-195`). The 22-item catalog does contain strong Chinese-life nouns such as `糖蒜玻璃罐`, `保温袋`, `地铁次卡`, `复查单`, and `粗瓷面碗` (`unruly_words/data/props_catalog.json:511-917`), but most are peripheral, progression-bound, or data-only rather than shaping the default hero frame.
- The title screen is a rich watercolor still life with noodles, chopsticks, tea, paper, lamp, rain, and chips (`build/v8_live_playtest/live_01_title.png`; AI-generated 2D disclosure at `unruly_words/assets/external/SOURCES.md:24`). Entering gameplay replaces it with sparse, hard-edged 3D geometry. The strongest warm Chinese dining cue exists in the pre-rendered illustration, not in the playable room.

**User harm:** the player enters expecting a lived-in room and gets a dark puzzle stage. Warmth exists as a beige/red filter and isolated props, not as evidence someone eats, works, rests, and keeps things here. The vision requires concrete life markers, layered motivated light, and objects that carry time (`docs/reboot_v9/product/01_title_and_vision.md:152-157`; `01_anti_slacking_audit_rubric.md:364-389`).

## 6. Missing Emotional Branching & Profiling Depth

The baseline contains deep-looking data, but almost none of it is connected to the player's first choice.

- The repository declares 6 life packs, 8 conflict arcs, 6 endings, and a 64-cell silent route matrix (`unruly_words/data/life_packs.json`; `unruly_words/data/conflict_arcs.json`). Yet onboarding exposes only **4 cards**, `L1`–`L4`, omitting `L5` and `L6` (`unruly_words/scripts/ui/onboarding_notes_ui.gd:17`, `:794-933`; screenshot `live_02_onboarding.png`). An older adult and a neutral/tired player cannot recognize themselves as first-class starting positions.
- Onboarding's completed payload contains `life_pack`, `n2_option`, `pronoun`, `unlocks_fact`, `hook_id`, and `skipped`—but **no `conflict_arc`** (`unruly_words/scripts/ui/onboarding_notes_ui.gd:1486-1504`). The app consequently reads the missing field as `"D"` for every player (`unruly_words/scripts/core/app_root_v8.gd:1332-1336`). The `conflict_arc_hint` values stored on notes and packs are ignored whenever `"D"` is non-empty (`unruly_words/scripts/mechanics/level_runner_v8.gd:925-940`).
- `n2_option`, `unlocks_fact`, and `hook_id` have no consumer in the app or level runner after the payload is emitted. The level runner takes only life pack, conflict arc, and pronoun (`unruly_words/scripts/mechanics/level_runner_v8.gd:347-406`).
- Life-pack personalization is used only on four nodes: `LVL_04`, `LVL_08`, `LVL_09`, and `INT_02` (`unruly_words/scripts/core/app_root_v8.gd:1261-1279`). Everywhere else, `_resolve_life_context()` falls back to the generic `hints[0]` (`:1280-1288`). Scene 1, `LVL_01`, is not in that four-node set, so every player receives the exact same first sentence, explanation, captions, and board.
- The baseline explicitly forbids recording hesitation or drag-back counts (`unruly_words/scripts/domain/state_ledger_domain.gd:8`; `unruly_words/data/localization_zh.json:89`). That privacy choice is correct, but it has been paired with almost no explicit, inspectable context memory. The player is reduced to one of four boxes plus a pronoun.

**User harm:** from scene 1, the game does not respond to who arrived. A student, a shift worker, a caregiver, a parent, or a retired person all get the same night, same sentence, same three hints, and same arc `D`; personalization appears only later as a few swapped echo sentences. The deeper branch tables are decorative scaffolding. This is not a request for covert psychological scoring—it is a failure to remember declared context and let it change the first room action and first line.

---

## Top 5 Non-Negotiable Reboot Fixes

1. **Kill the old identity everywhere.** Adopt `给明天留一份` or another approved daily-care title; remove `字不听话`, `三笔短笺`, `六关旧稿`, direct “自己爱自己” chapter labels, and every “words are misbehaving” string from UI, data, tests, and docs.
2. **Delete `WordBoard` as the playable core.** Replace tile grids, verb/obstacle puzzles, insert chips, and `expected_text` answer matching with diegetic single-object actions and visible life consequences. No reusable tile chrome.
3. **Enforce a one-cue visual hierarchy.** One short caption maximum, one action at a time, no persistent hint-as-narration, no duplicate draft, no foley captions by default, and no stacked second-pen/evidence/toast walls. The 23-widget default and 66-hint corpus cannot survive.
4. **Bind the 532 real voices to relationships, not decoration.** Ship recurring, identity-consistent speakers across age/region groups, use at least two distinct real clips per active age band, and ban synthetic speech for human presence. One weather clip repeated twice is not an audio department.
5. **Make context visibly change scene 1.** Rebuild the opening room around layered evidence of an actual contemporary Chinese evening, and wire explicit onboarding context—life situation, relationship, boundary, preferred address, and language/voice—into conflict arc, props, room state, dialogue, and consequence from the first frame. Do not hide psych scores; do make declared context matter.

**Report path:** `/home/dianrobot/pkson/docs/reboot_v9/supervision/00_baseline_defect_autopsy.md`
