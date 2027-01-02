class_name Sorcerer
extends Node3D
## One of the sorcerer designs. He faces -Z and plays the clips Idle, Move and Cast, and some designs also Talk.

## How fast the Move clip carries him, in meters per second. The commander's feet slide at any other speed.
@export var move_speed: float = 2.0
## Seconds to ease from one clip into the next.
@export var blend_time: float = 0.35

@onready var animations: AnimationPlayer = find_child("AnimationPlayer")


func _ready() -> void:
	for clip: StringName in [&"Idle", &"Move", &"Battle"]:
		if has_clip(clip):
			animations.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	animations.playback_default_blend_time = blend_time
	play(&"Idle")


func play(clip: StringName) -> void:
	animations.play(clip, blend_time)


func has_clip(clip: StringName) -> bool:
	return animations.has_animation(clip)
