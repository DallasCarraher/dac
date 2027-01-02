class_name Glob
extends Area3D
## A blob of Numa lobbed in an arc. A marker shows where it will land and fills up until it does.
## It splashes on landing, and touching it in the air hurts the player too.

## How long it stays in the air, in seconds. This is the player's time to get out of the marker.
@export var flight_time: float = 1.3
## Downward acceleration in meters per second squared. Higher makes a taller arc.
@export var gravity_pull: float = 12.0
## How far the splash reaches, in meters. The marker is drawn this big.
@export var splash_radius: float = 1.1
## How high the player's feet must be to clear the splash, in meters.
@export var splash_height: float = 0.6

# The spot on the floor to land on. Set this before adding it to the level.
var target: Vector3
var velocity: Vector3
var age: float = 0.0

@onready var player: Player = get_tree().get_first_node_in_group("player")
@onready var marker: MeshInstance3D = $Marker


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	# Clear the air, so the player can't come back into it.
	player.respawned.connect(queue_free)
	marker.global_position = target + Vector3.UP * 0.04
	marker.scale = Vector3.ONE * splash_radius


## Picks the speed that brings it down on the target after exactly `flight_time`.
func launch_from(from: Vector3) -> void:
	global_position = from
	velocity = (target - from) / flight_time + Vector3.UP * gravity_pull * flight_time / 2.0


func _physics_process(delta: float) -> void:
	age += delta
	global_position += velocity * delta + Vector3.DOWN * gravity_pull * delta * delta / 2.0
	velocity.y -= gravity_pull * delta
	# Wobble like jelly.
	var wobble: float = 0.14 * sin(age * 20.0)
	$Visual.scale = Vector3(1.0 - wobble, 1.0 + wobble, 1.0 - wobble)
	$Visual.rotation = Vector3(age * 3.0, age * 2.0, 0.0)
	marker.set_instance_shader_parameter("progress", minf(age / flight_time, 1.0))
	if age >= flight_time:
		land()


func land() -> void:
	global_position = target
	var offset: Vector3 = player.global_position - target
	if Vector2(offset.x, offset.z).length() < splash_radius and offset.y > -0.5 and offset.y < splash_height:
		player.take_hit()
	burst()


func burst() -> void:
	set_physics_process(false)
	set_deferred("monitoring", false)
	$Visual.hide()
	$Trail.emitting = false
	$Burst.restart()
	$SplatSound.play()
	var tween: Tween = create_tween()
	tween.tween_method(func(value: float) -> void: marker.set_instance_shader_parameter("strength", value), 1.0, 0.0, 0.25)
	await $Burst.finished
	queue_free()


func _on_body_entered(other: Node3D) -> void:
	if other is Player:
		other.take_hit()
		burst()
	# It also bursts on walls, but the floor at the target belongs to `land`.
	elif global_position.distance_to(target) > 0.8:
		burst()
