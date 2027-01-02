class_name Checkpoint
extends AttackTarget

signal activated

@export var lantern_open_time: float = 0.55
## The scene origin stays on safe ground, away from the lantern.
@export var lantern_offset: float = -1.5

@onready var core: MeshInstance3D = $Lantern/Core


func _ready() -> void:
	$Lantern.position.x = lantern_offset
	$Collision.position.x = lantern_offset
	$Lantern/Canopy.position.y = 1.44
	core.material_override = preload("res://levels/amber.tres")
	core.hide()
	for part: MeshInstance3D in $Lantern.get_children():
		part.visibility_range_end = 75.0


func center() -> Vector3:
	return $Lantern.global_position + Vector3.UP * 1.12


func hit(_direction: Vector3, _damage: int = 1) -> void:
	if not is_in_group("attack_targets"):
		return
	# Checkpoints are placed in trail order. Retire skipped ones too, so they
	# can't steal a shot or move the respawn point back on the return trip.
	for pad: Checkpoint in get_tree().get_nodes_in_group("checkpoints"):
		pad.remove_from_group("attack_targets")
		pad.remove_from_group("checkpoints")
		if pad == self:
			break
	var player: Player = get_parent().get_node("Player")
	player.respawn_position = global_position
	activated.emit()
	$ReachedSound.play()
	var opening := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	opening.tween_property($Lantern/Canopy, "position:y", 2.07, lantern_open_time)
	core.show()
	opening.tween_property(core, "scale", Vector3.ONE, lantern_open_time).from(Vector3.ONE * 0.01)
	var glow := OmniLight3D.new()
	glow.position = core.position
	glow.light_color = Color("ff920c")
	glow.omni_range = 4.2
	glow.light_energy = 0.0
	$Lantern.add_child(glow)
	opening.tween_property(glow, "light_energy", 1.8, lantern_open_time)
