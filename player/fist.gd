class_name Fist
extends Area3D
## Floats beside the player, flies out when thrown, and comes back.

enum State { HELD, OUT, RETURNING }

## Flight speed in meters per second.
@export var throw_speed: float = 20.0
## How far the fist flies before turning back, in meters.
@export var throw_range: float = 7.0
## An enemy within this many degrees of straight ahead is targeted automatically. 0 turns it off.
@export var aim_assist_angle: float = 30.0
## Where the fist floats: meters right of, above, and behind the player's feet.
@export var hold_offset: Vector3 = Vector3(0.6, 0.9, -0.35)
## How far the floating fist trails the player, in seconds.
@export var hold_lag: float = 0.05
## How long the game freezes when the fist hits an enemy, in seconds. 0 turns it off.
@export var hit_freeze_time: float = 0.08

var state: State = State.HELD
var direction: Vector3 = Vector3.FORWARD
var traveled: float = 0.0
var target: Enemy = null

@onready var player: Player = get_parent()


func _ready() -> void:
	top_level = true
	reset()


func _physics_process(delta: float) -> void:
	match state:
		State.HELD:
			global_position = global_position.lerp(hold_point(), 1.0 - exp(-delta / hold_lag))
		State.OUT:
			fly_out(delta)
		State.RETURNING:
			global_position = global_position.move_toward(hold_point(), throw_speed * delta)
			if global_position.is_equal_approx(hold_point()):
				state = State.HELD


func throw() -> void:
	if state != State.HELD:
		return
	state = State.OUT
	traveled = 0.0
	target = find_target()
	$ThrowSound.play()
	# Aim from the player's center, because the fist itself starts off to one side.
	var aim_point: Vector3 = player.global_position + Vector3.UP * hold_offset.y + player.facing * throw_range
	direction = global_position.direction_to(aim_point)


func reset() -> void:
	state = State.HELD
	global_position = hold_point()


func hold_point() -> Vector3:
	return player.global_position + Basis.looking_at(player.facing) * hold_offset


func fly_out(delta: float) -> void:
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
