class_name EnergyBall
extends Area3D
## The ball of energy the player throws. It bursts on whatever it hits, or holds on to a ring so he can swing.

enum State { READY, FLYING, HOOKED, SPENT }

## Flight speed in meters per second.
@export var throw_speed: float = 20.0
## How far the ball flies before it bursts, in meters.
@export var throw_range: float = 7.0
## An enemy within this many degrees of straight ahead is targeted automatically. 0 turns it off.
@export var aim_assist_angle: float = 30.0
## How far away a ring can be grabbed, in meters.
@export var ring_range: float = 9.0
## A ring within this many degrees of straight ahead is grabbed automatically.
@export var ring_aim_angle: float = 50.0
## Where a throw starts: meters right of, above, and behind the player's feet.
@export var hold_offset: Vector3 = Vector3(0.25, 1.0, -0.4)
## How long the game freezes when the ball hits an enemy, in seconds. 0 turns it off.
@export var hit_freeze_time: float = 0.08
## How far the ball appears to curve out to the right, in meters, so his body does not hide it. Aim is not affected.
@export var arc_width: float = 0.6
## How long the ring of light from a burst lasts, in seconds.
@export var burst_time: float = 0.3

var state: State = State.READY
var direction: Vector3 = Vector3.FORWARD
var traveled: float = 0.0
# Distance to whatever the throw is aimed at.
var reach: float = 1.0
var cooldown_left: float = 0.0
var age: float = 0.0
var burst_tween: Tween
var target: Enemy = null
var ring: SwingRing = null

@onready var player: Player = get_parent()
@onready var visual: Node3D = $Visual
@onready var ball: MeshInstance3D = $Visual/Ball
@onready var sparkles: CPUParticles3D = $Visual/Sparkles
@onready var tether: MeshInstance3D = $Tether
@onready var hand_glow: MeshInstance3D = $HandGlow


func _ready() -> void:
	top_level = true
	global_position = hold_point()


func _physics_process(delta: float) -> void:
	match state:
		State.READY:
			global_position = hold_point()
		State.FLYING:
			fly(delta)
		State.SPENT:
			cooldown_left -= delta
			if cooldown_left <= 0.0:
				reset()


# Runs after the body has taken its pose, so the tether stays attached to the hand.
func _process(delta: float) -> void:
	age += delta
	ball.visible = state == State.FLYING or state == State.HOOKED
	ball.scale = Vector3.ONE * (1.0 + 0.08 * sin(age * 22.0))
	sparkles.emitting = state == State.FLYING
	tether.visible = state == State.HOOKED
	hand_glow.visible = tether.visible
	# The ball's Y axis points to the player's right, which works even when it flies straight up.
	var right: Vector3 = player.facing.cross(Vector3.UP)
	visual.position = Vector3.ZERO
	if state == State.FLYING:
		basis = Basis.looking_at(direction, right)
		visual.position.y = arc_width * sin(PI * clampf(traveled / reach, 0.0, 1.0))
	elif state == State.HOOKED:
		var hand: Vector3 = player.character.right_hand.global_position
		var length: float = maxf(hand.distance_to(global_position), 0.1)
		basis = Basis.looking_at(global_position - hand, right)
		# The mesh is 1 m tall along Y, so stretch it to reach from the hand to the ball.
		tether.position = Vector3(0.0, 0.0, length / 2.0)
		tether.scale = Vector3(1.0, length, 1.0)
		hand_glow.position = Vector3(0.0, 0.0, length)


func throw() -> void:
	if state != State.READY:
		return
	state = State.FLYING
	traveled = 0.0
	target = find_target()
	ring = null if target else find_ring()
	$ThrowSound.play()
	# Aim from the player's center, because the ball itself starts off to one side.
	var aim_point: Vector3 = player.global_position + Vector3.UP * hold_offset.y + player.facing * throw_range
	if target:
		aim_point = target.center()
	elif ring:
		aim_point = ring.global_position
	direction = global_position.direction_to(aim_point)
	reach = global_position.distance_to(aim_point)


## Ends the throw with a burst. The next one has to wait longer the further this one got.
func burst() -> void:
	state = State.SPENT
	cooldown_left = global_position.distance_to(hold_point()) / throw_speed
	$Burst.global_position = visual.global_position
	$Burst/Sparks.restart()
	var shockwave: MeshInstance3D = $Burst/Shockwave
	shockwave.visible = true
	shockwave.scale = Vector3.ONE * 0.35
	shockwave.transparency = 0.0
	if burst_tween:
		burst_tween.kill()
	burst_tween = create_tween().set_parallel()
	burst_tween.tween_property(shockwave, "scale", Vector3.ONE, burst_time)
	burst_tween.tween_property(shockwave, "transparency", 1.0, burst_time)
	burst_tween.chain().tween_callback(shockwave.hide)


## Takes the ball back without a burst.
func reset() -> void:
	state = State.READY
	global_position = hold_point()


func hold_point() -> Vector3:
	return player.global_position + Basis.looking_at(player.facing) * hold_offset


func fly(delta: float) -> void:
	if ring:
		global_position = global_position.move_toward(ring.global_position, throw_speed * delta)
		traveled += throw_speed * delta
		if global_position.is_equal_approx(ring.global_position):
			state = State.HOOKED
			$GrabSound.play()
			player.start_swing()
		return
	if is_instance_valid(target):
		direction = global_position.direction_to(target.center())
	global_position += direction * throw_speed * delta
	traveled += throw_speed * delta
	for area: Area3D in get_overlapping_areas():
		if area is Enemy:
			area.hit(direction)
			freeze()
			player.camera_arm.shake()
			burst()
			return
	for body: Node3D in get_overlapping_bodies():
		if body != player:
			burst()
			return
	if traveled >= throw_range:
		burst()


func freeze() -> void:
	if hit_freeze_time <= 0.0:
		return
	# Nearly stopped instead of paused, so a jump pressed during the freeze still counts.
	Engine.time_scale = 0.05
	# The timer runs in real time and outlives the level, so the game can't get stuck slow.
	get_tree().create_timer(hit_freeze_time, true, false, true).timeout.connect(Engine.set_time_scale.bind(1.0))


# The nearest enemy in range and roughly ahead, or null.
func find_target() -> Enemy:
	var best: Enemy = null
	var best_distance: float = throw_range
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		var to_enemy: Vector3 = enemy.global_position - player.global_position
		var distance: float = to_enemy.length()
		to_enemy.y = 0.0
		if distance < best_distance and rad_to_deg(player.facing.angle_to(to_enemy)) <= aim_assist_angle:
			best = enemy
			best_distance = distance
	return best


# The nearest ring in range and roughly ahead, or null. Always null until the player has unlocked swinging.
func find_ring() -> SwingRing:
	if not Progress.has_ability("swing"):
		return null
	var best: SwingRing = null
	var best_distance: float = ring_range
	for candidate: SwingRing in get_tree().get_nodes_in_group("rings"):
		var to_ring: Vector3 = candidate.global_position - player.grip()
		var distance: float = to_ring.length()
		to_ring.y = 0.0
		if distance < best_distance and rad_to_deg(player.facing.angle_to(to_ring)) <= ring_aim_angle:
			best = candidate
			best_distance = distance
	return best
