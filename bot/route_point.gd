class_name RoutePoint
extends Marker3D
## One stop on the playthrough bot's route. Put it where Dac's feet should pass: on a platform he
## should reach, or in mid-air where a jump should carry him through a Whorl (about 1 m below it).
## The bot heads for the points under BotRoute in order and works out when to jump by itself.

enum Move {
	## Run there, jumping at ledges, walls and points higher than his feet.
	RUN,
	## Like RUN, but open the glide after the jump's peak and hold it until landing.
	GLIDE,
	## Jump and swing from ring to ring toward this point, then land on it.
	SWING,
}

@export var move: Move = Move.RUN
## Chained jumps for this point. 3 reaches about 4 m up but needs a runway of roughly 10 m.
@export_range(1, 3) var jumps: int = 1
## Hold still until this point comes within this many meters, such as a point on a moving platform.
## 0 sets off at once.
@export var wait_within: float = 0.0
## A moving node this point travels with, such as a moving platform.
@export var follow: Node3D

# Where `follow` was when the level started, so the point keeps its offset from it.
var follow_start: Vector3


func _ready() -> void:
	if follow:
		follow_start = follow.global_position


## Where Dac's feet should be now.
func target() -> Vector3:
	return global_position + (follow.global_position - follow_start if follow else Vector3.ZERO)
