class_name NumaSurge
extends Node3D
## Raw white Numa that fills Dac for a short while. His hair shines, and his punches, spins and spheres hit much harder.
## A `NumaSpring` starts it. The ring around his portrait shows how much is left.

signal started
signal ended

## How long it lasts, in seconds. Another spring fills it up again.
@export var duration: float = 14.0
## Damage of every punch, spin and sphere while it lasts. Normally they do 1.
@export_range(1, 10) var damage: int = 3
## The glow flickers for this long before it runs out, in seconds.
@export var warning_time: float = 3.0
## How much bigger his spheres get.
@export var sphere_size: float = 1.9
## Color of his spin trail while it lasts.
@export var trail_color: Color = Color(1.0, 0.98, 0.92, 0.95)

# 0 without Numa, 1 with. In between while it fades in or out.
var glow: float = 0.0
var time_left: float = 0.0
var meshes: Array[MeshInstance3D] = []
var hair := ShaderMaterial.new()
var trail: ShaderMaterial

@onready var player: Player = get_parent()
@onready var character: Character = $"../Character"
@onready var wisps: CPUParticles3D = $Wisps
@onready var light: OmniLight3D = $Light


func _ready() -> void:
	# The character comes first in the scene, so his parts are set up by now.
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://player/numa_glow.gdshader")
	hair.shader = skin.shader
	hair.set_shader_parameter(&"hair", 1.0)
	for part: Node in character.model.find_children("*", "MeshInstance3D", true, false):
		meshes.append(part)
		part.material_overlay = hair if part.name == &"HeadMesh" else skin
	trail = character.crescent.mesh.material
	# The material outlives a restart, so clear what an earlier surge left on it. Null means the color in the shader.
	trail.set_shader_parameter(&"tint", null)
	show_glow()


func active() -> bool:
	return time_left > 0.0


func start() -> void:
	time_left = duration
	trail.set_shader_parameter(&"tint", trail_color)
	wisps.emitting = true
	splash(player.global_position + Vector3.UP)
	$StartSound.play()
	started.emit()


func stop() -> void:
	if not active():
		return
	time_left = 0.0
	trail.set_shader_parameter(&"tint", null)
	wisps.emitting = false
	$EndSound.play()
	ended.emit()


func _physics_process(delta: float) -> void:
	if active():
		if time_left <= delta:
			stop()
		else:
			time_left -= delta
	var goal: float = 1.0 if active() else 0.0
	if active() and time_left < warning_time:
		# Flickers faster toward the end.
		goal = 0.55 + 0.45 * cos((warning_time - time_left) ** 1.5 * 8.0)
	glow = move_toward(glow, goal, delta * 6.0)
	show_glow()


func show_glow() -> void:
	# The face has a texture for each expression.
	hair.set_shader_parameter(&"albedo", character.face.albedo_texture)
	for part: MeshInstance3D in meshes:
		part.set_instance_shader_parameter(&"glow", glow)
	light.light_energy = 2.2 * glow


## A white burst where a powered hit lands.
func splash(point: Vector3) -> void:
	$Splash.global_position = point
	$Splash.restart()


## Turns a thrown sphere into a big, pearly one that hits as hard as his fists.
func fill_sphere(shot: EnergyBall) -> void:
	shot.damage = maxi(shot.damage, damage)
	shot.size = sphere_size
	for sparks: CPUParticles3D in [shot.sparkles, shot.get_node("Burst/Sparks")]:
		sparks.amount *= 2
		sparks.scale_amount_max *= 1.6
		sparks.color_initial_ramp = wisps.color_initial_ramp
	# A soft white flash instead of the blue ring.
	var flash: QuadMesh = $Splash.mesh.duplicate()
	flash.size = Vector2.ONE * 2.2 * sphere_size
	shot.get_node("Burst/Shockwave").mesh = flash
	shot.get_node("Visual/Ball/Light").light_energy = 3.0
