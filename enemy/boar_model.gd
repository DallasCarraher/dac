class_name BoarModel
extends AnimalModel
## Moves the legs, head, ears and tail of a boar. Its front is +Z, so a positive turn around X lowers the head
## and swings a leg back.


## Trots with diagonal legs together. `gallop` blends to front legs together, then back legs together.
func walk(distance: float, gallop: float = 0.0) -> void:
	advance(distance)
	var swing: float = lerpf(0.5, 0.85, gallop)
	for leg: Array in [["LeftFrontLeg", 0.0, 0.0], ["RightBackLeg", 0.0, PI], ["RightFrontLeg", PI, 0.5], ["LeftBackLeg", PI, PI + 0.5]]:
		turn(leg[0], Vector3(swing * sin(steps + lerpf(leg[1], leg[2], gallop)), 0.0, 0.0))


## Stretches the legs out to brace: front legs forward, back legs back.
func brace(front: float, back: float) -> void:
	for side: String in ["Left", "Right"]:
		turn(side + "FrontLeg", Vector3(-front, 0.0, 0.0))
		turn(side + "BackLeg", Vector3(back, 0.0, 0.0))


## Positive spreads the ears out flat, negative folds them up.
func pose_ears(out: float) -> void:
	turn("LeftEar", Vector3(0.0, 0.0, -out))
	turn("RightEar", Vector3(0.0, 0.0, out))
