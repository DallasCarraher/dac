class_name Brute
extends Grunt
## The sorcerer's heavy. Slower and tougher than the grunt, with a cannon on each arm: he fires one, then the other.
## When the player gets close, or after a few volleys, he slams the floor and sends out a ring to jump over.

## Seconds between the first cannon and the second. `fire_interval` is the rest after the pair.
@export_range(0.1, 1.5, 0.05) var second_shot_delay: float = 0.45

@export_group("Ground slam")
## He slams when the player is closer than this, in meters.
@export var slam_distance: float = 3.0
## Shortest time from one slam to the next, in seconds. This is the player's chance to hit him up close.
@export var slam_cooldown: float = 3.5
## From further away he slams instead of firing after this many volleys. 0 means he only slams up close.
@export var volleys_per_slam: int = 2
@export var ring: PackedScene

# When his cannons hit the floor in the Slam clip, in seconds.
const SLAM_IMPACT: float = 1.18

# Seconds into a slam, or negative when he isn't slamming.
var slam_time: float = -1.0
var slam_wait: float = 0.0
var volleys: int = 0


func _ready() -> void:
	muzzles["Right"] = $Visual/RightMuzzle
	super()
	animations.get_animation("Slam").loop_mode = Animation.LOOP_NONE
	# His helmet sits lower over his eyes than the grunt's hat, so he looks up further.
	poser.face_angle = 20.0


func _physics_process(delta: float) -> void:
	super(delta)
	if state != State.CHASE:
		slam_time = -1.0
		slam_wait = 0.0
		volleys = 0
		cannon = "Left"
	if slam_time >= 0.0:
		# Both cannons light up as he raises them. This is the player's warning.
		for side: String in muzzles:
			muzzles[side].scale = Vector3.ONE * (clampf(slam_time / 0.8, 0.01, 1.0) if slam_time < SLAM_IMPACT else 0.01)


func aiming() -> bool:
	return super() and slam_time < 0.0


func chase(delta: float) -> void:
	slam_wait -= delta
	if slam_time >= 0.0:
		slam(delta)
		return
	var gap: Vector3 = player.global_position - global_position
	var close: bool = Vector2(gap.x, gap.z).length() < slam_distance and absf(gap.y) < 2.5
	var volley_due: bool = volleys_per_slam > 0 and volleys >= volleys_per_slam and reload_left <= windup_time
	if slam_wait <= 0.0 and (close or volley_due) and cannon == "Left":
		slam_time = 0.0
		volleys = 0
		walking = false
		velocity = Vector3.ZERO
		return
	super(delta)


func slam(delta: float) -> void:
	var before: float = slam_time
	slam_time += delta
	if before < SLAM_IMPACT and slam_time >= SLAM_IMPACT:
		var wave: SlamRing = ring.instantiate()
		add_sibling(wave)
		wave.global_position = global_position
		player.camera_arm.shake()
	if slam_time >= animations.get_animation("Slam").length:
		slam_time = -1.0
		slam_wait = slam_cooldown
		reload_left = fire_interval


func animate(delta: float) -> void:
	if slam_time < 0.0:
		super(delta)
		return
	if animations.current_animation != "Slam":
		animations.play("Slam", 0.15)
	animations.advance(delta)
	toes_before.clear()


## The hit that damages him also breaks off a slam, and he needs the full cooldown before the next.
func stagger() -> void:
	slam_time = -1.0
	slam_wait = slam_cooldown
	super()


func fire() -> void:
	super()
	if cannon == "Left":
		cannon = "Right"
		reload_left = second_shot_delay
	else:
		cannon = "Left"
		volleys += 1


## He is too wide for Dac to reach his middle, so hits land on the front of his belly.
func melee_point() -> Vector3:
	var toward: Vector3 = player.global_position - global_position
	toward.y = 0.0
	return global_position + toward.limit_length(0.75) + Vector3.UP * 1.3
