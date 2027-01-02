class_name Tide
extends Node3D
## The water inside the Tidebell. Each crescent dial lowers it one step, uncovering the platforms below.
## Touching the water sends the player back to the last checkpoint, because Dac can't swim.

## Water height at each stage, in meters, from flooded to drained. The last one sits under the floor.
@export var levels: Array[float] = [12.0, 8.0, 4.0, -1.0]
## How long one drop takes, in seconds. Long enough to watch the next platforms come up.
@export var drop_time: float = 3.0
## The orb in the dome's crown, which glows brighter with each drop.
@export var orb: MeshInstance3D
@export var orb_light: OmniLight3D
## Orb glow when flooded and when drained. It brightens evenly in between.
@export var orb_glow_dim: float = 0.3
@export var orb_glow_lit: float = 6.0
@export var light_energy_lit: float = 8.0

var stage: int = 0


func _ready() -> void:
	position.y = levels[0]
	set_glow(0.0)


## Lowers the water if the dial for this stage is the one that was hit. Returns whether it did.
func lower(dial_stage: int) -> bool:
	if dial_stage != stage or stage >= levels.size() - 1:
		return false
	stage += 1
	var progress: float = float(stage) / (levels.size() - 1)
	var drop: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Physics ticks, so the water's edge and the platforms never disagree for a frame.
	drop.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	drop.tween_property(self, "position:y", levels[stage], drop_time)
	drop.tween_method(set_glow, float(stage - 1) / (levels.size() - 1), progress, drop_time)
	return true


func set_glow(amount: float) -> void:
	var material: StandardMaterial3D = orb.get_active_material(0)
	material.emission_energy_multiplier = lerpf(orb_glow_dim, orb_glow_lit, amount)
	orb_light.light_energy = light_energy_lit * amount
