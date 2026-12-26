class_name RenderTierManager
extends Node
## AppRoot child service (not an Autoload). Picks a quality tier and exposes budgets.
## Never touches Engine.time_scale.

signal tier_changed(tier: int)

enum Tier { LOW, MID, HIGH }

const BUDGETS := {
	Tier.LOW: {"msaa": 0, "shadow_size": 1024, "shadows": false, "particles": 32},
	Tier.MID: {"msaa": 1, "shadow_size": 2048, "shadows": true, "particles": 96},
	Tier.HIGH: {"msaa": 2, "shadow_size": 4096, "shadows": true, "particles": 256},
}

var tier: int = Tier.MID
var reduced_motion: bool = false
var is_compatibility: bool = true
var is_mobile_platform: bool = false


func _ready() -> void:
	detect()


func detect() -> int:
	var method := str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "gl_compatibility"))
	is_compatibility = method == "gl_compatibility"
	is_mobile_platform = OS.has_feature("mobile") or OS.has_feature("web")
	var t: int = Tier.MID
	if DisplayServer.get_name() == "headless" or is_mobile_platform or is_compatibility:
		t = Tier.LOW if (is_mobile_platform or DisplayServer.get_name() == "headless") else Tier.MID
	else:
		t = Tier.HIGH
	set_tier(t)
	return tier


func set_tier(t: int) -> void:
	t = clampi(t, Tier.LOW, Tier.HIGH)
	if t == tier and not is_node_ready():
		return
	var changed := t != tier
	tier = t
	if changed:
		tier_changed.emit(tier)


func apply_settings(settings: Dictionary) -> void:
	reduced_motion = bool(settings.get("reduced_motion", reduced_motion))


func budget() -> Dictionary:
	var b: Dictionary = (BUDGETS[tier] as Dictionary).duplicate()
	if reduced_motion:
		b["particles"] = int(b["particles"]) / 4
	return b


func particle_budget() -> int:
	return int(budget()["particles"])


func msaa_for_viewport() -> Viewport.MSAA:
	match int(budget()["msaa"]):
		2: return Viewport.MSAA_4X
		1: return Viewport.MSAA_2X
	return Viewport.MSAA_DISABLED


func apply_to_viewport(vp: Viewport) -> void:
	if vp != null:
		vp.msaa_3d = msaa_for_viewport()
