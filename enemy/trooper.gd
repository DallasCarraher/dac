class_name Trooper
extends Grunt
## The sorcerer's rank and file, about Dac's height. Fires while he marches in, then winds up and punches.
## Every hit knocks him out of what he was doing. In a group one closes in to punch while the rest hang back and shoot,
## and a hit on the one in front sends the next one in.

@export_group("Punch")
## He starts a punch when the player is this close, in meters.
@export var punch_distance: float = 2.1
## How long he pulls his fist back first, in seconds. This is the player's warning.
@export var punch_windup: float = 0.6
## How long before the punch he stops turning after the player, in seconds. This is what makes a sidestep work.
@export var punch_commit: float = 0.3
## How far he lunges, in meters.
@export var punch_lunge: float = 0.9
## How far in front of him the fist reaches after the lunge, in meters.
@export var punch_reach: float = 1.7
## How long he stands open after a punch, in seconds.
@export var punch_recovery: float = 0.7
## Shortest time from one punch to the next, in seconds.
@export var punch_cooldown: float = 1.2

@export_group("")
## Closer than this he keeps his blaster down, in meters. If it isn't his turn to punch, he backs off to here first.
@export var shoot_distance: float = 3.0
## The others stop this far from the player, in meters.
@export var wait_distance: float = 3.8
## How soon after noticing the player he fires his first shot, in seconds.
@export var first_shot: float = 1.0
## How much room he leaves to the next trooper, in meters.
@export var spacing: float = 2.2

# How long the fist takes to shoot out, in seconds.
const THRUST_TIME: float = 0.12

# Seconds into a punch, or negative when he isn't punching.
var punch_time: float = -1.0
var punch_wait: float = 0.0
var landed: bool = false
# Whether he is the one who closes in.
var leading: bool = false

@onready var model: Node3D = $Visual/Model
@onready var close_distance: float = stop_distance


func _physics_process(delta: float) -> void:
	super(delta)
	if state != State.CHASE:
		punch_time = -1.0
		punch_wait = 0.0
		leading = false
		reload_left = first_shot
	pose_punch(delta)


func aiming() -> bool:
	return super() and punch_time < 0.0 and shooting()


func shooting() -> bool:
	return player_distance() > shoot_distance


func player_distance() -> float:
	return Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length()


func chase(delta: float) -> void:
	punch_wait -= delta
	if not leading:
		leading = not others().any(func(other: Trooper) -> bool: return other.leading)
	stop_distance = close_distance if leading else wait_distance
	if punch_time >= 0.0:
		punch(delta)
		return
	var level: bool = absf(player.global_position.y - global_position.y) < 1.2
	if leading and punch_wait <= 0.0 and level and player_distance() < punch_distance:
		punch_time = 0.0
		landed = false
		walking = false
		velocity = Vector3.ZERO
		return
	if not leading and not shooting():
		walking = true
		walk_toward(global_position * 2.0 - player.global_position, pace, delta)
		blocked = velocity.length() < pace * 0.15
		return
	super(delta)


func punch(delta: float) -> void:
	punch_time += delta
	if punch_time < punch_windup - punch_commit:
		face(player.global_position - global_position, delta)
	elif punch_time >= punch_windup and punch_time < punch_windup + THRUST_TIME:
		var forward: Vector3 = -visual.global_basis.z
		if player_distance() > 1.1 and has_floor_toward(forward):
			global_position += forward * punch_lunge * delta / THRUST_TIME
		var gap: Vector3 = player.global_position - global_position
		var height: float = gap.y
		gap.y = 0.0
		if not landed and gap.length() < punch_reach and gap.normalized().dot(forward) > 0.8 and absf(height) < 1.4:
			landed = true
			player.take_hit()
	elif punch_time >= punch_windup + THRUST_TIME + punch_recovery:
		punch_time = -1.0
		punch_wait = punch_cooldown


## Pulls the fist back while his eyes flare, then throws it forward with his whole body behind it.
func pose_punch(delta: float) -> void:
	var back: float = 0.0
	var out: float = 0.0
	if punch_time >= 0.0:
		out = smoothstep(punch_windup, punch_windup + THRUST_TIME, punch_time)
		back = smoothstep(0.0, punch_windup * 0.6, punch_time) * (1.0 - out)
		out *= 1.0 - smoothstep(0.35, 1.0, (punch_time - punch_windup - THRUST_TIME) / punch_recovery)
	poser.fist_weight = maxf(back, out) if punch_time >= 0.0 else move_toward(poser.fist_weight, 0.0, delta / 0.15)
	if punch_time >= 0.0:
		# The model faces +Z, so its right arm is on the -X side.
		poser.fist_direction = Vector3(-0.55, 0.45, -0.7).lerp(Vector3(0.2, -0.05, 1.0), out / maxf(back + out, 0.001)).normalized()
	model.rotation = Vector3(-0.16 * back + 0.24 * out, PI - 0.55 * back + 0.5 * out, 0.0)
	for eye: Node3D in $Visual/Eyes.get_children():
		eye.scale = Vector3.ONE * (1.0 + 1.2 * back)


func reload(delta: float) -> void:
	# Never shoot while another one punches, so the player only has one thing to dodge.
	if shooting() and not others().any(func(other: Trooper) -> bool: return other.punch_time >= 0.0):
		super(delta)
	else:
		reload_left = maxf(reload_left, windup_time)


func others() -> Array:
	return get_tree().get_nodes_in_group("enemies").filter(func(enemy: Enemy) -> bool: return enemy is Trooper and enemy != self)


## Steers away from the other troopers, so they don't walk through each other.
func walk_toward(point: Vector3, top_speed: float, delta: float) -> void:
	var away: Vector3 = Vector3.ZERO
	for other: Trooper in others():
		var offset: Vector3 = global_position - other.global_position
		offset.y = 0.0
		away += offset.normalized() * clampf(1.0 - offset.length() / spacing, 0.0, 1.0) * 2.0
	super(point + away * global_position.distance_to(point), top_speed, delta)


func flinch() -> void:
	super()
	# The hit that damages him already staggers him.
	if stagger_left <= 0.0:
		stagger()


## Spheres don't knock him out of his punch, apart from the one that damages him.
func sting() -> void:
	super.flinch()


func stagger() -> void:
	punch_time = -1.0
	punch_wait = punch_cooldown / 2.0
	leading = false
	super()


func melee_point() -> Vector3:
	return global_position + Vector3.UP * 1.0
