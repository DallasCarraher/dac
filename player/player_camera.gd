extends SpringArm3D

## How far the camera trails sideways and forward movement, in seconds. 0 follows rigidly.
@export var horizontal_lag: float = 0.1
## How far the camera trails jumps and falls, in seconds. Higher keeps the view steadier.
@export var vertical_lag: float = 0.1
## Degrees the camera turns per pixel of mouse movement.
@export var mouse_sensitivity: float = 0.15
## Degrees the camera turns per second with the right stick pushed all the way.
@export var stick_speed: float = 180.0
## How long the camera takes to swing in behind the player when he locks on, in seconds.
@export var lock_lag: float = 0.14
## How far to the side the camera sits while locked on, in degrees, so the player doesn't hide the enemy.
@export var lock_side_angle: float = 9.0
## How far down the camera can look, in degrees.
@export var min_pitch: float = -70.0
## How far up the camera can look, in degrees.
@export var max_pitch: float = 20.0
## The player's body is hidden when the camera is closer than this, in meters.
@export var hide_body_distance: float = 1.2
## How far the camera jumps around when a hit shakes it, in meters.
@export var shake_distance: float = 0.12
## How long a shake takes to die down, in seconds. 0 turns it off.
@export var shake_time: float = 0.2

var shake_left: float = 0.0
var body_hidden: bool = false

@onready var player: Player = get_parent()
@onready var character: Character = $"../Character"
@onready var camera: Camera3D = $Camera
@onready var offset: Vector3 = position


func _ready() -> void:
	# Stop inheriting the player's movement, so the camera can catch up at its own pace.
	top_level = true
	# The arm starts inside the player, so it must not count the player as a wall.
	add_excluded_object(player.get_rid())
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		turn(event.screen_relative * mouse_sensitivity)
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		# This click only takes the mouse back; it must not also throw the energy ball.
		get_viewport().set_input_as_handled()


# Runs on physics ticks, right after the player moves, so the two never drift apart and jitter.
func _physics_process(delta: float) -> void:
	var stick: Vector2 = Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if player.locked_enemy:
		# Sideways flicks switch enemies instead.
		stick.x = 0.0
	turn(stick * stick_speed * delta)

	if player.locking:
		var behind: float = atan2(-player.facing.x, -player.facing.z)
		if player.locked_enemy:
			behind += deg_to_rad(lock_side_angle)
		rotation.y = lerp_angle(rotation.y, behind, 1.0 - exp(-delta / lock_lag))

	var target: Vector3 = player.global_position + offset
	# Close a fixed share of the gap per second. exp() keeps that share the same at any tick rate.
	var horizontal: float = 1.0 - exp(-delta / horizontal_lag)
	var vertical: float = 1.0 - exp(-delta / vertical_lag)
	global_position.x = lerpf(global_position.x, target.x, horizontal)
	global_position.y = lerpf(global_position.y, target.y, vertical)
	global_position.z = lerpf(global_position.z, target.z, horizontal)

	if shake_left > 0.0:
		shake_left = maxf(shake_left - delta, 0.0)
		var strength: float = shake_distance * shake_left / shake_time
		# These offsets move only the picture, so the shake can't disturb the follow or the wall check.
		camera.h_offset = randf_range(-strength, strength)
		camera.v_offset = randf_range(-strength, strength)

	# Backed against a wall the camera ends up inside the player, so keep only the shadow.
	var too_close: bool = camera.position.z < hide_body_distance
	if too_close != body_hidden:
		body_hidden = too_close
		character.show_only_shadow(too_close)


## Turns by the player's input, scaled by the camera speed they chose in the options.
func turn(degrees: Vector2) -> void:
	degrees *= Settings.camera_speed
	rotation_degrees.y = wrapf(rotation_degrees.y - degrees.x, -180.0, 180.0)
	var ceiling := minf(max_pitch, 4.0) if player.swimming else max_pitch
	rotation_degrees.x = clampf(rotation_degrees.x - degrees.y, min_pitch, ceiling)


func shake() -> void:
	shake_left = shake_time


func snap_to_player() -> void:
	global_position = player.global_position + offset
