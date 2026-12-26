class_name Fist
extends Area3D
## The player's right hand once thrown: it flies out and comes back, or holds on to a ring. Hidden while still on the arm.

enum State { HELD, OUT, HOOKED, RETURNING }

## Flight speed in meters per second.
@export var throw_speed: float = 20.0
## How far the fist flies before turning back, in meters.
@export var throw_range: float = 7.0
## An enemy within this many degrees of straight ahead is targeted automatically. 0 turns it off.
@export var aim_assist_angle: float = 30.0
## How far away a ring can be grabbed, in meters.
@export var ring_range: float = 9.0
## A ring within this many degrees of straight ahead is grabbed automatically.
@export var ring_aim_angle: float = 50.0
## Where a throw starts: meters right of, above, and behind the player's feet.
@export var hold_offset: Vector3 = Vector3(0.25, 1.0, -0.4)
## How long the game freezes when the fist hits an enemy, in seconds. 0 turns it off.
@export var hit_freeze_time: float = 0.08

var state: State = State.HELD
var direction: Vector3 = Vector3.FORWARD
var traveled: float = 0.0
var target: Enemy = null
var ring: SwingRing = null

@onready var player: Player = get_parent()
@onready var rope: MeshInstance3D = $Rope


func _ready() -> void:
	top_level = true
	reset()


func _physics_process(delta: float) -> void:
	match state:
		State.HELD:
			global_position = hold_point()
		State.OUT:
			fly_out(delta)
		State.RETURNING:
			global_position = global_position.move_toward(hold_point(), throw_speed * delta)
			if global_position.is_equal_approx(hold_point()):
				reset()


# Runs after the body has taken its pose, so the cloth stays attached to the wrist.
func _process(_delta: float) -> void:
	rope.visible = state != State.HELD and ring != null
	if not rope.visible:
		return
	var wrist: Vector3 = player.character.right_hand.global_position
	var length: float = wrist.distance_to(global_position)
	if length < 0.1:
		return
	basis = Basis.looking_at(global_position - wrist, player.facing.cross(Vector3.UP))
	# The mesh is 1 m tall along Y, so stretch it to reach from the wrist to the fist.
	rope.position = Vector3(0.0, 0.0, length / 2.0)
	rope.scale = Vector3(1.0, length, 1.0)


func throw() -> void:
	if state != State.HELD:
		return
	state = State.OUT
	visible = true
	traveled = 0.0
	target = find_target()
	ring = null if target else find_ring()
	$ThrowSound.play()
	# Aim from the player's center, because the fist itself starts off to one side.
	var aim_point: Vector3 = player.global_position + Vector3.UP * hold_offset.y + player.facing * throw_range
	direction = global_position.direction_to(aim_point)
	basis = Basis.looking_at(player.facing)


func reset() -> void:
	state = State.HELD
	visible = false
	global_position = hold_point()


func hold_point() -> Vector3:
	return player.global_position + Basis.looking_at(player.facing) * hold_offset


func fly_out(delta: float) -> void:
	if ring:
		global_position = global_position.move_toward(ring.global_position, throw_speed * delta)
		if global_position.is_equal_approx(ring.global_position):
			state = State.HOOKED
			$GrabSound.play()
			player.start_swing()
		return
	if is_instance_valid(target):
		direction = global_position.direction_to(target.center())
	global_position += direction * throw_speed * delta
	traveled += throw_speed * delta
	if traveled >= throw_range:
		state = State.RETURNING
	for area: Area3D in get_overlapping_areas():
		if area is Enemy:
			area.hit(direction)
			freeze()
			player.camera_arm.shake()
			state = State.RETURNING
			return
	for body: Node3D in get_overlapping_bodies():
		if body != player:
			state = State.RETURNING


func let_go() -> void:
	state = State.RETURNING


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
