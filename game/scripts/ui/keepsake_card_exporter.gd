class_name KeepsakeCardExporter
extends RefCounted

## Generates a clean, unwatermarked warm linen-paper PNG card (1080x1350)
## pairing a subtle sunlit scene wash and the player's real watercolor prop PNG
## with ONLY the player's self-chosen short phrase:
##   - ZERO game title, logo, URL, or watermark
##   - ZERO scores, personality labels, or decorative badges
##   - Renders real HarfBuzz-shaped LXGW WenKai typography via Godot 4.8 TextServer
##     on CPU Image so output is identical on live Vulkan/GLES and --headless CI.
##   - Writes atomically via temp file + DirAccess.rename_absolute to user://keepsake_note.png.

const CARD_WIDTH: int = 1080
const CARD_HEIGHT: int = 1350
const DEFAULT_OUTPUT_PATH: String = "user://keepsake_note.png"
const FONT_PATH: String = "res://assets/fonts/lxgw_wenkai.ttf"
const PROPS_DIR: String = "res://assets/props/"
const SCENES_DIR: String = "res://assets/scenes/"
const KEEPSAKES_DIR: String = "res://assets/keepsakes/"
const DEFAULT_PROP_ID: StringName = &"prop_hot_mug"
const DEFAULT_SCENE_ID: StringName = &"scene_05_morning_open_window"
const MAX_PHRASE_CHARS: int = 22

## Warm unbleached cotton-linen stationery palette (WCAG AAA ink contrast > 12:1).
const COLOR_PAPER_CENTER: Color = Color(0.961, 0.941, 0.898, 1.0)
const COLOR_PAPER_EDGE: Color = Color(0.925, 0.894, 0.835, 1.0)
const COLOR_MORNING_GLOW: Color = Color(1.0, 0.945, 0.820, 1.0)
const COLOR_HAIRLINE_BORDER: Color = Color(0.835, 0.788, 0.706, 1.0)
const COLOR_SOFT_DIVIDER: Color = Color(0.812, 0.753, 0.659, 0.75)
const COLOR_INK_WARM: Color = Color(0.169, 0.145, 0.125, 1.0)

## Maps all 16 canonical prop IDs, story aliases, and PNG basenames to real RGBA PNGs.
const PROP_PNG_MAP: Dictionary[StringName, String] = {
	&"prop_steaming_bowl": "prop_steaming_bowl.png",
	&"prop_noodle_bowl": "prop_steaming_bowl.png",
	&"prop_hot_bowl": "prop_steaming_bowl.png",
	&"prop_porridge_bowl": "prop_steaming_bowl.png",
	&"prop_congee_pot": "prop_steaming_bowl.png",
	&"prop_porridge_bag": "prop_porridge_bag.png",
	&"prop_warm_bag": "prop_porridge_bag.png",
	&"prop_parcel": "prop_porridge_bag.png",
	&"prop_thermos": "prop_porridge_bag.png",
	&"prop_kettle": "prop_porridge_bag.png",
	&"prop_tangerine_peeled": "prop_tangerine_peeled.png",
	&"prop_tangerine": "prop_tangerine_peeled.png",
	&"prop_garlic": "prop_tangerine_peeled.png",
	&"prop_tangerine_whole": "prop_tangerine_whole.png",
	&"prop_phone_idle": "prop_phone_idle.png",
	&"prop_phone": "prop_phone_idle.png",
	&"prop_desk_phone": "prop_phone_idle.png",
	&"prop_voice_bar": "prop_phone_idle.png",
	&"prop_phone_flipped": "prop_phone_flipped.png",
	&"prop_calendar_note": "prop_calendar_note.png",
	&"prop_note": "prop_calendar_note.png",
	&"prop_note_paper": "prop_calendar_note.png",
	&"prop_red_papers": "prop_calendar_note.png",
	&"prop_hot_mug": "prop_hot_mug.png",
	&"prop_hot_cup": "prop_hot_mug.png",
	&"prop_warm_cup": "prop_hot_mug.png",
	&"prop_hot_drink": "prop_hot_mug.png",
	&"prop_milk_bottle": "prop_hot_mug.png",
	&"morning_cup_fallback": "prop_hot_mug.png",
	&"prop_riceball": "prop_riceball.png",
	&"prop_riceball_cold": "prop_riceball.png",
	&"prop_sweet_potato": "prop_riceball.png",
	&"prop_veggie_bag": "prop_veggie_bag.png",
	&"prop_veg_bag": "prop_veggie_bag.png",
	&"prop_greens_bag": "prop_veggie_bag.png",
	&"prop_radio": "prop_radio.png",
	&"prop_old_radio": "prop_radio.png",
	&"prop_old_tv": "prop_radio.png",
	&"prop_desk_lamp": "prop_desk_lamp.png",
	&"prop_voice_lamp": "prop_desk_lamp.png",
	&"prop_hall_switch": "prop_desk_lamp.png",
	&"prop_stair_well": "prop_desk_lamp.png",
	&"prop_drawer_flashlight": "prop_desk_lamp.png",
	&"prop_stove_candle": "prop_desk_lamp.png",
	&"prop_red_stool": "prop_red_stool.png",
	&"prop_umbrella": "prop_umbrella.png",
	&"prop_fog_glass": "prop_umbrella.png",
	&"prop_store_glass": "prop_umbrella.png",
	&"prop_rain_window": "prop_umbrella.png",
	&"prop_window_sill": "prop_umbrella.png",
	&"prop_freezer_door": "prop_umbrella.png",
	&"prop_envelope_stamp": "prop_envelope_stamp.png",
	&"prop_fold_seal": "prop_envelope_stamp.png",
	&"prop_sunset_photo": "prop_sunset_photo.png",
	&"prop_tissue_pack": "prop_calendar_note.png",
}

const SCENE_PNG_MAP: Dictionary[StringName, String] = {
	&"scene_00": "scene_00_title_warm_window.png",
	&"scene_00_title_warm_window": "scene_00_title_warm_window.png",
	&"scene_01": "scene_01_rain_commute_store.png",
	&"scene_01_rain_commute_store": "scene_01_rain_commute_store.png",
	&"scene_02": "scene_02_apt_night_desk.png",
	&"scene_02_apt_night_desk": "scene_02_apt_night_desk.png",
	&"scene_03": "scene_03_hallway_outage_awning.png",
	&"scene_03_hallway_outage_awning": "scene_03_hallway_outage_awning.png",
	&"scene_04": "scene_04_dusk_doorway_kitchen.png",
	&"scene_04_dusk_doorway_kitchen": "scene_04_dusk_doorway_kitchen.png",
	&"scene_05": "scene_05_morning_open_window.png",
	&"scene_05_morning_open_window": "scene_05_morning_open_window.png",
}

var _cached_font: FontFile = null


## Resolves any canonical prop ID or alias to its real res://assets/props/prop_*.png path.
## Prefers dedicated <prop_id>.png if present on disk (supports all 21 RGBA prop PNGs).
static func resolve_prop_texture_path(prop_id: StringName) -> String:
	if prop_id == &"":
		return PROPS_DIR + "prop_hot_mug.png"
	var raw: String = String(prop_id).strip_edges()
	if raw.begins_with("res://"):
		return raw
	var direct_name: String = raw if raw.ends_with(".png") else (raw + ".png")
	var direct_path: String = PROPS_DIR + direct_name
	if ResourceLoader.exists(direct_path) or FileAccess.file_exists(ProjectSettings.globalize_path(direct_path)):
		return direct_path
	if PROP_PNG_MAP.has(prop_id):
		return PROPS_DIR + PROP_PNG_MAP[prop_id]
	return PROPS_DIR + "prop_hot_mug.png"


## Resolves Act I–IV dedicated cotton-paper keepsake vignettes (512x320) with graceful
## fallback to the matching scene plate if a vignette PNG is absent.
static func resolve_keepsake_vignette_path(
	pillar: NarrativeTypes.EmotionalPillar,
	fallback_stage_id: StringName = &""
) -> String:
	var file_name: String = "keepsake_act4.png"
	var fallback_scene: StringName = fallback_stage_id
	match pillar:
		NarrativeTypes.EmotionalPillar.SELF_LOVE:
			file_name = "keepsake_act1.png"
			if fallback_scene == &"":
				fallback_scene = &"scene_02_apt_night_desk"
		NarrativeTypes.EmotionalPillar.UNDERSTAND_LOVE:
			file_name = "keepsake_act2.png"
			if fallback_scene == &"":
				fallback_scene = &"scene_03_hallway_outage_awning"
		NarrativeTypes.EmotionalPillar.BEING_LOVED:
			file_name = "keepsake_act3.png"
			if fallback_scene == &"":
				fallback_scene = &"scene_04_dusk_doorway_kitchen"
		NarrativeTypes.EmotionalPillar.LOVE_OTHERS:
			file_name = "keepsake_act4.png"
			if fallback_scene == &"":
				fallback_scene = &"scene_05_morning_open_window"
	var candidate: String = KEEPSAKES_DIR + file_name
	if ResourceLoader.exists(candidate) or FileAccess.file_exists(ProjectSettings.globalize_path(candidate)):
		return candidate
	return resolve_scene_plate_path(fallback_scene)


## Resolves a stage_id directly to its Act I–IV keepsake vignette (fallback: scene plate).
static func resolve_keepsake_vignette_for_stage(stage_id: StringName) -> String:
	match stage_id:
		&"scene_02", &"scene_02_apt_night_desk":
			return resolve_keepsake_vignette_path(NarrativeTypes.EmotionalPillar.SELF_LOVE, stage_id)
		&"scene_03", &"scene_03_hallway_outage_awning":
			return resolve_keepsake_vignette_path(NarrativeTypes.EmotionalPillar.UNDERSTAND_LOVE, stage_id)
		&"scene_04", &"scene_04_dusk_doorway_kitchen":
			return resolve_keepsake_vignette_path(NarrativeTypes.EmotionalPillar.BEING_LOVED, stage_id)
		&"scene_05", &"scene_05_morning_open_window":
			return resolve_keepsake_vignette_path(NarrativeTypes.EmotionalPillar.LOVE_OTHERS, stage_id)
	return resolve_scene_plate_path(stage_id)


## Resolves any stage/scene ID to its real res://assets/scenes/scene_0*.png path.
static func resolve_scene_plate_path(scene_id: StringName) -> String:
	if scene_id == &"":
		return SCENES_DIR + "scene_05_morning_open_window.png"
	if SCENE_PNG_MAP.has(scene_id):
		return SCENES_DIR + SCENE_PNG_MAP[scene_id]
	var raw: String = String(scene_id).strip_edges()
	if raw.begins_with("res://"):
		return raw
	var file_name: String = raw if raw.ends_with(".png") else (raw + ".png")
	var candidate: String = SCENES_DIR + file_name
	if ResourceLoader.exists(candidate) or FileAccess.file_exists(ProjectSettings.globalize_path(candidate)):
		return candidate
	return SCENES_DIR + "scene_05_morning_open_window.png"


## Loads a Texture2D cleanly from res:// (with Image.load_from_file fallback for unimported files).
static func load_texture_safe(res_path: String) -> Texture2D:
	if res_path.is_empty():
		return null
	if ResourceLoader.exists(res_path):
		var res: Resource = load(res_path)
		if res is Texture2D:
			return res as Texture2D
	var global_p: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(global_p):
		var raw_img: Image = Image.load_from_file(global_p)
		if raw_img != null and not raw_img.is_empty():
			return ImageTexture.create_from_image(raw_img)
	return null


## Loads a CPU Image cleanly for offline/headless card composition.
static func load_image_safe(res_path: String) -> Image:
	if res_path.is_empty():
		return null
	var global_p: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(global_p):
		var disk_img: Image = Image.load_from_file(global_p)
		if disk_img != null and not disk_img.is_empty():
			return disk_img
	if ResourceLoader.exists(res_path):
		var res: Resource = load(res_path)
		if res is Texture2D:
			var tex_img: Image = (res as Texture2D).get_image()
			if tex_img != null and not tex_img.is_empty():
				return tex_img
	return null


## Sanitizes raw user phrase into a clean single short phrase (<= 22 chars).
## Never appends any branding, watermark, or extra text.
static func sanitize_phrase(raw_phrase: String) -> String:
	var cleaned: String = raw_phrase.replace("\r", " ").replace("\n", " ").strip_edges()
	while cleaned.find("  ") >= 0:
		cleaned = cleaned.replace("  ", " ")
	if cleaned.length() > MAX_PHRASE_CHARS:
		cleaned = cleaned.substr(0, MAX_PHRASE_CHARS)
	return cleaned


## Atomic export convenience API returning Godot Error.
func export_phrase_card(
	phrase: String,
	output_path: String = DEFAULT_OUTPUT_PATH,
	prop_id: StringName = DEFAULT_PROP_ID,
	scene_id: StringName = DEFAULT_SCENE_ID
) -> Error:
	var res: Dictionary[String, Variant] = export_card_result(phrase, output_path, prop_id, scene_id)
	return int(res.get("error", ERR_CANT_CREATE)) as Error


## Full atomic export API returning structured diagnostics for UI & QA verification.
func export_card_result(
	phrase: String,
	output_path: String = DEFAULT_OUTPUT_PATH,
	prop_id: StringName = DEFAULT_PROP_ID,
	scene_id: StringName = DEFAULT_SCENE_ID
) -> Dictionary[String, Variant]:
	var clean_phrase: String = sanitize_phrase(phrase)
	if clean_phrase.is_empty():
		return {
			"ok": false,
			"error": ERR_INVALID_PARAMETER,
			"path": output_path,
			"global_path": "",
			"width": 0,
			"height": 0,
			"phrase": "",
			"ink_pixels": 0,
			"prop_rendered": false,
			"scene_accent_rendered": false,
		}

	var target_path: String = output_path if not output_path.strip_edges().is_empty() else DEFAULT_OUTPUT_PATH
	var render_bundle: Dictionary[String, Variant] = _render_card_with_metrics(clean_phrase, prop_id, scene_id)
	var image: Image = render_bundle["image"] as Image
	var ink_pixels: int = int(render_bundle["ink_pixels"])
	var prop_rendered: bool = bool(render_bundle["prop_rendered"])
	var scene_accent_rendered: bool = bool(render_bundle["scene_accent_rendered"])
	if image == null:
		return {
			"ok": false,
			"error": ERR_CANT_CREATE,
			"path": target_path,
			"global_path": "",
			"width": 0,
			"height": 0,
			"phrase": clean_phrase,
			"ink_pixels": 0,
			"prop_rendered": false,
			"scene_accent_rendered": false,
		}

	var global_out: String = _globalize(target_path)
	var parent_dir: String = global_out.get_base_dir()
	if not parent_dir.is_empty():
		var mk_err: Error = DirAccess.make_dir_recursive_absolute(parent_dir)
		if mk_err != OK and mk_err != ERR_ALREADY_EXISTS:
			return {
				"ok": false,
				"error": mk_err,
				"path": target_path,
				"global_path": global_out,
				"width": CARD_WIDTH,
				"height": CARD_HEIGHT,
				"phrase": clean_phrase,
				"ink_pixels": ink_pixels,
				"prop_rendered": prop_rendered,
				"scene_accent_rendered": scene_accent_rendered,
			}

	var tmp_path: String = target_path + ".tmp.png"
	var global_tmp: String = _globalize(tmp_path)
	var save_err: Error = image.save_png(global_tmp)
	if save_err != OK:
		if FileAccess.file_exists(global_tmp):
			DirAccess.remove_absolute(global_tmp)
		return {
			"ok": false,
			"error": save_err,
			"path": target_path,
			"global_path": global_out,
			"width": CARD_WIDTH,
			"height": CARD_HEIGHT,
			"phrase": clean_phrase,
			"ink_pixels": ink_pixels,
			"prop_rendered": prop_rendered,
			"scene_accent_rendered": scene_accent_rendered,
		}

	var rename_err: Error = DirAccess.rename_absolute(global_tmp, global_out)
	if rename_err != OK:
		if FileAccess.file_exists(global_tmp):
			DirAccess.remove_absolute(global_tmp)
		return {
			"ok": false,
			"error": rename_err,
			"path": target_path,
			"global_path": global_out,
			"width": CARD_WIDTH,
			"height": CARD_HEIGHT,
			"phrase": clean_phrase,
			"ink_pixels": ink_pixels,
			"prop_rendered": prop_rendered,
			"scene_accent_rendered": scene_accent_rendered,
		}

	return {
		"ok": true,
		"error": OK,
		"path": target_path,
		"global_path": global_out,
		"width": image.get_width(),
		"height": image.get_height(),
		"phrase": clean_phrase,
		"ink_pixels": ink_pixels,
		"prop_rendered": prop_rendered,
		"scene_accent_rendered": scene_accent_rendered,
	}


## Pure in-memory 1080x1350 warm linen-paper Image render (no disk write).
func render_card_image(
	phrase: String,
	prop_id: StringName = DEFAULT_PROP_ID,
	scene_id: StringName = DEFAULT_SCENE_ID
) -> Image:
	var clean_phrase: String = sanitize_phrase(phrase)
	var bundle: Dictionary[String, Variant] = _render_card_with_metrics(clean_phrase, prop_id, scene_id)
	return bundle["image"] as Image


func _render_card_with_metrics(
	clean_phrase: String,
	prop_id: StringName,
	scene_id: StringName
) -> Dictionary[String, Variant]:
	var img: Image = Image.create(CARD_WIDTH, CARD_HEIGHT, false, Image.FORMAT_RGBA8)
	_paint_warm_linen_paper(img)

	var scene_accent_rendered: bool = _paint_soft_scene_header_wash(img, scene_id)
	var prop_rendered: bool = _paint_centered_prop_vignette(img, prop_id)
	_paint_hairline_frame(img)

	var ink_pixels: int = 0
	if not clean_phrase.is_empty():
		var lines: Array[String] = _split_balanced_lines(clean_phrase)
		var font_size: int = 62 if lines.size() == 1 and clean_phrase.length() <= 10 else 52
		var text_center_y: float = 885.0 if prop_rendered else float(CARD_HEIGHT) * 0.5
		if prop_rendered:
			_paint_soft_center_rule(img, 756)
		ink_pixels = _render_phrase_lines(img, lines, font_size, text_center_y)

	return {
		"image": img,
		"ink_pixels": ink_pixels,
		"prop_rendered": prop_rendered,
		"scene_accent_rendered": scene_accent_rendered,
	}


## Blends a soft watercolor-feathered warm scene strip along the upper stationery zone
## (inside the hairline frame, smoothly dissolving into linen paper with zero hard edges).
func _paint_soft_scene_header_wash(dst_img: Image, scene_id: StringName) -> bool:
	var scene_path: String = resolve_scene_plate_path(scene_id)
	var src_img: Image = load_image_safe(scene_path)
	if src_img == null or src_img.is_empty():
		return false

	var band_x0: int = 78
	var band_y0: int = 78
	var band_w: int = CARD_WIDTH - 156
	var band_h: int = 290

	var scaled: Image = src_img.duplicate() as Image
	if scaled.is_compressed():
		scaled.decompress()
	if scaled.get_format() != Image.FORMAT_RGBA8:
		scaled.convert(Image.FORMAT_RGBA8)

	# Cover-crop the 16:9 scene plate cleanly into the upper watercolor header band.
	var src_aspect: float = float(scaled.get_width()) / maxf(1.0, float(scaled.get_height()))
	var target_aspect: float = float(band_w) / float(band_h)
	var crop_w: int = scaled.get_width()
	var crop_h: int = scaled.get_height()
	if src_aspect < target_aspect:
		crop_h = maxi(1, int(round(float(crop_w) / target_aspect)))
	else:
		crop_w = maxi(1, int(round(float(crop_h) * target_aspect)))
	var crop_x: int = clampi((scaled.get_width() - crop_w) / 2, 0, scaled.get_width() - 1)
	var crop_y: int = clampi((scaled.get_height() - crop_h) / 3, 0, scaled.get_height() - 1)
	var cropped: Image = scaled.get_region(Rect2i(crop_x, crop_y, crop_w, crop_h))
	cropped.resize(band_w, band_h, Image.INTERPOLATE_LANCZOS)

	for ly: int in range(band_h):
		var ny: float = float(ly) / float(band_h - 1)
		# Smooth watercolor fade: gentle top edge, luminous middle, soft melt to 0 at bottom.
		var top_fade: float = clampf(ny / 0.14, 0.0, 1.0)
		var bot_fade: float = clampf((1.0 - ny) / 0.52, 0.0, 1.0)
		bot_fade = bot_fade * bot_fade * (3.0 - 2.0 * bot_fade)
		var row_alpha: float = 0.42 * top_fade * bot_fade
		if row_alpha <= 0.005:
			continue
		var dy: int = band_y0 + ly
		for lx: int in range(band_w):
			var nx: float = float(lx) / float(band_w - 1)
			var side_fade: float = clampf(minf(nx, 1.0 - nx) / 0.09, 0.0, 1.0)
			var a: float = row_alpha * side_fade
			if a <= 0.005:
				continue
			var dx: int = band_x0 + lx
			var bg: Color = dst_img.get_pixel(dx, dy)
			var sc: Color = cropped.get_pixel(lx, ly)
			# Lift dark tones slightly toward warm paper so header stays airy and luminous.
			var lifted: Color = sc.lerp(COLOR_PAPER_CENTER, 0.24)
			var blended: Color = bg.lerp(lifted, a)
			blended.a = 1.0
			dst_img.set_pixel(dx, dy, blended)

	return true


## Alpha-composites the real transparent RGBA watercolor prop PNG centered above the phrase.
func _paint_centered_prop_vignette(dst_img: Image, prop_id: StringName) -> bool:
	var prop_path: String = resolve_prop_texture_path(prop_id)
	var src_img: Image = load_image_safe(prop_path)
	if src_img == null or src_img.is_empty():
		return false

	var work: Image = src_img.duplicate() as Image
	if work.is_compressed():
		work.decompress()
	if work.get_format() != Image.FORMAT_RGBA8:
		work.convert(Image.FORMAT_RGBA8)

	var max_dim: int = 264
	var sw: int = work.get_width()
	var sh: int = work.get_height()
	if sw <= 0 or sh <= 0:
		return false
	var scale_f: float = float(max_dim) / float(maxi(sw, sh))
	var tw: int = maxi(1, int(round(float(sw) * scale_f)))
	var th: int = maxi(1, int(round(float(sh) * scale_f)))
	work.resize(tw, th, Image.INTERPOLATE_LANCZOS)

	var dst_x0: int = (CARD_WIDTH - tw) / 2
	var dst_y0: int = 446 + (max_dim - th) / 2

	# Subtle warm ambient halo behind the watercolor prop so it rests naturally on cotton linen.
	var halo_cx: float = float(CARD_WIDTH) * 0.5
	var halo_cy: float = float(dst_y0) + float(th) * 0.54
	var halo_r: float = float(max_dim) * 0.62
	var hx0: int = clampi(int(halo_cx - halo_r), 0, CARD_WIDTH - 1)
	var hx1: int = clampi(int(halo_cx + halo_r), 0, CARD_WIDTH - 1)
	var hy0: int = clampi(int(halo_cy - halo_r), 0, CARD_HEIGHT - 1)
	var hy1: int = clampi(int(halo_cy + halo_r), 0, CARD_HEIGHT - 1)
	for py: int in range(hy0, hy1 + 1):
		var dy_f: float = (float(py) - halo_cy) / halo_r
		var dy2: float = dy_f * dy_f
		for px: int in range(hx0, hx1 + 1):
			var dx_f: float = (float(px) - halo_cx) / halo_r
			var d2: float = dx_f * dx_f + dy2
			if d2 < 1.0:
				var falloff: float = (1.0 - d2) * (1.0 - d2) * 0.16
				var bg_h: Color = dst_img.get_pixel(px, py)
				var warm_h: Color = bg_h.lerp(COLOR_MORNING_GLOW, falloff)
				warm_h.a = 1.0
				dst_img.set_pixel(px, py, warm_h)

	var painted_any: bool = false
	for sy: int in range(th):
		var dy: int = dst_y0 + sy
		if dy < 0 or dy >= CARD_HEIGHT:
			continue
		for sx: int in range(tw):
			var dx: int = dst_x0 + sx
			if dx < 0 or dx >= CARD_WIDTH:
				continue
			var fg: Color = work.get_pixel(sx, sy)
			if fg.a <= 0.01:
				continue
			var bg: Color = dst_img.get_pixel(dx, dy)
			var out_c: Color = bg.lerp(fg, clampf(fg.a, 0.0, 1.0))
			out_c.a = 1.0
			dst_img.set_pixel(dx, dy, out_c)
			painted_any = true

	return painted_any


func _paint_soft_center_rule(img: Image, y_pos: int) -> void:
	var half_len: int = 44
	var cx: int = CARD_WIDTH / 2
	for x: int in range(cx - half_len, cx + half_len + 1):
		var dist: float = absf(float(x - cx)) / float(half_len)
		var a: float = (1.0 - dist * dist) * COLOR_SOFT_DIVIDER.a
		var bg: Color = img.get_pixel(x, y_pos)
		var blended: Color = bg.lerp(COLOR_SOFT_DIVIDER, a)
		blended.a = 1.0
		img.set_pixel(x, y_pos, blended)


func _paint_warm_linen_paper(img: Image) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(w * h * 4)

	var inv_w: float = 1.0 / float(w)
	var inv_h: float = 1.0 / float(h)
	var idx: int = 0

	for y: int in range(h):
		var ny: float = float(y) * inv_h
		var dy: float = (ny - 0.48) * 1.15
		var dy2: float = dy * dy
		var weft_wave: float = sin(float(y) * 0.78) * 0.0045
		var sun_dy: float = ny - 0.14
		var sun_dy2: float = sun_dy * sun_dy
		var row_hash: int = (y * 73856093) & 0xFFFF

		for x: int in range(w):
			var nx: float = float(x) * inv_w
			var dx: float = nx - 0.50
			var vig: float = clampf((dx * dx + dy2) * 1.15, 0.0, 1.0)

			var r: float = lerpf(COLOR_PAPER_CENTER.r, COLOR_PAPER_EDGE.r, vig)
			var g: float = lerpf(COLOR_PAPER_CENTER.g, COLOR_PAPER_EDGE.g, vig)
			var b: float = lerpf(COLOR_PAPER_CENTER.b, COLOR_PAPER_EDGE.b, vig)

			# Subtle morning window warmth falling softly across upper-left paper.
			var sun_dx: float = nx - 0.22
			var sun_dist2: float = sun_dx * sun_dx + sun_dy2
			if sun_dist2 < 0.42:
				var glow: float = (1.0 - sun_dist2 / 0.42) * 0.11
				r = lerpf(r, COLOR_MORNING_GLOW.r, glow)
				g = lerpf(g, COLOR_MORNING_GLOW.g, glow)
				b = lerpf(b, COLOR_MORNING_GLOW.b, glow)

			# Gentle cotton-linen weave + deterministic micro-fiber grain.
			var warp_wave: float = sin(float(x) * 0.62) * 0.0035
			var grain_bits: int = ((row_hash ^ (x * 19349663)) >> 4) & 31
			var grain: float = (float(grain_bits) / 31.0 - 0.5) * 0.011 + weft_wave + warp_wave

			bytes[idx] = clampi(int((r + grain) * 255.0), 0, 255)
			bytes[idx + 1] = clampi(int((g + grain * 0.95) * 255.0), 0, 255)
			bytes[idx + 2] = clampi(int((b + grain * 0.85) * 255.0), 0, 255)
			bytes[idx + 3] = 255
			idx += 4

	var painted: Image = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, bytes)
	img.blit_rect(painted, Rect2i(0, 0, w, h), Vector2i.ZERO)


func _paint_hairline_frame(img: Image) -> void:
	var margin: int = 76
	var x0: int = margin
	var y0: int = margin
	var x1: int = CARD_WIDTH - margin - 1
	var y1: int = CARD_HEIGHT - margin - 1
	for x: int in range(x0, x1 + 1):
		img.set_pixel(x, y0, COLOR_HAIRLINE_BORDER)
		img.set_pixel(x, y1, COLOR_HAIRLINE_BORDER)
	for y: int in range(y0, y1 + 1):
		img.set_pixel(x0, y, COLOR_HAIRLINE_BORDER)
		img.set_pixel(x1, y, COLOR_HAIRLINE_BORDER)


func _split_balanced_lines(phrase: String) -> Array[String]:
	if phrase.length() <= 12:
		return [phrase]
	var half: int = int(floor(float(phrase.length()) * 0.5))
	var best_break: int = -1
	var best_dist: int = 999
	var punct: PackedStringArray = PackedStringArray(["，", "。", "、", "？", "！", " "])
	for i: int in range(3, phrase.length() - 2):
		var ch: String = phrase.substr(i, 1)
		if ch in punct:
			var dist: int = absi(i + 1 - half)
			if dist < best_dist:
				best_dist = dist
				best_break = i + 1
	if best_break > 0:
		var left_part: String = phrase.substr(0, best_break).strip_edges()
		var right_part: String = phrase.substr(best_break).strip_edges()
		if not left_part.is_empty() and not right_part.is_empty():
			return [left_part, right_part]
	return [
		phrase.substr(0, half).strip_edges(),
		phrase.substr(half).strip_edges(),
	]


func _render_phrase_lines(img: Image, lines: Array[String], font_size: int, center_y: float) -> int:
	var font_file: FontFile = _load_font_file()
	if font_file == null:
		return 0
	var rids: Array[RID] = font_file.get_rids()
	if rids.is_empty():
		return 0
	var font_rid: RID = rids[0]
	var ts: TextServer = TextServerManager.get_primary_interface()
	if ts == null:
		return 0

	var size_i: Vector2i = Vector2i(font_size, 0)
	var line_spacing: float = float(font_size) * 1.54
	var total_block_h: float = float(lines.size() - 1) * line_spacing + float(font_size)
	var start_baseline_y: float = center_y - total_block_h * 0.5 + float(font_size) * 0.78
	var ink_pixels: int = 0
	var atlas_cache: Dictionary[int, Image] = {}

	for line_idx: int in range(lines.size()):
		var line_text: String = lines[line_idx]
		var shaped: RID = ts.create_shaped_text()
		ts.shaped_text_add_string(shaped, line_text, [font_rid], font_size)
		var glyphs: Array[Dictionary] = ts.shaped_text_get_glyphs(shaped)

		var total_w: float = 0.0
		for g: Dictionary in glyphs:
			total_w += float(g.get("advance", 0.0))

		var pen_x: float = (float(CARD_WIDTH) - total_w) * 0.5
		var baseline_y: float = start_baseline_y + float(line_idx) * line_spacing

		for g: Dictionary in glyphs:
			var glyph_index: int = int(g.get("index", 0))
			var adv: float = float(g.get("advance", 0.0))
			var g_x_off: float = float(g.get("x_off", 0.0))
			var g_y_off: float = float(g.get("y_off", 0.0))

			var tex_idx: int = ts.font_get_glyph_texture_idx(font_rid, size_i, glyph_index)
			if tex_idx >= 0:
				var uv_rect: Rect2 = ts.font_get_glyph_uv_rect(font_rid, size_i, glyph_index)
				var glyph_off: Vector2 = ts.font_get_glyph_offset(font_rid, size_i, glyph_index)
				var atlas_img: Image = atlas_cache.get(tex_idx, null)
				if atlas_img == null:
					atlas_img = ts.font_get_texture_image(font_rid, size_i, tex_idx)
					if atlas_img != null:
						atlas_cache[tex_idx] = atlas_img
				if atlas_img != null and uv_rect.size.x > 0.0 and uv_rect.size.y > 0.0:
					var dst_x: int = int(round(pen_x + g_x_off + glyph_off.x))
					var dst_y: int = int(round(baseline_y + g_y_off + glyph_off.y))
					ink_pixels += _blend_glyph_from_atlas(img, atlas_img, uv_rect, dst_x, dst_y)

			pen_x += adv

		ts.free_rid(shaped)

	return ink_pixels


func _blend_glyph_from_atlas(
	dst_img: Image,
	atlas_img: Image,
	uv_rect: Rect2,
	dst_x: int,
	dst_y: int
) -> int:
	var src_x0: int = int(round(uv_rect.position.x))
	var src_y0: int = int(round(uv_rect.position.y))
	var gw: int = int(round(uv_rect.size.x))
	var gh: int = int(round(uv_rect.size.y))
	var atlas_w: int = atlas_img.get_width()
	var atlas_h: int = atlas_img.get_height()
	var fmt: Image.Format = atlas_img.get_format()
	var use_red_channel: bool = (fmt == Image.FORMAT_L8 or fmt == Image.FORMAT_R8)
	var written: int = 0

	for gy: int in range(gh):
		var sy: int = src_y0 + gy
		var dy: int = dst_y + gy
		if sy < 0 or sy >= atlas_h or dy < 0 or dy >= CARD_HEIGHT:
			continue
		for gx: int in range(gw):
			var sx: int = src_x0 + gx
			var dx: int = dst_x + gx
			if sx < 0 or sx >= atlas_w or dx < 0 or dx >= CARD_WIDTH:
				continue
			var sample: Color = atlas_img.get_pixel(sx, sy)
			var coverage: float = sample.r if use_red_channel else sample.a
			if coverage <= 0.01:
				continue
			var bg: Color = dst_img.get_pixel(dx, dy)
			var blended: Color = bg.lerp(COLOR_INK_WARM, clampf(coverage, 0.0, 1.0))
			blended.a = 1.0
			dst_img.set_pixel(dx, dy, blended)
			if coverage >= 0.25:
				written += 1

	return written


func _load_font_file() -> FontFile:
	if _cached_font != null:
		return _cached_font
	if ResourceLoader.exists(FONT_PATH):
		var res: Resource = load(FONT_PATH)
		if res is FontFile:
			_cached_font = res
			return _cached_font
	return null


func _globalize(path: String) -> String:
	if path.begins_with("user://") or path.begins_with("res://"):
		return ProjectSettings.globalize_path(path)
	return path
