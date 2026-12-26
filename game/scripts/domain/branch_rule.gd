class_name BranchRule
extends Resource

@export var next_event_id: StringName = &""
@export var priority: int = 0

## Empty = matches any primary track.
@export var match_tracks: Array[NarrativeTypes.PrimaryTrack] = []
@export var require_family_boundary_locked: bool = false
@export var required_flags: Array[StringName] = []
@export var forbidden_flags: Array[StringName] = []
@export var forbidden_boundaries: Array[StringName] = []
## Optional minimum soft resonance on a pillar (pillar int -> min float).
@export var min_pillar_resonance: Dictionary[int, float] = {}
