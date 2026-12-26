extends AnimatableBody3D
## Carries the player back and forth between where it is placed and a second point.

## How far it travels from where it is placed, in meters. Up is Y.
@export var travel: Vector3 = Vector3(4.0, 0.0, 0.0)
## How long one trip takes, in seconds.
@export var travel_time: float = 3.0
## How long it waits at each end, in seconds, so the player can get on and off.
@export var wait_time: float = 0.75


func _ready() -> void:
	var start: Vector3 = position
	# Move on physics ticks, like the player, so he rides along without jitter.
	var tween: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_loops()
	# Speed up and slow down gently, so a rider isn't jerked at the ends.
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_interval(wait_time)
	tween.tween_property(self, "position", start + travel, travel_time)
	tween.tween_interval(wait_time)
	tween.tween_property(self, "position", start, travel_time)
