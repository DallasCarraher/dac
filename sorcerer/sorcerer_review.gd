extends Node3D
## A room for comparing the sorcerer designs next to Dac. Open sorcerer_review.tscn and press F6.
## Each one stands, drifts or walks toward you, casts, and goes back.

## Seconds each one stands still before moving.
@export var idle_time: float = 3.0
## How far each one comes forward, in meters.
@export var walk_distance: float = 5.0


func _ready() -> void:
	for sorcerer: Sorcerer in find_children("*", "Sorcerer"):
		show_off(sorcerer)


func show_off(sorcerer: Sorcerer) -> void:
	while is_inside_tree():
		await wait(idle_time)
		await play_once(sorcerer, &"Talk")
		await walk(sorcerer)
		await play_once(sorcerer, &"Cast")
		await turn_around(sorcerer)
		await walk(sorcerer)
		await turn_around(sorcerer)


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


func play_once(sorcerer: Sorcerer, clip: StringName) -> void:
	if sorcerer.has_clip(clip):
		sorcerer.play(clip)
		await sorcerer.animations.animation_finished
	sorcerer.play(&"Idle")


func walk(sorcerer: Sorcerer) -> void:
	sorcerer.play(&"Move")
	var target: Vector3 = sorcerer.position - sorcerer.basis.z * walk_distance
	var tween: Tween = create_tween()
	tween.tween_property(sorcerer, "position", target, walk_distance / sorcerer.move_speed)
	await tween.finished
	sorcerer.play(&"Idle")


func turn_around(sorcerer: Sorcerer) -> void:
	var tween: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(sorcerer, "rotation:y", sorcerer.rotation.y + PI, 0.9)
	await tween.finished
