class_name BeatChoice
extends Resource

const MIN_CHOICE_CHARS: int = 3
const MAX_CHOICE_CHARS: int = 8
const MAX_CHOICE_CHARS_HARD: int = 12

@export var choice_id: StringName = &""
@export var choice_key: StringName = &""
## Concise natural Chinese reply or quiet action (preferred 3–8 CJK glyphs; hard cap <= 12).
@export var label_text: String = ""
## True for silence / stepping back / leaving space — always equal dignity, zero penalty.
@export var is_quiet_option: bool = false

## Optional soft profile updates (no questionnaires, no fail states).
@export var track_nudge: NarrativeTypes.PrimaryTrack = NarrativeTypes.PrimaryTrack.UNSET
@export var track_weight: float = 0.0
@export var dialect_nudge: int = -1 # -1 = unchanged, else NarrativeTypes.DialectAffinity
@export var erasure_pattern_nudge: NarrativeTypes.SelfErasurePattern = NarrativeTypes.SelfErasurePattern.UNSET
@export var sets_lens_intimacy: bool = false
@export var sets_lens_ai_fatigue: bool = false
@export var sets_low_social_battery: bool = false
@export var locks_family_boundary: bool = false
@export var pillar_deltas: Dictionary[int, float] = {}
@export var sets_flags: Array[StringName] = []
@export var sets_boundaries: Array[StringName] = []

## Optional jump inside the same SceneEventDef (empty = continue sequentially).
@export var jump_to_beat_id: StringName = &""
