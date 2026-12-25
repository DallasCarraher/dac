class_name Player
extends CharacterBody3D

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
## Downward acceleration in meters per second squared. Real gravity is 9.8, which feels floaty.
@export var gravity: float = 25.0
## Gravity while still rising after the jump button is released. Higher makes a tap jump lower.
@export var jump_release_gravity: float = 80.0


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		var cut_jump: bool = velocity.y > 0.0 and not Input.is_action_pressed("jump")
		velocity.y -= (jump_release_gravity if cut_jump else gravity) * delta
	elif Input.is_action_just_pressed("jump"):
		# The launch speed that gravity cancels out exactly at jump_height.
		velocity.y = sqrt(2.0 * gravity * jump_height)

	# The camera always looks along -Z, so stick up (negative y) is away from the camera.
	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var rate: float
	if is_on_floor():
		rate = ground_deceleration if input.is_zero_approx() else ground_acceleration
	else:
		rate = air_deceleration if input.is_zero_approx() else air_acceleration
	var run: Vector2 = Vector2(velocity.x, velocity.z).move_toward(input * speed, rate * delta)
	velocity.x = run.x
	velocity.z = run.y

	move_and_slide()
