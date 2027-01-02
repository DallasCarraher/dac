extends Area3D
## Unlocks an ability for good. Each inherited scene supplies its own shape.

## Name the ability is saved under. The player's script checks for the same name.
@export var ability: String
## Degrees it turns per second.
@export var spin_speed: float = 90.0


func _ready() -> void:
	if Progress.has_ability(ability):
		queue_free()
		return
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	$Visual.rotate_y(deg_to_rad(spin_speed) * delta)


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		Progress.unlock_ability(ability)
		set_deferred("monitoring", false)
		$Visual.hide()
		$UnlockSound.play()
		await $UnlockSound.finished
		queue_free()
