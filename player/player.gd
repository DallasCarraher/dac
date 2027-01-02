class_name Player
extends CharacterBody3D

signal respawned
signal health_changed
## `chain` is 1 for a normal jump, and 2 or 3 for chained ones.
signal jumped(chain: int)
## `fall_speed` is how fast the player hit the floor, in meters per second.
signal landed(fall_speed: float)
signal punch_connected(contact: Vector3)

## Run speed in meters per second.
@export var speed: float = 7.2
@export var swim_speed: float = 4.6
@export var fast_swim_speed: float = 7.6
@export var swim_acceleration: float = 17.0
## Extra braking when reversing a stroke.
@export var swim_turn_braking: float = 16.0
## Height of the feet above the water at the top of a hop.
@export var swim_jump_height: float = 0.85
## Depth of the feet when floating at the surface.
@export var swim_depth: float = 1.04
## Metres below the floating pose while holding Spin.
@export_range(1.0, 3.8) var dive_depth: float = 3.25
@export var dive_speed: float = 3.6
## How fast the player gains speed or turns on the ground, in meters per second squared.
@export var ground_acceleration: float = 60.0
## Extra braking when steering against the current run, strongest on a full reversal.
@export var turn_braking: float = 48.0
## How fast the player stops on the ground when there is no input.
@export var ground_deceleration: float = 72.0
## How fast the player gains speed or turns in the air. Lower means more committed jumps.
@export var air_acceleration: float = 32.0
## How fast the player loses speed in the air when there is no input.
@export var air_deceleration: float = 14.0
## Height in meters of a jump with the button held all the way up.
@export var jump_height: float = 2.0
## Height in meters of a second jump made soon after landing the first.
@export var second_jump_height: float = 2.75
## Height in meters of a third jump made soon after landing the second. The next one starts over.
@export var third_jump_height: float = 4.0
## Run speed in meters per second needed for the third jump. Slower than this, the chain starts over.
@export var third_jump_min_speed: float = 4.0
## How long after landing a jump still continues the chain, in seconds. 0 turns chaining off.
@export var jump_chain_time: float = 0.2
## Downward acceleration in meters per second squared. Real gravity is 9.8, which feels floaty.
@export var gravity: float = 36.0
## Gravity while still rising after the jump button is released. Higher makes a tap jump lower.
@export var jump_release_gravity: float = 115.0
## How long after running off a ledge the player can still jump, in seconds. 0 turns it off.
@export var coyote_time: float = 0.1
## How long before landing a jump press still counts, in seconds. 0 turns it off.
@export var jump_buffer_time: float = 0.1
## How fast the player sinks while gliding, in meters per second. Lower glides further.
@export var glide_fall_speed: float = 2.0
## How fast opening the glide slows a fall, in meters per second squared. Higher catches him more sharply.
@export var glide_braking: float = 60.0
## Gravity on the tether and after release, independent of running jump timing.
@export var swing_gravity: float = 25.0
## How far below a ring the player swings, in meters. Longer swings are wider and slower.
@export var swing_length: float = 3.5
## How fast the player is pulled up to that distance after grabbing a ring, in meters per second.
@export var swing_reel_speed: float = 8.0
## How hard the move input pushes a swing, in meters per second squared. Higher builds up a swing sooner.
@export var swing_acceleration: float = 14.0
## The fastest a swing can get, in meters per second. This also limits how high it goes.
@export var swing_max_speed: float = 10.0
## Upward speed added by jumping off a ring, in meters per second.
@export var swing_jump_speed: float = 5.0
## How much higher each chained jump sounds than the one before. 0 makes them all sound the same.
@export var jump_chain_pitch: float = 0.15
## Landings slower than this are silent, in meters per second, so tiny drops don't tap.
@export var land_sound_min_speed: float = 3.0

@export_group("Combat")
@export_range(1, 8) var max_health: int = 3
## Seconds to escape a touching enemy before it can hurt Dac again.
@export_range(0.2, 3.0, 0.05) var hurt_grace: float = 1.25
@export_range(0.2, 1.0) var punch_time: float = 0.33
@export_range(0.2, 1.0) var kick_time: float = 0.56
@export var lunge_distance: float = 2.25
@export_range(1, 3) var kick_turns: int = 2
## Seconds of slowed descent on the first spin of a jump.
@export_range(0.0, 0.5, 0.01) var spin_hang_time: float = 0.24
@export var punch_reach: float = 1.55
@export var kick_radius: float = 1.85
## How far into the punch the jump button starts to count for the uppercut, from 0 to 1. Earlier than this he finishes the lunge.
@export_range(0.0, 1.0, 0.05) var uppercut_from: float = 0.7
## How long after the punch the jump button still counts for the uppercut, in seconds.
@export_range(0.0, 0.5, 0.01) var uppercut_grace: float = 0.15
## How high jumping out of a punch carries the uppercut, in meters.
@export var uppercut_height: float = 2.4
## How long the uppercut takes, in seconds.
@export_range(0.2, 1.0) var uppercut_time: float = 0.5
## How fast the uppercut travels forward while it rises, in meters per second. It stops under a nearby enemy.
@export var uppercut_speed: float = 6.0
## How close an enemy must be for the uppercut to steer under it, in meters.
@export var uppercut_reach: float = 5.0
## How far to each side the uppercut hits, in meters.
@export var uppercut_radius: float = 1.35
## How far in front of an enemy on the ground the uppercut stops, in meters, so he comes down beside it and not on its head.
@export var uppercut_gap: float = 1.15
@export_range(0.12, 0.5) var throw_interval: float = 0.21
@export_range(0.3, 2.0) var charge_time: float = 0.75
## Seconds for Tide curl to turn into place on a new target.
@export_range(0.05, 0.5, 0.01) var lock_turn_time: float = 0.2

@export_group("Lock-on")
## How close an enemy must be to lock on to it, in meters.
@export var lock_range: float = 14.0
## How far away the locked enemy must get before the lock lets go, in meters.
@export var unlock_range: float = 18.0
## Running speed while locked on, in meters per second.
@export var lock_speed: float = 5.0
## Seconds before the lock moves on to another enemy, once the first is gone.
@export var relock_delay: float = 0.5

enum Attack { NONE, PUNCH, KICK, THROW, UPPERCUT }
# These keep both hands busy, so they rule out gliding and throwing.
const MELEE: Array[Attack] = [Attack.PUNCH, Attack.KICK, Attack.UPPERCUT]

# True while the lock-on button is held. Without an enemy in range he still keeps facing the same way.
var locking: bool = false
var locked_enemy: Enemy
var relock_left: float = 0.0
var uppercut_target: Enemy
var uppercut_left: float = 0.0
# How high his feet were when it began, in the level.
var uppercut_start: float = 0.0
# True from flicking the right stick until it returns to the middle, so one flick switches once.
var flicked: bool = false
var marked_target: AttackTarget
var lock_progress: float = 0.0
var attack: Attack = Attack.NONE
var phase: float = 0.0
var struck: Array[AttackTarget] = []
var punch_blocked := false
var spin_hang_left: float = 0.0
var spin_hang_used: bool = false
var queued_throw: bool = false
var backhand: bool = false
var chaining: bool = false
var charging: bool = false
var charge: float = 0.0
var charged: bool = false

# Where the energy tether pulls on the player, in meters above the feet.
const GRIP_HEIGHT: float = 1.2

var coyote_left: float = 0.0
var jump_buffer_left: float = 0.0
var jump_chain_left: float = 0.0
var jumps_chained: int = 0
var gliding: bool = false
var tether_length: float = 0.0
# True from jumping off a ring until landing, so letting go of the button doesn't cut the leap short like a jump.
var flung: bool = false
var fall_gravity: float:
	get:
		return swing_gravity if flung else gravity
# Sideways velocity gained from a moving platform or a swing, on top of running. Kept until landing.
var carried: Vector2 = Vector2.ZERO
# Level direction the player last moved in. The energy ball flies this way.
var facing: Vector3 = Vector3.FORWARD
var immunity_left: float = 0.0
var water_level: float = -INF
var wading: float:
	get:
		return clampf((water_level - global_position.y) / swim_depth, 0.0, 1.0) if is_on_floor() else 0.0
var swimming := false
var submerged: float:
	get:
		return maxf(0.0, water_level - swim_depth - global_position.y) if swimming else 0.0
var water_jump := false

@onready var camera_arm: Node3D = $CameraArm
@onready var health: int = max_health
@onready var energy_ball: EnergyBall = $EnergyBall
@onready var target_marker: Sprite3D = $TargetMarker
@onready var character: Character = $Character
@onready var surge: NumaSurge = $NumaSurge
# Starts at the player's place in the level. Checkpoints move it.
@onready var respawn_position: Vector3 = global_position


func _unhandled_input(event: InputEvent) -> void:
	if swimming or water_jump or character.celebrating or energy_ball.ring or attack in MELEE:
		return
	if event.is_action_pressed("attack"):
		queued_throw = true
		charging = Progress.has_ability("charge")
	elif attack == Attack.NONE and (event.is_action_pressed("punch") or event.is_action_pressed("spin")):
		attack = Attack.PUNCH if event.is_action_pressed("punch") else Attack.KICK
		phase = 0.0
		struck.clear()
		punch_blocked = false
		if attack == Attack.KICK and not is_on_floor() and not spin_hang_used:
			spin_hang_left = spin_hang_time
			spin_hang_used = true
		gliding = false
		queued_throw = false
		charging = false
		charge = 0.0


func advance_attack(delta: float) -> void:
	if attack in MELEE:
		var times: Dictionary[Attack, float] = {Attack.PUNCH: punch_time, Attack.KICK: kick_time, Attack.UPPERCUT: uppercut_time}
		phase += delta / times[attack]
		if phase >= 1.0:
			spin_hang_left = 0.0
			if attack == Attack.PUNCH:
				uppercut_left = uppercut_grace
			attack = Attack.NONE
		return
	if energy_ball.ring:
		return
	if charging:
		if Input.is_action_pressed("attack"):
			charge = minf(1.0, charge + delta / charge_time)
		else:
			charging = false
			charged = charge >= 1.0
			queued_throw = queued_throw or charged
			charge = 0.0
	# A tap fires immediately after the windup. Buffer one more through follow-through.
	if queued_throw and (attack == Attack.NONE or phase >= 1.0):
		chaining = attack == Attack.THROW
		backhand = chaining and not backhand
		attack = Attack.THROW
		phase = 0.0
		queued_throw = false
	if attack == Attack.THROW:
		var previous: float = phase
		phase += delta / throw_interval
		if previous < 0.34 and phase >= 0.34:
			energy_ball.throw(charged)
			charged = false
			if energy_ball.ring:
				charging = false
				charge = 0.0
				queued_throw = false
		if phase >= 1.7:
			attack = Attack.NONE


func kick_angle() -> float:
	return TAU * kick_turns * smoothstep(0.04, 0.96, phase)


func strike() -> void:
	var origin: Vector3 = global_position + Vector3.UP * 0.8
	var right: Vector3 = facing.cross(Vector3.UP)
	for enemy: AttackTarget in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("attack_targets"):
		var point: Vector3 = enemy.melee_point()
		var offset: Vector3 = point - origin
		# The uppercut reaches from the waist to above the raised fist.
		var highest: float = 1.5 if attack == Attack.UPPERCUT else 0.95
		if enemy in struck or not enemy.can_be_hit() or offset.y < -0.95 or offset.y > highest:
			continue
		if attack == Attack.UPPERCUT:
			if Vector2(offset.x, offset.z).length() > uppercut_radius:
				continue
		elif attack == Attack.PUNCH:
			var forward: float = offset.dot(facing)
			if forward < 0.0 or forward > punch_reach or absf(offset.dot(right)) > 0.8:
				continue
		elif offset.length() > kick_radius or offset.normalized().dot(right.rotated(Vector3.UP, kick_angle())) < 0.65:
			continue
		var ray := PhysicsRayQueryParameters3D.create(origin, point, energy_ball.collision_mask, [get_rid()])
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		struck.append(enemy)
		if attack == Attack.PUNCH and not enemy is Enemy:
			punch_blocked = true
		if attack != Attack.KICK:
			punch_connected.emit(point - facing * 0.5 + Vector3.UP * 0.18)
		if surge.active():
			surge.splash(point - facing * 0.3)
		enemy.hit(offset.normalized() if attack == Attack.KICK else facing, surge.damage if surge.active() else 1)
		energy_ball.freeze()
		camera_arm.shake()


func _physics_process(delta: float) -> void:
	if immunity_left > 0.0:
		immunity_left -= delta
		if immunity_left <= 0.0:
			# A chaser can stay in contact without triggering body_entered again.
			for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
				if enemy.monitoring and enemy.overlaps_body(self):
					take_hit()
					break
	update_lock(delta)
	if energy_ball.state == EnergyBall.State.HOOKED:
		swing(delta)
		return

	# The beach continues underwater. Switch to strokes only when the feet lose
	# their footing, and let the normal slide carry us back up the slope.
	var surface := water_level - swim_depth
	var afloat := global_position.y <= surface + 0.001 and (swimming or velocity.y <= 0.0)
	if afloat or is_on_floor():
		water_jump = false
	if afloat and not swimming:
		global_position.y = surface
		cancel_attacks()
		gliding = false
		carried = Vector2.ZERO
		jumps_chained = 0
		flung = false
	swimming = afloat
	var pace := lerpf(speed, swim_speed, smoothstep(0.0, 0.95, wading))
	if swimming or water_jump:
		pace = fast_swim_speed if Input.is_action_pressed("attack") else swim_speed
	if swimming:
		velocity.y = 0.0
		if submerged > 0.05 or not Input.is_action_just_pressed("jump"):
			var paddle := move_input()
			var direction := Vector3(paddle.x, 0, paddle.y)
			if not direction.is_zero_approx():
				facing = direction.normalized()
			var braking := swim_turn_braking * maxf(0.0, -velocity.normalized().dot(direction))
			velocity = velocity.move_toward(direction * pace, (swim_acceleration + braking) * delta)
			var diving := Input.is_action_pressed("spin") and not Input.is_action_pressed("jump")
			var target := surface - dive_depth if diving else surface
			velocity.y = clampf((target - global_position.y) / delta, -dive_speed, dive_speed)
			move_and_slide()
			return

	if is_on_floor():
		flung = false
		spin_hang_used = false
		coyote_left = coyote_time
		jump_chain_left -= delta
		if jump_chain_left <= 0.0:
			jumps_chained = 0
	else:
		coyote_left -= delta
		var cut_jump: bool = velocity.y > 0.0 and not flung and not water_jump and attack != Attack.UPPERCUT and not Input.is_action_pressed("jump")
		velocity.y -= (jump_release_gravity if cut_jump else fall_gravity) * delta
		# Keep the normal jump height. Catch the fall, never lift him or stack stalls.
		if attack == Attack.KICK and spin_hang_left > 0.0 and velocity.y < 0.0:
			velocity.y = maxf(velocity.y, -0.65)
			spin_hang_left -= delta
		if gliding and velocity.y < -glide_fall_speed:
			# Cancel gravity too, so he sinks at a steady speed.
			velocity.y = move_toward(velocity.y, -glide_fall_speed, (fall_gravity + glide_braking) * delta)

	var jump_pressed: bool = Input.is_action_just_pressed("jump")
	if jump_pressed:
		jump_buffer_left = jump_buffer_time
	else:
		jump_buffer_left -= delta

	uppercut_left -= delta
	var punching: bool = attack == Attack.PUNCH
	var uppercut_ready: bool = (punching and phase >= uppercut_from) or (attack == Attack.NONE and uppercut_left > 0.0)
	# A jump pressed too early in the punch waits in the buffer, so just missing the moment still works.
	if (jump_pressed or jump_buffer_left > 0.0) and (swimming or is_on_floor() or coyote_left > 0.0) and (uppercut_ready or not punching):
		# Use up both grace periods, so one press can't jump twice and a second can't jump in mid-air.
		coyote_left = 0.0
		jump_buffer_left = 0.0
		if uppercut_ready:
			start_uppercut()
		else:
			jump()
	elif jump_pressed and Progress.has_ability("glide") and attack not in MELEE:
		# Close to the floor the press is an early jump instead. Gliding would delay that landing past the buffer.
		var reach: float = maxf((-velocity.y + fall_gravity * jump_buffer_time / 2.0) * jump_buffer_time, 0.0)
		gliding = not test_move(global_transform, Vector3.DOWN * reach)
	if is_on_floor() or not Input.is_action_pressed("jump"):
		gliding = false

	var input: Vector2 = move_input()
	if locking:
		face_locked_enemy()
	elif not input.is_zero_approx() and (attack != Attack.PUNCH or phase == 0.0):
		facing = Vector3(input.x, 0.0, input.y).normalized()
	var previous_phase: float = phase
	advance_attack(delta)
	var run := Vector2(velocity.x, velocity.z)
	var rate: float
	if is_on_floor():
		rate = ground_deceleration if input.is_zero_approx() else ground_acceleration
		rate += turn_braking * maxf(0.0, -run.normalized().dot(input))
	else:
		rate = air_deceleration if input.is_zero_approx() else air_acceleration
	run = run.move_toward(input * (lock_speed if locking and is_on_floor() else pace) + carried, rate * delta)
	if attack == Attack.UPPERCUT and velocity.y > 0.0:
		run = uppercut_run()
	velocity.x = run.x
	velocity.z = run.y
	# Only add the dash for this slide. It must not become permanent air speed.
	var lunging: bool = attack == Attack.PUNCH and not punch_blocked and is_on_floor() and phase < 0.75
	if lunging:
		var step: float = smoothstep(0.14, 0.67, phase) - smoothstep(0.14, 0.67, previous_phase)
		velocity.x = facing.x * lunge_distance * step / delta
		velocity.z = facing.z * lunge_distance * step / delta

	# Moving onto the floor clears both of these, so read them first.
	var was_airborne: bool = not is_on_floor()
	var fall_speed: float = -velocity.y
	var platform: Vector3 = get_platform_velocity()
	move_and_slide()
	if lunging:
		velocity.x = run.x
		velocity.z = run.y
	if (attack == Attack.PUNCH and phase >= 0.22 and phase <= 0.62) or (attack == Attack.KICK and phase >= 0.16 and phase <= 0.83) or (attack == Attack.UPPERCUT and phase >= 0.08):
		strike()
	var enemy: AttackTarget = null if energy_ball.ring else energy_ball.aim_target() as AttackTarget
	if enemy != marked_target:
		marked_target = enemy
		lock_progress = 0.0
	target_marker.visible = enemy != null
	if enemy:
		lock_progress = minf(lock_progress + delta / lock_turn_time, 1.0)
		var turn: float = -TAU * 0.25 * (1.0 - lock_progress) ** 2
		# Face the camera manually because billboarding would discard the curl's rotation.
		target_marker.global_basis = camera_arm.global_basis * Basis(Vector3.BACK, turn)
		# Bigger while locked on, and faded when a throw would fall short.
		target_marker.scale = Vector3.ONE * (1.35 if locked_enemy else 1.0)
		target_marker.modulate.a = 1.0 if energy_ball.in_range(enemy) else 0.45
		target_marker.global_position = enemy.marker_point() + Vector3.UP * 0.06 * sin(energy_ball.age * 8.0)
	if not was_airborne and not is_on_floor():
		# Godot adds the platform's velocity on leaving. Steer around it, or air deceleration would brake it away.
		carried = Vector2(platform.x, platform.z)
	if was_airborne and is_on_floor():
		water_jump = false
		carried = Vector2.ZERO
		# On a platform, velocity is relative to it, so without this he would slide on after landing.
		velocity.x -= get_platform_velocity().x
		velocity.z -= get_platform_velocity().z
		landed.emit(fall_speed)
		if fall_speed >= land_sound_min_speed:
			$LandSound.play()


## The move input in the level's directions, turned by the camera's heading so forward always runs away from the camera.
func move_input() -> Vector2:
	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	# Angles are negated because Vector2 turns the opposite way from a rotation around Y.
	# Locked on, forward is toward the enemy, so sidestepping circles it even before the camera has swung round.
	return input.rotated(-atan2(-facing.x, -facing.z) if locked_enemy else -camera_arm.rotation.y)


## Holds on to one enemy for as long as the button is down.
func update_lock(delta: float) -> void:
	var stick: float = Input.get_axis("look_left", "look_right")
	var flick: bool = absf(stick) > 0.7 and not flicked
	flicked = absf(stick) > (0.3 if flicked else 0.7)
	var held: bool = locking
	locking = Input.is_action_pressed("lock_on") and not swimming and energy_ball.state != EnergyBall.State.HOOKED and not character.celebrating
	if not locking:
		locked_enemy = null
		relock_left = 0.0
		return
	if locked_enemy:
		if is_instance_valid(locked_enemy) and locked_enemy.is_in_group("enemies") and global_position.distance_to(locked_enemy.center()) < unlock_range:
			if flick:
				switch_lock(signf(stick))
			return
		locked_enemy = null
		relock_left = relock_delay
	relock_left -= delta
	if relock_left > 0.0:
		return
	# The enemy he is already aiming at comes first, then the nearest one. A new press also looks behind him,
	# but while the button stays down only enemies ahead count, so the camera never whips round by itself.
	if is_instance_valid(marked_target) and marked_target.is_in_group("enemies"):
		locked_enemy = marked_target as Enemy
	else:
		locked_enemy = energy_ball.find_target(lock_range, 90.0 if held else 360.0)


## Moves the lock to the next enemy on that side of the current one: 1 is right, -1 is left.
func switch_lock(side: float) -> void:
	var next: Enemy = null
	var smallest: float = PI
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		var toward: Vector3 = enemy.center() - global_position
		toward.y = 0.0
		var turn: float = -side * facing.signed_angle_to(toward, Vector3.UP)
		if enemy != locked_enemy and turn > 0.0 and turn < smallest and energy_ball.can_reach(enemy, lock_range):
			next = enemy
			smallest = turn
	if next:
		locked_enemy = next


func face_locked_enemy() -> void:
	if not locked_enemy:
		return
	var toward: Vector3 = locked_enemy.center() - global_position
	toward.y = 0.0
	# Right underneath it there is no direction to face.
	if toward.length() > 0.3:
		facing = toward.normalized()


func jump() -> void:
	if jumps_chained == 2 and Vector2(velocity.x, velocity.z).length() < third_jump_min_speed:
		jumps_chained = 0
	var heights: Array[float] = [jump_height, second_jump_height, third_jump_height]
	water_jump = swimming
	swimming = false
	var height := swim_depth + swim_jump_height if water_jump else heights[jumps_chained]
	# The launch speed that gravity cancels out exactly at the wanted height.
	velocity.y = sqrt(2.0 * gravity * height)
	$JumpSound.pitch_scale = 1.0 + jump_chain_pitch * jumps_chained
	$JumpSound.play()
	jumped.emit(jumps_chained + 1)
	jumps_chained = 0 if water_jump else (jumps_chained + 1) % heights.size()
	# Only drains on the ground, so it measures the time since landing.
	jump_chain_left = jump_chain_time


## Jumping at the end of a punch turns it into an uppercut that carries him up and under a flying enemy.
func start_uppercut() -> void:
	attack = Attack.UPPERCUT
	phase = 0.0
	uppercut_left = 0.0
	# The uppercut can hit an enemy that the punch already hit.
	struck.clear()
	# The lunge may already have carried him past the enemy, so look behind him too.
	uppercut_start = global_position.y
	uppercut_target = energy_ball.find_target(uppercut_reach, 360.0)
	velocity.y = sqrt(2.0 * gravity * uppercut_height)
	jumps_chained = 0
	jump_chain_left = 0.0
	$JumpSound.pitch_scale = 1.2
	$JumpSound.play()
	jumped.emit(1)


## Forward, but slowing down to end up under the nearest flying enemy, or just in front of one on the ground.
func uppercut_run() -> Vector2:
	if is_instance_valid(uppercut_target):
		# Once it is beaten he goes straight up, so the winning punch can't carry him off a ledge.
		if not uppercut_target.is_in_group("enemies"):
			return Vector2.ZERO
		var offset: Vector3 = uppercut_target.melee_point() - global_position
		var flat: Vector2 = Vector2(offset.x, offset.z)
		if uppercut_target.melee_point().y - uppercut_start < 1.75:
			flat -= flat.normalized() * uppercut_gap
		return (flat / 0.15).limit_length(uppercut_speed)
	return Vector2(facing.x, facing.z) * uppercut_speed


## The point that hangs from the ring while swinging.
func grip() -> Vector3:
	return global_position + Vector3.UP * GRIP_HEIGHT


## Called by the energy ball when it grabs a ring.
func start_swing() -> void:
	attack = Attack.NONE
	tether_length = maxf(grip().distance_to(energy_ball.global_position), swing_length)
	gliding = false
	carried = Vector2.ZERO
	coyote_left = 0.0
	jump_buffer_left = 0.0
	jumps_chained = 0


## A pendulum: gravity and input push the player freely, then the tether pulls him back to its length.
func swing(delta: float) -> void:
	if Input.is_action_just_pressed("jump"):
		jump_off_ring()
		return

	velocity.y -= swing_gravity * delta
	var input: Vector2 = move_input()
	# Only push along with the swing, like on a playground swing, so simply holding forward builds it up.
	if input.dot(Vector2(velocity.x, velocity.z)) >= 0.0:
		velocity += Vector3(input.x, 0.0, input.y) * swing_acceleration * delta
	velocity = velocity.limit_length(swing_max_speed)

	tether_length = move_toward(tether_length, swing_length, swing_reel_speed * delta)
	var ring: Vector3 = energy_ball.global_position
	var from_ring: Vector3 = grip() + velocity * delta - ring
	if from_ring.length() <= tether_length:
		move_and_slide()
		return
	var outward: Vector3 = from_ring.normalized()
	velocity = (ring + outward * tether_length - grip()) / delta
	move_and_slide()
	# Keep only the speed around the ring. The pull toward it would otherwise carry on as speed of its own.
	velocity = velocity.slide(outward)


func jump_off_ring() -> void:
	energy_ball.burst()
	velocity.y += swing_jump_speed
	flung = true
	# Swinging is faster than running, so keep the extra speed, or steering would brake it away.
	var run: Vector2 = Vector2(velocity.x, velocity.z)
	carried = run - run.limit_length(speed)
	$JumpSound.pitch_scale = 1.0
	$JumpSound.play()
	jumped.emit(1)


func take_hit() -> void:
	if immunity_left > 0.0 or not is_physics_processing():
		return
	health -= 1
	health_changed.emit()
	if health == 0:
		respawn()
		return
	immunity_left = hurt_grace
	camera_arm.shake()


func respawn() -> void:
	swimming = false
	water_jump = false
	health = max_health
	immunity_left = hurt_grace
	health_changed.emit()
	$DeathSound.play()
	global_position = respawn_position
	velocity = Vector3.ZERO
	carried = Vector2.ZERO
	coyote_left = 0.0
	jump_buffer_left = 0.0
	jumps_chained = 0
	gliding = false
	flung = false
	spin_hang_used = false
	camera_arm.snap_to_player()
	cancel_attacks()
	surge.stop()
	respawned.emit()


func cancel_attacks() -> void:
	locked_enemy = null
	uppercut_left = 0.0
	marked_target = null
	target_marker.hide()
	attack = Attack.NONE
	spin_hang_left = 0.0
	queued_throw = false
	charging = false
	charge = 0.0
	charged = false
	energy_ball.reset()
