class_name NarrativeTypes
extends RefCounted

## The 4-pillar emotional progression of 《给明天留一份》.
enum EmotionalPillar {
	SELF_LOVE = 0,        # 爱自己
	UNDERSTAND_LOVE = 1,  # 理解爱
	BEING_LOVED = 2,      # 被人爱
	LOVE_OTHERS = 3,      # 爱别人
}

## Implicit primary narrative track sensed from opening S1-S3 micro-events (zero questionnaires).
enum PrimaryTrack {
	UNSET = 0,
	CAMPUS = 1,          # Track U: 大学生 / 校园轻社交与成长
	WORKPLACE = 2,       # Track W: 职场青年 / 效率反噬与身体停机
	SOLO_URBAN = 3,      # Track S: 独居人群 / 城市孤岛与活人回响
	FAMILY_INTIMATE = 4, # Track F: 亲密与代际（F-A / F-B / F-C 由透镜与边界锁分流）
}

## Regional vocal affinity for casting real human voices naturally.
enum DialectAffinity {
	MANDARIN = 0,         # 标准普通话 / 北方自然口音
	SOUTHERN_SOFT = 1,    # 南方柔和普通话 / 闽台江浙语感
	CANTONESE = 2,        # 粤语 / 广府生活声景
}

## Quiet coping / self-erasure pattern sensed organically during Act I.
enum SelfErasurePattern {
	UNSET = 0,
	OVER_FUNCTIONING = 1, # 过度承担 / 嘴硬扛着
	SHUTDOWN = 2,         # 低电量退缩 / 停机
	SILENCE_ACHE = 3,     # 咽回委屈 / 沉默失语
}

## Shared-engine run mode (100% identical graph & stage scenes; zero fake demo forks).
enum RunMode {
	FULL_RUN = 0,        # 12–18 min 完整四支柱流程
	SHOWCASE_SLICE = 1,  # 3.5–4.5 min 同源精粹路演流
}

## Grounded contemporary Chinese-realism lighting palettes (warmth progression).
enum LightingMood {
	RAIN_NIGHT = 0,       # 冷雨蓝灰 + 远处暖窗点光
	CONVENIENCE_NEON = 1, # 深夜便利店荧光暖白 + 玻璃雨反光
	WARM_LAMP = 2,        # 室内台灯 2700K 琥珀暖光
	STEAM_DUSK = 3,       # 傍晚厨房油烟机暖黄 + 夕照余晖
	MORNING_SUN = 4,      # 晴朗晨光斜照 + 窗台绿意
}

## Delivery style for a single dialogue beat.
enum DeliveryMode {
	SPOKEN_VOICE = 0,     # 主对话：真实人声 + 单轨极简字幕
	AMBIENT_OVERHEARD = 1,# 环境旁听：街巷/电台/邻家真声，低干扰浮现
	QUIET_THOUGHT = 2,    # 轻声内心独白：低音量近麦或留白文字
	PROP_NOTE = 3,        # 物件便签/短信/小票上的真实生活短句
}

## Everyday physical gesture kinds (ZERO word-tile verbs; aligned with Lock §7.2).
enum GestureKind {
	TAP_TOUCH = 0,        # 轻触（开关台灯、接过热茶、递出纸巾）
	HOLD_WARMTH = 1,      # 长按停留（捧住热碗、陪坐片刻、深呼吸）
	DRAG_WIPE = 2,        # 轻擦（擦散雨窗/冰柜雾气）
	SLIDE_OPEN = 3,       # 掀开/拉开（揭开锅盖、拉开晨光窗帘、翻开便签）
	VOICE_OR_HOLD = 4,    # 轻声开口/吹气/哼唱 —— 与长按 100% 平权等效
	DRAG_MOVE = 5,        # 轻移/递过去（提菜袋、拎保温袋、挪动红凳）
	PEEL_DRAG = 6,        # 慢剥（剥开橘子皮）
	ROTATE_DIAL = 7,      # 轻旋（旋拧老收音机旋钮）
	FLIP_FACE = 8,        # 翻扣（将手机扣放在桌面上）
	STAMP_PRESS = 9,      # 轻按封缄（压下信封/折笺印记）
}

## Tactile physical verbs mapped by TactilePropController (M07).
enum GestureVerb {
	WIPE = 0,
	POUR = 1,
	PEEL = 2,
	HOLD = 3,
	PLACE = 4,
	FLIP = 5,
	STAMP = 6,
}

enum GesturePhase {
	BEGAN = 0,
	CHANGED = 1,
	ENDED = 2,
	CANCELLED = 3,
}

enum VoiceTransport {
	IDLE = 0,
	PLAYING = 1,
	PAUSED = 2,
	FINISHED = 3,
}

enum QAMode {
	NONE = 0,
	SMOKE = 1,
	CAPTURE = 2,
}
