extends Node3D
## Counts and saves collectibles, and ends the level at the goal. Levels inherit level.tscn, which holds what they all share.

## Scene that jump loads after finishing: the next level, or the title screen after the last one.
@export_file("*.tscn") var next_scene: String
## Seconds after finishing before jump continues, so a jump into the goal doesn't skip the message.
@export var continue_delay: float = 1.0
## How long the music takes to fade out at the goal, in seconds, to make room for the fanfare.
@export var music_fade_time: float = 0.6

var collected: int = 0
var total: int = 0
var finished: bool = false
var can_continue: bool = false

# The name this level is saved under, such as "level_1".
@onready var level_name: String = scene_file_path.get_file().get_basename()
@onready var player: Player = $Player
@onready var goal: Goal = $Goal
@onready var count_label: Label = $HUD/Count
@onready var message_label: Label = $HUD/Message


func _ready() -> void:
	var found: PackedStringArray = Progress.get_collected(level_name)
	for collectible: Collectible in $Collectibles.get_children():
		total += 1
		if collectible.name in found:
			collected += 1
			collectible.queue_free()
		else:
			collectible.collected.connect(_on_collected.bind(collectible.name))
	Progress.enter_level(level_name, total)
	goal.reached.connect(_on_goal_reached)
	update_count()


func _unhandled_input(event: InputEvent) -> void:
	if can_continue and event.is_action_pressed("jump"):
		get_tree().change_scene_to_file(next_scene)


func update_count() -> void:
	count_label.text = "%d / %d" % [collected, total]


func _on_collected(collectible: String) -> void:
	# Saved right away, so dying or leaving the level never loses one.
	Progress.add_collected(level_name, collectible)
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
	message_label.text = "Level complete!\n%d of %d collected\nJump to continue" % [collected, total]
	message_label.show()
	create_tween().tween_property($Music, "volume_linear", 0.0, music_fade_time)
	await get_tree().create_timer(continue_delay).timeout
	can_continue = true
