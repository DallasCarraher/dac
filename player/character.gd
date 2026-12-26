class_name Character
extends Node3D
## The player's visible body. It poses itself from what the player is doing and never affects movement.

## How far the player runs during one full cycle of two steps, in meters. Lower means quicker feet.
@export var stride_length: float = 3.7
## How far the legs swing forward and back at full speed, in degrees.
@export var leg_swing: float = 50.0
## How far the body leans into a full-speed run, in degrees.
@export var run_lean: float = 26.0
## How far the body springs up between steps at full speed, in meters. 0 keeps the run flat.
@export var run_bounce: float = 0.14
## How much the body squashes on each step and stretches in between. 0 keeps it rigid.
@export var run_squash: float = 0.05
## How long turning toward a new direction takes to catch up, in seconds.
@export var turn_lag: float = 0.06
## How long changing pose takes to catch up, in seconds. Higher looks softer.
@export var pose_lag: float = 0.04
## How long the somersault on the third chained jump lasts, in seconds. 0 turns it off.
@export var flip_time: float = 0.75
## How deep the knees bend after landing, in degrees.
@export var land_bend: float = 45.0
## How long the knees take to straighten after landing, in seconds.
@export var land_time: float = 0.18
## Landing at a run from at least this high ends in a forward roll, in meters.
@export var roll_min_drop: float = 3.2
## How long the landing roll lasts, in seconds. 0 turns it off.
@export var roll_time: float = 0.5
## How high he hops when he celebrates, in meters.
@export var cheer_height: float = 0.45
## How long each of those hops lasts, crouch included, in seconds.
@export var cheer_hop_time: float = 0.65
## How long he holds the victory pose between pairs of hops, in seconds.
@export var cheer_hold_time: float = 2.2
## How hard hair and cloth spring back into place. Higher makes them stiffer.
@export var trail_stiffness: float = 220.0
## How much the air holds hair and cloth back as he moves. Higher makes them trail further.
@export var trail_drag: float = 9.0
## The furthest the loosest part can swing, in degrees. 0 keeps everything rigid.
@export var trail_angle: float = 80.0
## Wind blowing through his hair and clothes, in meters per second.
@export var wind: Vector3 = Vector3.ZERO

const HIP_HEIGHT: float = 0.86
const THIGH_LENGTH: float = 0.38
const SHIN_LENGTH: float = 0.38
const ANKLE_HEIGHT: float = 0.1

var stride: float = 0.0
var breath: float = 0.0
var flip_left: float = 0.0
var land_left: float = 0.0
var roll_left: float = 0.0
var was_on_floor: bool = true
# Set by the results screen when a level is complete.
var celebrating: bool = false
var cheer_time: float = 0.0
var cheer_lift: float = 0.0

@onready var player: Player = get_parent()
@onready var hips: Node3D = $Hips
@onready var torso: Node3D = $Hips/Torso
@onready var head: Node3D = $Hips/Torso/Head
@onready var sail: Node3D = $Hips/Torso/Sail
@onready var left_arm: Node3D = $Hips/Torso/LeftArm
@onready var right_arm: Node3D = $Hips/Torso/RightArm
@onready var left_leg: Node3D = $Hips/LeftLeg
@onready var right_leg: Node3D = $Hips/RightLeg
@onready var right_hand: Node3D = $Hips/Torso/RightArm/Elbow/Hand


func _ready() -> void:
	player.jumped.connect(_on_player_jumped)
	player.landed.connect(_on_player_landed)
	player.respawned.connect(_on_player_respawned)


func _physics_process(delta: float) -> void:
	var blend: float = 1.0 - exp(-delta / pose_lag)
	var facing_angle: float = atan2(-player.facing.x, -player.facing.z)
	rotation.y = lerp_angle(rotation.y, facing_angle, 1.0 - exp(-delta / turn_lag))
	var swinging: bool = player.energy_ball.state == EnergyBall.State.HOOKED
	var throwing: bool = player.energy_ball.state != EnergyBall.State.READY and not swinging
	# Tilt around the point the tether pulls on, so the body stays in line with it.
	var pull: Vector3 = Vector3.UP
	if swinging:
		pull = player.grip().direction_to(player.energy_ball.global_position).rotated(Vector3.UP, -rotation.y)
		flip_left = 0.0
		roll_left = 0.0
	rotation.x = lerp_angle(rotation.x, atan2(pull.z, pull.y), blend)
	rotation.z = lerp_angle(rotation.z, -atan2(pull.x, pull.y), blend)
	var grip: Vector3 = Vector3.UP * Player.GRIP_HEIGHT
	position = grip - basis * grip

	var on_floor: bool = player.is_on_floor() and not swinging
	if on_floor:
		flip_left = 0.0
		if not was_on_floor:
			land_left = land_time
	was_on_floor = on_floor
	flip_left = maxf(flip_left - delta, 0.0)
	land_left = maxf(land_left - delta, 0.0)
	roll_left = maxf(roll_left - delta, 0.0)

	if roll_left > 0.0:
		# A jump during the roll starts right away, and he finishes turning in the air.
		pose_ball(blend)
	elif flip_left > 0.0:
		pose_tuck(blend)
	elif swinging:
		pose_swing(blend)
	elif on_floor and celebrating:
		pose_cheer(delta, blend)
	elif on_floor:
		pose_ground(delta, blend)
	elif player.gliding:
		pose_glide(blend)
	else:
		pose_air(blend)
	if throwing and roll_left <= 0.0:
		pose_arm(right_arm, 95.0, 5.0, 0.0, blend)
		turn_joint(torso, Vector3(torso.rotation_degrees.x, 25.0, 0.0), blend)

	# A somersault finishes before the sail opens, so the sail never turns upside down.
	var open: float = 1.0 if player.gliding and flip_left <= 0.0 and roll_left <= 0.0 else 0.0
	sail.scale = Vector3.ONE * maxf(lerpf(sail.scale.x, open, blend), 0.01)
	sail.visible = sail.scale.x > 0.05

	# Forward somersault or roll. Both end on a full turn, which looks the same as no turn.
	var turned: float = 0.0
	if roll_left > 0.0:
		turned = 1.0 - roll_left / roll_time
	elif flip_left > 0.0:
		turned = 1.0 - flip_left / flip_time
	hips.rotation.x = -TAU * turned
	# Keep the lower foot on the ground, so bending the knees lowers the body instead of lifting the feet.
	var height: float = HIP_HEIGHT
	var stretch: float = 0.0
	var shift: float = 0.0
	if on_floor and roll_left > 0.0:
		var ball: Vector2 = ball_offset()
		shift = ball.x
		height = ball.y
		# He turns too fast for the usual easing, which would leave him floating or sunk into the floor.
		hips.position.y = height
	elif on_floor:
		height = ANKLE_HEIGHT + maxf(leg_reach(left_leg), leg_reach(right_leg))
		# Running, he hops from foot to foot: low as each foot passes under him, high while his legs are split.
		var run: float = run_amount()
		var hop: float = HIP_HEIGHT - 0.08 + run_bounce * absf(sin(stride))
		height = maxf(height, lerpf(height, hop, run))
		stretch = run_squash * (absf(sin(stride)) * 2.0 - 1.0) * run
		height += cheer_lift
	hips.position.y = lerpf(hips.position.y, height, blend)
	hips.position.z = lerpf(hips.position.z, shift, blend)
	# Thinner when taller and wider when shorter, so he looks springy instead of resized.
	var tall: float = lerpf(torso.scale.y, 1.0 + stretch, blend)
	torso.scale = Vector3(1.0 / sqrt(tall), tall, 1.0 / sqrt(tall))


func pose_ground(delta: float, blend: float) -> void:
	var run: float = run_amount()
	# Tie the legs to distance covered instead of time, so the feet don't slide at any speed.
	stride = fposmod(stride + run * player.speed * delta / stride_length * TAU, TAU)
	breath = fposmod(breath + delta * 2.5, TAU)
	var bend: float = land_bend * land_left / land_time if land_time > 0.0 else 0.0
	for leg: Node3D in [left_leg, right_leg]:
		var phase: float = stride if leg == left_leg else stride + PI
		# The knee folds up while the leg swings forward, gives a little under his weight, and straightens to push off.
		var fold: float = 5.0 + (100.0 if cos(phase) > 0.0 else 28.0) * absf(cos(phase))
		pose_leg(leg, sin(phase) * leg_swing * run + 15.0 * run + bend, fold * run + bend * 2.0, blend)
	var swing: float = sin(stride) * 65.0 * run
	var sway: float = sin(breath) * 2.0
	# Arms swing against the legs, which keeps the body from looking like it twists off balance.
	# The elbow folds as the arm comes forward and opens behind, so the big hands flop around.
	var flop: float = sin(stride) * 30.0
	pose_arm(left_arm, -swing, lerpf(14.0 + sway, 30.0, run), lerpf(15.0, 70.0 - flop, run), blend)
	pose_arm(right_arm, swing, lerpf(14.0 + sway, 30.0, run), lerpf(15.0, 70.0 + flop, run), blend)
	turn_joint(torso, Vector3(-run_lean * run - bend * 0.4 + sway * 0.5, sin(stride) * -14.0 * run, cos(stride) * 3.0 * run), blend)
	turn_joint(head, Vector3(run_lean * run * 0.7 - sway * 0.5, sin(stride) * 12.0 * run, cos(stride) * -3.0 * run), blend)


func pose_air(blend: float) -> void:
	# 1 while rising fast, 0 while falling fast, and in between around the top of the jump.
	var rise: float = clampf(player.velocity.y / 10.0 + 0.5, 0.0, 1.0)
	pose_leg(left_leg, lerpf(35.0, 75.0, rise), lerpf(45.0, 95.0, rise), blend)
	pose_leg(right_leg, lerpf(-5.0, -20.0, rise), lerpf(30.0, 35.0, rise), blend)
	pose_arm(left_arm, lerpf(10.0, -35.0, rise), lerpf(105.0, 35.0, rise), lerpf(20.0, 50.0, rise), blend)
	pose_arm(right_arm, lerpf(10.0, 150.0, rise), lerpf(105.0, 15.0, rise), lerpf(20.0, 15.0, rise), blend)
	turn_joint(torso, Vector3(lerpf(-12.0, -4.0, rise), 0.0, 0.0), blend)
	turn_joint(head, Vector3(lerpf(-10.0, 12.0, rise), 0.0, 0.0), blend)


## Hangs from the sail with both arms up and the legs dangling behind.
func pose_glide(blend: float) -> void:
	var run: float = run_amount()
	pose_leg(left_leg, lerpf(12.0, -20.0, run), 30.0, blend)
	pose_leg(right_leg, lerpf(2.0, -35.0, run), 40.0, blend)
	for arm: Node3D in [left_arm, right_arm]:
		pose_arm(arm, 0.0, 142.0, 0.0, blend)
	turn_joint(torso, Vector3(-10.0 * run, 0.0, 0.0), blend)
	turn_joint(head, Vector3(8.0 * run, 0.0, 0.0), blend)


## Hangs from the right arm, with the legs swept ahead or behind by the swing.
func pose_swing(blend: float) -> void:
	var forward: float = clampf(player.velocity.dot(player.facing) / player.swing_max_speed, -1.0, 1.0)
	pose_leg(left_leg, 15.0 + 45.0 * forward, 35.0 - 20.0 * forward, blend)
	pose_leg(right_leg, 5.0 + 30.0 * forward, 45.0 - 20.0 * forward, blend)
	pose_arm(right_arm, 175.0, 0.0, 0.0, blend)
	pose_arm(left_arm, -35.0 * forward, 50.0, 25.0, blend)
	turn_joint(torso, Vector3(8.0 * forward, 0.0, 0.0), blend)
	turn_joint(head, Vector3(10.0, 0.0, 0.0), blend)


## Two hops with both arms thrown up, then a raised fist, over and over.
func pose_cheer(delta: float, blend: float) -> void:
	cheer_time = fposmod(cheer_time + delta, cheer_hop_time * 2.0 + cheer_hold_time)
	cheer_lift = 0.0
	if cheer_time >= cheer_hop_time * 2.0:
		var pump: float = sin((cheer_time - cheer_hop_time * 2.0) * 9.0)
		pose_leg(left_leg, 6.0, 12.0, blend)
		pose_leg(right_leg, -4.0, 6.0, blend)
		pose_arm(right_arm, 168.0, 12.0, 12.0 + 12.0 * pump, blend)
		pose_arm(left_arm, 5.0, 28.0, 100.0, blend)
		turn_joint(torso, Vector3(5.0, 10.0, -4.0), blend)
		turn_joint(head, Vector3(8.0, -8.0, 3.0), blend)
		return
	var hop: float = fposmod(cheer_time, cheer_hop_time) / cheer_hop_time
	if hop < 0.3:
		# Crouching first makes the hop look like effort instead of floating.
		for leg: Node3D in [left_leg, right_leg]:
			pose_leg(leg, 45.0, 85.0, blend)
		for arm: Node3D in [left_arm, right_arm]:
			pose_arm(arm, -40.0, 20.0, 30.0, blend)
		turn_joint(torso, Vector3(-22.0, 0.0, 0.0), blend)
		turn_joint(head, Vector3(12.0, 0.0, 0.0), blend)
		return
	var air: float = (hop - 0.3) / 0.7
	cheer_lift = cheer_height * 4.0 * air * (1.0 - air)
	pose_leg(left_leg, 35.0, 60.0, blend)
	pose_leg(right_leg, -10.0, 45.0, blend)
	for arm: Node3D in [left_arm, right_arm]:
		pose_arm(arm, 165.0, 25.0, 10.0, blend)
	turn_joint(torso, Vector3(6.0, 0.0, 0.0), blend)
	turn_joint(head, Vector3(10.0, 0.0, 0.0), blend)


func pose_tuck(blend: float) -> void:
	for leg: Node3D in [left_leg, right_leg]:
		pose_leg(leg, 115.0, 125.0, blend)
	for arm: Node3D in [left_arm, right_arm]:
		pose_arm(arm, 50.0, 8.0, 50.0, blend)
	turn_joint(torso, Vector3(-40.0, 0.0, 0.0), blend)
	turn_joint(head, Vector3(-30.0, 0.0, 0.0), blend)


## Curled up tighter than in the air, so he rolls over his back instead of his head.
func pose_ball(blend: float) -> void:
	for leg: Node3D in [left_leg, right_leg]:
		pose_leg(leg, 125.0, 135.0, blend)
	for arm: Node3D in [left_arm, right_arm]:
		pose_arm(arm, 60.0, 8.0, 60.0, blend)
	turn_joint(torso, Vector3(-65.0, 0.0, 0.0), blend)
	turn_joint(head, Vector3(-55.0, 0.0, 0.0), blend)


## Where the hips go so the curled-up body rests on the floor (y) and turns around its middle (x is forward and back).
func ball_offset() -> Vector2:
	# The parts that can touch the floor, as a center and a radius each.
	var parts: Array[Vector4] = [
		ball_part(hips, Vector3.ZERO, 0.13),
		ball_part(torso, Vector3(0.0, -0.12, 0.0), 0.17),
		ball_part(torso, Vector3(0.0, 0.25, 0.0), 0.14),
		ball_part(head, Vector3(0.0, 0.17, 0.0), 0.16),
	]
	for leg: Node3D in [left_leg, right_leg]:
		parts.append(ball_part(leg.get_node("Knee"), Vector3.ZERO, 0.12))
		parts.append(ball_part(leg.get_node("Knee/Foot"), Vector3(0.0, 0.0, 0.03), 0.1))
		parts.append(ball_part(leg.get_node("Knee/Foot"), Vector3(0.0, 0.0, -0.13), 0.1))
	var lowest: float = INF
	var front: float = INF
	var back: float = -INF
	for part: Vector4 in parts:
		lowest = minf(lowest, part.y - part.w)
		front = minf(front, part.z - part.w)
		back = maxf(back, part.z + part.w)
	return Vector2(-(front + back) / 2.0, -lowest)


## A point in a joint's own space, relative to the hips but in the character's directions, with `radius` as w.
func ball_part(joint: Node3D, offset: Vector3, radius: float) -> Vector4:
	var point: Vector3 = to_local(joint.to_global(offset)) - hips.position
	return Vector4(point.x, point.y, point.z, radius)


## 0 standing still, 1 at full running speed.
func run_amount() -> float:
	return clampf(Vector2(player.velocity.x, player.velocity.z).length() / player.speed, 0.0, 1.0)


## Swings the leg forward by `swing` and folds the knee back by `fold`, in degrees.
func pose_leg(leg: Node3D, swing: float, fold: float, blend: float) -> void:
	turn_joint(leg, Vector3(swing, 0.0, 0.0), blend)
	turn_joint(leg.get_node("Knee"), Vector3(-fold, 0.0, 0.0), blend)
	# Cancel most of the leg's tilt, so the sole stays roughly level.
	turn_joint(leg.get_node("Knee/Foot"), Vector3((fold - swing) * 0.6, 0.0, 0.0), blend)


## Swings the arm forward by `swing`, out to the side by `spread`, and folds the elbow, in degrees.
func pose_arm(arm: Node3D, swing: float, spread: float, fold: float, blend: float) -> void:
	turn_joint(arm, Vector3(swing, 0.0, spread if arm == right_arm else -spread), blend)
	turn_joint(arm.get_node("Elbow"), Vector3(fold, 0.0, 0.0), blend)


func turn_joint(joint: Node3D, degrees: Vector3, blend: float) -> void:
	joint.rotation_degrees = joint.rotation_degrees.lerp(degrees, blend)


## How far below the hip the ankle is, in meters.
func leg_reach(leg: Node3D) -> float:
	var knee: Node3D = leg.get_node("Knee")
	return THIGH_LENGTH * cos(leg.rotation.x) + SHIN_LENGTH * cos(leg.rotation.x + knee.rotation.x)


## Hides the body but keeps its shadow, for when the camera is inside it.
func show_only_shadow(only_shadow: bool) -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if only_shadow
			else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		)


func _on_player_jumped(chain: int) -> void:
	flip_left = flip_time if chain == 3 else 0.0


func _on_player_landed(fall_speed: float) -> void:
	var drop: float = fall_speed * fall_speed / (2.0 * player.gravity)
	if drop >= roll_min_drop and run_amount() >= 0.5:
		roll_left = roll_time


func _on_player_respawned() -> void:
	roll_left = 0.0
	flip_left = 0.0
	land_left = 0.0
