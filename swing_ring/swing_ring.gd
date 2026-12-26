class_name SwingRing
extends Node3D
## A ring the energy ball can grab, so the player swings below it. Its origin is the bottom of the ring, where the ball holds on.

## How much bigger the ring gets while a throw would grab it.
@export var ready_scale: float = 1.35

@onready var player: Player = get_tree().get_first_node_in_group("player")


func _physics_process(delta: float) -> void:
	var size: float = ready_scale if player.energy_ball.find_ring() == self else 1.0
	scale = scale.lerp(Vector3.ONE * size, 1.0 - exp(-delta * 12.0))
