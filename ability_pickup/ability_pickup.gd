extends Area3D
## Unlocks an ability for good, then shows how to use it. It is gone once the player has the ability.
## Each ability has its own scene that inherits this one and adds the shape and the instructions.

## Name the ability is saved under. The player's script checks for the same name.
@export var ability: String
## Degrees it turns per second.
@export var spin_speed: float = 90.0
## How long the instructions stay on screen, in seconds.
@export var hint_time: float = 6.0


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
		$HUD.show()
		await get_tree().create_timer(hint_time, false).timeout
		queue_free()
