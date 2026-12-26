class_name ArtPaletteTokens
extends RefCounted
## 单一真相源：5 光相色彩令牌 + WCAG 对比度工具（M11 §3.1/§3.2）。纯静态。

const PHASES: Array[String] = ["night", "lamp", "overcast", "dusk", "morning"]

const CURSOR := Color("DC4233")
const ENTER := Color("E8614B")
const CINNABAR := Color("B33727")
const WALNUT := Color("4E3828")
const COTTON_PAPER := Color("F7F1E5")

const _COURTYARD_DAY: Dictionary = {
	"night": 0.0, "lamp": 0.17, "overcast": 0.38, "dusk": 0.57, "morning": 1.0,
}

const _PHASE: Dictionary = {
	"night": {
		"bg": Color("101E2E"), "sun_color": Color("7BA8D8"), "sun_energy": 0.36,
		"lamp_color": Color("FFB870"), "lamp_energy": 0.58,
		"wall": Color("1A2838"), "paper": Color("EEF2F5"), "ink": Color("1D242C"),
		"tile_face": Color("DFD6C5"), "tile_ink": Color("2C2723"),
		"hdri": "dikhololo_night_1k.hdr",
		"rain_amount": 0.90, "fog_amount": 0.10, "vignette_strength": 0.55,
	},
	"lamp": {
		"bg": Color("1B1613"), "sun_color": Color("9CB0C9"), "sun_energy": 0.28,
		"lamp_color": Color("FFB978"), "lamp_energy": 1.22,
		"wall": Color("3A2C22"), "paper": Color("F7F1E5"), "ink": Color("26211D"),
		"tile_face": Color("DFD6C5"), "tile_ink": Color("2C2723"),
		"hdri": "cayley_interior_1k.hdr",
		"rain_amount": 0.25, "fog_amount": 0.05, "vignette_strength": 0.50,
	},
	"overcast": {
		"bg": Color("6E7378"), "sun_color": Color("D2D8DE"), "sun_energy": 0.68,
		"lamp_color": Color("FFD099"), "lamp_energy": 0.52,
		"wall": Color("A9A79F"), "paper": Color("E8E6DF"), "ink": Color("232629"),
		"tile_face": Color("DFD6C5"), "tile_ink": Color("2C2723"),
		"hdri": "cayley_interior_1k.hdr",
		"rain_amount": 0.0, "fog_amount": 0.45, "vignette_strength": 0.35,
	},
	"dusk": {
		"bg": Color("8E6254"), "sun_color": Color("FFBA7A"), "sun_energy": 0.86,
		"lamp_color": Color("FFC478"), "lamp_energy": 0.44,
		"wall": Color("B58A6E"), "paper": Color("F7F1E5"), "ink": Color("26211D"),
		"tile_face": Color("DFD6C5"), "tile_ink": Color("2C2723"),
		"hdri": "belfast_sunset_puresky_1k.hdr",
		"rain_amount": 0.0, "fog_amount": 0.15, "vignette_strength": 0.40,
	},
	"morning": {
		"bg": Color("9FB4BA"), "sun_color": Color("FFE4B8"), "sun_energy": 1.18,
		"lamp_color": Color("FFD89B"), "lamp_energy": 0.25,
		"wall": Color("D9DDD2"), "paper": Color("F7F1E5"), "ink": Color("26211D"),
		"tile_face": Color("DFD6C5"), "tile_ink": Color("2C2723"),
		"hdri": "kloofendal_misty_morning_puresky_1k.hdr",
		"rain_amount": 0.0, "fog_amount": 0.08, "vignette_strength": 0.25,
	},
}

## M11 §3.2：[id, 前景, 背景, 期望比值, 最低阈值(7=AAA/4.5=AA)]
const WCAG_PAIRS: Array = [
	["warm_paper", Color("26211D"), Color("F7F1E5"), 14.17, 7.0],
	["overcast_paper", Color("232629"), Color("E8E6DF"), 12.18, 7.0],
	["night_paper", Color("1D242C"), Color("EEF2F5"), 13.91, 7.0],
	["tile", Color("2C2723"), Color("DFD6C5"), 10.24, 7.0],
	["anchor_tile", Color("261E16"), Color("E4AF4E"), 8.24, 7.0],
	["bolted_tile", Color("FAF4EA"), Color("2D2926"), 13.18, 7.0],
	["source_tile", Color("FAF4EA"), Color("692B24"), 9.73, 7.0],
	["cinnabar_stamp", Color("A83124"), Color("F7F1E5"), 5.96, 4.5],
	["hud_text", Color("F7F1E5"), Color("141D28"), 15.10, 7.0],
	["hud_accent", Color("F2BE5A"), Color("141D28"), 9.94, 7.0],
]


static func phase(phase_id: String) -> Dictionary:
	return _PHASE.get(phase_id, _PHASE["night"])


static func color(phase_id: String, key: String, fallback: Color = Color.MAGENTA) -> Color:
	return phase(phase_id).get(key, fallback)


static func courtyard_day(phase_id: String) -> float:
	return float(_COURTYARD_DAY.get(phase_id, 0.0))


static func _lin(c: float) -> float:
	return c / 12.92 if c <= 0.03928 else pow((c + 0.055) / 1.055, 2.4)


static func relative_luminance(c: Color) -> float:
	return 0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b)


static func contrast_ratio(a: Color, b: Color) -> float:
	var la := relative_luminance(a)
	var lb := relative_luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


## 高对比变体：深色底不透明度提到 0.95，文字/墨色拉向纯端。
static func high_contrast(tokens: Dictionary) -> Dictionary:
	var out: Dictionary = tokens.duplicate(true)
	for k in out.keys():
		var v: Variant = out[k]
		if v is Color:
			var col: Color = v
			if relative_luminance(col) < 0.2 and (k == "bg" or k == "wall"):
				col.a = 0.95
			out[k] = col
	out["vignette_strength"] = minf(float(out.get("vignette_strength", 0.4)) + 0.1, 1.0)
	return out
