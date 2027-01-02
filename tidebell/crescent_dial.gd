class_name CrescentDial
extends StaticBody3D
## A dark crescent in the Tidebell's wall. Lighting it lowers the water, but only in order:
## a dial lights when the water has reached its stage.

@export var tide: Tide
## Which drop this dial starts, from 0 (the first, highest dial).
@export var stage: int = 0
## A locked dial ignores the energy ball. A disc channel unlocks and lights it once its light gets through.
@export var locked: bool = false
@export var lit_color: Color = Color(0.95, 0.55, 0.12)

var lit: bool = false


func hit(_direction: Vector3, _damage: int = 1) -> void:
	if not locked:
		light()


func light() -> void:
	if lit or not tide.lower(stage):
		return
	lit = true
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = lit_color
	material.emission_enabled = true
	material.emission = lit_color
	material.emission_energy_multiplier = 1.2
	$Crescent.material_override = material
	$LitSound.play()
