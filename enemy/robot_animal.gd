class_name RobotAnimal
extends Chaser
## A local animal the sorcerer's machines have locked inside an iron shell. Beating it breaks the shell and frees
## the real animal.

## The real animal that comes out.
@export var freed: PackedScene
## The mesh in the model that breaks off and lands on the real animal. Hidden until then.
@export var loose_part: String
## How far toward its starting place the real animal lands, in meters, so it can't drop off the platform's edge.
@export var landing_margin: float = 0.8

@onready var loose: MeshInstance3D = $Visual/Model.find_child(loose_part)


func _ready() -> void:
	super()
	loose.hide()


func flinch() -> void:
	stagger()
	squash()


## Spheres hurt but don't interrupt it, so throwing from afar can't stop it from ever attacking.
func sting() -> void:
	squash()
	if state in [State.PATROL, State.RETURN]:
		notice()


func squash() -> void:
	body.scale = Vector3(1.25, 0.6, 1.25)
	create_tween().tween_property(body, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func explode() -> void:
	super()
	$Visual/Scrap.restart()
	var animal: FreedAnimal = freed.instantiate()
	add_sibling(animal)
	var part: MeshInstance3D = loose.duplicate()
	part.show()
	animal.pop_out(visual.global_position, landing_point(), part)


## Where on the floor the real animal lands.
func landing_point() -> Vector3:
	return global_position.move_toward(start, landing_margin)
