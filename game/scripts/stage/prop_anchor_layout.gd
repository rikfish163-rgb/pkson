class_name PropAnchorLayout
extends RefCounted

const DESIGN_SIZE: Vector2 = Vector2(1280.0, 720.0)
const SUBTITLE_SAFE_Y_MAX: float = 0.84
const V10_SUBTITLE_SAFE_Y_MAX: float = 0.78
const UTILITY_CORNER_X_MIN: float = 0.90
const UTILITY_CORNER_Y_MAX: float = 0.12

const SCENE_00_TITLE_WARM_WINDOW: String = "scene_00_title_warm_window"
const SCENE_01_RAIN_COMMUTE_STORE: String = "scene_01_rain_commute_store"
const SCENE_02_APT_NIGHT_DESK: String = "scene_02_apt_night_desk"
const SCENE_03_HALLWAY_OUTAGE_AWNING: String = "scene_03_hallway_outage_awning"
const SCENE_04_DUSK_DOORWAY_KITCHEN: String = "scene_04_dusk_doorway_kitchen"
const SCENE_05_MORNING_OPEN_WINDOW: String = "scene_05_morning_open_window"
const SCENE_06_RAINY_BALCONY_POTHOS: String = "scene_06_rainy_balcony_pothos"
const SCENE_07_ALLEY_PARCEL_BENCH: String = "scene_07_alley_parcel_bench"
const SCENE_08_MIDNIGHT_KITCHEN_CORNER: String = "scene_08_midnight_kitchen_corner"
const SCENE_09_KEEPSAKE_DESK_WORKBENCH: String = "scene_09_keepsake_desk_workbench"

const PROP_BUS_CARD: String = "prop_bus_card"
const PROP_CLOTHES_POLE: String = "prop_clothes_pole"
const PROP_GARLIC_CLOVES: String = "prop_garlic_cloves"
const PROP_GINGER_MUG: String = "prop_ginger_mug"
const PROP_HOUSE_KEYS: String = "prop_house_keys"
const PROP_KETTLE: String = "prop_kettle"
const PROP_NIGHTLIGHT: String = "prop_nightlight"
const PROP_OSMANTHUS_BOOKMARK: String = "prop_osmanthus_bookmark"
const PROP_PARCEL_BOX: String = "prop_parcel_box"
const PROP_POTHOS_POT: String = "prop_pothos_pot"
const PROP_SLIPPERS: String = "prop_slippers"
const PROP_STEAMED_BUN: String = "prop_steamed_bun"
const PROP_STRAY_CAT: String = "prop_stray_cat"
const PROP_WATERING_CAN: String = "prop_watering_can"
const PROP_WAX_STAMP_TOOL: String = "prop_wax_stamp_tool"
const PROP_WONTON_BOX: String = "prop_wonton_box"

const PROP_TISSUE_PACK: String = "prop_tissue_pack"
const PROP_VEG_BAG: String = "prop_veg_bag"
const PROP_FOG_GLASS: String = "prop_fog_glass"
const PROP_RICEBALL: String = "prop_riceball"
const PROP_PHONE: String = "prop_phone"
const PROP_RAIN_WINDOW: String = "prop_rain_window"
const PROP_VOICE_LAMP: String = "prop_voice_lamp"
const PROP_WARM_BAG: String = "prop_warm_bag"
const PROP_CALENDAR_NOTE: String = "prop_calendar_note"
const PROP_HOT_CUP: String = "prop_hot_cup"
const PROP_NOODLE_BOWL: String = "prop_noodle_bowl"
const PROP_TANGERINE: String = "prop_tangerine"
const PROP_RADIO: String = "prop_radio"
const PROP_DESK_LAMP: String = "prop_desk_lamp"
const PROP_THERMOS: String = "prop_thermos"
const PROP_FOLD_SEAL: String = "prop_fold_seal"
const SAFE_EPSILON: float = 0.00001

class PropAnchorSpec extends RefCounted:
	var prop_id: String = ""
	var anchor_norm: Vector2 = Vector2(0.5, 0.5)
	var hitbox_norm: Vector2 = Vector2(0.1, 0.1)
	var pivot_ratio: Vector2 = Vector2(0.5, 0.5)
	var z_order: int = 20

	func _init(
		p_prop_id: String,
		p_anchor_norm: Vector2,
		p_hitbox_norm: Vector2,
		p_z_order: int,
		p_pivot_ratio: Vector2 = Vector2(0.5, 0.5)
	) -> void:
		prop_id = p_prop_id
		anchor_norm = p_anchor_norm
		hitbox_norm = p_hitbox_norm
		z_order = p_z_order
		pivot_ratio = p_pivot_ratio

var _scene_specs: Dictionary[String, Array] = {}
var _v10_scene_specs: Dictionary[String, Array] = {}


func _init() -> void:
	_scene_specs = _build_canonical_scene_specs()
	_v10_scene_specs = _build_v10_scene_specs()


static func get_v10_scene_ids() -> PackedStringArray:
	return PackedStringArray([
		SCENE_00_TITLE_WARM_WINDOW,
		SCENE_01_RAIN_COMMUTE_STORE,
		SCENE_02_APT_NIGHT_DESK,
		SCENE_03_HALLWAY_OUTAGE_AWNING,
		SCENE_04_DUSK_DOORWAY_KITCHEN,
		SCENE_05_MORNING_OPEN_WINDOW,
		SCENE_06_RAINY_BALCONY_POTHOS,
		SCENE_07_ALLEY_PARCEL_BENCH,
		SCENE_08_MIDNIGHT_KITCHEN_CORNER,
		SCENE_09_KEEPSAKE_DESK_WORKBENCH,
	])


static func get_v10_prop_ids() -> PackedStringArray:
	return PackedStringArray([
		PROP_BUS_CARD,
		PROP_CLOTHES_POLE,
		PROP_GARLIC_CLOVES,
		PROP_GINGER_MUG,
		PROP_HOUSE_KEYS,
		PROP_KETTLE,
		PROP_NIGHTLIGHT,
		PROP_OSMANTHUS_BOOKMARK,
		PROP_PARCEL_BOX,
		PROP_POTHOS_POT,
		PROP_SLIPPERS,
		PROP_STEAMED_BUN,
		PROP_STRAY_CAT,
		PROP_WATERING_CAN,
		PROP_WAX_STAMP_TOOL,
		PROP_WONTON_BOX,
	])


static func get_canonical_scene_ids() -> PackedStringArray:
	return PackedStringArray([
		SCENE_00_TITLE_WARM_WINDOW,
		SCENE_01_RAIN_COMMUTE_STORE,
		SCENE_02_APT_NIGHT_DESK,
		SCENE_03_HALLWAY_OUTAGE_AWNING,
		SCENE_04_DUSK_DOORWAY_KITCHEN,
		SCENE_05_MORNING_OPEN_WINDOW,
	])


static func get_canonical_prop_ids() -> PackedStringArray:
	return PackedStringArray([
		PROP_TISSUE_PACK,
		PROP_VEG_BAG,
		PROP_FOG_GLASS,
		PROP_RICEBALL,
		PROP_PHONE,
		PROP_RAIN_WINDOW,
		PROP_VOICE_LAMP,
		PROP_WARM_BAG,
		PROP_CALENDAR_NOTE,
		PROP_HOT_CUP,
		PROP_NOODLE_BOWL,
		PROP_TANGERINE,
		PROP_RADIO,
		PROP_DESK_LAMP,
		PROP_THERMOS,
		PROP_FOLD_SEAL,
	])


func get_anchors_for_scene(scene_id: String, viewport_size: Vector2) -> Dictionary:
	var normalized_id: String = scene_id.strip_edges()
	if not _scene_specs.has(normalized_id):
		return {}

	var safe_viewport: Vector2 = viewport_size
	if safe_viewport.x <= 0.0 or safe_viewport.y <= 0.0:
		safe_viewport = DESIGN_SIZE

	var specs: Array = _scene_specs[normalized_id]
	var result: Dictionary = {}
	for item: Variant in specs:
		if not (item is PropAnchorSpec):
			continue
		var spec: PropAnchorSpec = item
		var clamped_norm: Rect2 = clamp_normalized_rect(spec.anchor_norm, spec.hitbox_norm)
		var pivot_norm: Vector2 = Vector2(
			clamped_norm.position.x + clamped_norm.size.x * clampf(spec.pivot_ratio.x, 0.0, 1.0),
			clamped_norm.position.y + clamped_norm.size.y * clampf(spec.pivot_ratio.y, 0.0, 1.0)
		)
		var pixel_rect: Rect2 = _norm_rect_to_pixel_rect(clamped_norm, safe_viewport)
		var pixel_pivot: Vector2 = _norm_point_to_pixel_point(pivot_norm, pixel_rect, safe_viewport)
		result[spec.prop_id] = {
			"prop_id": spec.prop_id,
			"rect": pixel_rect,
			"pivot": pixel_pivot,
			"z_order": spec.z_order,
			"anchor_norm": pivot_norm,
			"hitbox_norm": clamped_norm.size,
			"rect_norm": clamped_norm,
		}
	return result


func get_scenes_for_prop(prop_id: String) -> PackedStringArray:
	var scenes: PackedStringArray = PackedStringArray()
	for scene_id: String in get_canonical_scene_ids():
		var specs: Array = _scene_specs.get(scene_id, [])
		for item: Variant in specs:
			if item is PropAnchorSpec:
				var spec: PropAnchorSpec = item
				if spec.prop_id == prop_id:
					scenes.append(scene_id)
					break
	return scenes


func get_v10_anchors_for_scene(scene_id: String, viewport_size: Vector2) -> Dictionary:
	var normalized_id: String = scene_id.strip_edges()
	var safe_viewport: Vector2 = viewport_size
	if safe_viewport.x <= 0.0 or safe_viewport.y <= 0.0:
		safe_viewport = DESIGN_SIZE

	var result: Dictionary = {}
	var combined_specs: Array = []
	if _scene_specs.has(normalized_id):
		for item: Variant in _scene_specs[normalized_id]:
			combined_specs.append(item)
	if _v10_scene_specs.has(normalized_id):
		for item: Variant in _v10_scene_specs[normalized_id]:
			combined_specs.append(item)

	for item: Variant in combined_specs:
		if not (item is PropAnchorSpec):
			continue
		var spec: PropAnchorSpec = item
		var clamped_norm: Rect2 = clamp_normalized_rect_with_y(
			spec.anchor_norm,
			spec.hitbox_norm,
			V10_SUBTITLE_SAFE_Y_MAX
		)
		var pivot_norm: Vector2 = Vector2(
			clamped_norm.position.x + clamped_norm.size.x * clampf(spec.pivot_ratio.x, 0.0, 1.0),
			clamped_norm.position.y + clamped_norm.size.y * clampf(spec.pivot_ratio.y, 0.0, 1.0)
		)
		var pixel_rect: Rect2 = _norm_rect_to_pixel_rect(clamped_norm, safe_viewport)
		var pixel_pivot: Vector2 = _norm_point_to_pixel_point(pivot_norm, pixel_rect, safe_viewport)
		result[spec.prop_id] = {
			"prop_id": spec.prop_id,
			"rect": pixel_rect,
			"pivot": pixel_pivot,
			"z_order": spec.z_order,
			"anchor_norm": pivot_norm,
			"hitbox_norm": clamped_norm.size,
			"rect_norm": clamped_norm,
		}
	return result


static func clamp_normalized_rect(anchor_norm: Vector2, hitbox_norm: Vector2) -> Rect2:
	return clamp_normalized_rect_with_y(anchor_norm, hitbox_norm, SUBTITLE_SAFE_Y_MAX)


static func clamp_normalized_rect_with_y(
	anchor_norm: Vector2,
	hitbox_norm: Vector2,
	max_y_norm: float
) -> Rect2:
	var width: float = clampf(hitbox_norm.x, 0.01, 1.0)
	var height: float = clampf(hitbox_norm.y, 0.01, max_y_norm)
	var pos_x: float = clampf(anchor_norm.x - width * 0.5, 0.0, 1.0 - width)
	var pos_y: float = clampf(anchor_norm.y - height * 0.5, 0.0, max_y_norm - height)

	if pos_x + width > UTILITY_CORNER_X_MIN and pos_y < UTILITY_CORNER_Y_MAX:
		var can_shift_left: bool = UTILITY_CORNER_X_MIN - width >= 0.0
		var can_shift_down: bool = UTILITY_CORNER_Y_MAX + height <= max_y_norm
		var shift_left_cost: float = (pos_x + width) - UTILITY_CORNER_X_MIN
		var shift_down_cost: float = UTILITY_CORNER_Y_MAX - pos_y
		if can_shift_left and (not can_shift_down or shift_left_cost <= shift_down_cost):
			pos_x = UTILITY_CORNER_X_MIN - width
		elif can_shift_down:
			pos_y = UTILITY_CORNER_Y_MAX
		else:
			width = minf(width, UTILITY_CORNER_X_MIN)
			pos_x = UTILITY_CORNER_X_MIN - width

	return Rect2(Vector2(pos_x, pos_y), Vector2(width, height))


func validate_all_v10_layouts() -> Array[String]:
	var errors: Array[String] = []
	var covered_v10: Dictionary[String, bool] = {}
	for scene_id: String in get_v10_scene_ids():
		var anchors: Dictionary = get_v10_anchors_for_scene(scene_id, DESIGN_SIZE)
		if anchors.is_empty():
			errors.append("Empty v10 anchor set for scene: %s" % scene_id)
			continue
		for prop_key: Variant in anchors.keys():
			var prop_id: String = String(prop_key)
			covered_v10[prop_id] = true
			var raw_entry: Variant = anchors[prop_key]
			if raw_entry is Dictionary:
				var entry: Dictionary = raw_entry
				var raw_rect: Variant = entry.get("rect_norm", Rect2())
				if raw_rect is Rect2:
					var rect_norm: Rect2 = raw_rect
					if rect_norm.end.y > V10_SUBTITLE_SAFE_Y_MAX + SAFE_EPSILON:
						errors.append("v10 y<=0.78 violation for %s in %s: %s" % [prop_id, scene_id, str(rect_norm)])
					if not is_rect_in_safe_zone(rect_norm):
						errors.append("v10 safe-zone violation for %s in %s: %s" % [prop_id, scene_id, str(rect_norm)])
	for v10_prop: String in get_v10_prop_ids():
		if not covered_v10.has(v10_prop):
			errors.append("Missing v10 prop across all 10 scenes: %s" % v10_prop)
	return errors


static func is_rect_in_safe_zone(rect_norm: Rect2) -> bool:
	if rect_norm.size.x <= 0.0 or rect_norm.size.y <= 0.0:
		return false
	if rect_norm.position.x < -SAFE_EPSILON or rect_norm.position.y < -SAFE_EPSILON:
		return false
	if rect_norm.end.x > 1.0 + SAFE_EPSILON or rect_norm.end.y > SUBTITLE_SAFE_Y_MAX + SAFE_EPSILON:
		return false
	if rect_norm.end.x > UTILITY_CORNER_X_MIN + SAFE_EPSILON and rect_norm.position.y < UTILITY_CORNER_Y_MAX - SAFE_EPSILON:
		return false
	return true


func validate_all_layouts() -> Array[String]:
	var errors: Array[String] = []
	var covered_props: Dictionary[String, bool] = {}
	for scene_id: String in get_canonical_scene_ids():
		var anchors: Dictionary = get_anchors_for_scene(scene_id, DESIGN_SIZE)
		if anchors.is_empty():
			errors.append("Empty anchor set for scene: %s" % scene_id)
			continue
		for prop_key: Variant in anchors.keys():
			var prop_id: String = String(prop_key)
			covered_props[prop_id] = true
			var raw_entry: Variant = anchors[prop_key]
			if raw_entry is Dictionary:
				var entry: Dictionary = raw_entry
				var raw_rect: Variant = entry.get("rect_norm", Rect2())
				if raw_rect is Rect2:
					var rect_norm: Rect2 = raw_rect
					if not is_rect_in_safe_zone(rect_norm):
						errors.append("Safe-zone violation for %s in %s: %s" % [prop_id, scene_id, str(rect_norm)])
	for canonical_prop: String in get_canonical_prop_ids():
		if not covered_props.has(canonical_prop):
			errors.append("Missing canonical prop across all scenes: %s" % canonical_prop)
	return errors


static func _norm_rect_to_pixel_rect(rect_norm: Rect2, viewport_size: Vector2) -> Rect2:
	var max_y_px: float = floorf(SUBTITLE_SAFE_Y_MAX * viewport_size.y)
	var util_x_px: float = floorf(UTILITY_CORNER_X_MIN * viewport_size.x)
	var util_y_px: float = ceilf(UTILITY_CORNER_Y_MAX * viewport_size.y)

	var left_px: float = floorf(rect_norm.position.x * viewport_size.x)
	var top_px: float = floorf(rect_norm.position.y * viewport_size.y)
	var right_px: float = ceilf(rect_norm.end.x * viewport_size.x)
	var bottom_px: float = ceilf(rect_norm.end.y * viewport_size.y)

	left_px = clampf(left_px, 0.0, viewport_size.x - 1.0)
	top_px = clampf(top_px, 0.0, max_y_px - 1.0)
	right_px = clampf(right_px, left_px + 1.0, viewport_size.x)
	bottom_px = clampf(bottom_px, top_px + 1.0, max_y_px)

	if right_px > util_x_px and top_px < util_y_px:
		if util_x_px - (right_px - left_px) >= 0.0:
			var width_px: float = right_px - left_px
			right_px = util_x_px
			left_px = right_px - width_px
		else:
			var height_px: float = bottom_px - top_px
			top_px = util_y_px
			bottom_px = minf(top_px + height_px, max_y_px)

	return Rect2(Vector2(left_px, top_px), Vector2(right_px - left_px, bottom_px - top_px))


static func _norm_point_to_pixel_point(point_norm: Vector2, pixel_rect: Rect2, viewport_size: Vector2) -> Vector2:
	var px_x: float = roundf(point_norm.x * viewport_size.x)
	var px_y: float = roundf(point_norm.y * viewport_size.y)
	px_x = clampf(px_x, pixel_rect.position.x, pixel_rect.end.x)
	px_y = clampf(px_y, pixel_rect.position.y, pixel_rect.end.y)
	return Vector2(px_x, px_y)


static func _size_from_design(width_px: float, height_px: float) -> Vector2:
	return Vector2(width_px / DESIGN_SIZE.x, height_px / DESIGN_SIZE.y)


static func _build_canonical_scene_specs() -> Dictionary[String, Array]:
	var specs: Dictionary[String, Array] = {
		SCENE_00_TITLE_WARM_WINDOW: [
			PropAnchorSpec.new(PROP_RAIN_WINDOW, Vector2(0.47, 0.35), _size_from_design(280.0, 220.0), 10),
			PropAnchorSpec.new(PROP_DESK_LAMP, Vector2(0.35, 0.44), _size_from_design(124.0, 148.0), 20),
			PropAnchorSpec.new(PROP_NOODLE_BOWL, Vector2(0.53, 0.63), _size_from_design(148.0, 112.0), 25),
			PropAnchorSpec.new(PROP_CALENDAR_NOTE, Vector2(0.66, 0.57), _size_from_design(116.0, 96.0), 30),
		],
		SCENE_01_RAIN_COMMUTE_STORE: [
			PropAnchorSpec.new(PROP_FOG_GLASS, Vector2(0.52, 0.45), _size_from_design(360.0, 210.0), 10),
			PropAnchorSpec.new(PROP_VEG_BAG, Vector2(0.16, 0.63), _size_from_design(124.0, 148.0), 20),
			PropAnchorSpec.new(PROP_HOT_CUP, Vector2(0.43, 0.62), _size_from_design(104.0, 118.0), 25),
			PropAnchorSpec.new(PROP_RICEBALL, Vector2(0.48, 0.56), _size_from_design(110.0, 100.0), 28),
			PropAnchorSpec.new(PROP_TISSUE_PACK, Vector2(0.22, 0.68), _size_from_design(104.0, 86.0), 30),
			PropAnchorSpec.new(PROP_PHONE, Vector2(0.32, 0.68), _size_from_design(104.0, 128.0), 32),
		],
		SCENE_02_APT_NIGHT_DESK: [
			PropAnchorSpec.new(PROP_RAIN_WINDOW, Vector2(0.21, 0.44), _size_from_design(280.0, 260.0), 10),
			PropAnchorSpec.new(PROP_RADIO, Vector2(0.31, 0.54), _size_from_design(124.0, 96.0), 18),
			PropAnchorSpec.new(PROP_DESK_LAMP, Vector2(0.78, 0.53), _size_from_design(136.0, 172.0), 20),
			PropAnchorSpec.new(PROP_HOT_CUP, Vector2(0.39, 0.60), _size_from_design(104.0, 116.0), 22),
			PropAnchorSpec.new(PROP_NOODLE_BOWL, Vector2(0.47, 0.58), _size_from_design(148.0, 114.0), 24),
			PropAnchorSpec.new(PROP_PHONE, Vector2(0.64, 0.63), _size_from_design(104.0, 128.0), 28),
			PropAnchorSpec.new(PROP_CALENDAR_NOTE, Vector2(0.58, 0.70), _size_from_design(118.0, 96.0), 30),
			PropAnchorSpec.new(PROP_TANGERINE, Vector2(0.71, 0.68), _size_from_design(92.0, 92.0), 32),
		],
		SCENE_03_HALLWAY_OUTAGE_AWNING: [
			PropAnchorSpec.new(PROP_VOICE_LAMP, Vector2(0.30, 0.24), _size_from_design(140.0, 118.0), 15),
			PropAnchorSpec.new(PROP_WARM_BAG, Vector2(0.36, 0.55), _size_from_design(128.0, 152.0), 22),
			PropAnchorSpec.new(PROP_NOODLE_BOWL, Vector2(0.72, 0.49), _size_from_design(150.0, 130.0), 25),
			PropAnchorSpec.new(PROP_PHONE, Vector2(0.60, 0.69), _size_from_design(120.0, 120.0), 30),
		],
		SCENE_04_DUSK_DOORWAY_KITCHEN: [
			PropAnchorSpec.new(PROP_NOODLE_BOWL, Vector2(0.34, 0.47), _size_from_design(140.0, 120.0), 18),
			PropAnchorSpec.new(PROP_THERMOS, Vector2(0.55, 0.52), _size_from_design(118.0, 168.0), 20),
			PropAnchorSpec.new(PROP_HOT_CUP, Vector2(0.45, 0.60), _size_from_design(106.0, 116.0), 22),
			PropAnchorSpec.new(PROP_CALENDAR_NOTE, Vector2(0.66, 0.52), _size_from_design(110.0, 100.0), 24),
			PropAnchorSpec.new(PROP_WARM_BAG, Vector2(0.73, 0.61), _size_from_design(138.0, 164.0), 26),
			PropAnchorSpec.new(PROP_PHONE, Vector2(0.24, 0.64), _size_from_design(104.0, 128.0), 28),
			PropAnchorSpec.new(PROP_TANGERINE, Vector2(0.81, 0.69), _size_from_design(102.0, 102.0), 30),
		],
		SCENE_05_MORNING_OPEN_WINDOW: [
			PropAnchorSpec.new(PROP_RAIN_WINDOW, Vector2(0.19, 0.48), _size_from_design(220.0, 260.0), 10),
			PropAnchorSpec.new(PROP_HOT_CUP, Vector2(0.48, 0.60), _size_from_design(106.0, 114.0), 22),
			PropAnchorSpec.new(PROP_CALENDAR_NOTE, Vector2(0.57, 0.61), _size_from_design(118.0, 96.0), 26),
			PropAnchorSpec.new(PROP_FOLD_SEAL, Vector2(0.65, 0.55), _size_from_design(138.0, 124.0), 30),
		],
	}
	return specs


## v10 supplemental domestic RGBA prop anchors (all 16 new props across scenes 00..09, clamped y <= 0.78).
static func _build_v10_scene_specs() -> Dictionary[String, Array]:
	var specs: Dictionary[String, Array] = {
		SCENE_00_TITLE_WARM_WINDOW: [
			PropAnchorSpec.new(PROP_POTHOS_POT, Vector2(0.24, 0.50), _size_from_design(108.0, 118.0), 18),
		],
		SCENE_01_RAIN_COMMUTE_STORE: [
			PropAnchorSpec.new(PROP_BUS_CARD, Vector2(0.27, 0.64), _size_from_design(92.0, 74.0), 34),
			PropAnchorSpec.new(PROP_STEAMED_BUN, Vector2(0.58, 0.56), _size_from_design(98.0, 86.0), 29),
		],
		SCENE_02_APT_NIGHT_DESK: [
			PropAnchorSpec.new(PROP_NIGHTLIGHT, Vector2(0.14, 0.64), _size_from_design(88.0, 92.0), 16),
			PropAnchorSpec.new(PROP_HOUSE_KEYS, Vector2(0.84, 0.66), _size_from_design(92.0, 76.0), 33),
		],
		SCENE_03_HALLWAY_OUTAGE_AWNING: [
			PropAnchorSpec.new(PROP_STRAY_CAT, Vector2(0.82, 0.66), _size_from_design(112.0, 102.0), 31),
			PropAnchorSpec.new(PROP_SLIPPERS, Vector2(0.22, 0.68), _size_from_design(110.0, 82.0), 20),
		],
		SCENE_04_DUSK_DOORWAY_KITCHEN: [
			PropAnchorSpec.new(PROP_GARLIC_CLOVES, Vector2(0.28, 0.54), _size_from_design(94.0, 84.0), 19),
			PropAnchorSpec.new(PROP_GINGER_MUG, Vector2(0.62, 0.64), _size_from_design(98.0, 108.0), 25),
		],
		SCENE_05_MORNING_OPEN_WINDOW: [
			PropAnchorSpec.new(PROP_OSMANTHUS_BOOKMARK, Vector2(0.75, 0.62), _size_from_design(84.0, 102.0), 31),
		],
		SCENE_06_RAINY_BALCONY_POTHOS: [
			PropAnchorSpec.new(PROP_POTHOS_POT, Vector2(0.32, 0.54), _size_from_design(116.0, 124.0), 20),
			PropAnchorSpec.new(PROP_WATERING_CAN, Vector2(0.52, 0.62), _size_from_design(124.0, 114.0), 24),
			PropAnchorSpec.new(PROP_CLOTHES_POLE, Vector2(0.72, 0.34), _size_from_design(148.0, 96.0), 18),
		],
		SCENE_07_ALLEY_PARCEL_BENCH: [
			PropAnchorSpec.new(PROP_PARCEL_BOX, Vector2(0.38, 0.60), _size_from_design(126.0, 112.0), 22),
			PropAnchorSpec.new(PROP_STRAY_CAT, Vector2(0.66, 0.64), _size_from_design(114.0, 102.0), 26),
			PropAnchorSpec.new(PROP_BUS_CARD, Vector2(0.22, 0.64), _size_from_design(92.0, 74.0), 28),
		],
		SCENE_08_MIDNIGHT_KITCHEN_CORNER: [
			PropAnchorSpec.new(PROP_KETTLE, Vector2(0.34, 0.54), _size_from_design(118.0, 134.0), 20),
			PropAnchorSpec.new(PROP_WONTON_BOX, Vector2(0.54, 0.62), _size_from_design(124.0, 102.0), 24),
			PropAnchorSpec.new(PROP_GINGER_MUG, Vector2(0.70, 0.60), _size_from_design(100.0, 110.0), 26),
			PropAnchorSpec.new(PROP_STEAMED_BUN, Vector2(0.44, 0.50), _size_from_design(100.0, 88.0), 22),
		],
		SCENE_09_KEEPSAKE_DESK_WORKBENCH: [
			PropAnchorSpec.new(PROP_WAX_STAMP_TOOL, Vector2(0.46, 0.56), _size_from_design(110.0, 110.0), 28),
			PropAnchorSpec.new(PROP_OSMANTHUS_BOOKMARK, Vector2(0.64, 0.58), _size_from_design(88.0, 104.0), 26),
			PropAnchorSpec.new(PROP_HOUSE_KEYS, Vector2(0.28, 0.60), _size_from_design(96.0, 80.0), 24),
		],
	}
	return specs
