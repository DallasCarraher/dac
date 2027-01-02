class_name DiscChannel
extends Node3D
## Carries light from a Mouth lamp through its StoneDisc children to a dial.
## Light runs along each Segment child until it meets a disc that is out of line.
## When every disc lines up, the dial unlocks and lights.

@export var dial: CrescentDial
@export var light_color: Color = Color(0.95, 0.55, 0.12)
## Seconds between the last disc lining up and the dial lighting, so the player sees the light arrive.
@export var arrive_delay: float = 0.5

var discs: Array[StoneDisc] = []
var segments: Array[GeometryInstance3D] = []
var lit_material: StandardMaterial3D = StandardMaterial3D.new()


func _ready() -> void:
	lit_material.albedo_color = light_color
	lit_material.emission_enabled = true
	lit_material.emission = light_color
	lit_material.emission_energy_multiplier = 1.5
	for child: Node in get_children():
		if child is StoneDisc:
			discs.append(child)
			child.turned.connect(update)
		elif child.name.begins_with("Segment"):
			segments.append(child)
	dial.locked = true
	update()


func update() -> void:
	# The first segment leaves the Mouth, so it is always lit. Each later one needs every disc before it lined up.
	var flowing: bool = true
	for i: int in segments.size():
		segments[i].material_override = lit_material if flowing else null
		if i < discs.size():
			flowing = flowing and discs[i].aligned()
			discs[i].set_lit(lit_material if flowing else null)
	if flowing:
		for disc: StoneDisc in discs:
			disc.locked = true
		await get_tree().create_timer(arrive_delay).timeout
		dial.locked = false
		dial.light()
