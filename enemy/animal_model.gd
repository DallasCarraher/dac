class_name AnimalModel
extends Node3D
## Poses the bones of a local animal's model from code. The robot and the real animal have the same bones.

## How far the animal travels in one full cycle of its legs, in meters.
@export var stride: float = 0.7

var steps: float = 0.0

@onready var skeleton: Skeleton3D = find_child("Skeleton3D")


## Moves the leg cycle along with the distance covered since the last call, in meters.
func advance(distance: float) -> void:
	steps += TAU * distance / stride
	# Ease the feet back to the floor when it stands still.
	if distance < 0.001:
		steps = lerp_angle(steps, 0.0, 0.2)


func turn(bone: String, angles: Vector3) -> void:
	skeleton.set_bone_pose_rotation(skeleton.find_bone(bone), Quaternion.from_euler(angles))
