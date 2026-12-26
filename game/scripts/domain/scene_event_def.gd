class_name SceneEventDef
extends Resource

@export var event_id: StringName = &""
@export var display_title: String = ""
@export var pillar: NarrativeTypes.EmotionalPillar = NarrativeTypes.EmotionalPillar.SELF_LOVE
@export_range(1, 30, 1) var day_index: int = 1
@export var time_label: String = ""

## Stage binding: resolves to res://scenes/stages/<stage_id>.tscn
@export var stage_id: StringName = &""
@export var entry_camera_cue_id: StringName = &"cam_wide"
@export var lighting_mood: NarrativeTypes.LightingMood = NarrativeTypes.LightingMood.RAIN_NIGHT
@export var ambience_track_id: StringName = &""
@export_range(0, 3, 1) var music_stem_level: int = 0

## Eligibility metadata for organic branching & QA reachability audits.
@export var eligibility_tracks: Array[NarrativeTypes.PrimaryTrack] = []
@export var included_in_showcase: bool = true
## Hard-blocked whenever profile.family_boundary_locked == true.
@export var is_family_reconcile_prompt: bool = false
@export var required_flags: Array[StringName] = []
@export var blocked_by_boundaries: Array[StringName] = []

## Cinema 4-beat framing holds for this scene (3.0–5.0s establish silence; 2.5–4.5s aftertaste hold).
@export_range(0.0, 8.0, 0.25) var establish_hold_sec: float = 3.5
@export_range(0.0, 8.0, 0.25) var aftertaste_hold_sec: float = 3.0

## Authored cinematic beats and grounded tactile prop interactions.
@export var beats: Array[DialogueBeat] = []
@export var tactile_actions: Array[TactilePropAction] = []

## Minimum tactile actions required before the scene can gently close (0 = pure cinema/choice beat).
@export var required_action_ids: Array[StringName] = []

## Evaluated in descending priority order; last rule with empty predicates acts as guaranteed fallback.
@export var next_rules: Array[BranchRule] = []
