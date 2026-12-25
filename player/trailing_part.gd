extends Node3D
## A lock of hair or strip of cloth that swings from its own origin and lags behind the character.
## How springy and heavy all the parts feel is set on the Character.

## The free end, in this node's own space.
@export var tip: Vector3 = Vector3.UP
## The side facing away from the body, in this node's own space. The part resists swinging the other way, into the body.
@export var outward: Vector3 = Vector3.BACK
## How far this part swings compared to the others. Hair is stiffer than cloth.
@export var looseness: float = 1.0

var tip_position: Vector3
var tip_velocity: Vector3

@onready var character: Character = owner
@onready var rest: Transform3D = transform


func _ready() -> void:
	tip_position = to_global(tip)


# Parents run first, so the body has already taken this tick's pose.
func _physics_process(delta: float) -> void:
	# Where the part would be if it were rigid.
	var rigid: Transform3D = get_parent_node_3d().global_transform * rest
	var rigid_arm: Vector3 = rigid * tip - rigid.origin
	var length: float = rigid_arm.length()
	if tip_position.distance_to(rigid.origin) > length + 1.0:
		# Respawning moved him, so don't drag the part across the level.
		tip_position = rigid.origin + rigid_arm
		tip_velocity = Vector3.ZERO

	# A spring pulls the tip home while the air holds it back. The faster he moves, the further it trails.
	tip_velocity += (rigid.origin + rigid_arm - tip_position) * character.trail_stiffness / looseness * delta
	tip_velocity = character.wind + (tip_velocity - character.wind) * exp(-character.trail_drag * delta)
	var arm: Vector3 = tip_position + tip_velocity * delta - rigid.origin

	var out: Vector3 = (rigid.basis * outward).normalized()
	arm -= out * minf((arm - rigid_arm).dot(out), 0.0)
	# Swing toward the tip, but never past the limit or longer than the part really is.
	var from: Vector3 = rigid_arm / length
	var axis: Vector3 = from.cross(arm)
	var angle: float = minf(from.angle_to(arm), deg_to_rad(character.trail_angle) * looseness)
	var swing: Basis = Basis.IDENTITY if axis.is_zero_approx() else Basis(axis.normalized(), angle)

	var new_position: Vector3 = rigid.origin + swing * rigid_arm
	tip_velocity = (new_position - tip_position) / delta
	tip_position = new_position
	global_basis = swing * rigid.basis
