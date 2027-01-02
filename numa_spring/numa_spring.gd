class_name NumaSpring
extends Area3D
## A ring of stones where raw Numa can break through the ground. While it flows, walking into it gives Dac a `NumaSurge`.

signal taken

## Seconds for the Numa to shoot up, or to sink back.
@export var rise_time: float = 0.45
## Starts flowing by itself. Turn it off when something else, like a boss fight, decides when.
@export var flows_at_start: bool = true

var flowing: bool = false
var tween: Tween

@onready var numa: Node3D = $Numa


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	numa.hide()
	if flows_at_start:
		erupt()


func erupt() -> void:
	flowing = true
	numa.show()
	numa.scale = Vector3(1.0, 0.01, 1.0)
	restart_tween().tween_property(numa, "scale", Vector3.ONE, rise_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	$Drops.emitting = true
	$EruptSound.play()
	# He may be standing on it already.
	for body: Node3D in get_overlapping_bodies():
		_on_body_entered(body)


func dry_up() -> void:
	flowing = false
	$Drops.emitting = false
	restart_tween().tween_property(numa, "scale", Vector3(0.3, 0.01, 0.3), rise_time)
	tween.tween_callback(numa.hide)


func restart_tween() -> Tween:
	if tween:
		tween.kill()
	tween = create_tween()
	return tween


func _on_body_entered(body: Node3D) -> void:
	if flowing and body is Player:
		dry_up()
		body.surge.start()
		taken.emit()
