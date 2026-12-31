class_name Collectible
extends Area3D

signal collected

## Height in meters and duration in seconds of one Whorl hover cycle.
@export var bob_height: float = 0.15
@export_range(0.2, 4.0, 0.05) var hover_time: float = 1.2
@onready var whorl: Sprite3D = $Whorl
@onready var phase: float = fposmod((global_position.x + global_position.z) * 0.1, 1.0)


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	phase = fmod(phase + delta / hover_time, 1.0)
	whorl.frame = int(phase * whorl.hframes * whorl.vframes)
	whorl.position.y = bob_height * sin(phase * TAU)


func _on_body_entered(body: Node3D) -> void:
	if body is Player and is_processing():
		set_process(false)
		collected.emit()
		set_deferred("monitoring", false)
		$CollectSound.play()
		var flash: Tween = create_tween()
		flash.tween_property(whorl, "modulate", Color(2, 2, 3), 0.08)
		flash.parallel().tween_property(whorl, "pixel_size", whorl.pixel_size * 1.45, 0.08)
		flash.tween_property(whorl, "pixel_size", 0.0, 0.19)
		flash.parallel().tween_property(whorl, "position:y", 0.85, 0.19)
		await flash.finished
		if $CollectSound.playing:
			await $CollectSound.finished
		queue_free()
