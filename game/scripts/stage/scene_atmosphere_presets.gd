class_name SceneAtmospherePresets
extends RefCounted

## Canonical 6-Scene Chinese-Realism Atmosphere, Lighting & Live Motion Presets.
## Single source of truth for 《给明天留一份》 across:
##   scene_00_title_warm_window     — Balcony rain turning warm under 2700K desk lamp
##   scene_01_rain_commute_store    — Rain-window reflection pulse + 24h store frosted glass
##   scene_02_apt_night_desk        — Friday 23:47 amber desk-lamp cone + aluminum rain streaks
##   scene_03_hallway_outage_awning — Aged hallway sensor light (<=6% dip, zero strobe) + awning steam
##   scene_04_dusk_doorway_kitchen  — Sunday honey-orange sunset shafts + dual kitchen steam
##   scene_05_morning_open_window   — Monday golden morning sunbeams + <=4.5 px curtain/dust drift
##
## Hard luminance & visual invariants (01_CANONICAL_RECONCILIATION_LOCK.md §4.3):
##   - Night scenes (00..03): lum_mean >= 0.18 floor (target 0.22–0.38)
##   - Dusk/Day scenes (04..05): lum_mean <= 0.68 ceiling (target 0.36–0.65)
##   - CanvasModulate channels ALWAYS >= 0.80 (zero dark black voids)
##   - Shadow swatch floor RGB >= (32, 42, 54) (0.125, 0.165, 0.212), zero #000000 / #FFFFFF
##   - Reduced motion freezes all pulse/drift cleanly (multipliers = 1.0, offsets = 0.0)

const STAGE_TITLE: StringName = &"scene_00_title_warm_window"
const STAGE_COMMUTE_STORE: StringName = &"scene_01_rain_commute_store"
const STAGE_NIGHT_DESK: StringName = &"scene_02_apt_night_desk"
const STAGE_HALLWAY_AWNING: StringName = &"scene_03_hallway_outage_awning"
const STAGE_DUSK_KITCHEN: StringName = &"scene_04_dusk_doorway_kitchen"
const STAGE_MORNING_WINDOW: StringName = &"scene_05_morning_open_window"
const STAGE_RAINY_BALCONY: StringName = &"scene_06_rainy_balcony_pothos"
const STAGE_ALLEY_PARCEL: StringName = &"scene_07_alley_parcel_bench"
const STAGE_MIDNIGHT_KITCHEN: StringName = &"scene_08_midnight_kitchen_corner"
const STAGE_KEEPSAKE_WORKBENCH: StringName = &"scene_09_keepsake_desk_workbench"

## Core 6 v9 canonical stage IDs (preserved verbatim for v9 QA & gallery parity).
const CANONICAL_STAGE_IDS: Array[StringName] = [
	STAGE_TITLE,
	STAGE_COMMUTE_STORE,
	STAGE_NIGHT_DESK,
	STAGE_HALLWAY_AWNING,
	STAGE_DUSK_KITCHEN,
	STAGE_MORNING_WINDOW,
]

## 4 v10 expanded Free-Roam neighborhood & apartment stage IDs.
const V10_EXTRA_STAGE_IDS: Array[StringName] = [
	STAGE_RAINY_BALCONY,
	STAGE_ALLEY_PARCEL,
	STAGE_MIDNIGHT_KITCHEN,
	STAGE_KEEPSAKE_WORKBENCH,
]

## Complete 10-scene v10 stage registry (scene_00..scene_09).
const ALL_STAGE_IDS: Array[StringName] = [
	STAGE_TITLE,
	STAGE_COMMUTE_STORE,
	STAGE_NIGHT_DESK,
	STAGE_HALLWAY_AWNING,
	STAGE_DUSK_KITCHEN,
	STAGE_MORNING_WINDOW,
	STAGE_RAINY_BALCONY,
	STAGE_ALLEY_PARCEL,
	STAGE_MIDNIGHT_KITCHEN,
	STAGE_KEEPSAKE_WORKBENCH,
]

const NIGHT_LUM_FLOOR: float = 0.18
const DAY_LUM_CEILING: float = 0.68
const SHADOW_FLOOR_R: float = 32.0 / 255.0
const SHADOW_FLOOR_G: float = 42.0 / 255.0
const SHADOW_FLOOR_B: float = 54.0 / 255.0


static func list_stage_ids() -> Array[StringName]:
	return CANONICAL_STAGE_IDS.duplicate()


static func list_all_stage_ids() -> Array[StringName]:
	return ALL_STAGE_IDS.duplicate()


## Resolves all 10 canonical scene IDs (scene_00..scene_09) plus audio/narrative/short aliases.
static func canonical_stage_id(raw_id: StringName) -> StringName:
	var key: String = String(raw_id).to_lower().strip_edges()
	match key:
		"scene_00_title_warm_window", "scene_00", "title", "title_warm_window":
			return STAGE_TITLE
		"scene_01_rain_commute_store", "scene_01", "prologue", "prologue_bus", "convenience_store", "bus", "store":
			return STAGE_COMMUTE_STORE
		"scene_02_apt_night_desk", "scene_02", "act1", "desk", "night_desk", "balcony", "balcony_rain", "prologue_home":
			return STAGE_NIGHT_DESK
		"scene_03_hallway_outage_awning", "scene_03", "act2", "hallway", "awning", "outage":
			return STAGE_HALLWAY_AWNING
		"scene_04_dusk_doorway_kitchen", "scene_04", "act3", "kitchen", "doorway", "dusk", "breakfast_street":
			return STAGE_DUSK_KITCHEN
		"scene_05_morning_open_window", "scene_05", "act4", "finale", "morning", "open_window":
			return STAGE_MORNING_WINDOW
		"scene_06_rainy_balcony_pothos", "scene_06", "rainy_balcony", "balcony_pothos":
			return STAGE_RAINY_BALCONY
		"scene_07_alley_parcel_bench", "scene_07", "alley_parcel", "parcel_bench", "alley":
			return STAGE_ALLEY_PARCEL
		"scene_08_midnight_kitchen_corner", "scene_08", "midnight_kitchen", "kitchen_corner":
			return STAGE_MIDNIGHT_KITCHEN
		"scene_09_keepsake_desk_workbench", "scene_09", "keepsake_workbench", "workbench", "3d_desk":
			return STAGE_KEEPSAKE_WORKBENCH
		_:
			return STAGE_TITLE


## Resolves canonical 16 prop IDs plus Stage 2/3 interaction aliases to one unified prop_id.
static func canonical_prop_id(raw_id: StringName) -> StringName:
	var key: String = String(raw_id).to_lower().strip_edges()
	match key:
		"prop_veggie_bag", "prop_veg_bag":
			return &"prop_veg_bag"
		"prop_store_glass", "prop_fog_glass":
			return &"prop_fog_glass"
		"prop_hall_switch", "prop_voice_lamp":
			return &"prop_voice_lamp"
		"prop_porridge_bag", "prop_warm_bag":
			return &"prop_warm_bag"
		"prop_hot_bowl", "prop_steaming_bowl", "prop_noodle_bowl":
			return &"prop_noodle_bowl"
		"prop_hot_mug", "prop_hot_cup":
			return &"prop_hot_cup"
		"prop_envelope_stamp", "prop_fold_seal":
			return &"prop_fold_seal"
		_:
			return raw_id


## Returns the complete atmosphere, shader, lighting, and prop-anchor preset for a stage.
static func get_preset(stage_id: StringName) -> Dictionary[String, Variant]:
	var canonical: StringName = canonical_stage_id(stage_id)
	match canonical:
		STAGE_TITLE:
			return {
				"stage_id": STAGE_TITLE,
				"is_night": true,
				"lum_floor": 0.22,
				"lum_ceiling": 0.42,
				"default_mood": int(NarrativeTypes.LightingMood.RAIN_NIGHT),
				"pulse_mode": &"window_warm_breath",
				"parallax_px": PackedFloat32Array([0.8, 1.8, 3.6, 7.2]),
				"canvas_modulate": Color(0.90, 0.93, 0.97, 1.0),
				"lamp_pos": Vector2(448.0, 316.0),
				"lamp_radius": 330.0,
				"lamp_glow_color": Color(0.95, 0.75, 0.45, 0.26),
				"secondary_glow_pos": Vector2(580.0, 224.0),
				"secondary_glow_radius": 340.0,
				"secondary_glow_color": Color(0.56, 0.69, 0.80, 0.09),
				"vignette_strength": 0.08,
				"grain_amount": 0.008,
				"warm_lift": 0.032,
				"exposure": 1.01,
				"rain_amount": 0.68,
				"rain_time_scale": 0.52,
				"rain_wind_tilt": 0.08,
				"rain_drop_scale": 1.0,
				"rain_highlight_gain": 0.35,
				"rain_tint_color": Color(0.60, 0.72, 0.86, 0.15),
				"fog_amount": 0.36,
				"fog_color": Color(0.84, 0.83, 0.80, 1.0),
				"refraction_px": 1.8,
				"steam_amount": 0.44,
				"steam_rise_speed": 0.28,
				"steam_curl_amp": 0.09,
				"beam_strength": 0.0,
				"beam_tint": Color(0.95, 0.78, 0.52, 1.0),
				"dust_amount": 0.14,
				"dust_speed": 0.05,
				"light_phase": 0,
				"rain_rect": Rect2(140.0, 48.0, 620.0, 380.0),
				"condensation_rect": Rect2(),
				"sunbeam_rect": Rect2(),
				"fallback_top": Color(0.18, 0.27, 0.34, 1.0),
				"fallback_bottom": Color(0.54, 0.45, 0.35, 1.0),
				"steam_sockets": [
					{"anchor": Vector2(0.53, 0.63), "size": Vector2(120.0, 190.0)},
				],
				"props": [
					{"prop_id": "prop_noodle_bowl", "anchor": Vector2(0.53, 0.63), "hit_size": Vector2(148.0, 112.0), "default_state": "hot"},
					{"prop_id": "prop_desk_lamp", "anchor": Vector2(0.35, 0.44), "hit_size": Vector2(124.0, 148.0), "default_state": "mid"},
					{"prop_id": "prop_calendar_note", "anchor": Vector2(0.66, 0.57), "hit_size": Vector2(116.0, 96.0), "default_state": "tucked"},
					{"prop_id": "prop_rain_window", "anchor": Vector2(0.47, 0.35), "hit_size": Vector2(280.0, 220.0), "default_state": "closed_rain"},
				],
			}
		STAGE_COMMUTE_STORE:
			return {
				"stage_id": STAGE_COMMUTE_STORE,
				"is_night": true,
				"lum_floor": 0.22,
				"lum_ceiling": 0.44,
				"default_mood": int(NarrativeTypes.LightingMood.CONVENIENCE_NEON),
				"pulse_mode": &"rain_window_reflection_pulse",
				"parallax_px": PackedFloat32Array([1.0, 2.0, 4.0, 8.0]),
				"canvas_modulate": Color(0.93, 0.94, 0.96, 1.0),
				"lamp_pos": Vector2(665.0, 324.0),
				"lamp_radius": 365.0,
				"lamp_glow_color": Color(1.0, 0.82, 0.54, 0.27),
				# Passing wet streetlamp/headlight reflection sweep across the rainy bus glass.
				"secondary_glow_pos": Vector2(280.0, 250.0),
				"secondary_glow_radius": 290.0,
				"secondary_glow_color": Color(0.94, 0.77, 0.52, 0.11),
				"vignette_strength": 0.08,
				"grain_amount": 0.008,
				"warm_lift": 0.034,
				"exposure": 1.02,
				"rain_amount": 0.72,
				"rain_time_scale": 0.64,
				"rain_wind_tilt": 0.14,
				"rain_drop_scale": 1.05,
				"rain_highlight_gain": 0.42,
				"rain_tint_color": Color(0.56, 0.70, 0.82, 0.17),
				"fog_amount": 0.78,
				"fog_color": Color(0.87, 0.84, 0.79, 1.0),
				"refraction_px": 2.2,
				"steam_amount": 0.46,
				"steam_rise_speed": 0.32,
				"steam_curl_amp": 0.10,
				"beam_strength": 0.0,
				"beam_tint": Color(0.97, 0.83, 0.59, 1.0),
				"dust_amount": 0.12,
				"dust_speed": 0.05,
				"light_phase": 1,
				"rain_rect": Rect2(48.0, 96.0, 410.0, 320.0),
				"condensation_rect": Rect2(486.0, 200.0, 435.0, 246.0),
				"sunbeam_rect": Rect2(),
				"fallback_top": Color(0.19, 0.29, 0.35, 1.0),
				"fallback_bottom": Color(0.58, 0.47, 0.34, 1.0),
				"steam_sockets": [
					{"anchor": Vector2(0.43, 0.62), "size": Vector2(96.0, 152.0)},
				],
				"props": [
					{"prop_id": "prop_tissue_pack", "anchor": Vector2(0.18, 0.72), "hit_size": Vector2(104.0, 86.0), "default_state": "closed"},
					{"prop_id": "prop_veg_bag", "anchor": Vector2(0.16, 0.63), "hit_size": Vector2(124.0, 148.0), "default_state": "seat"},
					{"prop_id": "prop_fog_glass", "anchor": Vector2(0.52, 0.45), "hit_size": Vector2(360.0, 210.0), "default_state": "fogged"},
					{"prop_id": "prop_riceball", "anchor": Vector2(0.48, 0.56), "hit_size": Vector2(110.0, 100.0), "default_state": "case_warm"},
					{"prop_id": "prop_hot_cup", "anchor": Vector2(0.43, 0.62), "hit_size": Vector2(104.0, 118.0), "default_state": "full"},
					{"prop_id": "prop_phone", "anchor": Vector2(0.31, 0.70), "hit_size": Vector2(98.0, 118.0), "default_state": "pocket_dark"},
				],
			}
		STAGE_NIGHT_DESK:
			return {
				"stage_id": STAGE_NIGHT_DESK,
				"is_night": true,
				"lum_floor": 0.24,
				"lum_ceiling": 0.48,
				"default_mood": int(NarrativeTypes.LightingMood.WARM_LAMP),
				"pulse_mode": &"amber_desk_lamp_cone",
				"parallax_px": PackedFloat32Array([0.8, 1.8, 3.8, 7.6]),
				"canvas_modulate": Color(0.98, 0.94, 0.89, 1.0),
				"lamp_pos": Vector2(972.0, 344.0),
				"lamp_radius": 390.0,
				"lamp_glow_color": Color(0.95, 0.75, 0.45, 0.31),
				# Cool aluminum rain-window counterbalance on the left so shadows stay breathable.
				"secondary_glow_pos": Vector2(268.0, 286.0),
				"secondary_glow_radius": 310.0,
				"secondary_glow_color": Color(0.52, 0.66, 0.78, 0.10),
				"vignette_strength": 0.08,
				"grain_amount": 0.008,
				"warm_lift": 0.045,
				"exposure": 1.02,
				"rain_amount": 0.56,
				"rain_time_scale": 0.50,
				"rain_wind_tilt": 0.07,
				"rain_drop_scale": 0.95,
				"rain_highlight_gain": 0.34,
				"rain_tint_color": Color(0.58, 0.70, 0.84, 0.14),
				"fog_amount": 0.42,
				"fog_color": Color(0.85, 0.83, 0.79, 1.0),
				"refraction_px": 2.0,
				"steam_amount": 0.50,
				"steam_rise_speed": 0.30,
				"steam_curl_amp": 0.10,
				# Localized warm desk-lamp dust cone on the right side of the desk.
				"beam_strength": 0.07,
				"beam_tint": Color(0.95, 0.76, 0.47, 1.0),
				"dust_amount": 0.28,
				"dust_speed": 0.05,
				"light_phase": 2,
				"rain_rect": Rect2(),
				"condensation_rect": Rect2(64.0, 64.0, 420.0, 390.0),
				"sunbeam_rect": Rect2(660.0, 176.0, 480.0, 420.0),
				"fallback_top": Color(0.20, 0.28, 0.35, 1.0),
				"fallback_bottom": Color(0.62, 0.48, 0.33, 1.0),
				"steam_sockets": [
					{"anchor": Vector2(0.47, 0.58), "size": Vector2(136.0, 210.0)},
				],
				"props": [
					{"prop_id": "prop_noodle_bowl", "anchor": Vector2(0.47, 0.58), "hit_size": Vector2(148.0, 114.0), "default_state": "hot"},
					{"prop_id": "prop_phone", "anchor": Vector2(0.64, 0.63), "hit_size": Vector2(104.0, 128.0), "default_state": "face_up_unread"},
					{"prop_id": "prop_calendar_note", "anchor": Vector2(0.58, 0.70), "hit_size": Vector2(118.0, 96.0), "default_state": "tucked"},
					{"prop_id": "prop_desk_lamp", "anchor": Vector2(0.78, 0.53), "hit_size": Vector2(136.0, 172.0), "default_state": "mid"},
					{"prop_id": "prop_rain_window", "anchor": Vector2(0.21, 0.44), "hit_size": Vector2(280.0, 260.0), "default_state": "closed_rain"},
					{"prop_id": "prop_radio", "anchor": Vector2(0.31, 0.54), "hit_size": Vector2(124.0, 96.0), "default_state": "off"},
					{"prop_id": "prop_tangerine", "anchor": Vector2(0.38, 0.66), "hit_size": Vector2(92.0, 92.0), "default_state": "whole"},
					{"prop_id": "prop_hot_cup", "anchor": Vector2(0.42, 0.63), "hit_size": Vector2(98.0, 110.0), "default_state": "half"},
				],
			}
		STAGE_HALLWAY_AWNING:
			return {
				"stage_id": STAGE_HALLWAY_AWNING,
				"is_night": true,
				"lum_floor": 0.20,
				"lum_ceiling": 0.44,
				"default_mood": int(NarrativeTypes.LightingMood.RAIN_NIGHT),
				"pulse_mode": &"hallway_sensor_light",
				"parallax_px": PackedFloat32Array([0.8, 1.9, 3.8, 7.6]),
				"canvas_modulate": Color(0.90, 0.92, 0.96, 1.0),
				# Grounded warm-white bulb at A-Zhen's congee stall awning.
				"lamp_pos": Vector2(920.0, 276.0),
				"lamp_radius": 365.0,
				"lamp_glow_color": Color(1.0, 0.91, 0.76, 0.27),
				# Old-building hallway voice-activated bulb + cozy under-door glow.
				"secondary_glow_pos": Vector2(384.0, 240.0),
				"secondary_glow_radius": 300.0,
				"secondary_glow_color": Color(0.95, 0.78, 0.49, 0.22),
				"vignette_strength": 0.09,
				"grain_amount": 0.008,
				"warm_lift": 0.030,
				"exposure": 1.01,
				"rain_amount": 0.46,
				"rain_time_scale": 0.60,
				"rain_wind_tilt": 0.06,
				"rain_drop_scale": 1.0,
				"rain_highlight_gain": 0.32,
				"rain_tint_color": Color(0.58, 0.69, 0.80, 0.14),
				"fog_amount": 0.14,
				"fog_color": Color(0.84, 0.83, 0.79, 1.0),
				"refraction_px": 1.5,
				"steam_amount": 0.60,
				"steam_rise_speed": 0.36,
				"steam_curl_amp": 0.12,
				"beam_strength": 0.0,
				"beam_tint": Color(0.95, 0.84, 0.64, 1.0),
				"dust_amount": 0.12,
				"dust_speed": 0.04,
				"light_phase": 0,
				"rain_rect": Rect2(710.0, 44.0, 510.0, 410.0),
				"condensation_rect": Rect2(),
				"sunbeam_rect": Rect2(),
				"fallback_top": Color(0.18, 0.26, 0.33, 1.0),
				"fallback_bottom": Color(0.55, 0.46, 0.36, 1.0),
				"steam_sockets": [
					{"anchor": Vector2(0.72, 0.49), "size": Vector2(152.0, 236.0)},
					{"anchor": Vector2(0.36, 0.55), "size": Vector2(88.0, 140.0)},
				],
				"props": [
					{"prop_id": "prop_voice_lamp", "anchor": Vector2(0.30, 0.24), "hit_size": Vector2(140.0, 118.0), "default_state": "waking"},
					{"prop_id": "prop_warm_bag", "anchor": Vector2(0.36, 0.55), "hit_size": Vector2(128.0, 152.0), "default_state": "hanging"},
					{"prop_id": "prop_noodle_bowl", "anchor": Vector2(0.72, 0.49), "hit_size": Vector2(150.0, 130.0), "default_state": "hot"},
					{"prop_id": "prop_phone", "anchor": Vector2(0.60, 0.69), "hit_size": Vector2(120.0, 120.0), "default_state": "face_up_unread"},
				],
			}
		STAGE_DUSK_KITCHEN:
			return {
				"stage_id": STAGE_DUSK_KITCHEN,
				"is_night": false,
				"lum_floor": 0.32,
				"lum_ceiling": 0.62,
				"default_mood": int(NarrativeTypes.LightingMood.STEAM_DUSK),
				"pulse_mode": &"honey_sunset_shafts",
				"parallax_px": PackedFloat32Array([0.8, 1.9, 3.8, 7.6]),
				"canvas_modulate": Color(1.0, 0.95, 0.88, 1.0),
				# Warm 2900K range-hood bulb over the cooking corner.
				"lamp_pos": Vector2(540.0, 260.0),
				"lamp_radius": 380.0,
				"lamp_glow_color": Color(1.0, 0.82, 0.54, 0.28),
				# Tangerine dusk sunlight bounce across the doorway threshold.
				"secondary_glow_pos": Vector2(920.0, 410.0),
				"secondary_glow_radius": 340.0,
				"secondary_glow_color": Color(0.96, 0.74, 0.44, 0.14),
				"vignette_strength": 0.07,
				"grain_amount": 0.007,
				"warm_lift": 0.052,
				"exposure": 1.03,
				"rain_amount": 0.0,
				"rain_time_scale": 0.0,
				"rain_wind_tilt": 0.0,
				"rain_drop_scale": 1.0,
				"rain_highlight_gain": 0.0,
				"rain_tint_color": Color(0.62, 0.74, 0.88, 0.0),
				"fog_amount": 0.0,
				"fog_color": Color(0.86, 0.84, 0.80, 1.0),
				"refraction_px": 0.0,
				"steam_amount": 0.54,
				"steam_rise_speed": 0.34,
				"steam_curl_amp": 0.11,
				"beam_strength": 0.16,
				"beam_tint": Color(0.96, 0.78, 0.49, 1.0),
				"dust_amount": 0.34,
				"dust_speed": 0.06,
				"light_phase": 3,
				"rain_rect": Rect2(),
				"condensation_rect": Rect2(),
				"sunbeam_rect": Rect2(96.0, 24.0, 720.0, 560.0),
				"fallback_top": Color(0.70, 0.54, 0.38, 1.0),
				"fallback_bottom": Color(0.66, 0.56, 0.45, 1.0),
				"steam_sockets": [
					{"anchor": Vector2(0.34, 0.47), "size": Vector2(140.0, 220.0)},
					{"anchor": Vector2(0.55, 0.52), "size": Vector2(96.0, 160.0)},
				],
				"props": [
					{"prop_id": "prop_warm_bag", "anchor": Vector2(0.73, 0.61), "hit_size": Vector2(138.0, 164.0), "default_state": "hanging"},
					{"prop_id": "prop_thermos", "anchor": Vector2(0.55, 0.52), "hit_size": Vector2(118.0, 168.0), "default_state": "closed"},
					{"prop_id": "prop_tangerine", "anchor": Vector2(0.81, 0.69), "hit_size": Vector2(102.0, 102.0), "default_state": "whole"},
					{"prop_id": "prop_hot_cup", "anchor": Vector2(0.45, 0.60), "hit_size": Vector2(106.0, 116.0), "default_state": "half"},
					{"prop_id": "prop_calendar_note", "anchor": Vector2(0.66, 0.52), "hit_size": Vector2(110.0, 100.0), "default_state": "tucked"},
					{"prop_id": "prop_noodle_bowl", "anchor": Vector2(0.34, 0.47), "hit_size": Vector2(136.0, 114.0), "default_state": "hot"},
				],
			}
		STAGE_MORNING_WINDOW:
			return {
				"stage_id": STAGE_MORNING_WINDOW,
				"is_night": false,
				"lum_floor": 0.40,
				"lum_ceiling": 0.66,
				"default_mood": int(NarrativeTypes.LightingMood.MORNING_SUN),
				"pulse_mode": &"morning_sunbeam_curtain_drift",
				"parallax_px": PackedFloat32Array([0.8, 1.8, 3.6, 7.2]),
				"canvas_modulate": Color(1.0, 0.99, 0.96, 1.0),
				# Translucent cotton-cloth backlit morning glow (never overexposed white).
				"lamp_pos": Vector2(588.0, 245.0),
				"lamp_radius": 420.0,
				"lamp_glow_color": Color(0.97, 0.85, 0.63, 0.18),
				# Gentle swaying sunlit curtain/breeze luminous veil (drifts <= 4.5 px at 720p).
				"secondary_glow_pos": Vector2(512.0, 260.0),
				"secondary_glow_radius": 380.0,
				"secondary_glow_color": Color(0.98, 0.92, 0.78, 0.14),
				"vignette_strength": 0.05,
				"grain_amount": 0.006,
				"warm_lift": 0.038,
				"exposure": 1.03,
				"rain_amount": 0.0,
				"rain_time_scale": 0.0,
				"rain_wind_tilt": 0.0,
				"rain_drop_scale": 1.0,
				"rain_highlight_gain": 0.0,
				"rain_tint_color": Color(0.62, 0.74, 0.88, 0.0),
				"fog_amount": 0.0,
				"fog_color": Color(0.86, 0.84, 0.80, 1.0),
				"refraction_px": 0.0,
				"steam_amount": 0.34,
				"steam_rise_speed": 0.26,
				"steam_curl_amp": 0.08,
				"beam_strength": 0.19,
				"beam_tint": Color(1.0, 0.94, 0.79, 1.0),
				"dust_amount": 0.44,
				"dust_speed": 0.09,
				"light_phase": 4,
				"rain_rect": Rect2(),
				"condensation_rect": Rect2(),
				"sunbeam_rect": Rect2(120.0, 12.0, 860.0, 620.0),
				"fallback_top": Color(0.64, 0.75, 0.81, 1.0),
				"fallback_bottom": Color(0.82, 0.77, 0.68, 1.0),
				"steam_sockets": [
					{"anchor": Vector2(0.48, 0.60), "size": Vector2(108.0, 176.0)},
				],
				"props": [
					{"prop_id": "prop_rain_window", "anchor": Vector2(0.24, 0.42), "hit_size": Vector2(220.0, 260.0), "default_state": "ajar"},
					{"prop_id": "prop_hot_cup", "anchor": Vector2(0.48, 0.60), "hit_size": Vector2(106.0, 114.0), "default_state": "full"},
					{"prop_id": "prop_calendar_note", "anchor": Vector2(0.64, 0.68), "hit_size": Vector2(118.0, 96.0), "default_state": "open"},
					{"prop_id": "prop_fold_seal", "anchor": Vector2(0.56, 0.67), "hit_size": Vector2(138.0, 124.0), "default_state": "flat"},
				],
			}
		STAGE_RAINY_BALCONY:
			return {
				"stage_id": STAGE_RAINY_BALCONY,
				"is_night": true,
				"lum_floor": 0.22,
				"lum_ceiling": 0.44,
				"default_mood": int(NarrativeTypes.LightingMood.RAIN_NIGHT),
				"pulse_mode": &"balcony_rain_breeze",
				"parallax_px": PackedFloat32Array([0.8, 1.8, 3.8, 7.6]),
				"canvas_modulate": Color(0.90, 0.93, 0.96, 1.0),
				"lamp_pos": Vector2(1024.0, 345.0),
				"lamp_radius": 340.0,
				"lamp_glow_color": Color(0.95, 0.77, 0.48, 0.24),
				"secondary_glow_pos": Vector2(308.0, 288.0),
				"secondary_glow_radius": 320.0,
				"secondary_glow_color": Color(0.54, 0.68, 0.78, 0.11),
				"vignette_strength": 0.08,
				"grain_amount": 0.008,
				"warm_lift": 0.030,
				"exposure": 1.01,
				"rain_amount": 0.70,
				"rain_time_scale": 0.58,
				"rain_wind_tilt": 0.11,
				"rain_drop_scale": 1.0,
				"rain_highlight_gain": 0.36,
				"rain_tint_color": Color(0.58, 0.71, 0.84, 0.15),
				"fog_amount": 0.22,
				"fog_color": Color(0.84, 0.84, 0.81, 1.0),
				"refraction_px": 1.6,
				"steam_amount": 0.0,
				"steam_rise_speed": 0.26,
				"steam_curl_amp": 0.08,
				"beam_strength": 0.0,
				"beam_tint": Color(0.88, 0.92, 0.96, 1.0),
				"dust_amount": 0.10,
				"dust_speed": 0.04,
				"light_phase": 0,
				"rain_rect": Rect2(72.0, 36.0, 680.0, 420.0),
				"condensation_rect": Rect2(),
				"sunbeam_rect": Rect2(),
				"fallback_top": Color(0.18, 0.28, 0.35, 1.0),
				"fallback_bottom": Color(0.48, 0.44, 0.36, 1.0),
				"steam_sockets": [],
				"props": [
					{"prop_id": "prop_rain_window", "anchor": Vector2(0.48, 0.36), "hit_size": Vector2(240.0, 220.0), "default_state": "closed_rain"},
					{"prop_id": "prop_radio", "anchor": Vector2(0.72, 0.62), "hit_size": Vector2(124.0, 96.0), "default_state": "tuned"},
					{"prop_id": "prop_hot_cup", "anchor": Vector2(0.64, 0.68), "hit_size": Vector2(104.0, 114.0), "default_state": "half"},
					{"prop_id": "prop_phone", "anchor": Vector2(0.78, 0.66), "hit_size": Vector2(104.0, 124.0), "default_state": "face_up_unread"},
				],
			}
		STAGE_ALLEY_PARCEL:
			return {
				"stage_id": STAGE_ALLEY_PARCEL,
				"is_night": true,
				"lum_floor": 0.21,
				"lum_ceiling": 0.45,
				"default_mood": int(NarrativeTypes.LightingMood.CONVENIENCE_NEON),
				"pulse_mode": &"alley_locker_glow",
				"parallax_px": PackedFloat32Array([0.9, 1.9, 3.8, 7.6]),
				"canvas_modulate": Color(0.92, 0.94, 0.96, 1.0),
				"lamp_pos": Vector2(742.0, 176.0),
				"lamp_radius": 380.0,
				"lamp_glow_color": Color(0.98, 0.82, 0.52, 0.25),
				"secondary_glow_pos": Vector2(230.0, 302.0),
				"secondary_glow_radius": 240.0,
				"secondary_glow_color": Color(0.68, 0.82, 0.90, 0.13),
				"vignette_strength": 0.08,
				"grain_amount": 0.008,
				"warm_lift": 0.032,
				"exposure": 1.01,
				"rain_amount": 0.54,
				"rain_time_scale": 0.56,
				"rain_wind_tilt": 0.08,
				"rain_drop_scale": 0.95,
				"rain_highlight_gain": 0.34,
				"rain_tint_color": Color(0.58, 0.70, 0.82, 0.14),
				"fog_amount": 0.18,
				"fog_color": Color(0.84, 0.83, 0.79, 1.0),
				"refraction_px": 1.6,
				"steam_amount": 0.38,
				"steam_rise_speed": 0.28,
				"steam_curl_amp": 0.09,
				"beam_strength": 0.0,
				"beam_tint": Color(0.96, 0.82, 0.56, 1.0),
				"dust_amount": 0.12,
				"dust_speed": 0.04,
				"light_phase": 1,
				"rain_rect": Rect2(440.0, 32.0, 760.0, 420.0),
				"condensation_rect": Rect2(),
				"sunbeam_rect": Rect2(),
				"fallback_top": Color(0.19, 0.28, 0.35, 1.0),
				"fallback_bottom": Color(0.54, 0.46, 0.36, 1.0),
				"steam_sockets": [
					{"anchor": Vector2(0.66, 0.62), "size": Vector2(96.0, 148.0)},
				],
				"props": [
					{"prop_id": "prop_warm_bag", "anchor": Vector2(0.56, 0.66), "hit_size": Vector2(128.0, 150.0), "default_state": "held"},
					{"prop_id": "prop_hot_cup", "anchor": Vector2(0.66, 0.62), "hit_size": Vector2(104.0, 114.0), "default_state": "full"},
					{"prop_id": "prop_phone", "anchor": Vector2(0.30, 0.64), "hit_size": Vector2(104.0, 124.0), "default_state": "face_up_unread"},
					{"prop_id": "prop_calendar_note", "anchor": Vector2(0.25, 0.56), "hit_size": Vector2(110.0, 96.0), "default_state": "open"},
				],
			}
		STAGE_MIDNIGHT_KITCHEN:
			return {
				"stage_id": STAGE_MIDNIGHT_KITCHEN,
				"is_night": true,
				"lum_floor": 0.24,
				"lum_ceiling": 0.48,
				"default_mood": int(NarrativeTypes.LightingMood.WARM_LAMP),
				"pulse_mode": &"midnight_kettle_warmth",
				"parallax_px": PackedFloat32Array([0.8, 1.8, 3.8, 7.4]),
				"canvas_modulate": Color(0.98, 0.94, 0.89, 1.0),
				"lamp_pos": Vector2(665.0, 202.0),
				"lamp_radius": 380.0,
				"lamp_glow_color": Color(0.98, 0.79, 0.48, 0.29),
				"secondary_glow_pos": Vector2(742.0, 388.0),
				"secondary_glow_radius": 220.0,
				"secondary_glow_color": Color(1.0, 0.74, 0.42, 0.14),
				"vignette_strength": 0.08,
				"grain_amount": 0.008,
				"warm_lift": 0.044,
				"exposure": 1.02,
				"rain_amount": 0.42,
				"rain_time_scale": 0.48,
				"rain_wind_tilt": 0.06,
				"rain_drop_scale": 0.95,
				"rain_highlight_gain": 0.30,
				"rain_tint_color": Color(0.58, 0.70, 0.82, 0.12),
				"fog_amount": 0.20,
				"fog_color": Color(0.86, 0.84, 0.80, 1.0),
				"refraction_px": 1.6,
				"steam_amount": 0.56,
				"steam_rise_speed": 0.34,
				"steam_curl_amp": 0.11,
				"beam_strength": 0.04,
				"beam_tint": Color(0.96, 0.78, 0.48, 1.0),
				"dust_amount": 0.20,
				"dust_speed": 0.04,
				"light_phase": 2,
				"rain_rect": Rect2(860.0, 64.0, 340.0, 310.0),
				"condensation_rect": Rect2(),
				"sunbeam_rect": Rect2(),
				"fallback_top": Color(0.21, 0.28, 0.34, 1.0),
				"fallback_bottom": Color(0.60, 0.48, 0.34, 1.0),
				"steam_sockets": [
					{"anchor": Vector2(0.58, 0.50), "size": Vector2(124.0, 196.0)},
					{"anchor": Vector2(0.31, 0.72), "size": Vector2(104.0, 168.0)},
				],
				"props": [
					{"prop_id": "prop_hot_cup", "anchor": Vector2(0.31, 0.72), "hit_size": Vector2(106.0, 116.0), "default_state": "full"},
					{"prop_id": "prop_thermos", "anchor": Vector2(0.58, 0.50), "hit_size": Vector2(122.0, 168.0), "default_state": "lid_open"},
					{"prop_id": "prop_noodle_bowl", "anchor": Vector2(0.44, 0.62), "hit_size": Vector2(142.0, 116.0), "default_state": "hot"},
					{"prop_id": "prop_calendar_note", "anchor": Vector2(0.18, 0.36), "hit_size": Vector2(114.0, 96.0), "default_state": "tucked"},
				],
			}
		STAGE_KEEPSAKE_WORKBENCH:
			return {
				"stage_id": STAGE_KEEPSAKE_WORKBENCH,
				"is_night": false,
				"lum_floor": 0.40,
				"lum_ceiling": 0.66,
				"default_mood": int(NarrativeTypes.LightingMood.MORNING_SUN),
				"pulse_mode": &"workbench_morning_dust",
				"parallax_px": PackedFloat32Array([0.7, 1.6, 3.4, 6.8]),
				"canvas_modulate": Color(1.0, 0.99, 0.95, 1.0),
				"lamp_pos": Vector2(640.0, 230.0),
				"lamp_radius": 420.0,
				"lamp_glow_color": Color(0.98, 0.88, 0.66, 0.18),
				"secondary_glow_pos": Vector2(760.0, 360.0),
				"secondary_glow_radius": 360.0,
				"secondary_glow_color": Color(0.99, 0.93, 0.78, 0.14),
				"vignette_strength": 0.05,
				"grain_amount": 0.006,
				"warm_lift": 0.038,
				"exposure": 1.03,
				"rain_amount": 0.0,
				"rain_time_scale": 0.0,
				"rain_wind_tilt": 0.0,
				"rain_drop_scale": 1.0,
				"rain_highlight_gain": 0.0,
				"rain_tint_color": Color(0.62, 0.74, 0.88, 0.0),
				"fog_amount": 0.0,
				"fog_color": Color(0.86, 0.84, 0.80, 1.0),
				"refraction_px": 0.0,
				"steam_amount": 0.32,
				"steam_rise_speed": 0.25,
				"steam_curl_amp": 0.08,
				"beam_strength": 0.18,
				"beam_tint": Color(1.0, 0.94, 0.79, 1.0),
				"dust_amount": 0.42,
				"dust_speed": 0.08,
				"light_phase": 4,
				"rain_rect": Rect2(),
				"condensation_rect": Rect2(),
				"sunbeam_rect": Rect2(140.0, 16.0, 840.0, 600.0),
				"fallback_top": Color(0.66, 0.76, 0.80, 1.0),
				"fallback_bottom": Color(0.82, 0.76, 0.67, 1.0),
				"steam_sockets": [
					{"anchor": Vector2(0.26, 0.60), "size": Vector2(104.0, 168.0)},
				],
				"props": [
					{"prop_id": "prop_fold_seal", "anchor": Vector2(0.84, 0.56), "hit_size": Vector2(138.0, 124.0), "default_state": "flat"},
					{"prop_id": "prop_calendar_note", "anchor": Vector2(0.66, 0.64), "hit_size": Vector2(118.0, 96.0), "default_state": "open"},
					{"prop_id": "prop_hot_cup", "anchor": Vector2(0.26, 0.60), "hit_size": Vector2(106.0, 114.0), "default_state": "full"},
					{"prop_id": "prop_tangerine", "anchor": Vector2(0.36, 0.66), "hit_size": Vector2(96.0, 96.0), "default_state": "whole"},
				],
			}
		_:
			return get_preset(STAGE_TITLE)


## Evaluates deterministic per-frame live atmospheric motion for the active scene preset.
## Periods divide 3600s cleanly; reduced_motion freezes all animation to neutral 1.0 / 0.0.
static func evaluate_live_pulse(
	preset: Dictionary[String, Variant],
	elapsed_sec: float,
	reduced_motion: bool
) -> Dictionary[String, float]:
	if reduced_motion or preset.is_empty():
		return {
			"lamp_alpha_mult": 1.0,
			"secondary_alpha_mult": 1.0,
			"secondary_offset_x": 0.0,
			"secondary_offset_y": 0.0,
			"beam_strength_mult": 1.0,
			"steam_mult": 1.0,
		}

	var mode: StringName = StringName(String(preset.get("pulse_mode", "window_warm_breath")))
	var t: float = fmod(maxf(elapsed_sec, 0.0), 3600.0)

	match mode:
		&"window_warm_breath":
			# Scene 00: Calm 8s amber desk-lamp breath + quiet cool rain air.
			var phase: float = (t / 8.0) * TAU
			return {
				"lamp_alpha_mult": 1.0 + 0.035 * sin(phase),
				"secondary_alpha_mult": 1.0 + 0.06 * cos(phase * 0.5),
				"secondary_offset_x": 0.0,
				"secondary_offset_y": 0.0,
				"beam_strength_mult": 1.0,
				"steam_mult": 1.0 + 0.04 * sin(phase * 0.5),
			}
		&"rain_window_reflection_pulse":
			# Scene 01: Soft passing streetlight/bus reflection pulse across wet glass (12s loop).
			var cycle: float = fmod(t, 12.0) / 12.0
			var pass_bell: float = exp(-pow((cycle - 0.36) / 0.12, 2.0))
			var sweep_x: float = (cycle - 0.36) * 140.0
			var sweep_y: float = sin(cycle * TAU) * 4.0
			return {
				"lamp_alpha_mult": 1.0 + 0.025 * sin((t / 6.0) * TAU),
				"secondary_alpha_mult": 0.65 + 0.70 * pass_bell,
				"secondary_offset_x": clampf(sweep_x, -44.0, 44.0),
				"secondary_offset_y": sweep_y,
				"beam_strength_mult": 1.0,
				"steam_mult": 1.0 + 0.04 * sin((t / 10.0) * TAU),
			}
		&"amber_desk_lamp_cone":
			# Scene 02: Grounded 2700K incandescent warmth with micro thermal drift (10s period).
			var phase2: float = (t / 10.0) * TAU
			return {
				"lamp_alpha_mult": 1.0 + 0.025 * sin(phase2) + 0.01 * sin(phase2 * 2.0),
				"secondary_alpha_mult": 1.0 + 0.05 * cos((t / 12.0) * TAU),
				"secondary_offset_x": 0.0,
				"secondary_offset_y": 0.0,
				"beam_strength_mult": 1.0 + 0.04 * sin(phase2),
				"steam_mult": 1.0 + 0.05 * sin((t / 9.0) * TAU),
			}
		&"hallway_sensor_light":
			# Scene 03: Old-building stairwell sensor lamp — single gentle <=6% micro-dip every 9s,
			# ZERO horror strobe; warm awning bulb & congee steam stay reassuringly steady.
			var cycle3: float = fmod(t, 9.0)
			var sensor_dip: float = 0.0
			if cycle3 > 4.20 and cycle3 < 4.32:
				var local_u: float = (cycle3 - 4.20) / 0.12
				sensor_dip = -0.06 * sin(local_u * PI)
			var steady_hum: float = 0.015 * sin((t / 6.0) * TAU)
			return {
				"lamp_alpha_mult": 1.0 + steady_hum,
				"secondary_alpha_mult": clampf(1.0 + sensor_dip + steady_hum, 0.92, 1.04),
				"secondary_offset_x": 0.0,
				"secondary_offset_y": 0.0,
				"beam_strength_mult": 1.0,
				"steam_mult": 1.0 + 0.07 * sin((t / 8.0) * TAU),
			}
		&"honey_sunset_shafts":
			# Scene 04: Late Sunday honey-orange sunset shafts gently breathing behind slow clouds (15s).
			var phase4: float = (t / 15.0) * TAU
			return {
				"lamp_alpha_mult": 1.0 + 0.02 * sin((t / 10.0) * TAU),
				"secondary_alpha_mult": 1.0 + 0.08 * sin(phase4),
				"secondary_offset_x": sin(phase4) * 3.0,
				"secondary_offset_y": cos(phase4) * 1.5,
				"beam_strength_mult": 1.0 + 0.05 * sin(phase4),
				"steam_mult": 1.0 + 0.05 * sin((t / 8.0) * TAU),
			}
		&"morning_sunbeam_curtain_drift":
			# Scene 05: Golden morning sunbeam + gentle translucent cotton curtain breeze (<= 4.5 px).
			var phase5: float = (t / 8.0) * TAU
			var slow5: float = (t / 12.0) * TAU
			var curtain_dx: float = clampf(sin(phase5) * 3.6 + sin(slow5) * 0.9, -4.5, 4.5)
			var curtain_dy: float = clampf(cos(phase5) * 1.4, -2.0, 2.0)
			return {
				"lamp_alpha_mult": 1.0 + 0.03 * sin(slow5),
				"secondary_alpha_mult": 1.0 + 0.06 * sin(phase5),
				"secondary_offset_x": curtain_dx,
				"secondary_offset_y": curtain_dy,
				"beam_strength_mult": 1.0 + 0.045 * sin(phase5),
				"steam_mult": 1.0 + 0.04 * cos(slow5),
			}
		&"balcony_rain_breeze":
			# Scene 06: Rainy balcony pothos & wet shirts swaying softly (<= 4.0 px) under room light spill.
			var phase6: float = (t / 10.0) * TAU
			return {
				"lamp_alpha_mult": 1.0 + 0.03 * sin(phase6),
				"secondary_alpha_mult": 1.0 + 0.07 * cos(phase6 * 0.5),
				"secondary_offset_x": clampf(sin(phase6) * 3.8, -4.0, 4.0),
				"secondary_offset_y": clampf(cos(phase6) * 1.5, -2.0, 2.0),
				"beam_strength_mult": 1.0,
				"steam_mult": 1.0,
			}
		&"alley_locker_glow":
			# Scene 07: Rain-washed residential alley streetlight + gentle parcel-locker screen breath.
			var phase7: float = (t / 10.0) * TAU
			return {
				"lamp_alpha_mult": 1.0 + 0.025 * sin(phase7),
				"secondary_alpha_mult": 1.0 + 0.05 * sin(phase7 * 2.0),
				"secondary_offset_x": 0.0,
				"secondary_offset_y": 0.0,
				"beam_strength_mult": 1.0,
				"steam_mult": 1.0 + 0.05 * sin(phase7),
			}
		&"midnight_kettle_warmth":
			# Scene 08: Midnight kitchen corner with cozy under-cabinet glow + steady boiling kettle steam.
			var phase8: float = (t / 8.0) * TAU
			return {
				"lamp_alpha_mult": 1.0 + 0.025 * sin(phase8),
				"secondary_alpha_mult": 1.0 + 0.06 * sin(phase8 * 1.5),
				"secondary_offset_x": 0.0,
				"secondary_offset_y": 0.0,
				"beam_strength_mult": 1.0,
				"steam_mult": 1.0 + 0.08 * sin(phase8),
			}
		&"workbench_morning_dust":
			# Scene 09: Golden morning keepsake workbench sunbeam + gentle dust & paper light breath.
			var phase9: float = (t / 12.0) * TAU
			return {
				"lamp_alpha_mult": 1.0 + 0.03 * sin(phase9),
				"secondary_alpha_mult": 1.0 + 0.05 * cos(phase9),
				"secondary_offset_x": clampf(sin(phase9) * 3.2, -3.5, 3.5),
				"secondary_offset_y": clampf(cos(phase9) * 1.2, -1.5, 1.5),
				"beam_strength_mult": 1.0 + 0.045 * sin(phase9),
				"steam_mult": 1.0 + 0.04 * cos(phase9),
			}
		_:
			return {
				"lamp_alpha_mult": 1.0,
				"secondary_alpha_mult": 1.0,
				"secondary_offset_x": 0.0,
				"secondary_offset_y": 0.0,
				"beam_strength_mult": 1.0,
				"steam_mult": 1.0,
			}


## Validates that a preset honors every canonical luminance, shadow-floor, and shader cap.
static func validate_preset_bounds(preset: Dictionary[String, Variant]) -> bool:
	var is_night: bool = bool(preset.get("is_night", true))
	var lum_floor: float = float(preset.get("lum_floor", 0.0))
	var lum_ceiling: float = float(preset.get("lum_ceiling", 1.0))
	if is_night and lum_floor < NIGHT_LUM_FLOOR:
		return false
	if (not is_night) and lum_ceiling > DAY_LUM_CEILING:
		return false

	var mod_var: Variant = preset.get("canvas_modulate", Color.BLACK)
	if not (mod_var is Color):
		return false
	var mod_c: Color = mod_var
	if mod_c.r < LightingDirector.MIN_MODULATE_CHANNEL \
			or mod_c.g < LightingDirector.MIN_MODULATE_CHANNEL \
			or mod_c.b < LightingDirector.MIN_MODULATE_CHANNEL:
		return false

	var top_var: Variant = preset.get("fallback_top", Color.BLACK)
	if not (top_var is Color):
		return false
	var top_c: Color = top_var
	if top_c.r < SHADOW_FLOOR_R or top_c.g < SHADOW_FLOOR_G or top_c.b < SHADOW_FLOOR_B:
		return false

	if float(preset.get("vignette_strength", 1.0)) > LightingDirector.MAX_VIGNETTE_STRENGTH:
		return false
	if float(preset.get("grain_amount", 1.0)) > LightingDirector.MAX_GRAIN_AMOUNT:
		return false
	if float(preset.get("beam_strength", 1.0)) > LightingDirector.MAX_BEAM_STRENGTH:
		return false

	var sockets_var: Variant = preset.get("steam_sockets", [])
	if sockets_var is Array and (sockets_var as Array).size() > 2:
		return false

	return true
