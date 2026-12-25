extends Camera3D

## How far the camera trails sideways and forward movement, in seconds. 0 follows rigidly.
@export var horizontal_lag: float = 0.1
## How far the camera trails jumps and falls, in seconds. Higher keeps the view steadier.
@export var vertical_lag: float = 0.1

@onready var player: Node3D = get_parent()
@onready var offset: Vector3 = position


func _ready() -> void:
	# Stop inheriting the player's movement, so the camera can catch up at its own pace.
	top_level = true


# Runs on physics ticks, right after the player moves, so the two never drift apart and jitter.
func _physics_process(delta: float) -> void:
	var target: Vector3 = player.global_position + offset
	# Close a fixed share of the gap per second. exp() keeps that share the same at any tick rate.
	var horizontal: float = 1.0 - exp(-delta / horizontal_lag)
	var vertical: float = 1.0 - exp(-delta / vertical_lag)
	global_position.x = lerpf(global_position.x, target.x, horizontal)
	global_position.y = lerpf(global_position.y, target.y, vertical)
	global_position.z = lerpf(global_position.z, target.z, horizontal)
