class_name RobotTortoise
extends RobotAnimal
## A local tortoise in an iron shell. Pulls in its head and legs, spins up, then ricochets around its platform.
## Hits clang off the shell and only knock it away, so Dac jumps over it until it runs down.
## Then it comes out dizzy, and every hit counts.

@export_group("Spin")
## It starts a spin when the player is this close, in meters.
@export var spin_range: float = 6.0
## How long it spins on the spot first, in seconds. This is the player's warning.
@export var spin_windup: float = 1.0
## How long before it takes off it picks its direction, in seconds.
@export var spin_commit: float = 0.25
## How fast it slides, in meters per second. The player runs at 6.
@export var spin_speed: float = 7.5
## How long it slides around, in seconds.
@export var spin_time: float = 3.6
## How long it takes to run down at the end of that, in seconds.
@export var slow_time: float = 0.9
## How much it turns toward the player with each bounce, from 0 (not at all) to 1 (straight at him).
@export_range(0.0, 1.0, 0.05) var homing: float = 0.5
## From its middle to where it meets a wall, in meters.
@export var shell_radius: float = 0.7
## How many times it turns around each second.
@export var turns_per_second: float = 3.2
## How long it is dizzy after a spin, in seconds. Touching it is safe then, and hits don't wake it up early.
@export var spin_recovery: float = 2.4
## Shortest time from one spin to the next, in seconds.
@export var spin_cooldown: float = 1.4
## How long touching it is safe after a hit on the shell, in seconds.
@export var clang_grace: float = 0.5

enum Phase { WALKING, TUCKING, SPINNING, DIZZY }

# How far the shell sinks when the legs are in, in meters.
const DROP: float = 0.27

var phase: Phase = Phase.WALKING
# Seconds left of this part of the attack, or until the next one can start.
var phase_left: float = 0.0
var direction: Vector3 = Vector3.FORWARD
var grace_left: float = 0.0
var angle: float = 0.0
# How far its head and legs are in, from 0 to 1.
var tucked: float = 0.0

@onready var model: TortoiseModel = $Visual/Model
@onready var model_height: float = model.position.y
@onready var dust: CPUParticles3D = $Visual/Dust
@onready var stars: Node3D = $Visual/Stars


func _physics_process(delta: float) -> void:
	var before: Vector3 = global_position
	grace_left -= delta
	super(delta)
	if state != State.CHASE:
		phase = Phase.WALKING
		phase_left = 0.0
	if stagger_left <= 0.0:
		monitoring = phase in [Phase.WALKING, Phase.SPINNING] and grace_left <= 0.0
	pose(before.distance_to(global_position), delta)


func chase(delta: float) -> void:
	phase_left -= delta
	var gap: Vector3 = player.global_position - global_position
	var height: float = gap.y
	gap.y = 0.0
	match phase:
		Phase.WALKING:
			if phase_left <= 0.0 and gap.length() < spin_range and absf(height) < 0.8:
				phase = Phase.TUCKING
				phase_left = spin_windup
				velocity = Vector3.ZERO
				$SpinSound.play()
			else:
				walk_toward(player.global_position, chase_speed, delta)
		Phase.TUCKING:
			if phase_left > spin_commit and not gap.is_zero_approx():
				direction = gap.normalized()
			elif phase_left <= 0.0:
				phase = Phase.SPINNING
				phase_left = spin_time
		Phase.SPINNING:
			slide(delta)
			if phase_left <= 0.0:
				phase = Phase.DIZZY
				phase_left = spin_recovery
				squash()
		Phase.DIZZY:
			if phase_left <= 0.0:
				phase = Phase.WALKING
				phase_left = spin_cooldown


## How fast it is sliding now, from 0 to 1.
func pace() -> float:
	return clampf(phase_left / slow_time, 0.0, 1.0)


func slide(delta: float) -> void:
	# Like a ball on a pool table: a wall across X only turns around the X part of its movement.
	var bounced: bool = false
	if blocked(Vector3(direction.x, 0.0, 0.0)):
		direction.x = -direction.x
		bounced = true
	if blocked(Vector3(0.0, 0.0, direction.z)):
		direction.z = -direction.z
		bounced = true
	if bounced:
		var to_player: Vector3 = player.global_position - global_position
		to_player.y = 0.0
		var aimed: Vector3 = direction.lerp(to_player.normalized(), homing).normalized()
		if not blocked(Vector3(aimed.x, 0.0, 0.0)) and not blocked(Vector3(0.0, 0.0, aimed.z)) and aimed.is_normalized():
			direction = aimed
		$BounceSound.play()
	global_position += direction * spin_speed * pace() * delta


## Whether a wall or the end of the floor is right there.
func blocked(way: Vector3) -> bool:
	if way.is_zero_approx():
		return false
	var from: Vector3 = global_position + Vector3.UP * 0.25
	var query := PhysicsRayQueryParameters3D.create(from, from + way.normalized() * shell_radius, 1, [player.get_rid()])
	return not has_floor_toward(way) or not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func pose(distance: float, delta: float) -> void:
	var inside: bool = phase in [Phase.TUCKING, Phase.SPINNING]
	tucked = move_toward(tucked, 1.0 if inside else 0.0, delta / 0.18)
	model.tuck(tucked, tucked)
	dust.emitting = inside
	stars.visible = phase == Phase.DIZZY
	stars.rotate_y(delta * 5.0)
	var head: Vector3 = Vector3.ZERO
	var wobble: float = 0.0
	match phase:
		Phase.WALKING:
			model.walk(distance)
		Phase.TUCKING:
			# Faster and faster, and rattling.
			var done: float = 1.0 - phase_left / spin_windup
			angle += TAU * turns_per_second * done * done * delta
			wobble = 0.06 * sin(phase_left * 60.0) * done
		Phase.SPINNING:
			angle += TAU * turns_per_second * maxf(pace(), 0.15) * delta
			# It tips from side to side as it runs down, like a coin.
			wobble = 0.16 * (1.0 - pace()) * sin(phase_left * 22.0)
		Phase.DIZZY:
			model.walk(0.0)
			head = Vector3(0.25 * cos(phase_left * 8.0), 0.35 * sin(phase_left * 8.0), 0.0)
			wobble = 0.07 * sin(phase_left * 6.0)
	if not inside:
		angle = lerp_angle(angle, 0.0, 1.0 - exp(-delta * 9.0))
	model.turn("Head", head)
	# The model faces +Z, so half a turn points it forward.
	model.rotation = Vector3(0.0, PI + angle, wobble)
	model.position.y = model_height - DROP * tucked


func melee_point() -> Vector3:
	return global_position + Vector3.UP * 1.0


func hit(from: Vector3, damage: int = 1) -> void:
	if phase in [Phase.TUCKING, Phase.SPINNING] and is_in_group("enemies"):
		clang(from)
		return
	super(from, damage)
	if health <= 0:
		stars.hide()
		dust.emitting = false


## The shell takes no damage, but a hit sends it sliding the other way.
func clang(from: Vector3) -> void:
	grace_left = clang_grace
	$BounceSound.play()
	$Visual/Sparks.restart()
	squash()
	var flat: Vector3 = Vector3(from.x, 0.0, from.z)
	if phase == Phase.SPINNING and not flat.is_zero_approx():
		direction = flat.normalized()


func flinch() -> void:
	if phase == Phase.DIZZY:
		squash()
		return
	# A hit while it walks scares it into its shell.
	phase_left = 0.0
	super()
