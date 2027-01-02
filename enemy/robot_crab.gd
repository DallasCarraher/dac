class_name RobotCrab
extends RobotAnimal
## A local crab the sorcerer's machines have locked inside an iron shell. Scuttles sideways around Dac, rears up,
## then dashes at him with both claws. Beating it breaks the shell and frees the real crab.

@export_group("Snap")
## It rears up to snap when the player is this close, in meters.
@export var snap_distance: float = 3.0
## How long it holds its claws up first, in seconds. This is the player's warning.
@export var snap_windup: float = 0.65
## How long before the dash it stops turning after the player, in seconds. This is what makes a sidestep work.
@export var snap_commit: float = 0.25
## How far it dashes, in meters. Touching it is what hurts.
@export var snap_dash: float = 2.8
## How long the dash takes, in seconds.
@export var snap_dash_time: float = 0.28
## How long it stands open after a dash, in seconds.
@export var snap_recovery: float = 0.8
## Shortest time from one snap to the next, in seconds.
@export var snap_cooldown: float = 1.1

@export_group("Scuttle")
## The distance it keeps while it waits to snap again, in meters.
@export var keep_distance: float = 2.6
## How far it weaves to each side, in meters.
@export var weave_width: float = 1.6
## How fast it weaves, in radians per second.
@export var weave_rate: float = 2.5

# Seconds into a snap, or negative when it isn't snapping.
var snap_time: float = -1.0
var snap_wait: float = 0.0
var weave: float = 0.0

@onready var model: CrabModel = $Visual/Model


func _physics_process(delta: float) -> void:
	var before: Vector3 = global_position
	super(delta)
	if state != State.CHASE:
		snap_time = -1.0
		snap_wait = 0.0
	# It is safe to touch while it stands open, so Dac can land beside it after jumping the dash.
	if stagger_left <= 0.0:
		monitoring = snap_time < snap_windup + snap_dash_time
	model.walk(0.0 if snap_time >= 0.0 else before.distance_to(global_position))
	pose()


## Faces the player in a fight, and otherwise walks sideways like a crab.
func face(direction: Vector3, delta: float) -> void:
	if state == State.CHASE:
		direction = player.global_position - global_position
	elif state != State.ALERT:
		direction = direction.rotated(Vector3.UP, -heading * PI / 2.0)
	super(direction, delta)


func chase(delta: float) -> void:
	if snap_time >= 0.0:
		snap(delta)
		return
	snap_wait -= delta
	weave += delta * weave_rate
	var gap: Vector3 = player.global_position - global_position
	var height: float = gap.y
	gap.y = 0.0
	if snap_wait <= 0.0 and gap.length() < snap_distance and absf(height) < 1.2:
		snap_time = 0.0
		velocity = Vector3.ZERO
		return
	var toward: Vector3 = gap.normalized()
	var spot: Vector3 = player.global_position - toward * keep_distance + toward.cross(Vector3.UP) * sin(weave) * weave_width
	walk_toward(spot, chase_speed, delta)


func snap(delta: float) -> void:
	snap_time += delta
	if snap_time < snap_windup - snap_commit:
		face(player.global_position - global_position, delta)
	elif snap_time >= snap_windup and snap_time < snap_windup + snap_dash_time:
		var forward: Vector3 = -visual.global_basis.z
		if has_floor_toward(forward):
			global_position += forward * snap_dash * delta / snap_dash_time
	elif snap_time >= snap_windup + snap_dash_time + snap_recovery:
		snap_time = -1.0
		snap_wait = snap_cooldown


func pose() -> void:
	var up: float = 0.0
	var out: float = 0.0
	if snap_time >= 0.0:
		out = smoothstep(snap_windup, snap_windup + snap_dash_time * 0.5, snap_time)
		up = smoothstep(0.0, snap_windup * 0.5, snap_time) * (1.0 - out)
		out *= 1.0 - smoothstep(0.5, 1.0, (snap_time - snap_windup - snap_dash_time) / snap_recovery)
	elif state == State.ALERT:
		up = 0.6
	# Trembling just before the dash makes the warning easy to spot.
	var tremble: float = sin(snap_time * 70.0) * 0.06 * up if snap_time >= 0.0 else 0.0
	model.pose_claws(-0.55 * up + 0.3 * out, -0.2 * up + 1.1 * out, tremble)
	model.pose_eyes(Vector3(-0.25 * up + 0.4 * out, 0.0, 0.0))
	# The model faces +Z, so a negative turn around X leans it back.
	model.rotation.x = -0.3 * up + 0.2 * out


## Near the top of its shell, so the uppercut doesn't rise past such a short enemy before it can hit.
func melee_point() -> Vector3:
	return global_position + Vector3.UP * 1.1


func flinch() -> void:
	snap_time = -1.0
	snap_wait = snap_cooldown / 2.0
	super()
