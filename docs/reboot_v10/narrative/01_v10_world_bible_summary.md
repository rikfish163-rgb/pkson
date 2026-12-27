# 《给明天留一份》（Save Some for Tomorrow）v10.0 World Bible Summary

- **Scope**: Python-measured live audit of all narrative, exploration, diegetic communication, and keepsake JSON data under `game/data/v10/` (built atop the frozen v9.0 core story graph `game/data/story/` of `8` JSON files, `19` events, `259` beats, `161` choices, and `437` localized strings).
- **Editorial Invariants Verified**:
  - **Legacy Word-Card / `《字不听话》` Contamination**: **`0` hits** (`字不听话`, `unruly_words`, `WordBoard`, `三笔短笺`, `六关旧稿`).
  - **Anti-Cringe / Chicken-Soup / Therapy-Speak Blacklist**: **`0` hits** (`一切都会好起来的`, `值得被温柔以待`, `情绪价值`, `自我疗愈`, `允许一切发生`, `灵魂漏雨`, `原生家庭和解`, `你真的已经很棒了`, `终身浪漫的开始`, `月光缝补伤口`, `接纳自己`, `与原生家庭和解`, `建立边界感`).
  - **JSON Parse Health**: **`100%` valid UTF-8 JSON (`0` parse errors)**.

---

## 1. Complete 16-Folder v10 JSON Inventory (Python-Measured)

| # | Subfolder (`game/data/v10/...`) | Schema(s) | Files | Measured Content Volume | Notes |
| :-: | :--- | :--- | :---: | :--- | :--- |
| 1 | `routes/` | `pkson.v10.route_expanded.v1` / `10.0` | **6** | **435** narrative beats, **187** choices | 6 expanded life routes (`chen` 72, `zhen` 74, `zhou` 72, `qiao` 72, `gu` 73, `self` 72) |
| 2 | `explore/` | `pkson.v10.free_roam_scene.v1`, `scene_map.v1`, `ambient_micro_events.v1`, `noticeboard.v1`, `guidance_bank.v1` | **14** | **10** free-roam scenes, **111** hotspots (**333** tiers, **130** choices), **48** micro-events, **20** noticeboard notes, **40** guidance whispers, **4** hubs / **16** transitions | Complete 10-scene neighborhood topology (`scene_00`–`scene_09`) |
| 3 | `interactions/` | `pkson.v10.domestic_rituals.v1` | **10** | **30** domestic tactile rituals, **142** physical steps | 3 multi-step tactile rituals per scene across all 10 scenes |
| 4 | `phone/` | `pkson.v10.wechat_threads.v1`, `pkson.v10.wechat_moments.v1` | **10** | **24** WeChat threads (**164** message turns, **75+** choices), **18** Moments posts | Includes work/self, neighbors, intimacy, family-boundary threads & extra building/delivery threads |
| 5 | `radio/` | `pkson.v10.radio_channel.v1` (+ `radio_special.v1` Wave 4) | **6+** | **6** FM channels, **96** broadcast segments | FM 88.6 / 93.4 / 98.2 / 103.8 / 106.5 / Cantonese Morning Tea + Wave 4 special broadcasts |
| 6 | `callbacks/` | `pkson.v10.memory_callbacks.v1` | **6** | **120** dynamic memory callbacks | 20 callbacks per route (`chen`, `zhen`, `zhou`, `qiao`, `gu`, `self`) across Acts I–IV |
| 7 | `vignettes/` | `pkson.v10.side_vignette.v1` | **6** | **120** vignette beats, **75** choices | Late bus, convenience night shift, balcony stray cat, parcel locker rain, midnight kettle, Monday postcards |
| 8 | `dialogues/` | `pkson.v10.deep_conversation.v1` | **4** | **112** multi-turn dialogue beats, **34** choices | Deep exchanges: Chen stairwell tea, A-Zhen midnight stall, Gu rain walk, Qiao/Zhou/Peng courtyard |
| 9 | `epilogue/` | `pkson.v10.epilogue_chapter.v1` | **8** | **144** epilogue beats, **80** choices, **32** letter templates | 6 route epilogues + `ending_07_boundary_protected_dawn` + `ending_08_pure_silence_keepsake` |
| 10 | `linger/` | `pkson.v10.linger_thoughts.v1` | **10** | **120** quiet linger thoughts | 12 unhurried ambient inner thoughts per scene (`scene_00`–`scene_09`) |
| 11 | `album/` | `pkson.v10.companion_album.v1` | **8** | **56** companion memory album entries | 8 cast members (`chen`, `zhen`, `zhou`, `qiao`, `gu`, `peng`, `clerk`, `radio_host`) |
| 12 | `encounters/` | `pkson.v10.street_encounter.v1` | **6** | **131** street encounter beats, **47** choices | Elevator pause, soy milk breakfast, rain laundry rescue, pharmacy warm water, delivery nod, Cantonese tea radio |
| 13 | `diary/` | `pkson.v10.diary_reflections.v1` | **2** | **60** private diary reflections | Packs A & B spanning all 5 acts, grounded in lived details without self-judgment |
| 14 | `interludes/` | `pkson.v10.interlude.v1` | **3+** | **42+** quiet interlude beats, **13+** choices | Route-specific breathing interludes (`interlude_01_chen`, `interlude_03_zhou`, `interlude_06_self`, etc.) |
| 15 | `keepsakes/` | `pkson.v10.workbench_stories.v1` | **12** | **56** 3D workbench keepsake stories | Museum-card micro-memories paired with handcrafted Blender 3D `.glb` keepsakes |
| 16 | `atmosphere/` | `pkson.v10.atmosphere_choreography.v1` | **10** | **60** ambient sound choreography cues | Lighting, weather, and diegetic sound choreography across all 10 scenes |

**Combined v10 + v9 Narrative Scale**:
- **v10 Expansion Alone**: **`121+` JSON files** (`~1.5 MiB`), **`984+` new narrative beats**, **`641+` new player choices**, **`111` free-roam hotspots (`333` inspection tiers)**, **`30` multi-step rituals (`142` steps)**, **`24` WeChat threads (`164` turns) + `18` Moments**, **`96+` FM radio segments**, **`120` callbacks**, **`120` linger thoughts**, **`60` diary entries**, **`56` companion album entries**, **`56` workbench keepsake stories**, **`60` atmosphere sound cues**.
- **Total Shipped Narrative Graph (v9 Core + v10 Expansion)**: **`1,243+` narrative beats** and **`802+` player choices** across **10 contemporary Chinese domestic & neighborhood scenes**.

---

## 2. Six Life Routes & Eight Equal-Dignity Epilogues

1. **`chen`（陈阿婆 · 老楼独居与加班互照线）** — `route_chen_expanded.json` (`72` beats) + `callbacks_chen.json` (`20`) + `ending_01_chen_warm_thermos.json`.
2. **`zhen`（阿珍 · 低电量夜班粥摊雨棚线）** — `route_zhen_expanded.json` (`74` beats) + `callbacks_zhen.json` (`20`) + `ending_02_zhen_morning_bun.json`.
3. **`zhou`（周叔 · 笨拙照应与老阳台慢说话线）** — `route_zhou_expanded.json` (`72` beats) + `callbacks_zhou.json` (`20`) + `ending_03_zhou_dry_umbrella.json`.
4. **`qiao`（乔乔 · 习惯先照顾别人与互助线）** — `route_qiao_expanded.json` (`72` beats) + `callbacks_qiao.json` (`20`) + `ending_04_qiao_shared_bowl.json`.
5. **`gu`（顾宁 · 表演式亲密与周末空荡线）** — `route_gu_expanded.json` (`73` beats) + `callbacks_gu.json` (`20`) + `ending_05_gu_quiet_walk.json`.
6. **`self`（彭哥与自己 · 医院独扛与边界护持线）** — `route_self_expanded.json` (`72` beats) + `callbacks_self.json` (`20`) + `ending_06_self_frozen_wontons.json`.
7. **Dedicated Universal Equal-Dignity Endings**:
   - `ending_07_boundary_protected_dawn.json` — primary dawn closure under irreversible `family_boundary_locked` (100% zero reconciliation pressure).
   - `ending_08_pure_silence_keepsake.json` — full-dignity completion for quiet/silent/pause-first playthroughs.

---

## 3. Ten-Scene Free-Roam Neighborhood Topology

Defined in `game/data/v10/explore/v10_scene_transitions_and_map.json` (`schema: pkson.v10.scene_map.v1`):
- **Prologue Hub (`hub_prologue_commute`)**: `scene_00_title_warm_window` → `scene_01_rain_commute_store`.
- **Act I Apartment Hub (`hub_act1_apartment`)**: `scene_02_apt_night_desk` ↔ `scene_06_rainy_balcony_pothos` ↔ `scene_08_midnight_kitchen_corner` (plus direct desk ↔ kitchen doorway).
- **Act II–III Neighborhood Hub (`hub_act2_3_neighborhood`)**: `scene_03_hallway_outage_awning` ↔ `scene_07_alley_parcel_bench` ↔ `scene_04_dusk_doorway_kitchen`.
- **Act IV Morning Hub (`hub_act4_morning`)**: `scene_05_morning_open_window` ↔ `scene_09_keepsake_desk_workbench`.

All `16` scene transitions carry grounded whispers (`max=16 <= 22` chars), `doorway_label`s (`4–6` chars), and verified ambience (`amb_rain_night` / `amb_room_warm` / `amb_morning_breeze`) + Foley SFX crossfade cues.

---

## 4. Ethical Guardrails & Family Boundary Protection

- **Zero Questionnaires & Zero Labels**: All branching remains implicitly sensed through everyday domestic gestures; players are never diagnosed, scored, or lectured.
- **Irreversible `family_boundary_locked`**: Over **`1,798+`** explicit `family_boundary_safe` / `boundary_safe` annotations exist across v10 JSONs; every family-touching beat/thread (`family_boundary_safe: false`) pairs with safe alternate routing or silent omission so zero `回家` or forced-reconciliation prompts ever appear under lock.
- **Equal Dignity for Silence & Refusal**: Quiet, pause, and `先不回 / 扣下手机` choices carry full narrative progression across main routes, WeChat threads, vignettes, and `ending_08_pure_silence_keepsake`.
