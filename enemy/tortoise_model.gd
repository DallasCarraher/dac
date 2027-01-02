class_name TortoiseModel
extends AnimalModel
## Moves the legs, head and tail of a tortoise, and pulls them into its shell. Its front is +Z, so a positive turn
## around X lowers the head and swings a leg back.

const LEGS: Array[String] = ["LeftFrontLeg", "RightBackLeg", "RightFrontLeg", "LeftBackLeg"]


## Plods with diagonal legs together.
func walk(distance: float) -> void:
	advance(distance)
	for i: int in LEGS.size():
		turn(LEGS[i], Vector3(0.45 * sin(steps + (PI if i >= 2 else 0.0)), 0.0, 0.0))


## 0 is all the way out, 1 is all the way in. The joints are inside the shell, so shrinking a part hides it there.
func tuck(legs: float, head: float) -> void:
	for bone: String in LEGS + ["Tail"]:
		skeleton.set_bone_pose_scale(skeleton.find_bone(bone), Vector3.ONE * lerpf(1.0, 0.05, legs))
	skeleton.set_bone_pose_scale(skeleton.find_bone("Head"), Vector3.ONE * lerpf(1.0, 0.05, head))
