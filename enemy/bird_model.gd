class_name BirdModel
extends AnimalModel
## Moves the wings, legs, head and crest of a bird. Its front is +Z, so a positive turn around X lowers the head
## and swings a leg back.


## Wings hang down at 0, spread out flat at about 0.75 and point up at 1.5. `sweep` folds them back.
func pose_wings(lift: float, sweep: float = 0.0) -> void:
	turn("LeftWing", Vector3(0.0, sweep, lift))
	turn("RightWing", Vector3(0.0, -sweep, -lift))


func pose_legs(back: float) -> void:
	turn("LeftLeg", Vector3(back, 0.0, 0.0))
	turn("RightLeg", Vector3(back, 0.0, 0.0))


## Only the robot bird has knees.
func pose_shins(back: float) -> void:
	turn("LeftShin", Vector3(back, 0.0, 0.0))
	turn("RightShin", Vector3(back, 0.0, 0.0))
