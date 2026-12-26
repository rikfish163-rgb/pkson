class_name PolaroidGallery3D
extends Node3D
## 3D Polaroid photo card & fridge sticky-note display system (M13 / Phase 2 world-6).
## Dynamically loads editorial_2d textures via ResourceLoader.exists()+load() with procedural warm watercolor fallback.

@warning_ignore("unused_signal")
signal card_hovered(card_id: String)

const EDITORIAL_DIR: String = "res://assets/textures/editorial_2d/"
const PAPER_TILE_PATH: String = "res://assets/textures/editorial_2d/paper_cotton_tile.png"

const DEFAULT_POLAROIDS: Array[String] = [
	"polaroid_01_noodles",
	"polaroid_02_cat",
	"polaroid_03_sunset_tea",
	"polaroid_04_morning_sprout",
]

const DEFAULT_FRIDGE_NOTES: Array[String] = [
	"note_doodle_noodles",
	"note_doodle_plant",
	"note_doodle_soup",
	"note_doodle_umbrella",
]

const PHASES: Array[String] = ["night", "lamp", "overcast", "dusk", "morning"]

const CARD_SIZE := Vector3(0.11, 0.132, 0.004)
const PHOTO_SIZE := Vector2(0.094, 0.094)
const PHOTO_OFFSET_Y: float = 0.011
const NOTE_SIZE := Vector3(0.082, 0.082, 0.0018)
const NOTE_DOODLE_SIZE := Vector2(0.068, 0.068)

const PHOTO_ROUGHNESS: float = 0.35
const PHOTO_HOVER_ROUGHNESS: float = 0.26
const PAPER_ROUGHNESS: float = 0.88
const BACK_ROUGHNESS: float = 0.91
const MAGNET_ROUGHNESS: float = 0.28

const HOVER_LIFT := Vector3(0.0, 0.016, 0.014)
const HOVER_DURATION: float = 0.18

const COTTON_PAPER := Color("F7F1E5")
const PAPER_BACK := Color("EBE0CE")
const PAPER_RECESS := Color("DFD4C2")
const WARM_HIGHLIGHT := Color("FFB978")
const WALNUT_INK := Color("3D2D22")

const MAGNET_COLORS: Array[Color] = [
	Color("B33727"),
	Color("7A9483"),
	Color("CFA35A"),
	Color("C67D5A"),
]

const PHASE_PAPER_TINT: Dictionary = {
	"night": Color("EDF1F5"),
	"lamp": Color("FBF3E4"),
	"overcast": Color("EAE8E1"),
	"dusk": Color("F9ECDC"),
	"morning": Color("F7F4EA"),
}

const DEFAULT_DESK_POSES: Array[Dictionary] = [
	{"pos": Vector3(-1.34, 0.018, 0.44), "rot": Vector3(-76.0, 16.0, -2.0)},
	{"pos": Vector3(-0.66, 0.018, -0.82), "rot": Vector3(-76.0, 8.0, 2.2)},
	{"pos": Vector3(0.54, 0.018, -0.83), "rot": Vector3(-76.0, -10.0, -1.8)},
	{"pos": Vector3(1.36, 0.018, 0.22), "rot": Vector3(-76.0, -18.0, 2.0)},
]

const FALLBACK_FRIDGE_SOCKETS: Array[Vector3] = [
	Vector3(-0.12, 0.40, 0.24),
	Vector3(-0.02, 0.30, 0.24),
	Vector3(0.08, 0.46, 0.24),
	Vector3(-0.06, 0.74, 0.24),
]

var reduced_motion: bool = false

var _cards_root: Node3D
var _fallback_fridge_root: Node3D
var _desk_anchor: Node3D
var _hovered_card_id: String = ""
var _current_phase: String = "lamp"
var _populating_defaults: bool = false

var _items: Dictionary = {}
var _hover_tweens: Dictionary = {}
var _phase_tween: Tween
var _owned_sockets: Array[Node3D] = []
var _fallback_tex_cache: Dictionary = {}
var _paper_tile_tex: Texture2D
var _paper_tile_checked: bool = false


func _enter_tree() -> void:
	_connect_event_bus()


func _ready() -> void:
	_ensure_containers()
	_sync_initial_settings()
	_connect_event_bus()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_disconnect_event_bus()
		_kill_all_tweens()
		_cleanup_external_and_orphan_nodes()


func _exit_tree() -> void:
	_disconnect_event_bus()
	_kill_all_tweens()
	_cleanup_external_and_orphan_nodes()
	_items.clear()
	_owned_sockets.clear()
	_fallback_tex_cache.clear()
	_paper_tile_tex = null
	_paper_tile_checked = false
	_desk_anchor = null
	_hovered_card_id = ""


# --- Public API ---

func populate_default_gallery(desk_anchor: Node3D = null, fridge_sockets: Array = []) -> void:
	_ensure_containers()
	_clear_default_items()
	_desk_anchor = desk_anchor if (desk_anchor != null and is_instance_valid(desk_anchor)) else null

	_populating_defaults = true
	for i: int in range(DEFAULT_POLAROIDS.size()):
		var base_name: String = DEFAULT_POLAROIDS[i]
		var pose: Dictionary = DEFAULT_DESK_POSES[i % DEFAULT_DESK_POSES.size()]
		var rot_deg: Vector3 = pose.get("rot", Vector3(-76.0, 0.0, 0.0)) as Vector3
		var pos: Vector3 = pose.get("pos", Vector3.ZERO) as Vector3
		var basis := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)))
		add_polaroid(base_name, base_name, Transform3D(basis, pos), "")

	var resolved_sockets: Array[Node3D] = _resolve_fridge_sockets(fridge_sockets)
	for i: int in range(DEFAULT_FRIDGE_NOTES.size()):
		var doodle_name: String = DEFAULT_FRIDGE_NOTES[i]
		var sock: Node3D = resolved_sockets[i % resolved_sockets.size()]
		add_fridge_note(doodle_name, doodle_name, sock, "")
	_populating_defaults = false


func add_polaroid(card_id: String, texture_base_name: String, local_xform: Transform3D, bound_entry_id: String = "") -> Node3D:
	_ensure_containers()
	_connect_event_bus()
	var resolved_id: String = card_id if not card_id.is_empty() else ("polaroid_%d" % _items.size())
	_remove_item_by_id(resolved_id)

	var tex_info: Dictionary = _load_polaroid_texture(texture_base_name)
	var photo_tex: Texture2D = tex_info["texture"] as Texture2D
	var is_framed: bool = bool(tex_info["is_framed"])

	var card_root := Node3D.new()
	card_root.name = _sanitize_node_name("Polaroid_" + resolved_id)
	card_root.transform = local_xform
	card_root.set_meta("card_id", resolved_id)
	card_root.set_meta("bound_entry_id", bound_entry_id)

	var paper_tint: Color = PHASE_PAPER_TINT.get(_current_phase, COTTON_PAPER) as Color

	# 1. Physical warm cotton-paper Polaroid frame (0.11m x 0.132m x 0.004m, roughness 0.88)
	var frame_mesh_inst := MeshInstance3D.new()
	frame_mesh_inst.name = "FrameMesh"
	var frame_box := BoxMesh.new()
	frame_box.size = CARD_SIZE
	frame_mesh_inst.mesh = frame_box
	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = paper_tint
	var paper_tex: Texture2D = _get_paper_tile_texture()
	if paper_tex != null:
		frame_mat.albedo_texture = paper_tex
	frame_mat.roughness = PAPER_ROUGHNESS
	frame_mat.metallic = 0.0
	frame_mat.metallic_specular = 0.22
	frame_mat.emission_enabled = true
	frame_mat.emission = WARM_HIGHLIGHT
	frame_mat.emission_energy_multiplier = 0.0
	frame_mesh_inst.material_override = frame_mat
	card_root.add_child(frame_mesh_inst)

	# 2. Recessed window rim + front photo emulsion face (roughness ~0.35)
	var recess_inst := MeshInstance3D.new()
	recess_inst.name = "RecessRim"
	var recess_quad := QuadMesh.new()
	recess_quad.size = PHOTO_SIZE + Vector2(0.0018, 0.0018)
	recess_inst.mesh = recess_quad
	recess_inst.position = Vector3(0.0, PHOTO_OFFSET_Y, CARD_SIZE.z * 0.5 + 0.00006)
	var recess_mat := StandardMaterial3D.new()
	recess_mat.albedo_color = PAPER_RECESS
	recess_mat.roughness = 0.90
	recess_mat.metallic = 0.0
	recess_inst.material_override = recess_mat
	recess_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card_root.add_child(recess_inst)

	var photo_inst := MeshInstance3D.new()
	photo_inst.name = "PhotoFace"
	var photo_quad := QuadMesh.new()
	photo_quad.size = PHOTO_SIZE
	photo_inst.mesh = photo_quad
	photo_inst.position = Vector3(0.0, PHOTO_OFFSET_Y, CARD_SIZE.z * 0.5 + 0.00016)
	var photo_mat := StandardMaterial3D.new()
	photo_mat.albedo_color = Color.WHITE
	photo_mat.albedo_texture = photo_tex
	photo_mat.roughness = PHOTO_ROUGHNESS
	photo_mat.metallic = 0.02
	photo_mat.metallic_specular = 0.56
	photo_mat.emission_enabled = true
	photo_mat.emission = WARM_HIGHLIGHT
	photo_mat.emission_energy_multiplier = 0.0
	if is_framed and photo_tex != null:
		var crop: Dictionary = _compute_framed_photo_uv(photo_tex)
		photo_mat.uv1_offset = crop["offset"] as Vector3
		photo_mat.uv1_scale = crop["scale"] as Vector3
	photo_inst.material_override = photo_mat
	photo_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card_root.add_child(photo_inst)

	# 3. Warm paper backing layer
	var back_inst := MeshInstance3D.new()
	back_inst.name = "PaperBack"
	var back_quad := QuadMesh.new()
	back_quad.size = Vector2(CARD_SIZE.x - 0.004, CARD_SIZE.y - 0.004)
	back_inst.mesh = back_quad
	back_inst.position = Vector3(0.0, 0.0, -CARD_SIZE.z * 0.5 - 0.0001)
	back_inst.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	var back_mat := StandardMaterial3D.new()
	back_mat.albedo_color = PAPER_BACK
	if paper_tex != null:
		back_mat.albedo_texture = paper_tex
	back_mat.roughness = BACK_ROUGHNESS
	back_mat.metallic = 0.0
	back_inst.material_override = back_mat
	back_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card_root.add_child(back_inst)

	_attach_pick_area(card_root, resolved_id, Vector3(CARD_SIZE.x, CARD_SIZE.y, 0.010))

	var parent_target: Node3D = _desk_anchor if (_desk_anchor != null and is_instance_valid(_desk_anchor)) else _cards_root
	parent_target.add_child(card_root)

	_items[resolved_id] = {
		"id": resolved_id,
		"kind": "polaroid",
		"node": card_root,
		"base_origin": local_xform.origin,
		"bound_entry_id": bound_entry_id,
		"primary_mat": photo_mat,
		"frame_mat": frame_mat,
		"base_roughness": PHOTO_ROUGHNESS,
		"is_default": _populating_defaults,
	}
	return card_root


func add_fridge_note(note_id: String, doodle_base_name: String, target_socket: Node3D, bound_entry_id: String = "") -> Node3D:
	_ensure_containers()
	_connect_event_bus()
	var resolved_id: String = note_id if not note_id.is_empty() else ("note_%d" % _items.size())
	_remove_item_by_id(resolved_id)

	var tex_info: Dictionary = _load_note_texture(doodle_base_name)
	var doodle_tex: Texture2D = tex_info["texture"] as Texture2D
	var use_alpha: bool = bool(tex_info["is_alpha"])

	var note_root := Node3D.new()
	note_root.name = _sanitize_node_name("FridgeNote_" + resolved_id)
	var h: int = absi(resolved_id.hash())
	var tilt_z: float = float((h % 9) - 4) * 1.15
	note_root.rotation_degrees = Vector3(-1.6, 0.0, tilt_z)
	note_root.set_meta("card_id", resolved_id)
	note_root.set_meta("bound_entry_id", bound_entry_id)

	var paper_tint: Color = PHASE_PAPER_TINT.get(_current_phase, COTTON_PAPER) as Color

	# 1. Warm cotton sticky-note paper backing
	var paper_inst := MeshInstance3D.new()
	paper_inst.name = "NotePaperMesh"
	var paper_box := BoxMesh.new()
	paper_box.size = NOTE_SIZE
	paper_inst.mesh = paper_box
	paper_inst.position = Vector3(0.0, -0.006, 0.0012)
	var paper_mat := StandardMaterial3D.new()
	paper_mat.albedo_color = paper_tint
	var paper_tex: Texture2D = _get_paper_tile_texture()
	if paper_tex != null:
		paper_mat.albedo_texture = paper_tex
	paper_mat.roughness = 0.90
	paper_mat.metallic = 0.0
	paper_mat.emission_enabled = true
	paper_mat.emission = WARM_HIGHLIGHT
	paper_mat.emission_energy_multiplier = 0.0
	paper_inst.material_override = paper_mat
	note_root.add_child(paper_inst)

	# 2. Hand-drawn doodle layer
	var doodle_inst := MeshInstance3D.new()
	doodle_inst.name = "DoodleFace"
	var doodle_quad := QuadMesh.new()
	doodle_quad.size = NOTE_DOODLE_SIZE
	doodle_inst.mesh = doodle_quad
	doodle_inst.position = Vector3(0.0, -0.008, 0.00225)
	var doodle_mat := StandardMaterial3D.new()
	doodle_mat.albedo_color = Color.WHITE
	doodle_mat.albedo_texture = doodle_tex
	doodle_mat.roughness = 0.86
	doodle_mat.metallic = 0.0
	doodle_mat.emission_enabled = true
	doodle_mat.emission = WARM_HIGHLIGHT
	doodle_mat.emission_energy_multiplier = 0.0
	if use_alpha:
		doodle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	doodle_inst.material_override = doodle_mat
	doodle_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	note_root.add_child(doodle_inst)

	# 3. Miniature round magnet pin (ferrite core + glazed cap)
	var core_inst := MeshInstance3D.new()
	core_inst.name = "MagnetFerriteCore"
	var core_cyl := CylinderMesh.new()
	core_cyl.top_radius = 0.0052
	core_cyl.bottom_radius = 0.0052
	core_cyl.height = 0.0018
	core_cyl.radial_segments = 14
	core_inst.mesh = core_cyl
	core_inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	core_inst.position = Vector3(0.0, 0.025, 0.0022)
	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = WALNUT_INK
	core_mat.roughness = 0.55
	core_mat.metallic = 0.25
	core_inst.material_override = core_mat
	note_root.add_child(core_inst)

	var pin_inst := MeshInstance3D.new()
	pin_inst.name = "MagnetPinCap"
	var pin_cyl := CylinderMesh.new()
	pin_cyl.top_radius = 0.0076
	pin_cyl.bottom_radius = 0.0085
	pin_cyl.height = 0.0044
	pin_cyl.radial_segments = 18
	pin_inst.mesh = pin_cyl
	pin_inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	pin_inst.position = Vector3(0.0, 0.025, 0.0044)
	var pin_mat := StandardMaterial3D.new()
	pin_mat.albedo_color = MAGNET_COLORS[h % MAGNET_COLORS.size()]
	pin_mat.roughness = MAGNET_ROUGHNESS
	pin_mat.metallic = 0.08
	pin_mat.metallic_specular = 0.62
	pin_inst.material_override = pin_mat
	note_root.add_child(pin_inst)

	_attach_pick_area(note_root, resolved_id, Vector3(NOTE_SIZE.x, NOTE_SIZE.y, 0.010))

	var socket_parent: Node3D = target_socket if (target_socket != null and is_instance_valid(target_socket)) else _fallback_fridge_root
	socket_parent.add_child(note_root)

	_items[resolved_id] = {
		"id": resolved_id,
		"kind": "fridge_note",
		"node": note_root,
		"base_origin": note_root.position,
		"bound_entry_id": bound_entry_id,
		"primary_mat": doodle_mat,
		"frame_mat": paper_mat,
		"base_roughness": 0.86,
		"is_default": _populating_defaults,
	}
	return note_root


func set_hovered_card(card_id: String) -> void:
	if card_id == _hovered_card_id:
		return
	var prev_id: String = _hovered_card_id
	_hovered_card_id = card_id if (not card_id.is_empty() and _items.has(card_id)) else ""
	if not prev_id.is_empty() and _items.has(prev_id):
		_animate_item_hover(prev_id, false)
	if not _hovered_card_id.is_empty():
		_animate_item_hover(_hovered_card_id, true)
	card_hovered.emit(_hovered_card_id)


func remove_by_entry_id(entry_id: String) -> int:
	if entry_id.is_empty():
		return 0
	var to_remove: Array[String] = []
	for k: Variant in _items.keys():
		var item_id: String = String(k)
		var rec: Dictionary = _items[item_id] as Dictionary
		if String(rec.get("bound_entry_id", "")) == entry_id:
			to_remove.append(item_id)
	for item_id: String in to_remove:
		_remove_item_by_id(item_id)
	return to_remove.size()


func set_reduced_motion(enabled: bool) -> void:
	reduced_motion = enabled
	if reduced_motion and not _hover_tweens.is_empty():
		var active_ids: Array = _hover_tweens.keys()
		for k: Variant in active_ids:
			var item_id: String = String(k)
			_kill_hover_tween(item_id)
			if _items.has(item_id):
				_apply_hover_immediate(item_id, item_id == _hovered_card_id)


func clear_gallery() -> void:
	var all_ids: Array = _items.keys()
	for k: Variant in all_ids:
		_remove_item_by_id(String(k))
	_free_owned_sockets()
	_hovered_card_id = ""


func get_hovered_card_id() -> String:
	return _hovered_card_id


func get_card_node(item_id: String) -> Node3D:
	if not _items.has(item_id):
		return null
	var rec: Dictionary = _items[item_id] as Dictionary
	var n: Variant = rec.get("node", null)
	if n is Node3D and is_instance_valid(n):
		return n as Node3D
	return null


func get_polaroid_count() -> int:
	return _count_kind("polaroid")


func get_fridge_note_count() -> int:
	return _count_kind("fridge_note")


func apply_light_phase(phase_id: String, duration: float = 0.6) -> void:
	_current_phase = phase_id if PHASES.has(phase_id) else "lamp"
	var target_tint: Color = PHASE_PAPER_TINT.get(_current_phase, COTTON_PAPER) as Color
	if _phase_tween != null and _phase_tween.is_valid():
		_phase_tween.kill()
	_phase_tween = null
	if reduced_motion or duration <= 0.01 or not is_inside_tree():
		_set_all_paper_tints(target_tint)
		return
	_phase_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var has_step: bool = false
	for k: Variant in _items.keys():
		var rec: Dictionary = _items[String(k)] as Dictionary
		var fmat: Variant = rec.get("frame_mat", null)
		if fmat is StandardMaterial3D:
			_phase_tween.tween_property(fmat as StandardMaterial3D, "albedo_color", target_tint, duration)
			has_step = true
	if not has_step and _phase_tween != null:
		_phase_tween.kill()
		_phase_tween = null


# --- Hover animation & internal state ---

func _animate_item_hover(item_id: String, hovered: bool) -> void:
	_kill_hover_tween(item_id)
	if reduced_motion or not is_inside_tree():
		_apply_hover_immediate(item_id, hovered)
		return
	var rec: Dictionary = _items.get(item_id, {}) as Dictionary
	var node: Variant = rec.get("node", null)
	if not (node is Node3D) or not is_instance_valid(node):
		return
	var n3d: Node3D = node as Node3D
	var base_origin: Vector3 = rec.get("base_origin", Vector3.ZERO) as Vector3
	var lift: Vector3 = HOVER_LIFT if String(rec.get("kind", "")) == "polaroid" else Vector3(0.0, 0.006, 0.008)
	var target_pos: Vector3 = base_origin + lift if hovered else base_origin
	var pmat: StandardMaterial3D = rec.get("primary_mat", null) as StandardMaterial3D
	var fmat: StandardMaterial3D = rec.get("frame_mat", null) as StandardMaterial3D
	var base_rough: float = float(rec.get("base_roughness", PHOTO_ROUGHNESS))
	var target_rough: float = PHOTO_HOVER_ROUGHNESS if (hovered and base_rough <= 0.45) else base_rough
	var target_p_emit: float = 0.18 if hovered else 0.0
	var target_f_emit: float = 0.08 if hovered else 0.0

	var tw: Tween = create_tween().set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(n3d, "position", target_pos, HOVER_DURATION)
	if pmat != null:
		tw.tween_property(pmat, "emission_energy_multiplier", target_p_emit, HOVER_DURATION)
		tw.tween_property(pmat, "roughness", target_rough, HOVER_DURATION)
	if fmat != null:
		tw.tween_property(fmat, "emission_energy_multiplier", target_f_emit, HOVER_DURATION)
	_hover_tweens[item_id] = tw


func _apply_hover_immediate(item_id: String, hovered: bool) -> void:
	var rec: Dictionary = _items.get(item_id, {}) as Dictionary
	var node: Variant = rec.get("node", null)
	if node is Node3D and is_instance_valid(node):
		var base_origin: Vector3 = rec.get("base_origin", Vector3.ZERO) as Vector3
		var lift: Vector3 = HOVER_LIFT if String(rec.get("kind", "")) == "polaroid" else Vector3(0.0, 0.006, 0.008)
		(node as Node3D).position = base_origin + lift if hovered else base_origin
	var pmat: StandardMaterial3D = rec.get("primary_mat", null) as StandardMaterial3D
	var fmat: StandardMaterial3D = rec.get("frame_mat", null) as StandardMaterial3D
	var base_rough: float = float(rec.get("base_roughness", PHOTO_ROUGHNESS))
	if pmat != null:
		pmat.emission_energy_multiplier = 0.18 if hovered else 0.0
		pmat.roughness = PHOTO_HOVER_ROUGHNESS if (hovered and base_rough <= 0.45) else base_rough
	if fmat != null:
		fmat.emission_energy_multiplier = 0.08 if hovered else 0.0


func _remove_item_by_id(item_id: String) -> void:
	_kill_hover_tween(item_id)
	if _hovered_card_id == item_id:
		_hovered_card_id = ""
	if not _items.has(item_id):
		return
	var rec: Dictionary = _items[item_id] as Dictionary
	_items.erase(item_id)
	var node: Variant = rec.get("node", null)
	if node is Node and is_instance_valid(node):
		var n: Node = node as Node
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
		n.free()


func _clear_default_items() -> void:
	var defaults: Array[String] = []
	for k: Variant in _items.keys():
		var item_id: String = String(k)
		var rec: Dictionary = _items[item_id] as Dictionary
		if bool(rec.get("is_default", false)):
			defaults.append(item_id)
	for item_id: String in defaults:
		_remove_item_by_id(item_id)
	_free_owned_sockets()


# --- Dynamic texture loading & warm watercolor procedural fallback ---

func _load_polaroid_texture(base_name: String) -> Dictionary:
	var clean: String = _normalize_base_name(base_name, "_framed")
	var framed_path: String = EDITORIAL_DIR + clean + "_framed.png"
	if ResourceLoader.exists(framed_path):
		var res_f: Variant = load(framed_path)
		if res_f is Texture2D:
			return {"texture": res_f as Texture2D, "is_framed": true}
	var raw_path: String = EDITORIAL_DIR + clean + ".png"
	if ResourceLoader.exists(raw_path):
		var res_r: Variant = load(raw_path)
		if res_r is Texture2D:
			return {"texture": res_r as Texture2D, "is_framed": false}
	return {"texture": _get_fallback_watercolor_texture(clean, false), "is_framed": false}


func _load_note_texture(base_name: String) -> Dictionary:
	var clean: String = _normalize_base_name(base_name, "_alpha")
	var alpha_path: String = EDITORIAL_DIR + clean + "_alpha.png"
	if ResourceLoader.exists(alpha_path):
		var res_a: Variant = load(alpha_path)
		if res_a is Texture2D:
			return {"texture": res_a as Texture2D, "is_alpha": true}
	var raw_path: String = EDITORIAL_DIR + clean + ".png"
	if ResourceLoader.exists(raw_path):
		var res_r: Variant = load(raw_path)
		if res_r is Texture2D:
			return {"texture": res_r as Texture2D, "is_alpha": false}
	return {"texture": _get_fallback_watercolor_texture(clean, true), "is_alpha": true}


func _get_paper_tile_texture() -> Texture2D:
	if _paper_tile_checked:
		return _paper_tile_tex
	_paper_tile_checked = true
	if ResourceLoader.exists(PAPER_TILE_PATH):
		var res: Variant = load(PAPER_TILE_PATH)
		if res is Texture2D:
			_paper_tile_tex = res as Texture2D
	return _paper_tile_tex


func _get_fallback_watercolor_texture(seed_key: String, is_doodle: bool) -> ImageTexture:
	var cache_key: String = ("doodle:" if is_doodle else "photo:") + seed_key
	if _fallback_tex_cache.has(cache_key):
		return _fallback_tex_cache[cache_key] as ImageTexture

	var palettes: Array[Array] = [
		[Color("E8C89E"), Color("C98A6B"), Color("6D7F8A")],
		[Color("DFE6DF"), Color("9AB0A2"), Color("C89F78")],
		[Color("F2CFA0"), Color("D68C6A"), Color("826A5C")],
		[Color("CFE0E3"), Color("9FB4BA"), Color("B8C49E")],
	]
	var h: int = absi(seed_key.hash())
	var pal: Array = palettes[h % palettes.size()]
	var c_top: Color = pal[0] as Color
	var c_mid: Color = pal[1] as Color
	var c_acc: Color = pal[2] as Color

	var sz: int = 64
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y: int in range(sz):
		var v: float = float(y) / float(sz - 1)
		for x: int in range(sz):
			var u: float = float(x) / float(sz - 1)
			var dx: float = u - 0.5
			var dy: float = v - 0.48
			var dist: float = sqrt(dx * dx + dy * dy)
			var grain: float = (sin(float(x * 13 + y * 29 + h % 97)) * 0.5 + 0.5 - 0.5) * 0.035
			if is_doodle:
				var ring: float = absf(dist - 0.24)
				var wash_a: float = clampf((0.30 - dist) * 2.2, 0.0, 0.42)
				var stroke_a: float = clampf((0.032 - ring) * 26.0, 0.0, 0.88)
				var stem: float = absf(dx + sin(v * 5.0) * 0.04)
				if v > 0.32 and v < 0.76 and stem < 0.025:
					stroke_a = maxf(stroke_a, 0.82)
				var col: Color = c_mid.lerp(WALNUT_INK, clampf(stroke_a, 0.0, 1.0))
				col.a = maxf(wash_a, stroke_a)
				img.set_pixel(x, y, col)
			else:
				var base: Color = c_top.lerp(c_mid, smoothstep(0.08, 0.78, v))
				var bloom: float = clampf(1.0 - dist * 2.1, 0.0, 1.0)
				var horizon: float = smoothstep(0.62, 0.70, v)
				var col_p: Color = base.lerp(COTTON_PAPER, bloom * 0.38).lerp(c_acc, horizon * 0.32)
				col_p = Color(
					clampf(col_p.r + grain, 0.08, 0.98),
					clampf(col_p.g + grain, 0.08, 0.97),
					clampf(col_p.b + grain, 0.08, 0.95),
					1.0
				)
				img.set_pixel(x, y, col_p)

	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_fallback_tex_cache[cache_key] = tex
	return tex


func _compute_framed_photo_uv(tex: Texture2D) -> Dictionary:
	var w: float = maxf(1.0, float(tex.get_width()))
	var h: float = maxf(1.0, float(tex.get_height()))
	if h / w < 1.05:
		return {"offset": Vector3.ZERO, "scale": Vector3.ONE}
	# Matches harmony_pass_2d.py 1262x1406 framed Polaroid inner window (x=119..1143, y=119..1143)
	return {
		"offset": Vector3(119.0 / 1262.0, 119.0 / 1406.0, 0.0),
		"scale": Vector3(1024.0 / 1262.0, 1024.0 / 1406.0, 1.0),
	}


func _normalize_base_name(raw_name: String, strip_suffix: String) -> String:
	var clean: String = raw_name.strip_edges()
	if clean.begins_with(EDITORIAL_DIR):
		clean = clean.substr(EDITORIAL_DIR.length())
	if clean.ends_with(".png"):
		clean = clean.substr(0, clean.length() - 4)
	if not strip_suffix.is_empty() and clean.ends_with(strip_suffix):
		clean = clean.substr(0, clean.length() - strip_suffix.length())
	if clean.is_empty():
		return "fallback_card"
	return clean


# --- Containers, sockets, ray-pick areas & lifecycle cleanup ---

func _ensure_containers() -> void:
	if _cards_root == null or not is_instance_valid(_cards_root):
		_cards_root = Node3D.new()
		_cards_root.name = "PolaroidCardsRoot"
		add_child(_cards_root)
	if _fallback_fridge_root == null or not is_instance_valid(_fallback_fridge_root):
		_fallback_fridge_root = Node3D.new()
		_fallback_fridge_root.name = "FallbackFridgeNotesRoot"
		_fallback_fridge_root.position = Vector3(-2.18, 0.0, -0.78)
		_fallback_fridge_root.rotation_degrees = Vector3(0.0, 12.0, 0.0)
		add_child(_fallback_fridge_root)
		for i: int in range(FALLBACK_FRIDGE_SOCKETS.size()):
			var mk := Marker3D.new()
			mk.name = "Socket_Magnet_%d" % i
			mk.position = FALLBACK_FRIDGE_SOCKETS[i]
			_fallback_fridge_root.add_child(mk)


func _resolve_fridge_sockets(fridge_sockets: Array) -> Array[Node3D]:
	var valid: Array[Node3D] = []
	for s: Variant in fridge_sockets:
		if s is Node3D and is_instance_valid(s):
			valid.append(s as Node3D)
	if valid.is_empty():
		var search_root: Node = _desk_anchor if (_desk_anchor != null and is_instance_valid(_desk_anchor)) else get_parent()
		if search_root != null and is_instance_valid(search_root):
			for i: int in range(4):
				var found: Node = search_root.find_child("Socket_Magnet_%d" % i, true, false)
				if found is Node3D:
					valid.append(found as Node3D)
	if valid.is_empty():
		for child: Node in _fallback_fridge_root.get_children():
			if child is Node3D:
				valid.append(child as Node3D)
		return valid
	while valid.size() < DEFAULT_FRIDGE_NOTES.size():
		var idx: int = valid.size()
		var base_sock: Node3D = valid[0]
		var host: Node = base_sock.get_parent() if base_sock.get_parent() != null else base_sock
		var extra := Marker3D.new()
		extra.name = "Socket_Magnet_Auto_%d" % idx
		if host == base_sock:
			extra.position = Vector3(0.06, 0.34, 0.0)
		else:
			extra.position = base_sock.position + Vector3(0.06, 0.34 * float(idx - 2), 0.0)
		host.add_child(extra)
		_owned_sockets.append(extra)
		valid.append(extra)
	return valid


func _attach_pick_area(holder: Node3D, item_id: String, box_size: Vector3) -> void:
	var area := Area3D.new()
	area.name = "HoverArea"
	area.monitoring = false
	area.monitorable = true
	area.input_ray_pickable = true
	area.set_meta("card_id", item_id)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	area.add_child(col)
	area.mouse_entered.connect(_on_area_mouse_entered.bind(item_id))
	area.mouse_exited.connect(_on_area_mouse_exited.bind(item_id))
	holder.add_child(area)


func _on_area_mouse_entered(item_id: String) -> void:
	set_hovered_card(item_id)


func _on_area_mouse_exited(item_id: String) -> void:
	if _hovered_card_id == item_id:
		set_hovered_card("")


func _set_all_paper_tints(tint: Color) -> void:
	for k: Variant in _items.keys():
		var rec: Dictionary = _items[String(k)] as Dictionary
		var fmat: Variant = rec.get("frame_mat", null)
		if fmat is StandardMaterial3D:
			(fmat as StandardMaterial3D).albedo_color = tint


func _count_kind(kind_name: String) -> int:
	var n: int = 0
	for k: Variant in _items.keys():
		var rec: Dictionary = _items[String(k)] as Dictionary
		if String(rec.get("kind", "")) == kind_name:
			n += 1
	return n


func _sanitize_node_name(raw: String) -> String:
	var out: String = raw.replace("/", "_").replace(":", "_").replace(".", "_")
	return out if not out.is_empty() else "Item"


func _get_autoload(autoload_name: String) -> Node:
	var tree: SceneTree = get_tree() if is_inside_tree() else null
	if tree == null:
		var ml: MainLoop = Engine.get_main_loop()
		if ml is SceneTree:
			tree = ml as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null(autoload_name)


func _sync_initial_settings() -> void:
	var ledger: Node = _get_autoload("SoulLedger")
	if ledger != null and "settings" in ledger:
		var s_obj: Variant = ledger.get("settings")
		if s_obj is Object and (s_obj as Object).has_method("get_setting"):
			var rm: Variant = (s_obj as Object).call("get_setting", "reduced_motion", false)
			set_reduced_motion(bool(rm))


func _connect_event_bus() -> void:
	var bus: Node = _get_autoload("EventBus")
	if bus == null:
		return
	if bus.has_signal("entry_hard_deleted") and not bus.is_connected("entry_hard_deleted", _on_bus_entry_hard_deleted):
		bus.connect("entry_hard_deleted", _on_bus_entry_hard_deleted)
	if bus.has_signal("settings_changed") and not bus.is_connected("settings_changed", _on_bus_settings_changed):
		bus.connect("settings_changed", _on_bus_settings_changed)
	if bus.has_signal("light_phase_changed") and not bus.is_connected("light_phase_changed", _on_bus_light_phase_changed):
		bus.connect("light_phase_changed", _on_bus_light_phase_changed)


func _disconnect_event_bus() -> void:
	var bus: Node = _get_autoload("EventBus")
	if bus == null:
		return
	if bus.has_signal("entry_hard_deleted") and bus.is_connected("entry_hard_deleted", _on_bus_entry_hard_deleted):
		bus.disconnect("entry_hard_deleted", _on_bus_entry_hard_deleted)
	if bus.has_signal("settings_changed") and bus.is_connected("settings_changed", _on_bus_settings_changed):
		bus.disconnect("settings_changed", _on_bus_settings_changed)
	if bus.has_signal("light_phase_changed") and bus.is_connected("light_phase_changed", _on_bus_light_phase_changed):
		bus.disconnect("light_phase_changed", _on_bus_light_phase_changed)


func _on_bus_entry_hard_deleted(entry_id: String, _state_epoch: int = 0, _affected_props: Array = []) -> void:
	remove_by_entry_id(entry_id)


func _on_bus_settings_changed(a: Variant = null, b: Variant = null) -> void:
	if a is Dictionary:
		var d: Dictionary = a as Dictionary
		if d.has("reduced_motion"):
			set_reduced_motion(bool(d["reduced_motion"]))
	elif String(a) == "reduced_motion":
		set_reduced_motion(bool(b))


func _on_bus_light_phase_changed(phase: String, duration: float = 0.6) -> void:
	apply_light_phase(phase, duration)


func _kill_hover_tween(item_id: String) -> void:
	if not _hover_tweens.has(item_id):
		return
	var tw: Variant = _hover_tweens[item_id]
	_hover_tweens.erase(item_id)
	if tw is Tween and (tw as Tween).is_valid():
		(tw as Tween).kill()


func _kill_all_tweens() -> void:
	for k: Variant in _hover_tweens.keys():
		var tw: Variant = _hover_tweens[k]
		if tw is Tween and (tw as Tween).is_valid():
			(tw as Tween).kill()
	_hover_tweens.clear()
	if _phase_tween != null and _phase_tween.is_valid():
		_phase_tween.kill()
	_phase_tween = null


func _free_owned_sockets() -> void:
	for sock: Node3D in _owned_sockets:
		if is_instance_valid(sock):
			if sock.get_parent() == null:
				sock.free()
			elif sock.get_parent().is_inside_tree():
				sock.get_parent().remove_child(sock)
				sock.free()
	_owned_sockets.clear()


func _cleanup_external_and_orphan_nodes() -> void:
	for k: Variant in _items.keys():
		var rec: Dictionary = _items[String(k)] as Dictionary
		var node: Variant = rec.get("node", null)
		if node is Node and is_instance_valid(node):
			var n: Node = node as Node
			var p: Node = n.get_parent()
			if p == null:
				n.free()
			elif p != self and not is_ancestor_of(n) and p.is_inside_tree():
				p.remove_child(n)
				n.free()
	_free_owned_sockets()
