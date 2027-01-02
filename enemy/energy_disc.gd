class_name EnergyDisc
extends Area3D
## A violet disc fired by the sorcerer's automatons. Flies straight, so the player can sidestep or jump it.

## Flight speed in meters per second. The player runs at 6.
@export var speed: float = 9.0
## How far it flies before it fizzles out, in meters.
@export var max_range: float = 16.0

var direction: Vector3 = Vector3.FORWARD
var traveled: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	# Clear the air, so the player can't come back into a shot.
	get_tree().get_first_node_in_group("player").respawned.connect(queue_free)


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	$Visual.rotate_y(delta * 12.0)
	traveled += speed * delta
	if traveled >= max_range:
		burst()


func burst() -> void:
	set_physics_process(false)
	set_deferred("monitoring", false)
	$Visual.hide()
	$Trail.emitting = false
	$Burst.restart()
	await $Burst.finished
	queue_free()


func _on_body_entered(other: Node3D) -> void:
	if other is Player:
		other.take_hit()
	burst()
