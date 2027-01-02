class_name EnergyBall
extends Area3D
## The ball of energy the player throws. It bursts on whatever it hits, or holds on to a ring so he can swing.

enum State { READY, FLYING, HOOKED, SPENT }

## Flight speed in meters per second.
@export var throw_speed: float = 20.0
## How far the ball flies before it bursts, in meters.
@export var throw_range: float = 5.5
@export var ricochet_range: float = 26.0
@export_range(1, 5) var max_bounces: int = 2
@export var charge_color: Color = Color(1.0, 0.55, 0.12)
## Horizontal half-angle for nearby targets. Height is handled by the sphere.
@export_range(0.0, 90.0) var aim_assist_angle: float = 85.0
## How far away a ring can be grabbed, in meters.
@export var ring_range: float = 9.0
## A ring within this many degrees of straight ahead is grabbed automatically.
@export var ring_aim_angle: float = 50.0
## Where a throw starts: meters right of, above, and behind the player's feet.
@export var hold_offset: Vector3 = Vector3(0.25, 1.0, -0.4)
## How long the game freezes when the ball hits an enemy, in seconds. 0 turns it off.
@export var hit_freeze_time: float = 0.08
## How long the ring of light from a burst lasts, in seconds.
@export var burst_time: float = 0.3

var state: State = State.READY
var direction: Vector3 = Vector3.FORWARD
var traveled: float = 0.0
var bounces: int = 0
var damage: int = 1
# How much bigger the ball looks than a normal one.
var size: float = 1.0
var cooldown_left: float = 0.0
var age: float = 0.0
var burst_tween: Tween
var target: AttackTarget = null
var ring: SwingRing = null

@onready var player: Player = get_parent()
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
				if self == player.energy_ball:
					state = State.READY
				else:
					queue_free()


# Runs after the body has taken its pose, so the tether stays attached to the hand.
func _process(delta: float) -> void:
	age += delta
	ball.visible = state == State.FLYING or state == State.HOOKED
	ball.scale = Vector3.ONE * (1.0 + 0.08 * sin(age * 22.0)) * size
	sparkles.emitting = state == State.FLYING
	tether.visible = state == State.HOOKED
	hand_glow.visible = tether.visible
	if state == State.READY and player.charge > 0.2:
		hand_glow.visible = true
		hand_glow.global_position = player.character.right_hand.global_position
		hand_glow.scale = Vector3.ONE * player.charge
	elif state == State.HOOKED:
		var hand: Vector3 = player.character.right_hand.global_position
		var length: float = maxf(hand.distance_to(global_position), 0.1)
		basis = Basis.looking_at(global_position - hand, player.facing.cross(Vector3.UP))
		# The mesh is 1 m tall along Y, so stretch it to reach from the hand to the ball.
		tether.position = Vector3(0.0, 0.0, length / 2.0)
		tether.scale = Vector3(1.0, length, 1.0)
		hand_glow.position = Vector3(0.0, 0.0, length)
		hand_glow.scale = Vector3.ONE * 0.42


## The marker and the throw use the same priority: nearby target, ring, distant target.
func aim_target() -> Node3D:
	if player.locked_enemy:
		return player.locked_enemy
	var enemy := find_target(throw_range, aim_assist_angle, true)
	if enemy:
		return enemy
	var nearby_ring: SwingRing = find_ring()
	if nearby_ring:
		return nearby_ring
	return find_target(ricochet_range, 30.0, true) if Progress.has_ability("ricochet") else null


## Whether a throw gets as far as this enemy.
func in_range(enemy: AttackTarget) -> bool:
	var reach: float = ricochet_range if Progress.has_ability("ricochet") else throw_range
	return (player.global_position + Vector3.UP * hold_offset.y).distance_to(enemy.center()) <= reach


func throw(charged: bool) -> void:
	var aim: Node3D = aim_target()
	# Reserve the original ball for the tether. Each free shot owns its own burst.
	ring = aim as SwingRing
	var shot: EnergyBall = self
	if not ring:
		var upgraded: bool = Progress.has_ability("ricochet")
		shot = load(scene_file_path).instantiate()
		player.add_child(shot)
		shot.throw_range = ricochet_range if upgraded else throw_range
		shot.throw_speed = throw_speed
		shot.burst_time = burst_time
		shot.hit_freeze_time = hit_freeze_time
		shot.bounces = max_bounces if upgraded else 0
		shot.target = aim as AttackTarget
		if charged:
			shot.damage = 3
			shot.size = 1.6
			shot.ball.material_override = ball.mesh.material.duplicate()
			shot.ball.material_override.albedo_color = charge_color
			shot.get_node("Visual/Ball/Light").light_color = charge_color
			shot.sparkles.color = charge_color
		if player.surge.active():
			player.surge.fill_sphere(shot)
	# Don't spawn through a wall when Dac is pressed right up against it.
	var origin: Vector3 = player.global_position + Vector3.UP * hold_offset.y
	var ray := PhysicsRayQueryParameters3D.create(origin, hold_point(), collision_mask, [player.get_rid()])
	shot.global_position = hold_point() if get_world_3d().direct_space_state.intersect_ray(ray).is_empty() else origin
	shot.direction = player.facing
	shot.state = State.FLYING
	shot.traveled = 0.0
	shot.get_node("ThrowSound").play()


## Leave enough time for the last sparks to fade.
func burst() -> void:
	state = State.SPENT
	ring = null
	cooldown_left = maxf(burst_time, $Burst/Sparks.lifetime)
	$Burst.global_position = global_position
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
	for child in player.get_children():
		if child is EnergyBall and child != self:
			child.queue_free()
	ring = null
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
	if is_instance_valid(target) and not target.can_be_hit():
		target = null
	if is_instance_valid(target):
		direction = global_position.direction_to(target.center())
	for area: Area3D in get_overlapping_areas():
		if area is AttackTarget and area.can_be_hit():
			if area.hit_by_sphere(direction, damage):
				freeze()
				player.camera_arm.shake()
			burst()
			return
	# Sweep to the next position so even a thin wall supplies a reflection normal.
	var step: float = minf(throw_speed * delta, throw_range - traveled)
	var end: Vector3 = global_position + direction * step
	var ray := PhysicsRayQueryParameters3D.create(global_position, end, collision_mask, [player.get_rid()])
	var wall: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	if wall.is_empty():
		global_position = end
		traveled += step
	else:
		traveled += global_position.distance_to(wall.position)
		global_position = wall.position + wall.normal * 0.01
		# Switches in the level, such as the Tidebell's dials, react when the ball bursts on them.
		if wall.collider.has_method("hit"):
			wall.collider.hit(direction, damage)
			burst()
			return
		if bounces == 0:
			burst()
			return
		target = null
		bounces -= 1
		direction = direction.bounce(wall.normal)
	if traveled >= throw_range:
		burst()


func freeze() -> void:
	if hit_freeze_time <= 0.0:
		return
	# Nearly stopped instead of paused, so a jump pressed during the freeze still counts.
	Engine.time_scale = 0.05
	# The timer runs in real time and outlives the level, so the game can't get stuck slow.
	get_tree().create_timer(hit_freeze_time, true, false, true).timeout.connect(Engine.set_time_scale.bind(1.0))


## Whether an enemy is within `distance_limit` with no wall in between.
func can_reach(enemy: AttackTarget, distance_limit: float) -> bool:
	var origin: Vector3 = player.global_position + Vector3.UP * hold_offset.y
	if origin.distance_to(enemy.center()) > distance_limit:
		return false
	var ray := PhysicsRayQueryParameters3D.create(origin, enemy.center(), collision_mask, [player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


# Measure reach in 3D from throwing height, but don't require aiming up at flyers.
func find_target(distance_limit: float, angle: float, include_scenery: bool = false) -> AttackTarget:
	var best: AttackTarget = null
	var best_distance: float = distance_limit
	var origin: Vector3 = player.global_position + Vector3.UP * hold_offset.y
	var candidates := get_tree().get_nodes_in_group("enemies")
	if include_scenery:
		candidates.append_array(get_tree().get_nodes_in_group("attack_targets"))
	for enemy: AttackTarget in candidates:
		var to_enemy: Vector3 = enemy.center() - origin
		var distance: float = to_enemy.length()
		to_enemy.y = 0.0
		var cone := angle if enemy is Enemy else minf(angle, 25.0)
		if distance > best_distance or rad_to_deg(player.facing.angle_to(to_enemy)) > cone:
			continue
		if can_reach(enemy, distance_limit):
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
