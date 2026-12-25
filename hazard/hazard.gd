extends Area3D
## Sends the player back to the last checkpoint. Also used for the pit below a level.


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		body.respawn()
