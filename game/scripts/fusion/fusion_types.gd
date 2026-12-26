class_name FusionTypes
extends RefCounted

## Soft-Anchored Fusion data definitions uniting 《给明天留一份》 6 watercolor plates
## with 《字不听话》 5 physical word-editing verbs and growing red heart cursor (20 -> 54).
## Zero forbidden glyphs, zero numeric HUD spreadsheets, full emotional continuity.

enum VerbKind {
	STRIKE = 0,
	WEDGE = 1,
	REORDER = 2,
	HOLD_CUT = 3,
	WAX_SEAL = 4,
}

const FONT_PATH: String = "res://assets/fonts/lxgw_wenkai.ttf"
const FORBIDDEN_GLYPHS: Array[String] = ["\u26a1", "\u2504", "\u26a0", "\u2702", "\u2713"]

const WATERCOLOR_STAGES: Dictionary[String, String] = {
	"act0": "scene_00_title_warm_window",
	"act1": "scene_01_rain_commute_store",
	"act2": "scene_02_apt_night_desk",
	"act3": "scene_03_hallway_outage_awning",
	"act4": "scene_04_dusk_doorway_kitchen",
	"act5": "scene_05_morning_open_window",
}


static func get_act_definitions() -> Array[Dictionary]:
	return [
		{
			"id": "act1",
			"title": "雨夜 · 便利店",
			"stage_id": "scene_01_rain_commute_store",
			"mood": NarrativeTypes.LightingMood.CONVENIENCE_NEON,
			"ambience": "amb_rain_night",
			"stem_level": 0,
			"subtitle": "雨很大，先别着急应付自己。",
			"next_subtitle": "把那口热的留给了自己。",
			"cards": [
				{
					"id": "act1_strike_umbrella",
					"verb": VerbKind.STRIKE,
					"harsh_text": "淋雨算了，别",
					"warm_text": "撑开伞",
					"keepsake_text": "雨夜里记得撑开伞",
					"hint_text": "划掉前半句",
					"sfx": "sfx_paper_rustle",
					"anchor_norm": Vector2(0.30, 0.50),
					"hearts_after": 24,
					"love_level": 1,
					"growth_after": 0.80,
					"mood_after": NarrativeTypes.LightingMood.CONVENIENCE_NEON,
				},
				{
					"id": "act1_strike_meal",
					"verb": VerbKind.STRIKE,
					"harsh_text": "随便将就，不",
					"warm_text": "买份热的",
					"keepsake_text": "晚归也要买份热的",
					"hint_text": "划掉前半句",
					"sfx": "sfx_ceramic_tap",
					"anchor_norm": Vector2(0.68, 0.48),
					"hearts_after": 28,
					"love_level": 1,
					"growth_after": 0.88,
					"mood_after": NarrativeTypes.LightingMood.WARM_LAMP,
				},
			],
		},
		{
			"id": "act2",
			"title": "夜灯 · 书桌",
			"stage_id": "scene_02_apt_night_desk",
			"mood": NarrativeTypes.LightingMood.RAIN_NIGHT,
			"ambience": "amb_rain_night",
			"stem_level": 1,
			"subtitle": "桌面嗡嗡响个不停，先给自己留一道缝。",
			"next_subtitle": "撑开一道缝，明早就有光。",
			"cards": [
				{
					"id": "act2_strike_phone",
					"verb": VerbKind.STRIKE,
					"anxious_jitter": true,
					"harsh_text": "现在别歇，",
					"warm_text": "先翻面歇会儿",
					"keepsake_text": "把催促扣下，先歇会儿",
					"hint_text": "划掉前半句",
					"sfx": "sfx_phone_flip_wood",
					"anchor_norm": Vector2(0.30, 0.46),
					"hearts_after": 32,
					"love_level": 2,
					"growth_after": 0.94,
					"mood_after": NarrativeTypes.LightingMood.WARM_LAMP,
				},
				{
					"id": "act2_wedge_tomorrow",
					"verb": VerbKind.WEDGE,
					"harsh_text": "今晚|明天",
					"warm_text": "今晚 · 留一份给明天",
					"keepsake_text": "在今晚与明天间留一份暖",
					"hint_text": "按住往下撑开",
					"sfx": "sfx_lamp_click",
					"anchor_norm": Vector2(0.67, 0.48),
					"hearts_after": 36,
					"love_level": 2,
					"growth_after": 1.00,
					"mood_after": NarrativeTypes.LightingMood.WARM_LAMP,
				},
			],
		},
		{
			"id": "act3",
			"title": "楼道 · 停电夜",
			"stage_id": "scene_03_hallway_outage_awning",
			"mood": NarrativeTypes.LightingMood.RAIN_NIGHT,
			"ambience": "amb_room_warm",
			"stem_level": 1,
			"subtitle": "楼下笨拙的好意，也值得轻轻接住。",
			"next_subtitle": "一句顺手的关心，把楼道点亮了。",
			"cards": [
				{
					"id": "act3_strike_warm_light",
					"verb": VerbKind.STRIKE,
					"harsh_text": "停电真烦，别",
					"warm_text": "借这点暖光",
					"keepsake_text": "停电夜里借了点楼道暖光",
					"hint_text": "划掉前半句",
					"sfx": "sfx_lamp_click",
					"anchor_norm": Vector2(0.30, 0.44),
					"hearts_after": 40,
					"love_level": 3,
					"growth_after": 1.06,
					"mood_after": NarrativeTypes.LightingMood.WARM_LAMP,
				},
				{
					"id": "act3_reorder_kindness",
					"verb": VerbKind.REORDER,
					"harsh_text": "不用麻烦",
					"warm_text": "顺手多的，谢谢你",
					"keepsake_text": "接住了楼道里笨拙的好意",
					"hint_text": "轻拖归位",
					"sfx": "sfx_tangerine_peel",
					"anchor_norm": Vector2(0.68, 0.50),
					"hearts_after": 44,
					"love_level": 3,
					"growth_after": 1.12,
					"mood_after": NarrativeTypes.LightingMood.WARM_LAMP,
				},
			],
		},
		{
			"id": "act4",
			"title": "黄昏 · 门边",
			"stage_id": "scene_04_dusk_doorway_kitchen",
			"mood": NarrativeTypes.LightingMood.STEAM_DUSK,
			"ambience": "amb_room_warm",
			"stem_level": 2,
			"subtitle": "有些催促不必硬扛，找准根就能松口气。",
			"next_subtitle": "守住自己的步调，晚霞依然很暖。",
			"cards": [
				{
					"id": "act4_hold_cut_boundary",
					"verb": VerbKind.HOLD_CUT,
					"harsh_text": "你总是不够懂事",
					"warm_text": "我有自己的步调",
					"keepsake_text": "剪断催促，守住自己的步调",
					"hint_text": "划断「你总是」",
					"sfx": "sfx_switch_click",
					"anchor_norm": Vector2(0.50, 0.46),
					"hearts_after": 50,
					"love_level": 4,
					"growth_after": 1.22,
					"mood_after": NarrativeTypes.LightingMood.STEAM_DUSK,
				},
			],
		},
		{
			"id": "act5",
			"title": "清晨 · 开窗",
			"stage_id": "scene_05_morning_open_window",
			"mood": NarrativeTypes.LightingMood.MORNING_SUN,
			"ambience": "amb_morning_breeze",
			"stem_level": 3,
			"subtitle": "昨晚那一笔，真的给今早留了一份。",
			"next_subtitle": "新的一天，风是暖的。",
			"cards": [
				{
					"id": "act5_wax_seal_morning",
					"verb": VerbKind.WAX_SEAL,
					"harsh_text": "封存早安",
					"warm_text": "早安",
					"keepsake_text": "把整夜的暖意封存给明天",
					"hint_text": "长按盖下火漆印",
					"sfx": "sfx_paper_fold_stamp",
					"anchor_norm": Vector2(0.50, 0.48),
					"hearts_after": 54,
					"love_level": 4,
					"growth_after": 1.32,
					"mood_after": NarrativeTypes.LightingMood.MORNING_SUN,
				},
			],
		},
	]


static func verb_name(verb: int) -> String:
	match verb:
		VerbKind.STRIKE:
			return "strike"
		VerbKind.WEDGE:
			return "wedge"
		VerbKind.REORDER:
			return "reorder"
		VerbKind.HOLD_CUT:
			return "hold_cut"
		VerbKind.WAX_SEAL:
			return "wax_seal"
		_:
			return "strike"


static func has_forbidden_glyph(text: String) -> bool:
	for glyph: String in FORBIDDEN_GLYPHS:
		if text.contains(glyph):
			return true
	return false
