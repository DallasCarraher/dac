class_name StoneDisc
extends StaticBody3D
## A stone disc in a Numa channel. Each hit from the energy ball turns it one step.
## Its groove carries the light only when it lines up with the channel.

signal turned

## Steps it starts out of line. 0 is lined up. The groove looks the same upside down, so 4 steps is a full cycle.
@export_range(0, 3) var start_turns: int = 2
## How far one hit turns it, in degrees.
@export var step_degrees: float = 45.0
## How long one turn takes, in seconds.
@export var turn_time: float = 0.25

var turns: int = 0
var locked: bool = false

@onready var face: Node3D = $Face
@onready var groove: GeometryInstance3D = $Face/Groove


func _ready() -> void:
	turns = start_turns
	face.rotation.z = deg_to_rad(turns * step_degrees)


func aligned() -> bool:
	return turns % 4 == 0


func hit(_direction: Vector3, _damage: int = 1) -> void:
	if locked:
		return
	turns += 1
	# Keep turning the same way instead of snapping back, so the stone visibly grinds round.
	var turn: Tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	turn.tween_property(face, "rotation:z", deg_to_rad(turns * step_degrees), turn_time)
	$TurnSound.play()
	turned.emit()


func set_lit(material: Material) -> void:
	groove.material_override = material
