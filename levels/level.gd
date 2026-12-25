extends Node3D

## Seconds after finishing before jump restarts the level, so a jump into the goal doesn't skip the message.
@export var restart_delay: float = 1.0
## How long the music takes to fade out at the goal, in seconds, to make room for the fanfare.
@export var music_fade_time: float = 0.6

var collected: int = 0
var total: int = 0
var finished: bool = false
var can_restart: bool = false

@onready var player: Player = $Player
@onready var goal: Goal = $Goal
@onready var count_label: Label = $HUD/Count
@onready var message_label: Label = $HUD/Message


func _ready() -> void:
	for collectible: Collectible in $Collectibles.get_children():
		total += 1
		collectible.collected.connect(_on_collected)
	goal.reached.connect(_on_goal_reached)
	update_count()


func _unhandled_input(event: InputEvent) -> void:
	if can_restart and event.is_action_pressed("jump"):
		get_tree().reload_current_scene()


func update_count() -> void:
	count_label.text = "%d / %d" % [collected, total]


func _on_collected() -> void:
	collected += 1
	update_count()


func _on_goal_reached() -> void:
	if finished:
		return
	finished = true
	player.set_physics_process(false)
	# He poses himself from his speed, so without this he would run in place.
	player.velocity = Vector3.ZERO
	player.set_process_unhandled_input(false)
	# Otherwise a chaser could still catch the player after the win.
	get_tree().call_group("enemies", "set_physics_process", false)
	message_label.text = "Level complete!\n%d of %d collected\nJump to play again" % [collected, total]
	message_label.show()
	create_tween().tween_property($Music, "volume_linear", 0.0, music_fade_time)
	await get_tree().create_timer(restart_delay).timeout
	can_restart = true
