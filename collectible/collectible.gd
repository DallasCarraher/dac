class_name Collectible
extends Area3D

signal collected

## Degrees the collectible turns per second.
@export var spin_speed: float = 120.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	rotate_y(deg_to_rad(spin_speed) * delta)


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		collected.emit()
		# Removing it now would cut off its sound, so hide it and wait for the sound to end.
		hide()
		set_deferred("monitoring", false)
		$CollectSound.play()
		await $CollectSound.finished
		queue_free()
