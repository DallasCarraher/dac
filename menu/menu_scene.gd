class_name MenuScene
extends Node3D
## Shared by the title and results screens: the player stands in the wind as decoration, without controls.

## Levels in order. On the title screen, each has a button named Level1, Level2 and so on.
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


func _ready() -> void:
	# Take away the controls, so menu input doesn't also run, jump, throw or turn the camera.
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	player.camera_arm.process_mode = Node.PROCESS_MODE_DISABLED
	player.facing = player_facing.normalized()
	# The player's camera captured the mouse when it loaded.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	# He only knows he is standing on the floor after a move, so press him gently onto it.
	player.velocity = Vector3.DOWN
	player.move_and_slide()

	time += delta
	# Two waves that rarely line up, so the gusts don't feel like a loop.
	var gust: float = 0.5 + 0.25 * sin(time * 1.3) + 0.25 * sin(time * 3.1)
	character.wind = wind * (1.0 - gustiness * gust)
