class_name RobotBoar
extends RobotAnimal
## A local boar in an iron shell. Lowers its head, paws the ground, then charges in a straight line until it runs out
## of floor or breath, or smashes into a wall. It can't turn on the way, so Dac sidesteps and hits it while it is dizzy.

@export_group("Charge")
## It gets ready to charge when the player is this close, in meters.
@export var charge_range: float = 9.0
## How long it paws the ground first, in seconds. This is the player's warning.
@export var charge_windup: float = 0.95
## How long before the charge it stops turning after the player, in seconds. This is what makes a sidestep work.
@export var charge_commit: float = 0.25
## Charging speed in meters per second. The player runs at 6.
@export var charge_speed: float = 11.0
## The longest it charges, in meters. A platform's edge stops it sooner.
@export var charge_length: float = 9.0
## How far it skids to a stop at the end, in meters.
@export var skid_length: float = 1.8
## How long it stands dizzy after a charge, in seconds. Touching it is safe then.
@export var charge_recovery: float = 1.3
## How long it stands dizzy after smashing into a wall, in seconds. Hits don't wake it up early.
@export var smash_recovery: float = 3.0
## How far it bounces back off the wall, in meters.
@export var smash_bounce: float = 0.5
## From its middle to the tip of its snout, in meters. This is where it meets a wall.
@export var snout_reach: float = 0.95
## Shortest time from one charge to the next, in seconds.
@export var charge_cooldown: float = 0.9
## The distance it keeps while it waits to charge again, in meters.
@export var keep_distance: float = 5.0

enum Charge { WAITING, PAWING, RUNNING, DIZZY }

var charge: Charge = Charge.WAITING
# Seconds left of waiting, pawing or being dizzy.
var charge_left: float = 0.0
# Meters left to run.
var run_left: float = 0.0
var run_direction: Vector3 = Vector3.FORWARD
# Whether there is a wall at the end of this charge. It doesn't slow down for one.
var wall_ahead: bool = false
# True while it is dizzy from a wall.
var smashed: bool = false

@onready var model: BoarModel = $Visual/Model
@onready var dust: CPUParticles3D = $Visual/Dust
@onready var stars: Node3D = $Visual/Stars


func _physics_process(delta: float) -> void:
	var before: Vector3 = global_position
	super(delta)
	if state != State.CHASE:
		charge = Charge.WAITING
		charge_left = 0.0
	if charge != Charge.DIZZY:
		smashed = false
	stars.visible = smashed
	stars.rotate_y(delta * 5.0)
	if stagger_left <= 0.0:
		monitoring = charge != Charge.DIZZY
	pose(before.distance_to(global_position), delta)


## Keeps its eyes on the player in a fight, even while it backs off.
func face(direction: Vector3, delta: float) -> void:
	if state == State.CHASE:
		direction = player.global_position - global_position
	super(direction, delta)


func chase(delta: float) -> void:
	charge_left -= delta
	var gap: Vector3 = player.global_position - global_position
	var height: float = gap.y
	gap.y = 0.0
	match charge:
		Charge.WAITING:
			if charge_left <= 0.0 and gap.length() < charge_range and absf(height) < 0.8:
				charge = Charge.PAWING
				charge_left = charge_windup
				velocity = Vector3.ZERO
			else:
				walk_toward(player.global_position - gap.normalized() * keep_distance, chase_speed, delta)
		Charge.PAWING:
			if charge_left > charge_commit:
				face(gap, delta)
			elif charge_left <= 0.0:
				charge = Charge.RUNNING
				run_direction = -visual.global_basis.z
				run_left = floor_ahead(run_direction)
				var to_wall: float = wall_distance(run_direction) - snout_reach
				# The floor check stops a little short of the edge, where a wall can stand.
				wall_ahead = to_wall < minf(run_left + edge_margin, charge_length)
				if wall_ahead:
					run_left = maxf(to_wall, 0.0)
		Charge.RUNNING:
			# Slow down evenly over the skid, but never so much that it stops short.
			var pace: float = charge_speed * (1.0 if wall_ahead else clampf(sqrt(run_left / skid_length), 0.15, 1.0))
			var step: float = minf(pace * delta, run_left)
			run_left -= step
			global_position += run_direction * step
			if run_left <= 0.0:
				charge = Charge.DIZZY
				charge_left = charge_recovery
				if wall_ahead:
					smash()
		Charge.DIZZY:
			if charge_left <= 0.0:
				charge = Charge.WAITING
				charge_left = charge_cooldown


## How far it can charge that way before the floor ends, in meters.
func floor_ahead(direction: Vector3) -> float:
	var from: Vector3 = global_position
	var length: float = 0.0
	while length < charge_length and has_floor_toward(direction):
		length += 0.1
		global_position = from + direction * length
	global_position = from
	return length


## How far away the nearest wall that way is, in meters.
func wall_distance(direction: Vector3) -> float:
	var from: Vector3 = global_position + Vector3.UP * 0.7
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * (charge_length + snout_reach), 1, [player.get_rid()])
	var wall: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return from.distance_to(wall.position) if wall else INF


func smash() -> void:
	smashed = true
	charge_left = smash_recovery
	$SmashSound.play()
	$Visual/Impact.restart()
	player.camera_arm.shake()
	squash()
	create_tween().tween_property(self, "global_position", global_position - run_direction * smash_bounce, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func pose(distance: float, delta: float) -> void:
	var lean: float = 0.0
	var head: Vector3 = Vector3.ZERO
	var ears: float = 0.0
	dust.emitting = charge == Charge.PAWING or charge == Charge.RUNNING
	match charge:
		Charge.WAITING:
			model.walk(distance)
		Charge.PAWING:
			# Sits back on its hind legs with its head down and scrapes the floor with one front leg, faster and faster.
			var done: float = 1.0 - charge_left / charge_windup
			lean = 0.08
			head.x = 0.45
			ears = 0.7
			model.brace(0.0, 0.25)
			model.turn("LeftFrontLeg", Vector3(0.75 * sin(done * done * 20.0 + done * 9.0), 0.0, 0.0))
		Charge.RUNNING:
			ears = 0.9
			if wall_ahead or run_left > skid_length:
				model.walk(distance, 1.0)
				lean = 0.1 * sin(model.steps)
				head.x = 0.35
			else:
				model.brace(0.7, -0.5)
				lean = -0.16
				head.x = -0.2
		Charge.DIZZY:
			model.brace(0.25, 0.25)
			head = Vector3(0.25 + 0.15 * cos(charge_left * 9.0), 0.0, 0.3 * sin(charge_left * 9.0))
			ears = 0.5 + 0.3 * sin(charge_left * 9.0)
	var blend: float = 1.0 - exp(-delta * 18.0)
	model.rotation.x = lerpf(model.rotation.x, lean, blend)
	model.turn("Head", head)
	model.pose_ears(ears)
	model.turn("Tail", Vector3(0.0, 0.0, 0.25 * sin(model.steps)))


func melee_point() -> Vector3:
	return global_position + Vector3.UP * 1.1


## Nothing stops it in the middle of a charge, though the hit still counts.
func flinch() -> void:
	if charge == Charge.RUNNING:
		return
	if smashed:
		squash()
		return
	charge = Charge.WAITING
	charge_left = charge_cooldown / 2.0
	super()


func hit(direction: Vector3, damage: int = 1) -> void:
	super(direction, damage)
	if health <= 0:
		stars.hide()
		dust.emitting = false
