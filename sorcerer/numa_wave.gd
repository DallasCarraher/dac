class_name NumaWave
extends Area3D
## A wide, low crescent of Numa that races along the floor. The player can jump it or step around its tips.

## Flight speed in meters per second. The player runs at 6.
@export var speed: float = 9.0
## How far it travels before it fades out, in meters.
@export var max_range: float = 15.0
## Distance from the middle of the crescent to its tips, in meters. The collision box in the scene is this wide.
@export var reach: float = 1.6

const HEIGHT: float = 0.45
const STEPS: int = 20

var direction: Vector3 = Vector3.FORWARD
var traveled: float = 0.0

@onready var crescent: MeshInstance3D = $Crescent


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	get_tree().get_first_node_in_group("player").respawned.connect(queue_free)
	look_at(global_position + direction)
	crescent.mesh = build_crescent()


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	traveled += speed * delta
	crescent.set_instance_shader_parameter("strength", clampf((max_range - traveled) / 3.0, 0.0, 1.0))
	if traveled >= max_range:
		queue_free()


## An upright strip, bent into an arc and pointed at both tips.
func build_crescent() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in STEPS + 1:
		var across: float = float(i) / STEPS * 2.0 - 1.0
		var point := Vector3(across * reach, -HEIGHT / 2.0, across * across * 0.9)
		var tall: float = HEIGHT * 1.8 * sqrt(1.0 - across * across)
		surface.add_vertex(point)
		surface.add_vertex(point + Vector3.UP * tall)
	return surface.commit()


func _on_body_entered(other: Node3D) -> void:
	if other is Player:
		other.take_hit()
