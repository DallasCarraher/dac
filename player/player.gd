class_name Player
extends CharacterBody3D

signal respawned
## `chain` is 1 for a normal jump, and 2 or 3 for chained ones.
signal jumped(chain: int)
## `fall_speed` is how fast the player hit the floor, in meters per second.
signal landed(fall_speed: float)

## Run speed in meters per second.
@export var speed: float = 6.0
## How fast the player gains speed or turns on the ground, in meters per second squared.
@export var ground_acceleration: float = 40.0
## How fast the player stops on the ground when there is no input.
@export var ground_deceleration: float = 50.0
## How fast the player gains speed or turns in the air. Lower means more committed jumps.
@export var air_acceleration: float = 20.0
## How fast the player loses speed in the air when there is no input.
@export var air_deceleration: float = 10.0
## Height in meters of a jump with the button held all the way up.
@export var jump_height: float = 2.0
## Height in meters of a second jump made soon after landing the first.
@export var second_jump_height: float = 2.75
## Height in meters of a third jump made soon after landing the second. The next one starts over.
@export var third_jump_height: float = 4.0
## Run speed in meters per second needed for the third jump. Slower than this, the chain starts over.
@export var third_jump_min_speed: float = 4.0
## How long after landing a jump still continues the chain, in seconds. 0 turns chaining off.
@export var jump_chain_time: float = 0.2
## Downward acceleration in meters per second squared. Real gravity is 9.8, which feels floaty.
@export var gravity: float = 25.0
## Gravity while still rising after the jump button is released. Higher makes a tap jump lower.
@export var jump_release_gravity: float = 80.0
## How long after running off a ledge the player can still jump, in seconds. 0 turns it off.
@export var coyote_time: float = 0.1
## How long before landing a jump press still counts, in seconds. 0 turns it off.
@export var jump_buffer_time: float = 0.1
## How fast the player sinks while gliding, in meters per second. Lower glides further.
@export var glide_fall_speed: float = 2.0
## How fast opening the glide slows a fall, in meters per second squared. Higher catches him more sharply.
@export var glide_braking: float = 60.0
## How much higher each chained jump sounds than the one before. 0 makes them all sound the same.
@export var jump_chain_pitch: float = 0.15
## Landings slower than this are silent, in meters per second, so tiny drops don't tap.
@export var land_sound_min_speed: float = 3.0

var coyote_left: float = 0.0
var jump_buffer_left: float = 0.0
var jump_chain_left: float = 0.0
var jumps_chained: int = 0
var gliding: bool = false
# Sideways velocity of the moving platform the player last left. Kept until landing.
var carried: Vector2 = Vector2.ZERO
# Level direction the player last moved in. The fist flies this way.
var facing: Vector3 = Vector3.FORWARD

@onready var camera_arm: Node3D = $CameraArm
@onready var fist: Fist = $Fist
# Starts at the player's place in the level. Checkpoints move it.
@onready var respawn_position: Vector3 = global_position


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("attack"):
		fist.throw()


func _physics_process(delta: float) -> void:
	if is_on_floor():
		coyote_left = coyote_time
		jump_chain_left -= delta
		if jump_chain_left <= 0.0:
			jumps_chained = 0
	else:
		coyote_left -= delta
		var cut_jump: bool = velocity.y > 0.0 and not Input.is_action_pressed("jump")
		velocity.y -= (jump_release_gravity if cut_jump else gravity) * delta
		if gliding and velocity.y < -glide_fall_speed:
			# Cancel gravity too, so he sinks at a steady speed.
			velocity.y = move_toward(velocity.y, -glide_fall_speed, (gravity + glide_braking) * delta)

	var jump_pressed: bool = Input.is_action_just_pressed("jump")
	if jump_pressed:
		jump_buffer_left = jump_buffer_time
	else:
		jump_buffer_left -= delta

	if (jump_pressed or jump_buffer_left > 0.0) and (is_on_floor() or coyote_left > 0.0):
		# Use up both grace periods, so one press can't jump twice and a second can't jump in mid-air.
		coyote_left = 0.0
		jump_buffer_left = 0.0
		if jumps_chained == 2 and Vector2(velocity.x, velocity.z).length() < third_jump_min_speed:
			jumps_chained = 0
		var heights: Array[float] = [jump_height, second_jump_height, third_jump_height]
		# The launch speed that gravity cancels out exactly at the wanted height.
		velocity.y = sqrt(2.0 * gravity * heights[jumps_chained])
		$JumpSound.pitch_scale = 1.0 + jump_chain_pitch * jumps_chained
		$JumpSound.play()
		jumped.emit(jumps_chained + 1)
		jumps_chained = (jumps_chained + 1) % heights.size()
		# Only drains on the ground, so it measures the time since landing.
		jump_chain_left = jump_chain_time
	elif jump_pressed and Progress.has_ability("glide"):
		# Close to the floor the press is an early jump instead. Gliding would delay that landing past the buffer.
		var reach: float = maxf((-velocity.y + gravity * jump_buffer_time / 2.0) * jump_buffer_time, 0.0)
		gliding = not test_move(global_transform, Vector3.DOWN * reach)
	if is_on_floor() or not Input.is_action_pressed("jump"):
		gliding = false

	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	# Turn the input by the camera's heading, so forward always runs away from the camera.
	# Angles are negated because Vector2 turns the opposite way from a rotation around Y.
	input = input.rotated(-camera_arm.rotation.y)
	if not input.is_zero_approx():
		facing = Vector3(input.x, 0.0, input.y).normalized()
	var rate: float
	if is_on_floor():
		rate = ground_deceleration if input.is_zero_approx() else ground_acceleration
	else:
		rate = air_deceleration if input.is_zero_approx() else air_acceleration
	var run: Vector2 = Vector2(velocity.x, velocity.z).move_toward(input * speed + carried, rate * delta)
	velocity.x = run.x
	velocity.z = run.y

	# Moving onto the floor clears both of these, so read them first.
	var was_airborne: bool = not is_on_floor()
	var fall_speed: float = -velocity.y
	var platform: Vector3 = get_platform_velocity()
	move_and_slide()
	if not was_airborne and not is_on_floor():
		# Godot adds the platform's velocity on leaving. Steer around it, or air deceleration would brake it away.
		carried = Vector2(platform.x, platform.z)
	if was_airborne and is_on_floor():
		carried = Vector2.ZERO
		# On a platform, velocity is relative to it, so without this he would slide on after landing.
		velocity.x -= get_platform_velocity().x
		velocity.z -= get_platform_velocity().z
		landed.emit(fall_speed)
		if fall_speed >= land_sound_min_speed:
			$LandSound.play()


func respawn() -> void:
	$DeathSound.play()
	global_position = respawn_position
	velocity = Vector3.ZERO
	carried = Vector2.ZERO
	coyote_left = 0.0
	jump_buffer_left = 0.0
	jumps_chained = 0
	gliding = false
	camera_arm.snap_to_player()
	fist.reset()
	respawned.emit()
