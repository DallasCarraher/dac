extends Node3D
## The first screen. The player stands in the scene as decoration until Play loads the first level.

@export_file("*.tscn") var first_level: String = "res://levels/level_1.tscn"
## Direction the player looks, in the level's directions.
@export var player_facing: Vector3 = Vector3(-0.4, 0.0, -1.0)
## Wind blowing through the player's hair and clothes, in meters per second.
@export var wind: Vector3 = Vector3(12.0, 1.0, 2.0)
## How much the wind comes and goes, from 0 (steady) to 1 (dies down completely).
@export var gustiness: float = 0.8

var time: float = 0.0

@onready var player: Player = $Player
@onready var character: Character = $Player/Character


func _ready() -> void:
	# Take away the controls, so menu input doesn't also run, jump, punch or turn the camera.
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	player.camera_arm.process_mode = Node.PROCESS_MODE_DISABLED
	player.facing = player_facing.normalized()
	# The player's camera captured the mouse when it loaded.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	$Menu/Buttons/Play.pressed.connect(_on_play_pressed)
	$Menu/Buttons/Quit.pressed.connect(get_tree().quit)
	$Menu/Buttons/Play.grab_focus()


func _physics_process(delta: float) -> void:
	# He only knows he is standing on the floor after a move, so press him gently onto it.
	player.velocity = Vector3.DOWN
	player.move_and_slide()

	time += delta
	# Two waves that rarely line up, so the gusts don't feel like a loop.
	var gust: float = 0.5 + 0.25 * sin(time * 1.3) + 0.25 * sin(time * 3.1)
	character.wind = wind * (1.0 - gustiness * gust)


func _on_play_pressed() -> void:
	get_tree().change_scene_to_file(first_level)
