class_name FreedAnimal
extends Node3D
## A real animal from inside a robot one. It isn't an enemy, so nothing can hurt it and it hurts nobody.
## What it does with the broken-off part is up to each animal.

## How high it pops out of the shell, in meters.
@export var pop_height: float = 1.3
## How high the broken-off part flies before it comes down on the animal, in meters.
@export var part_height: float = 3.2
## How long the part is in the air, in seconds. The animal is dizzy until then.
@export var part_time: float = 1.6
## How close the player must be for it to greet him, in meters.
@export var greet_range: float = 7.0
## Seconds between happy hops while it greets him.
@export var hop_interval: float = 2.2

# How long popping out takes, in seconds.
const POP_TIME: float = 0.55

var age: float = 0.0
var hop_left: float = 0.0
# Where it lives from now on, in the level.
var home: Vector3
var part: Node3D

@onready var player: Player = get_tree().get_first_node_in_group("player")
@onready var model: AnimalModel = $Model
@onready var model_size: Vector3 = model.scale


func _physics_process(delta: float) -> void:
	age += delta


func pop_out(from: Vector3, to: Vector3, broken: Node3D) -> void:
	home = to
	global_position = from
	part = broken
	add_child(part)
	face_player(1.0)
	var flight: Tween = create_tween()
	flight.tween_method(fly.bind(self, from, to, pop_height), 0.0, 1.0, POP_TIME)
	flight.parallel().tween_property(model, "rotation:y", model.rotation.y + TAU * 2.0, POP_TIME)
	flight.tween_callback(squash)


func player_near() -> bool:
	return global_position.distance_to(player.global_position) < greet_range


## Turns to Dac, and hops every now and then while he is near.
func greet(delta: float) -> void:
	face_player(delta)
	hop_left -= delta
	if player_near() and hop_left <= 0.0:
		hop_left = hop_interval
		$HopSound.play()
		var hop: Tween = create_tween()
		hop.tween_method(fly.bind(self, home, home, 0.5), 0.0, 1.0, 0.35)
		hop.tween_callback(squash)


func face_player(delta: float) -> void:
	var toward: Vector3 = player.global_position - global_position
	rotation.y = lerp_angle(rotation.y, atan2(-toward.x, -toward.z), 1.0 - exp(-delta * 10.0))


func fly(along: float, what: Node3D, from: Vector3, to: Vector3, height: float) -> void:
	what.global_position = from.lerp(to, along) + Vector3.UP * height * 4.0 * along * (1.0 - along)


## The broken-off part bounces off over the animal's back, down to the floor, and shrinks away.
func drop_part(height: float) -> void:
	part.reparent(get_parent())
	var from: Vector3 = part.global_position
	var bounce: Tween = part.create_tween()
	bounce.tween_method(fly.bind(part, from, from + global_basis.z * 2.5 + Vector3.DOWN * height, 1.2), 0.0, 1.0, 0.75)
	bounce.parallel().tween_property(part, "rotation:x", part.rotation.x + TAU * 1.5, 0.75)
	bounce.parallel().tween_property(part, "scale", Vector3.ONE * 0.01, 0.2).set_delay(0.55)
	bounce.tween_callback(part.queue_free)


func squash() -> void:
	model.scale = model_size * Vector3(1.3, 0.6, 1.3)
	create_tween().tween_property(model, "scale", model_size, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
