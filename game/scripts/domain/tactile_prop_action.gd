class_name TactilePropAction
extends Resource

@export var action_id: StringName = &""
## Must match prop_id in the active SceneStage25D layer manifest.
@export var prop_node_id: StringName = &""
@export var gesture_kind: NarrativeTypes.GestureKind = NarrativeTypes.GestureKind.TAP_TOUCH
@export var gesture_verb: NarrativeTypes.GestureVerb = NarrativeTypes.GestureVerb.HOLD

## Subtle diegetic cue: icon + <= 4 CJK chars, ONLY shown after idle_hint_delay_sec (zero tutorial banners).
@export var prompt_icon_id: StringName = &"warm_ring"
@export var prompt_short_hint: String = ""
@export_range(4.0, 20.0, 0.5) var idle_hint_delay_sec: float = 12.0

## Gesture completion thresholds (used deterministically in both live play and headless tests).
@export_range(0.0, 5.0, 0.05) var hold_fallback_sec: float = 1.2
@export_range(0.0, 400.0, 4.0) var drag_distance_px: float = 96.0

## Optional mic parity parameters (100% equivalent to hold_fallback_sec when mic is off/absent).
@export var mic_optional: bool = false
@export_range(-55.0, -10.0, 1.0) var mic_energy_threshold_db: float = -34.0
@export_range(0.2, 4.0, 0.05) var mic_sustain_sec: float = 0.9

## Real sensory feedback on the stage.
@export var foley_sfx_id: StringName = &""
@export var stage_state_after: StringName = &""
@export var reaction_beat_id: StringName = &""

## Organic profile & warmth ledger consequences.
@export var track_nudge: NarrativeTypes.PrimaryTrack = NarrativeTypes.PrimaryTrack.UNSET
@export var track_weight: float = 0.0
@export var locks_family_boundary: bool = false
@export var pillar_deltas: Dictionary[int, float] = {}
@export var sets_flags: Array[StringName] = []

## If >= 0 (valid EmotionalPillar), commits a grounded concrete memory to WarmthLedgerState.
@export var ledger_pillar: int = -1
@export var ledger_memory_key: StringName = &""
@export var ledger_memory_text: String = ""
@export var ledger_voice_echo_cue_id: StringName = &""
