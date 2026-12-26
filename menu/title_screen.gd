extends Node3D
## The first screen. The player stands in the scene as decoration until a level is chosen.

## Levels in order. Each has a button named Level1, Level2 and so on, shown once the player has reached it.
@export_file("*.tscn") var levels: Array[String] = ["res://levels/level_1.tscn", "res://levels/level_2.tscn"]
## Direction the player looks, in the level's directions.
@export var player_facing: Vector3 = Vector3(-0.4, 0.0, -1.0)
## Wind blowing through the player's hair and clothes, in meters per second.
@export var wind: Vector3 = Vector3(12.0, 1.0, 2.0)
## How much the wind comes and goes, from 0 (steady) to 1 (dies down completely).
@export var gustiness: float = 0.8

var time: float = 0.0

@onready var player: Player = $Player
@onready var character: Character = $Player/Character
@onready var new_game_button: Button = $Menu/Buttons/Row/NewGame


func _ready() -> void:
	# Take away the controls, so menu input doesn't also run, jump, throw or turn the camera.
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	player.camera_arm.process_mode = Node.PROCESS_MODE_DISABLED
	player.facing = player_facing.normalized()
	# The player's camera captured the mouse when it loaded.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	for i: int in levels.size():
		var button: Button = get_node("Menu/Buttons/Level%d" % (i + 1))
		button.pressed.connect(get_tree().change_scene_to_file.bind(levels[i]))
	new_game_button.pressed.connect(_on_new_game_pressed)
	new_game_button.focus_exited.connect(new_game_button.set_text.bind("New game"))
	$Menu/Buttons/Row/Quit.pressed.connect(get_tree().quit)
	show_progress()


func _physics_process(delta: float) -> void:
	# He only knows he is standing on the floor after a move, so press him gently onto it.
	player.velocity = Vector3.DOWN
	player.move_and_slide()

	time += delta
	# Two waves that rarely line up, so the gusts don't feel like a loop.
	var gust: float = 0.5 + 0.25 * sin(time * 1.3) + 0.25 * sin(time * 3.1)
	character.wind = wind * (1.0 - gustiness * gust)


## Labels each level the player has reached with how much of it is collected.
func show_progress() -> void:
	for i: int in levels.size():
		var button: Button = get_node("Menu/Buttons/Level%d" % (i + 1))
		var level: String = levels[i].get_file().get_basename()
		var reached: bool = Progress.has_reached(level)
		button.visible = reached or i == 0
		if reached:
			button.text = "Level %d    %d / %d" % [i + 1, Progress.get_collected(level).size(), Progress.get_total(level)]
		else:
			button.text = "Play"
	new_game_button.visible = Progress.has_reached(levels[0].get_file().get_basename())
	$Menu/Buttons/Level1.grab_focus()


func _on_new_game_pressed() -> void:
	# Erasing can't be undone, so ask for a second press.
	if new_game_button.text == "New game":
		new_game_button.text = "Erase all?"
	else:
		Progress.erase()
		show_progress()
