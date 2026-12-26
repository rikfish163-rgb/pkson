class_name StoryManifest
extends Resource

@export var schema_version: int = 1
@export var start_event_id: StringName = &""
@export var finale_event_id: StringName = &""
@export var events: Array[SceneEventDef] = []
