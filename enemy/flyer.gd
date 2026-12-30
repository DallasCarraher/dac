extends Enemy
## Crosses the path in a shallow dive, low enough to catch a runner at the bottom.

@export var dive_depth: float = 0.85
@export var wingbeats_per_second: float = 3.5

var phase: float = 0.0
var wingbeat: float = 0.0

@onready var player: Player = get_tree().get_first_node_in_group("player")


func _physics_process(delta: float) -> void:
	phase += delta * patrol_speed / maxf(patrol_distance, 0.01)
	wingbeat += delta * TAU * wingbeats_per_second
	global_position = start + global_basis.x * patrol_distance * sin(phase)
	global_position.y -= dive_depth * cos(2.0 * phase)
	face(player.global_position - global_position, delta)
	visual.rotation.z = -0.15 * cos(phase)
	var flap: float = 0.28 + 0.68 * sin(wingbeat)
	$Visual/RightWing.rotation.z = flap
	$Visual/LeftWing.rotation.z = -flap
