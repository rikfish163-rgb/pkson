# Stage 2 Entry Specs Alignment Audit

**Audit date**: 2026-12-26  
**Scope**: Stage 2 scene plates, props/shaders, voice/audio production, and Godot module contracts  
**Verdict**: `REJECT`

## [VERDICT]

`REJECT` — the four contracts do not share one ID/path/uniform vocabulary. The audio bus **names** align, but scene IDs, prop IDs, asset paths, shader filenames, shader uniforms, and runtime manifests contain direct contradictions that would produce integration failures between parallel Godot modules.

The forbidden legacy bus aliases (`BGM`, `Foley`, `Voice`, `VoiceClose`, `VoiceRoom`, `VoiceStreet`) are excluded from the mismatch count where they appear only in explicit rejection or load-time canonicalization lists. The `foley/` directory in the audio production tree is counted because it is an actual declared path.

## [DIAGNOSIS]

The root problem is structural rather than a handful of typos:

1. Four documents use four incompatible scene vocabularies: six composite scene-plate IDs, seven audio soundscape IDs, seven Chinese prop-mount labels, and a generic `stage_id`.
2. Scene plates identify interactable objects with display labels, while the props contract defines a separate 16-ID namespace. The two lists do not reconcile.
3. The art/shaders contract and M08 contract specify two different six-file shader sets, two different shader roots, and different uniform APIs.
4. Runtime audio manifests and scene manifests have different owners, paths, and field names.

## [FINDINGS / CHANGES]

### 1. Audio bus names — aligned

The canonical nine-bus tree is identical in the two authoritative audio contracts:

- `Master`
- `Music`
- `MusicDuck`
- `Ambience`
- `SFX`
- `Voice_Close`
- `Voice_Diegetic`
- `UI`
- `MicCapture`

Sources: `docs/reboot_v9/audio/04_full_voice_production_sheet.md:171-197` and `docs/reboot_v9/tech/01_stage2_godot_module_map.md:260-282`, `:384-402`.

**Bus-name mismatches: 0.**

One non-name metadata conflict remains: M05 is titled **`AudioStage 6-Bus`** at `docs/reboot_v9/tech/01_stage2_godot_module_map.md:346`, while the frozen tree contains nine buses at `:260-269`. Replace that stale count label with an explicit reference to the nine-bus AUD-4 tree.

### 2. Scene-ID mismatches

The documents declare four incompatible namespaces:

| Contract | Declared scene vocabulary |
|---|---|
| Scene plates (`art/04_scene_plates_asset_spec.md:221-226`) | `scene_00_title_warm_window`, `scene_01_rain_commute_store`, `scene_02_apt_night_desk`, `scene_03_hallway_outage_awning`, `scene_04_dusk_doorway_kitchen`, `scene_05_morning_open_window` |
| Audio soundscape (`audio/04_full_voice_production_sheet.md:152-158`) | `prologue_bus`, `convenience_store`, `hallway`, `balcony`, `awning`, `breakfast_street`, `morning` |
| Audio manifest example (`audio/04_full_voice_production_sheet.md:330`) | `prologue_home` |
| Props mount table (`art/05_props_and_shaders_spec.md:896-902`) | `末班车`, `便利店`, `楼道门`, `雨夜书桌`, `停电楼道/粥摊`, `黄昏厨房`, `晨光开窗` |
| Tech stage schema (`tech/01_stage2_godot_module_map.md:749`, `:784`, `:86`) | Generic `stage_id`; no concrete allowlist |

Every concrete mismatch:

| Art scene-plate ID | Conflicting audio/props identifier | Required resolution |
|---|---|---|
| `scene_01_rain_commute_store` | Audio splits it into `prologue_bus` and `convenience_store`; props use `末班车` and `便利店` | Define one visual stage ID plus an explicit audio-zone crosswalk, or split the visual stages |
| `scene_02_apt_night_desk` | Audio uses `balcony`; props use `雨夜书桌` | Freeze whether `balcony` belongs to `scene_00_title_warm_window`, `scene_02_apt_night_desk`, or a separate audio zone |
| `scene_03_hallway_outage_awning` | Audio splits it into `hallway` and `awning`; props use `楼道门` and `停电楼道/粥摊` | Declare both audio zones explicitly under the composite visual scene |
| `scene_04_dusk_doorway_kitchen` | Props use `黄昏厨房`; audio has no exact matching ID, while `breakfast_street` has no scene-plate owner | Add an explicit `scene_04` mapping and a declared owner for `breakfast_street`, or remove the orphan zone |
| `scene_05_morning_open_window` | Audio uses short alias `morning`; props use `晨光开窗` | Use the full scene ID or freeze a formal alias map |
| `scene_00_title_warm_window` | No audio `scene_id` maps to it; `balcony` is ambiguous | Declare whether title audio uses `balcony`, has no bed, or needs a dedicated zone |
| None | `prologue_home` appears in the audio manifest example | Add a matching visual/audio scene ID or replace the example with a valid canonical scene |
| None | `breakfast_street` appears as an audio scene ID | Add a matching visual scene or music/ambience owner, or remove it |

Field-level conflicts:

- Audio manifests use `scene_id` (`audio/04_full_voice_production_sheet.md:330`), while the Godot schema and asset tree use `stage_id` (`tech/01_stage2_godot_module_map.md:73`, `:749`).
- Scene packages use `res://assets/cinema/<scene_id>/` (`art/04_scene_plates_asset_spec.md:16`), while M06 uses `res://assets/cinema/<stage_id>/` (`tech/01_stage2_godot_module_map.md:73`).
- M12 stores stage manifests at `res://data/story/stages/<stage_id>.json` (`tech/01_stage2_godot_module_map.md:86`), while the art package contract declares `scene_layers.json` inside `res://assets/cinema/<scene_id>/` (`art/04_scene_plates_asset_spec.md:16`). The authoritative source is undefined.

### 3. Prop-ID and prop-name mismatches

The props contract freezes exactly sixteen IDs (`art/05_props_and_shaders_spec.md:83-100`). The scene plates instead expose thirty free-form labels (`art/04_scene_plates_asset_spec.md:42-46`, `:75-79`, `:108-112`, `:141-145`, `:174-178`, `:207-211`). No scene-plate anchor states a `prop_id`, and M06 merely accepts an unrestricted `prop_id` (`tech/01_stage2_godot_module_map.md:739`, `:787`).

#### 3.1 Canonical 16-prop audit

| Canonical prop_id | Source declaration | Scene-plate/contract conflict |
|---|---|---|
| `prop_tissue_pack` | Props table `:85` says `末班车` | No tissue-pack anchor or named layer in `scene_01_rain_commute_store` |
| `prop_veg_bag` | Props table `:86` says `末班车` | No vegetable-bag anchor or named layer in `scene_01_rain_commute_store` |
| `prop_fog_glass` | Props table `:87` says `便利店` | Scene uses label `Fogged food-case glass` (`scene_plates:75`); semantic match, ID unbound |
| `prop_riceball` | Props table `:88` says `便利店` | No riceball anchor in `scene_01_rain_commute_store` |
| `prop_phone` | Props table `:89` says `雨棚 / 书桌` | `scene_02` has state label `Face-down phone`; `scene_03` has no phone anchor despite `雨棚` |
| `prop_rain_window` | Props table `:90` says `书桌 / 阳台` | Scene labels `Window glass` (`scene_00:45`), `Rain window` (`scene_01:79`), and `Window handle` (`scene_02:112`, `scene_05:211`) are not ID-qualified; the scene_01 object is a bus window, not the specified aluminum apartment window |
| `prop_voice_lamp` | Props table `:91` says `楼道` | `scene_03:141` declares `Door-under light`, a different object description; no `prop_voice_lamp` anchor |
| `prop_warm_bag` | Props table `:92` says `楼道 / 门` | `scene_04:175` calls it `Insulated food bag`; no matching anchor in `scene_03` hallway |
| `prop_calendar_note` | Props table `:93` says `门 / 书桌` | Scene uses `Paper note` and `Folded note`; no anchor in `scene_04` despite the `门` claim |
| `prop_hot_cup` | Props table `:94` says `热水瓷杯`, `书桌 / 厨房` | `scene_01:77` uses `Hot paper cup`, a material conflict; no cup anchor in `scene_02`, `scene_04`, or `scene_05` |
| `prop_noodle_bowl` | Props table `:95` says `书桌 / 餐桌` | Scene uses `Noodle bowl` and `Hot bowl`; no declared `餐桌` scene ID |
| `prop_tangerine` | Props table `:96` says `书桌 / 门边` | `scene_04:178` matches conceptually; no anchor in `scene_02` despite the `书桌` claim |
| `prop_radio` | Props table `:97` says `书桌` | No radio anchor or named layer in `scene_02_apt_night_desk` |
| `prop_desk_lamp` | Props table `:98` says `书桌` | Scene exposes `Lamp switch`, not `prop_desk_lamp`; the interactable is named as a switch subpart |
| `prop_thermos` | Props table `:99` says `厨房` | `scene_04:177` calls it `Floral thermos`; semantic match, ID unbound |
| `prop_fold_seal` | Props table `:100` says `终幕桌面` | No anchor in `scene_05_morning_open_window`; scene has `Folded note`, `Photo frame`, and a background keepsake dish instead |

Additional primary-scene contradictions:

- `prop_phone` claims `雨棚` (`art/05_props_and_shaders_spec.md:89`), but `scene_03_hallway_outage_awning` does not expose a phone interaction.
- `prop_warm_bag` claims `楼道` (`:92`), but its apparent scene anchor is in `scene_04_dusk_doorway_kitchen`, not the hallway portion of `scene_03`.
- `prop_hot_cup` claims `书桌 / 厨房` (`:94`), but the only cup anchor is a paper cup in `scene_01`; the morning scene only names a background celadon mug.
- `prop_noodle_bowl` claims `书桌 / 餐桌` (`:95`), but no dining-table scene exists in the six-scene manifest.
- `prop_fold_seal` claims `终幕桌面` (`:100`), but the finale plate has no such interactive anchor.

#### 3.2 Complete 30-anchor scene-plate crosswalk

Every scene-plate anchor and its unbound or conflicting prop name is listed below:

| Scene | Scene-plate label | Nearest/required prop_id | Status |
|---|---|---|---|
| `scene_00_title_warm_window` | `Noodle bowl` | `prop_noodle_bowl` | Label is not an ID |
| `scene_00_title_warm_window` | `Lamp switch` | `prop_desk_lamp` | Subpart label; not an ID |
| `scene_00_title_warm_window` | `Paper note` | `prop_calendar_note` | Different object name; not an ID |
| `scene_00_title_warm_window` | `Window glass` | `prop_rain_window` | Subpart label; not an ID |
| `scene_00_title_warm_window` | `Pothos leaf` | none | Environment-only object, explicitly outside the 16 (`props:81`) |
| `scene_01_rain_commute_store` | `Fogged food-case glass` | `prop_fog_glass` | Semantic alias; not an ID |
| `scene_01_rain_commute_store` | `Red plastic stool` | none | Environment-only object, explicitly outside the 16 (`props:81`) |
| `scene_01_rain_commute_store` | `Hot paper cup` | `prop_hot_cup` | Material conflict: paper cup vs porcelain cup |
| `scene_01_rain_commute_store` | `Folded umbrella` | none | No prop ID in the 16 |
| `scene_01_rain_commute_store` | `Rain window` | `prop_rain_window` | Object conflict: bus window vs aluminum apartment window |
| `scene_02_apt_night_desk` | `Hot bowl` | `prop_noodle_bowl` | Display alias; not an ID |
| `scene_02_apt_night_desk` | `Face-down phone` | `prop_phone` | State label used instead of prop ID |
| `scene_02_apt_night_desk` | `Folded note` | `prop_calendar_note` | Different object name; not an ID |
| `scene_02_apt_night_desk` | `Lamp switch` | `prop_desk_lamp` | Subpart label; not an ID |
| `scene_02_apt_night_desk` | `Window handle` | `prop_rain_window` | Subpart label; not an ID |
| `scene_03_hallway_outage_awning` | `Door-under light` | `prop_voice_lamp` | Object conflict: under-door glow vs voice-activated corridor lamp |
| `scene_03_hallway_outage_awning` | `Congee pot lid` | none | No pot/lid prop ID in the 16 |
| `scene_03_hallway_outage_awning` | `Red plastic stool` | none | Environment-only object |
| `scene_03_hallway_outage_awning` | `Awning drip point` | none | Environment-only object |
| `scene_03_hallway_outage_awning` | `Stair handrail` | none | No prop ID in the 16 |
| `scene_04_dusk_doorway_kitchen` | `Door handle` | none | No prop ID; distinct from the hanging bag |
| `scene_04_dusk_doorway_kitchen` | `Insulated food bag` | `prop_warm_bag` | Display alias; not an ID |
| `scene_04_dusk_doorway_kitchen` | `Pot lid` | none | No pot/lid prop ID in the 16 |
| `scene_04_dusk_doorway_kitchen` | `Floral thermos` | `prop_thermos` | Display alias; not an ID |
| `scene_04_dusk_doorway_kitchen` | `Tangerine` | `prop_tangerine` | Display alias; not an ID |
| `scene_05_morning_open_window` | `White cotton cloth` | none | No prop ID in the 16 |
| `scene_05_morning_open_window` | `Pothos new leaf` | none | Environment-only object |
| `scene_05_morning_open_window` | `Folded note` | `prop_calendar_note` | Different object name; not an ID |
| `scene_05_morning_open_window` | `Photo frame` | none | No prop ID in the 16 |
| `scene_05_morning_open_window` | `Window handle` | `prop_rain_window` | Subpart label; not an ID |

M06 must not receive these display labels as `prop_id`. Every row needs a canonical ID before scene builders and interaction actions can compile against the same contract.

### 4. Shader filename and path mismatches

The art/shaders contract defines six files under `res://shaders/v9/` (`art/05_props_and_shaders_spec.md:935-940`). The module map declares six different files under `res://shaders/` (`tech/01_stage2_godot_module_map.md:171-177`). Its §6 comparison table calls the module-map names aliases (`art/05_props_and_shaders_spec.md:948-960`), but the module map itself still marks them as the exact six owned files and uses the same names in M08's frozen interface table.

| Art/shaders canonical file | M08/map file | Mismatch |
|---|---|---|
| `rain_window_25d.gdshader` | none; marked “并入玻璃” at `props:954` | Contract says standalone shader; M08 removes it |
| `condensation_wipe.gdshader` | `canvas_glass_rain_condensation.gdshader` | Filename mismatch; M08 merges rain and wipe into one shader |
| `warm_steam_rise.gdshader` | `canvas_atmos_warm_steam.gdshader` | Filename mismatch |
| `sunbeam_dust_25d.gdshader` | `canvas_light_shaft.gdshader` | Filename mismatch |
| `diegetic_warm_rim.gdshader` | `canvas_prop_response.gdshader` | Filename mismatch |
| `cinema_warm_grade.gdshader` | `canvas_atmos_film_vignette_grain.gdshader` | Filename mismatch |
| none | `canvas_surface_paper_fiber.gdshader` | M08-only shader with no art/shaders contract |

Path mismatches:

- Art/shaders root: `res://shaders/v9/` (`art/05_props_and_shaders_spec.md:30`, `:935-940`).
- M08 root: `res://shaders/` (`tech/01_stage2_godot_module_map.md:171-177`).

The two six-file sets are not interchangeable: art has two glass shaders and no paper-fiber shader; M08 has one combined glass shader and an ungoverned seventh effect represented inside its six-file set.

### 5. Shader-uniform mismatches

#### 5.1 `rain_window_25d` ↔ `canvas_glass_rain_condensation`

Art uniforms (`art/05_props_and_shaders_spec.md:455-464`):
`rain_amount`, `fog_amount`, `time_scale`, `wind_tilt`, `drop_scale`, `highlight_gain`, `tint_color`, `glass_mask`, `reduced_motion`.

M08 uniforms (`tech/01_stage2_godot_module_map.md:1002`):
`screen_texture`, `wipe_mask`, `rain_amount`, `refraction_px`, `fog_amount`.

- Shared: `rain_amount`, `fog_amount`.
- M08-only: `screen_texture`, `wipe_mask`, `refraction_px`.
- Art-only: `time_scale`, `wind_tilt`, `drop_scale`, `highlight_gain`, `tint_color`, `glass_mask`, `reduced_motion`.
- Additional conflict: art explicitly forbids screen reading in this shader (`art/05_props_and_shaders_spec.md:18`, `:445`), while M08's corresponding file requires `hint_screen_texture` (`tech/01_stage2_godot_module_map.md:1002`).

#### 5.2 `condensation_wipe` ↔ `canvas_glass_rain_condensation`

Art uniforms (`art/05_props_and_shaders_spec.md:522-537`):
`screen_tex`, `wipe_mask`, `glass_mask`, `fog_amount`, `fog_color`, `clear_lod`, `refraction_px`, `rain_amount`, `edge_gain`, `breath`, `reduced_motion`.

M08 uniforms (`tech/01_stage2_godot_module_map.md:1002`):
`screen_texture`, `wipe_mask`, `rain_amount`, `refraction_px`, `fog_amount`.

- Shared: `wipe_mask`, `rain_amount`, `refraction_px`, `fog_amount`.
- Renamed: `screen_tex` → `screen_texture`.
- Art-only: `glass_mask`, `fog_color`, `clear_lod`, `edge_gain`, `breath`, `reduced_motion`.
- M08 provides no reduced-motion uniform for this glass shader.

#### 5.3 `warm_steam_rise` ↔ `canvas_atmos_warm_steam`

Art uniforms (`art/05_props_and_shaders_spec.md:603-615`):
`steam_amount`, `rise_speed`, `curl_amp`, `steam_tint`, `noise_tex`, `octaves`, `soft_edge`, `reduced_motion`.

M08 uniforms (`tech/01_stage2_godot_module_map.md:1003`):
`steam_amount`, `steam_tint`, `motion_enabled`.

- Shared: `steam_amount`, `steam_tint`.
- Renamed/inverted: `reduced_motion` → `motion_enabled`.
- Art-only: `rise_speed`, `curl_amp`, `noise_tex`, `octaves`, `soft_edge`.

#### 5.4 `sunbeam_dust_25d` ↔ `canvas_light_shaft`

Art uniforms (`art/05_props_and_shaders_spec.md:677-690`):
`beam_mask`, `beam_tint`, `beam_strength`, `dust_amount`, `dust_speed`, `modulate_amp`, `night_cap`, `light_phase`, `reduced_motion`.

M08 uniforms (`tech/01_stage2_godot_module_map.md:1004`):
`beam_mask`, `beam_strength`, `beam_tint`, `motion_enabled`.

- Shared: `beam_mask`, `beam_strength`, `beam_tint`.
- Renamed/inverted: `reduced_motion` → `motion_enabled`.
- Art-only: `dust_amount`, `dust_speed`, `modulate_amp`, `night_cap`, `light_phase`.

#### 5.5 `diegetic_warm_rim` ↔ `canvas_prop_response`

Art uniforms (`art/05_props_and_shaders_spec.md:750-761`):
`response_mask`, `response_amount`, `response_tint`, `rim_power`, `warm_fill`, `breath`, `reduced_motion`.

M08 uniforms (`tech/01_stage2_godot_module_map.md:1005`):
`response_mask`, `response_amount`, `response_tint`.

- Shared: `response_mask`, `response_amount`, `response_tint`.
- Art-only: `rim_power`, `warm_fill`, `breath`, `reduced_motion`.

#### 5.6 `cinema_warm_grade` ↔ `canvas_atmos_film_vignette_grain`

Art uniforms (`art/05_props_and_shaders_spec.md:814-826`):
`vignette_strength`, `grain_amount`, `warm_lift`, `warm_tint`, `center_safe_radius`, `exposure`, `reduced_motion`, `grade_enabled`.

M08 uniforms (`tech/01_stage2_godot_module_map.md:1001`):
`vignette_strength`, `grain_amount`, `motion_enabled`, `grain_seed`.

- Shared: `vignette_strength`, `grain_amount`.
- Renamed/inverted: `reduced_motion` → `motion_enabled`. This changes default behavior because `reduced_motion=false` and `motion_enabled=true` encode opposite polarity.
- M08-only: `grain_seed`.
- Art-only: `warm_lift`, `warm_tint`, `center_safe_radius`, `exposure`, `grade_enabled`.

#### 5.7 M08-only `canvas_surface_paper_fiber`

M08 requires `fiber_tex` and `fiber_strength` (`tech/01_stage2_godot_module_map.md:1006`). Neither uniform exists in the art/shaders contract because this shader has no matching specification.

#### 5.8 Runtime look-writing mismatch

Art `SceneLook` writes `rain_amount`, `fog_amount`, `steam_amount`, `beam_strength`, `light_phase`, and `reduced_motion` (`art/05_props_and_shaders_spec.md:906`). M08 expects `motion_enabled` on film, steam, and light shaders (`tech/01_stage2_godot_module_map.md:1001`, `:1003`, `:1004`), and has no `light_phase` on the light-shaft contract. Stage-light code cannot satisfy both contracts.

### 6. Asset-path mismatches

| Domain | Contract A | Contract B/C | Conflict |
|---|---|---|---|
| Shader root | `res://shaders/v9/*.gdshader` (`props:935-940`) | `res://shaders/*.gdshader` (`tech:171-177`) | Different runtime roots |
| Prop textures | `res://assets/cinema/props/prop_<name>_<state>_<size>.png` (`props:941`) | `res://assets/cinema/<stage_id>/03_<prop>[_<state>\|_shadow].png` (`tech:73-78`); per-scene cropped PNGs in `res://assets/cinema/<scene_id>/` (`scene_plates:16`) | Three incompatible path schemes |
| VFX assets | `res://assets/cinema/vfx/vfx_steam_noise_256.png` and `vfx_glass_mask_<scene>.png` (`props:942-943`) | `res://assets/cinema/shared/` for shared noise and `res://assets/cinema/<stage_id>/06_<light>_mask.png` (`tech:72`, `:79`) | No `vfx/` path exists in M06; mask naming/owner differs |
| Foley directory | `game/assets/audio/foley/` (`audio:287`) | `res://assets/audio/sfx/` (`tech:66`) | Directory name conflicts with canonical `SFX` bus vocabulary |
| Voice manifest root | `game/assets/audio/voices/manifests/` (`audio:280-283`) | `res://data/audio/` (`tech:90-93`) | Runtime manifests live under different owners and directories |
| Scene manifest | `res://assets/cinema/<scene_id>/scene_layers.json` (`scene_plates:16`) | `res://assets/cinema/<stage_id>/scene_layers.json` (`tech:73-80`) plus `res://data/story/stages/<stage_id>.json` (`tech:86`) | Duplicate `scene_layers`/stage manifest authority is unresolved |

### 7. Runtime audio manifest and interface mismatches

The audio production sheet treats these as the runtime truth set (`audio/04_full_voice_production_sheet.md:280-283`, `:290-293`):

- `game/assets/audio/voices/manifests/voice_cast.json`
- `game/assets/audio/voices/manifests/diegetic_bed.json`
- `game/assets/audio/voices/manifests/foreground_lines.json`

The Godot map instead declares:

- `res://data/audio/voice_cast_index.json`
- `res://data/audio/audio_cues.json`
- `res://data/audio/string_audio_links.json`

Unresolved name/path pairs:

| Audio production contract | Godot map contract | Mismatch |
|---|---|---|
| `voices/manifests/voice_cast.json` | `data/audio/voice_cast_index.json` | Different filename and path |
| `voices/manifests/diegetic_bed.json` | none | No landing owner or loader input |
| `voices/manifests/foreground_lines.json` | `data/audio/audio_cues.json` (nearest candidate, not declared equivalent) | Different filename, schema, path, and declared truth source |
| none | `data/audio/string_audio_links.json` | No production-sheet counterpart |

Schema field conflicts:

- Audio JSON uses `intended_bus` (`audio/04_full_voice_production_sheet.md:329`); the frozen voice resource uses `bus_name` (`tech/01_stage2_godot_module_map.md:407`).
- Audio JSON uses `scene_id` (`audio:330`); stage resources and manifests use `stage_id` (`tech:749`, `:86`).

Interface gaps:

- `AudioStage.configure(cast_index, audio_cues)` (`tech:695`) has no input corresponding to `diegetic_bed.json` or `foreground_lines.json`.
- `AudioStage` exposes only `set_scene_sound(ambience_id, stem_level)` (`tech:705`); it has no public API for the 35-voice per-scene bed, the 5-voice selection rule, or scheduling gaps defined at `audio:148-165`.
- The audio contract depends on `AudioStreamPlayer3D`, `unit_size`, `max_distance`, `attenuation_filter_db`, `panning_strength`, and optional `Area3D` (`audio:152-158`, `:210`), while M05's frozen public interface has no 3D audio emitter or area-binding surface.

## Minimal fix set before Stage 2

1. Freeze one canonical scene taxonomy and publish an explicit table mapping visual scene IDs to audio zones. Remove or remap `prologue_home` and `breakfast_street`.
2. Put exact `prop_id` values in every scene-plate anchor row. Reconcile the 16-prop table with all 30 anchors and explicitly mark environment-only effects.
3. Choose one six-shader set, one directory, and one uniform API. Either restore the art contract's separate rain/wipe shaders or formally amend the art contract to the combined-glass design, and assign or remove the paper-fiber shader.
4. Reconcile `motion_enabled` versus `reduced_motion` everywhere, including `SceneLook` and stage lighting.
5. Freeze one asset path scheme for prop PNGs, masks, VFX, and shader files.
6. Freeze one runtime audio manifest set, one field schema, and matching `AudioStage` APIs.

## [VERIFIED / GAPS]

Verified:

- AUD-4 bus names and hierarchy match exactly between the two authoritative documents.
- All six scene-plate IDs and all seven soundscape IDs were compared.
- All sixteen prop IDs and all thirty scene-plate anchors were compared.
- All six art shader filenames, all six M08 filenames, and every uniform declared in both contracts were compared.
- All declared asset and runtime manifest paths relevant to the four documents were compared.

Gap:

- This is a document-contract audit only; no Godot project exists yet to compile or execute the conflicting interfaces.

`/home/dianrobot/pkson/docs/reboot_v9/supervision/audit_s2_specs_alignment.md`  
`REJECT`
