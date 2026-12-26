class_name WordPuzzleBoard3D
extends Node3D

const FONT_PATH: String = "res://assets/fonts/lxgw_wenkai.ttf"
const PAPER_TOP_Y: float = 0.045

const STRIKE_DEFS: Array[Dictionary] = [
	{
		"id": &"strike_food",
		"label": "随便应付",
		"truth": "先喝热的",
		"cost": 10,
		"prop_target": &"warm_mug",
		"pos": Vector3(-1.68, PAPER_TOP_Y, -0.64),
		"size": Vector3(1.72, 0.068, 0.64),
		"is_trap": false,
	},
	{
		"id": &"strike_lamp",
		"label": "今晚算了",
		"truth": "把灯按亮",
		"cost": 10,
		"prop_target": &"desk_lamp",
		"pos": Vector3(0.24, PAPER_TOP_Y, -0.64),
		"size": Vector3(1.72, 0.068, 0.64),
		"is_trap": false,
	},
	{
		"id": &"strike_phone",
		"label": "还得回消息",
		"truth": "先关静音",
		"cost": 12,
		"prop_target": &"buzz_phone",
		"pos": Vector3(-1.68, PAPER_TOP_Y, 0.16),
		"size": Vector3(1.72, 0.068, 0.64),
		"is_trap": false,
	},
	{
		"id": &"strike_trap",
		"label": "明天肯定搞砸",
		"truth": "别想太多",
		"cost": 14,
		"prop_target": &"tangerine",
		"pos": Vector3(0.24, PAPER_TOP_Y, 0.16),
		"size": Vector3(1.72, 0.068, 0.64),
		"is_trap": true,
	},
]

const WEDGE_ID: StringName = &"wedge_tomorrow"
const WEDGE_CENTER: Vector3 = Vector3(-0.72, PAPER_TOP_Y, 1.08)
const WEDGE_COST: int = 6
const WEDGE_TRUTH: String = "留一份"
const WEDGE_HALF_SIZE: Vector3 = Vector3(1.12, 0.072, 0.68)
const WEDGE_CLOSED_OFFSET: float = 0.60
const WEDGE_OPEN_EXTRA: float = 0.72

var _built: bool = false
var _font: Font
var _time: float = 0.0

var _strikes: Dictionary = {}
var _strike_order: Array[StringName] = []

var _wedge_root: Node3D
var _wedge_left: Node3D
var _wedge_right: Node3D
var _wedge_gap_glow: MeshInstance3D
var _wedge_gap_mat: StandardMaterial3D
var _wedge_hint_label: Label3D
var _wedge_truth_card: Node3D
var _wedge_truth_label: Label3D
var _wedge_progress: float = 0.0
var _wedge_completed: bool = false


func _ready() -> void:
	_ensure_built()


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	if ResourceLoader.exists(FONT_PATH):
		_font = load(FONT_PATH) as Font
	_build_strike_cards()
	_build_wedge_group()
	reset_board()


func _build_strike_cards() -> void:
	for def: Dictionary in STRIKE_DEFS:
		var id: StringName = def["id"] as StringName
		var base_pos: Vector3 = def["pos"] as Vector3
		var card_size: Vector3 = def["size"] as Vector3
		var label_text: String = def["label"] as String
		var truth_text: String = def["truth"] as String
		var cost: int = int(def["cost"])
		var prop_target: StringName = def["prop_target"] as StringName
		var is_trap: bool = bool(def["is_trap"])

		var slot: Node3D = Node3D.new()
		slot.name = "Slot_%s" % String(id)
		slot.position = base_pos
		add_child(slot)

		# 1. Under-card (folded warm truth card revealed when fake word pops off)
		var truth_node: Node3D = Node3D.new()
		truth_node.name = "Truth_%s" % String(id)
		truth_node.position = Vector3(0.0, 0.025, 0.0)
		truth_node.scale = Vector3(0.95, 1.0, 0.94)
		slot.add_child(truth_node)

		var truth_mat: StandardMaterial3D = StandardMaterial3D.new()
		truth_mat.albedo_color = Color("#F1D292")
		truth_mat.roughness = 0.88
		var truth_mesh: MeshInstance3D = _make_box_child(
			truth_node,
			"TruthBody",
			Vector3(card_size.x - 0.06, 0.052, card_size.z - 0.04),
			Vector3.ZERO,
			truth_mat,
			true
		)
		truth_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

		var truth_rim_mat: StandardMaterial3D = StandardMaterial3D.new()
		truth_rim_mat.albedo_color = Color("#D99E44")
		truth_rim_mat.roughness = 0.72
		_make_box_child(
			truth_node,
			"TruthGoldBorder",
			Vector3(card_size.x - 0.02, 0.036, card_size.z),
			Vector3(0.0, -0.008, 0.0),
			truth_rim_mat,
			false
		)

		var truth_lbl: Label3D = _make_flat_label(
			truth_node,
			truth_text,
			Vector3(0.0, 0.040, 0.0),
			66,
			0.0040,
			Color(0.27, 0.14, 0.07, 0.0)
		)

		# 2. Top-card (restless fake word card with red strikable cue border & cost badge)
		var fake_node: Node3D = Node3D.new()
		fake_node.name = "Fake_%s" % String(id)
		fake_node.position = Vector3(0.0, 0.062, 0.0)
		slot.add_child(fake_node)

		var fake_mat: StandardMaterial3D = StandardMaterial3D.new()
		fake_mat.albedo_color = Color("#F4E5D8") if is_trap else Color("#FBF2E4")
		fake_mat.roughness = 0.90
		fake_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_make_box_child(fake_node, "FakeBody", card_size, Vector3.ZERO, fake_mat, true)

		var accent_mat: StandardMaterial3D = StandardMaterial3D.new()
		accent_mat.albedo_color = Color("#B8403A") if is_trap else Color("#DA6356")
		accent_mat.roughness = 0.65
		accent_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		# Left & bottom subtle coral-red frame strips indicating "strikable"
		_make_box_child(
			fake_node,
			"StrikeEdgeTop",
			Vector3(card_size.x, 0.012, 0.036),
			Vector3(0.0, card_size.y * 0.5 + 0.002, -card_size.z * 0.5 + 0.018),
			accent_mat,
			false
		)
		_make_box_child(
			fake_node,
			"StrikeEdgeBottom",
			Vector3(card_size.x, 0.012, 0.036),
			Vector3(0.0, card_size.y * 0.5 + 0.002, card_size.z * 0.5 - 0.018),
			accent_mat,
			false
		)

		var fake_lbl: Label3D = _make_flat_label(
			fake_node,
			label_text,
			Vector3(-0.04, card_size.y * 0.5 + 0.016, 0.01),
			66 if label_text.length() <= 5 else 54,
			0.0040,
			Color("#352218")
		)

		var badge_lbl: Label3D = _make_flat_label(
			fake_node,
			"-%d" % cost,
			Vector3(card_size.x * 0.5 - 0.24, card_size.y * 0.5 + 0.018, -card_size.z * 0.5 + 0.14),
			34,
			0.0030,
			Color(0.72, 0.22, 0.18, 0.78)
		)

		# Live red ink strike-through bar growing left->right with progress
		var bar_mat: StandardMaterial3D = StandardMaterial3D.new()
		bar_mat.albedo_color = Color("#DE3A2E")
		bar_mat.emission_enabled = true
		bar_mat.emission = Color("#FF5647")
		bar_mat.emission_energy_multiplier = 0.72
		bar_mat.roughness = 0.40
		bar_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var bar_mesh: MeshInstance3D = _make_box_child(
			fake_node,
			"StrikeProgressBar",
			Vector3(card_size.x - 0.18, 0.016, 0.068),
			Vector3(-(card_size.x - 0.18) * 0.5, card_size.y * 0.5 + 0.028, 0.03),
			bar_mat,
			false
		)
		bar_mesh.scale = Vector3(0.001, 1.0, 1.0)
		bar_mesh.visible = false

		_strikes[id] = {
			"id": id,
			"slot": slot,
			"base_pos": base_pos,
			"size": card_size,
			"label": label_text,
			"truth": truth_text,
			"cost": cost,
			"prop_target": prop_target,
			"progress": 0.0,
			"completed": false,
			"dismiss_anim": 0.0,
			"reveal_anim": 0.0,
			"wobble_seed": float(_strike_order.size()) * 1.71,
			"fake_node": fake_node,
			"fake_mat": fake_mat,
			"accent_mat": accent_mat,
			"fake_lbl": fake_lbl,
			"badge_lbl": badge_lbl,
			"bar_mesh": bar_mesh,
			"bar_mat": bar_mat,
			"truth_node": truth_node,
			"truth_lbl": truth_lbl,
		}
		_strike_order.append(id)


func _build_wedge_group() -> void:
	_wedge_root = Node3D.new()
	_wedge_root.name = "WedgeTomorrowGroup"
	_wedge_root.position = WEDGE_CENTER
	add_child(_wedge_root)

	# Folded warm-gold truth card "留一份" hidden inside the seam
	_wedge_truth_card = Node3D.new()
	_wedge_truth_card.name = "WedgeTruthCard"
	_wedge_truth_card.position = Vector3(0.0, 0.032, 0.0)
	_wedge_root.add_child(_wedge_truth_card)

	var wt_mat: StandardMaterial3D = StandardMaterial3D.new()
	wt_mat.albedo_color = Color("#F2C978")
	wt_mat.emission_enabled = true
	wt_mat.emission = Color("#FFB84A")
	wt_mat.emission_energy_multiplier = 0.25
	wt_mat.roughness = 0.80
	_make_box_child(_wedge_truth_card, "WedgeTruthBody", Vector3(1.36, 0.058, 0.62), Vector3.ZERO, wt_mat, true)

	_wedge_truth_label = _make_flat_label(
		_wedge_truth_card,
		WEDGE_TRUTH,
		Vector3(0.0, 0.044, 0.0),
		68,
		0.0041,
		Color(0.28, 0.14, 0.06, 0.0)
	)

	# Left & Right words "今晚" | "明天"
	_wedge_left = _build_wedge_half("WedgeLeftCard", "今晚", Vector3(-WEDGE_CLOSED_OFFSET, 0.050, 0.0))
	_wedge_right = _build_wedge_half("WedgeRightCard", "明天", Vector3(WEDGE_CLOSED_OFFSET, 0.050, 0.0))

	# Pulsing glowing red elastic seam strip between the two words
	_wedge_gap_mat = StandardMaterial3D.new()
	_wedge_gap_mat.albedo_color = Color("#FF7D70")
	_wedge_gap_mat.emission_enabled = true
	_wedge_gap_mat.emission = Color("#F23C2F")
	_wedge_gap_mat.emission_energy_multiplier = 1.25
	_wedge_gap_mat.roughness = 0.35
	_wedge_gap_glow = _make_box_child(
		_wedge_root,
		"WedgeElasticGlow",
		Vector3(0.09, 0.092, 0.72),
		Vector3(0.0, 0.052, 0.0),
		_wedge_gap_mat,
		false
	)

	_wedge_hint_label = _make_flat_label(
		_wedge_root,
		"↔ 撑开 -%d" % WEDGE_COST,
		Vector3(0.0, 0.028, 0.44),
		40,
		0.0034,
		Color("#B82D24")
	)

	# Geometric 3D outward wedge arrows (shown when ready to open the seam)
	var arrow_mat: StandardMaterial3D = StandardMaterial3D.new()
	arrow_mat.albedo_color = Color("#FF6A52")
	arrow_mat.emission_enabled = true
	arrow_mat.emission = Color("#FF5238")
	arrow_mat.emission_energy_multiplier = 1.45
	arrow_mat.roughness = 0.28
	arrow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var wedge_arrows: Node3D = Node3D.new()
	wedge_arrows.name = "WedgeOutArrows3D"
	wedge_arrows.position = Vector3(0.0, 0.14, 0.0)
	wedge_arrows.visible = false
	_wedge_root.add_child(wedge_arrows)
	_build_3d_arrow(wedge_arrows, "OutLeftArrow", Vector3(-0.32, 0.0, 0.0), 180.0, 0.32, arrow_mat)
	_build_3d_arrow(wedge_arrows, "OutRightArrow", Vector3(0.32, 0.0, 0.0), 0.0, 0.32, arrow_mat)

	# Single glowing 3D horizontal swipe arrow spotlighting the active fake card
	var swipe_arrow: Node3D = Node3D.new()
	swipe_arrow.name = "ActiveSwipeArrow3D"
	swipe_arrow.position = Vector3(0.0, 0.19, 0.18)
	add_child(swipe_arrow)
	_build_3d_arrow(swipe_arrow, "SwipeShaft", Vector3(0.0, 0.0, 0.0), 0.0, 1.05, arrow_mat)


func _build_wedge_half(node_name: String, text_val: String, pos: Vector3) -> Node3D:
	var half: Node3D = Node3D.new()
	half.name = node_name
	half.position = pos
	_wedge_root.add_child(half)

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color("#EFE0C8")
	mat.roughness = 0.90
	_make_box_child(half, "HalfBody", WEDGE_HALF_SIZE, Vector3.ZERO, mat, true)

	_make_flat_label(
		half,
		text_val,
		Vector3(0.0, WEDGE_HALF_SIZE.y * 0.5 + 0.016, 0.0),
		70,
		0.0042,
		Color("#301E14")
	)
	return half


func _build_3d_arrow(parent: Node3D, node_name: String, pos: Vector3, yaw_deg: float, shaft_len: float, mat: Material) -> Node3D:
	var g: Node3D = Node3D.new()
	g.name = node_name
	g.position = pos
	g.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	parent.add_child(g)
	_make_box_child(g, "Shaft", Vector3(shaft_len, 0.026, 0.048), Vector3(0.0, 0.0, 0.0), mat, false)
	var head: MeshInstance3D = MeshInstance3D.new()
	head.name = "Head"
	var prism: PrismMesh = PrismMesh.new()
	prism.size = Vector3(0.18, 0.18, 0.028)
	head.mesh = prism
	head.material_override = mat
	head.position = Vector3(shaft_len * 0.5 + 0.06, 0.0, 0.0)
	head.rotation_degrees = Vector3(-90.0, 0.0, -90.0)
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(head)
	return g


func _make_box_child(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material, casts_shadow: bool) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _make_flat_label(parent: Node3D, text_val: String, pos: Vector3, font_size: int, pixel_size: float, color: Color) -> Label3D:
	var lbl: Label3D = Label3D.new()
	lbl.text = text_val
	lbl.position = pos
	lbl.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	lbl.font_size = font_size
	lbl.pixel_size = pixel_size
	lbl.modulate = color
	lbl.outline_size = 0
	lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	if _font != null:
		lbl.font = _font
	parent.add_child(lbl)
	return lbl


func _to_world(local_pos: Vector3) -> Vector3:
	if is_inside_tree():
		return global_position + local_pos
	return position + local_pos


func _to_local_xz(world_xz: Vector2) -> Vector2:
	var origin: Vector3 = global_position if is_inside_tree() else position
	return Vector2(world_xz.x - origin.x, world_xz.y - origin.z)


func _apply_strike_visuals(entry: Dictionary) -> void:
	var progress: float = float(entry["progress"])
	var completed: bool = bool(entry["completed"])
	var card_size: Vector3 = entry["size"] as Vector3
	var bar_mesh: MeshInstance3D = entry["bar_mesh"] as MeshInstance3D
	var full_w: float = card_size.x - 0.18
	if progress > 0.005:
		bar_mesh.visible = true
		bar_mesh.scale = Vector3(maxf(progress, 0.02), 1.0, 1.0)
		bar_mesh.position.x = -full_w * 0.5 + (full_w * progress) * 0.5
	else:
		bar_mesh.visible = false

	var fake_node: Node3D = entry["fake_node"] as Node3D
	var fake_mat: StandardMaterial3D = entry["fake_mat"] as StandardMaterial3D
	var accent_mat: StandardMaterial3D = entry["accent_mat"] as StandardMaterial3D
	var fake_lbl: Label3D = entry["fake_lbl"] as Label3D
	var badge_lbl: Label3D = entry["badge_lbl"] as Label3D
	var bar_mat: StandardMaterial3D = entry["bar_mat"] as StandardMaterial3D
	var truth_node: Node3D = entry["truth_node"] as Node3D
	var truth_lbl: Label3D = entry["truth_lbl"] as Label3D

	if not completed:
		fake_node.visible = true
		var fade_amt: float = lerpf(1.0, 0.88, progress)
		fake_mat.albedo_color.a = fade_amt
		accent_mat.albedo_color.a = fade_amt
		bar_mat.albedo_color.a = 1.0
		fake_lbl.modulate.a = fade_amt
		badge_lbl.modulate.a = fade_amt
		truth_node.position.y = 0.025
		truth_node.scale = Vector3(0.95, 1.0, 0.94)
		truth_lbl.modulate.a = 0.0
	else:
		var da: float = clampf(float(entry["dismiss_anim"]), 0.0, 1.0)
		var ra: float = clampf(float(entry["reveal_anim"]), 0.0, 1.0)
		fake_node.visible = da < 0.99
		var ease_out: float = 1.0 - pow(1.0 - da, 3.0)
		fake_node.position = Vector3(ease_out * 0.36, 0.062 + sin(da * PI) * 0.34, -ease_out * 0.22)
		fake_node.rotation_degrees = Vector3(0.0, ease_out * 14.0, ease_out * 18.0)
		var alpha_left: float = maxf(0.0, 1.0 - da)
		fake_mat.albedo_color.a = alpha_left
		accent_mat.albedo_color.a = alpha_left
		bar_mat.albedo_color.a = alpha_left
		fake_lbl.modulate.a = alpha_left
		badge_lbl.modulate.a = alpha_left

		# Truth card flips & settles warmly into full size
		var rev_ease: float = 1.0 - pow(1.0 - ra, 3.0)
		truth_node.position.y = lerpf(0.025, 0.056, rev_ease)
		truth_node.scale = Vector3(lerpf(0.95, 1.0, rev_ease), 1.0, lerpf(0.94, 1.0, rev_ease))
		truth_node.rotation_degrees = Vector3(lerpf(-28.0, 0.0, rev_ease), 0.0, 0.0)
		truth_lbl.modulate.a = clampf(ra * 1.4, 0.0, 1.0)


func _apply_wedge_visuals() -> void:
	var spread: float = WEDGE_CLOSED_OFFSET + _wedge_progress * WEDGE_OPEN_EXTRA
	_wedge_left.position.x = -spread
	_wedge_right.position.x = spread

	_wedge_gap_glow.visible = not _wedge_completed
	_wedge_hint_label.visible = not _wedge_completed
	var gap_width: float = maxf(0.08, _wedge_progress * WEDGE_OPEN_EXTRA * 1.65)
	_wedge_gap_glow.scale = Vector3(gap_width / 0.09, 1.0, 1.0)

	var unfold_x: float = lerpf(0.04, 1.0, _wedge_progress)
	_wedge_truth_card.scale = Vector3(unfold_x, 1.0, lerpf(0.86, 1.0, _wedge_progress))
	_wedge_truth_card.position.y = lerpf(0.022, 0.048, _wedge_progress)
	_wedge_truth_label.modulate = Color(0.28, 0.14, 0.06, clampf((_wedge_progress - 0.10) * 1.35, 0.0, 1.0))


# ---------------------------------------------------------------------------
# Frozen Public Interface
# ---------------------------------------------------------------------------

func hit_test_desk_xz(xz: Vector2) -> Dictionary:
	_ensure_built()
	var local_xz: Vector2 = _to_local_xz(xz)

	# Check the 4 strike cards
	for id: StringName in _strike_order:
		var entry: Dictionary = _strikes[id] as Dictionary
		var bp: Vector3 = entry["base_pos"] as Vector3
		var sz: Vector3 = entry["size"] as Vector3
		var half_x: float = sz.x * 0.5 + 0.06
		var half_z: float = sz.z * 0.5 + 0.06
		if absf(local_xz.x - bp.x) <= half_x and absf(local_xz.y - bp.z) <= half_z:
			return {
				"kind": "strike",
				"id": id,
				"cost": int(entry["cost"]),
				"world_pos": _to_world(bp + Vector3(0.0, sz.y, 0.0)),
				"progress": float(entry["progress"]),
				"label": entry["label"] as String,
				"truth": entry["truth"] as String,
				"prop_target": entry["prop_target"] as StringName,
				"completed": bool(entry["completed"]),
			}

	# Check wedge seam area ("今晚" | "明天" elastic seam)
	var wedge_half_x: float = (WEDGE_CLOSED_OFFSET + _wedge_progress * WEDGE_OPEN_EXTRA) + WEDGE_HALF_SIZE.x * 0.5 + 0.06
	var wedge_half_z: float = WEDGE_HALF_SIZE.z * 0.5 + 0.14
	if absf(local_xz.x - WEDGE_CENTER.x) <= wedge_half_x and absf(local_xz.y - WEDGE_CENTER.z) <= wedge_half_z:
		return {
			"kind": "wedge",
			"id": WEDGE_ID,
			"cost": WEDGE_COST,
			"world_pos": _to_world(WEDGE_CENTER + Vector3(0.0, 0.08, 0.0)),
			"progress": _wedge_progress,
			"label": "今晚 | 明天",
			"truth": WEDGE_TRUTH,
			"prop_target": &"tomorrow_box",
			"completed": _wedge_completed,
		}

	return {
		"kind": "",
		"id": &"",
		"cost": 0,
		"world_pos": Vector3.ZERO,
		"progress": 0.0,
		"label": "",
		"truth": "",
		"prop_target": &"",
		"completed": false,
	}


func advance_strike(id: StringName, delta_progress: float) -> Dictionary:
	_ensure_built()
	if not _strikes.has(id):
		return {
			"valid": false,
			"completed": false,
			"prop_target": &"",
			"truth_text": "",
			"cost": 0,
			"progress": 0.0,
			"world_pos": Vector3.ZERO,
		}
	var entry: Dictionary = _strikes[id] as Dictionary
	var bp: Vector3 = entry["base_pos"] as Vector3
	var sz: Vector3 = entry["size"] as Vector3
	var wpos: Vector3 = _to_world(bp + Vector3(0.0, sz.y, 0.0))
	if bool(entry["completed"]):
		return {
			"valid": false,
			"completed": true,
			"prop_target": entry["prop_target"] as StringName,
			"truth_text": entry["truth"] as String,
			"cost": int(entry["cost"]),
			"progress": 1.0,
			"world_pos": wpos,
		}

	var next_prog: float = clampf(float(entry["progress"]) + maxf(delta_progress, 0.0), 0.0, 1.0)
	entry["progress"] = next_prog
	var just_completed: bool = false
	if next_prog >= 1.0:
		entry["completed"] = true
		entry["dismiss_anim"] = 0.08
		entry["reveal_anim"] = 0.14
		just_completed = true
	_apply_strike_visuals(entry)
	return {
		"valid": true,
		"completed": just_completed,
		"prop_target": entry["prop_target"] as StringName,
		"truth_text": entry["truth"] as String,
		"cost": int(entry["cost"]),
		"progress": next_prog,
		"world_pos": wpos,
	}


func advance_wedge(delta_progress: float) -> Dictionary:
	_ensure_built()
	var wpos: Vector3 = _to_world(WEDGE_CENTER + Vector3(0.0, 0.08, 0.0))
	if _wedge_completed:
		return {
			"valid": false,
			"completed": true,
			"truth_text": WEDGE_TRUTH,
			"cost": WEDGE_COST,
			"progress": 1.0,
			"world_pos": wpos,
		}
	_wedge_progress = clampf(_wedge_progress + maxf(delta_progress, 0.0), 0.0, 1.0)
	var just_completed: bool = false
	if _wedge_progress >= 1.0:
		_wedge_completed = true
		just_completed = true
	_apply_wedge_visuals()
	return {
		"valid": true,
		"completed": just_completed,
		"truth_text": WEDGE_TRUTH,
		"cost": WEDGE_COST,
		"progress": _wedge_progress,
		"world_pos": wpos,
	}


func get_committed_truths() -> Array[String]:
	_ensure_built()
	var truths: Array[String] = []
	for id: StringName in _strike_order:
		var entry: Dictionary = _strikes[id] as Dictionary
		if bool(entry["completed"]):
			truths.append(entry["truth"] as String)
	if _wedge_completed:
		truths.append(WEDGE_TRUTH)
	return truths


func get_card_world_pos(id: StringName) -> Vector3:
	_ensure_built()
	if id == WEDGE_ID:
		return _to_world(WEDGE_CENTER + Vector3(0.0, 0.08, 0.0))
	if _strikes.has(id):
		var entry: Dictionary = _strikes[id] as Dictionary
		var bp: Vector3 = entry["base_pos"] as Vector3
		var sz: Vector3 = entry["size"] as Vector3
		return _to_world(bp + Vector3(0.0, sz.y, 0.0))
	return Vector3.ZERO


func is_wedge_completed() -> bool:
	_ensure_built()
	return _wedge_completed


func is_strike_completed(id: StringName) -> bool:
	_ensure_built()
	if not _strikes.has(id):
		return false
	return bool((_strikes[id] as Dictionary)["completed"])


func reset_board() -> void:
	_ensure_built()
	for id: StringName in _strike_order:
		var entry: Dictionary = _strikes[id] as Dictionary
		entry["progress"] = 0.0
		entry["completed"] = false
		entry["dismiss_anim"] = 0.0
		entry["reveal_anim"] = 0.0
		var fake_node: Node3D = entry["fake_node"] as Node3D
		fake_node.position = Vector3(0.0, 0.062, 0.0)
		fake_node.rotation_degrees = Vector3.ZERO
		fake_node.visible = true
		var truth_node: Node3D = entry["truth_node"] as Node3D
		truth_node.rotation_degrees = Vector3.ZERO
		_apply_strike_visuals(entry)
	_wedge_progress = 0.0
	_wedge_completed = false
	_apply_wedge_visuals()


func step_board(delta: float) -> void:
	_ensure_built()
	var dt: float = maxf(delta, 0.0)
	_time += dt

	# Restless micro-wobble on incomplete fake cards + flip-out animations on completed ones
	for id: StringName in _strike_order:
		var entry: Dictionary = _strikes[id] as Dictionary
		var fake_node: Node3D = entry["fake_node"] as Node3D
		if not bool(entry["completed"]):
			var seed_val: float = float(entry["wobble_seed"])
			var wobble: float = sin(_time * 2.6 + seed_val) * 0.012
			var tilt: float = cos(_time * 2.1 + seed_val * 1.3) * 0.9
			fake_node.position = Vector3(wobble, 0.062 + absf(sin(_time * 1.9 + seed_val)) * 0.008, 0.0)
			fake_node.rotation_degrees = Vector3(0.0, tilt, 0.0)
		else:
			var da: float = float(entry["dismiss_anim"])
			var ra: float = float(entry["reveal_anim"])
			if da < 1.0 or ra < 1.0:
				entry["dismiss_anim"] = minf(1.0, da + dt * 2.4)
				entry["reveal_anim"] = minf(1.0, ra + dt * 2.8)
				_apply_strike_visuals(entry)

	# Pulsing elastic glow on uncompleted wedge seam
	if not _wedge_completed and _wedge_gap_mat != null:
		_wedge_gap_mat.emission_energy_multiplier = 0.95 + sin(_time * 4.4) * 0.42

	# Spotlight guide: 1 clear pulsing 3D swipe arrow at a time (no cluttered table!)
	var cared_done: int = 0
	var active_strike_id: StringName = &""
	for id: StringName in _strike_order:
		var e: Dictionary = _strikes[id] as Dictionary
		if bool(e["completed"]):
			cared_done += 1
		elif active_strike_id == &"" and id != &"strike_trap":
			active_strike_id = id

	var swipe_arrow: Node3D = get_node_or_null("ActiveSwipeArrow3D") as Node3D
	var wedge_arrows: Node3D = _wedge_root.get_node_or_null("WedgeOutArrows3D") as Node3D if _wedge_root != null else null
	if cared_done < 2 and active_strike_id != &"":
		var ae: Dictionary = _strikes[active_strike_id] as Dictionary
		var abp: Vector3 = ae["base_pos"] as Vector3
		var aprog: float = float(ae["progress"])
		if swipe_arrow != null:
			swipe_arrow.visible = aprog < 0.95
			var bob: float = sin(_time * 3.8) * 0.08
			swipe_arrow.position = Vector3(abp.x + bob, abp.y + 0.16, abp.z + 0.21)
		if wedge_arrows != null:
			wedge_arrows.visible = false
	elif not _wedge_completed:
		if swipe_arrow != null:
			swipe_arrow.visible = false
		if wedge_arrows != null:
			wedge_arrows.visible = true
			var spread_pulse: float = sin(_time * 3.8) * 0.04
			var ol: Node3D = wedge_arrows.get_node_or_null("OutLeftArrow") as Node3D
			var orr: Node3D = wedge_arrows.get_node_or_null("OutRightArrow") as Node3D
			if ol != null:
				ol.position.x = -0.34 - spread_pulse
			if orr != null:
				orr.position.x = 0.34 + spread_pulse
	else:
		if swipe_arrow != null:
			swipe_arrow.visible = false
		if wedge_arrows != null:
			wedge_arrows.visible = false
