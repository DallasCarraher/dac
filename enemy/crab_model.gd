class_name CrabModel
extends AnimalModel
## Moves the legs, claws and eyes of a crab.


## Scuttles the legs along with the distance covered since the last call, in meters.
func walk(distance: float) -> void:
	advance(distance)
	for leg: Array in [["LeftFrontLeg", 1.0, 1.0], ["RightBackLeg", -1.0, 1.0], ["LeftBackLeg", 1.0, -1.0], ["RightFrontLeg", -1.0, -1.0]]:
		turn(leg[0], Vector3(0.0, 0.0, leg[1] * 0.55 * maxf(sin(steps) * leg[2], 0.0)))


## `inward` closes the claws over the head, or spreads them when negative. `forward` reaches ahead. Both in radians.
func pose_claws(inward: float, forward: float, wave: float = 0.0) -> void:
	turn("LeftClaw", Vector3(forward, 0.0, inward + wave))
	turn("RightClaw", Vector3(forward, 0.0, -inward + wave))


func pose_eyes(tilt: Vector3) -> void:
	turn("LeftEye", tilt)
	turn("RightEye", tilt)
