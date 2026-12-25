class_name Player
extends CharacterBody3D

## Run speed in meters per second.
@export var speed: float = 6.0
## Height of a jump in meters.
@export var jump_height: float = 2.0
## Downward acceleration in meters per second squared. Real gravity is 9.8, which feels floaty.
@export var gravity: float = 25.0


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	elif Input.is_action_just_pressed("jump"):
		# The launch speed that gravity cancels out exactly at jump_height.
		velocity.y = sqrt(2.0 * gravity * jump_height)

	# The camera always looks along -Z, so stick up (negative y) is away from the camera.
	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	velocity.x = input.x * speed
	velocity.z = input.y * speed

	move_and_slide()
