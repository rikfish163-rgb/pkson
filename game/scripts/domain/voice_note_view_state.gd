class_name VoiceNoteViewState
extends Resource

@export var cue_id: StringName = &""
@export var transport: NarrativeTypes.VoiceTransport = NarrativeTypes.VoiceTransport.IDLE
@export var position_sec: float = 0.0
@export var duration_sec: float = 0.0
@export var waveform: PackedFloat32Array = PackedFloat32Array()
@export var elapsed_label_key: StringName = &"voice_elapsed"
