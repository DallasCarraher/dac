extends Area3D

@export var active_color: Color = Color(0.2, 0.9, 0.4)

var active: bool = false

@onready var mesh: MeshInstance3D = $Mesh


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	# Only the first touch counts, so walking back never moves the respawn point backward.
	if body is Player and not active:
		active = true
		body.respawn_position = global_position
		$ReachedSound.play()
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_color = active_color
		mesh.material_override = material
