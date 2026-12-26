class_name DialogueBeat
extends Resource

const MAX_SUBTITLE_CHARS: int = 24
const MAX_SUBTITLE_CHARS_LARGE: int = 16
const MAX_SUBTITLE_CHARS_HARD: int = 28

@export var beat_id: StringName = &""
@export var line_key: StringName = &""
@export var delivery_mode: NarrativeTypes.DeliveryMode = NarrativeTypes.DeliveryMode.SPOKEN_VOICE

## Leave empty for clean filmic subtitles when speaker is visually obvious.
@export var speaker_display: String = ""
## Concise single-breath line (single rendered line; preferred <= 22, hard cap 24 / 16 large).
@export var line_text: String = ""

@export var voice_cue: VoiceCue = null
## Cinema pacing holds: pre_hold_sec = establish/breathe silence, post_hold_sec = aftertaste hold.
@export var pre_hold_sec: float = 0.35
@export var post_hold_sec: float = 0.85

## Optional camera cue or subtle stage pose cue triggered when this beat starts.
@export var camera_cue_id: StringName = &""
@export var stage_cue_id: StringName = &""

## Optional gating: beat only plays if all flags present and none of these boundaries are set.
@export var required_flags: Array[StringName] = []
@export var blocked_by_boundaries: Array[StringName] = []

## Optional mic-or-hold voice response beat (100% zero-mic parity).
@export var allow_mic_voice_response: bool = false
@export var mic_fallback_label: String = ""

## Empty = linear beat (advances on voice end / gentle tap). 2–3 = quiet choice cluster.
@export var choices: Array[BeatChoice] = []
