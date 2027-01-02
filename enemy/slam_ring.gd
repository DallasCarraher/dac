class_name SlamRing
extends Node3D
## A ring of Numa that spreads along the floor from a ground slam. It hurts the player unless he is in the air when it reaches him.

## How fast it spreads, in meters per second. The player runs at 6, so he can't outrun it.
@export var speed: float = 7.0
## How far it spreads before it fades out, in meters.
@export var max_radius: float = 9.0
## How high the player's feet must be to clear it, in meters. A full jump reaches 2.
@export var height: float = 0.45
## How thick the part that hurts is, in meters.
@export var thickness: float = 0.35

var radius: float = 0.6
# Where the player was compared to the ring on the last tick: positive is outside it.
var ahead_before: float = INF

@onready var player: Player = get_tree().get_first_node_in_group("player")


func _ready() -> void:
	# Clear the floor, so the player can't come back into it.
	player.respawned.connect(queue_free)
	draw()


func _physics_process(delta: float) -> void:
	radius += speed * delta
	if radius >= max_radius:
		queue_free()
		return
	var offset: Vector3 = player.global_position - global_position
	var ahead: float = Vector2(offset.x, offset.z).length() - radius
	# Also catch him when the ring steps right past him between two ticks.
	var crossing: bool = absf(ahead) < thickness / 2.0 or (ahead < 0.0) != (ahead_before < 0.0)
	ahead_before = ahead
	if crossing and offset.y > -0.5 and offset.y < height:
		player.take_hit()
	draw()


func draw() -> void:
	var strength: float = clampf((max_radius - radius) / 2.0, 0.0, 1.0)
	for part: MeshInstance3D in [$Core, $Wall]:
		part.set_instance_shader_parameter("radius", radius)
		part.set_instance_shader_parameter("strength", strength)
