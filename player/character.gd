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
var was_on_floor: bool = true

@onready var player: Player = get_parent()
@onready var hips: Node3D = $Hips
@onready var torso: Node3D = $Hips/Torso
@onready var head: Node3D = $Hips/Torso/Head
@onready var left_arm: Node3D = $Hips/Torso/LeftArm
@onready var right_arm: Node3D = $Hips/Torso/RightArm
@onready var left_leg: Node3D = $Hips/LeftLeg
@onready var right_leg: Node3D = $Hips/RightLeg
@onready var right_hand: Node3D = $Hips/Torso/RightArm/Elbow/Hand


func _ready() -> void:
	player.jumped.connect(_on_player_jumped)
	player.respawned.connect(_on_player_respawned)


func _physics_process(delta: float) -> void:
	var blend: float = 1.0 - exp(-delta / pose_lag)
	var facing_angle: float = atan2(-player.facing.x, -player.facing.z)
	rotation.y = lerp_angle(rotation.y, facing_angle, 1.0 - exp(-delta / turn_lag))
	# The thrown fist is his right hand, so the arm has none until it comes back.
	var fist_away: bool = player.fist.state != Fist.State.HELD
	right_hand.visible = not fist_away

	var on_floor: bool = player.is_on_floor()
	if on_floor:
		flip_left = 0.0
		if not was_on_floor:
			land_left = land_time
	was_on_floor = on_floor
	flip_left = maxf(flip_left - delta, 0.0)
	land_left = maxf(land_left - delta, 0.0)

	if flip_left > 0.0:
		pose_tuck(blend)
	elif on_floor:
		pose_ground(delta, blend)
	else:
		pose_air(blend)
	if fist_away:
		pose_arm(right_arm, 95.0, 5.0, 0.0, blend)
		turn_joint(torso, Vector3(torso.rotation_degrees.x, 25.0, 0.0), blend)

	# Forward somersault. It ends on a full turn, which looks the same as no turn.
	hips.rotation.x = -TAU * (1.0 - flip_left / flip_time) if flip_left > 0.0 else 0.0
	# Keep the lower foot on the ground, so bending the knees lowers the body instead of lifting the feet.
	var height: float = HIP_HEIGHT
	var stretch: float = 0.0
	if on_floor:
		height = ANKLE_HEIGHT + maxf(leg_reach(left_leg), leg_reach(right_leg))
		# Running, he hops from foot to foot: low as each foot passes under him, high while his legs are split.
		var run: float = run_amount()
		var hop: float = HIP_HEIGHT - 0.08 + run_bounce * absf(sin(stride))
		height = maxf(height, lerpf(height, hop, run))
		stretch = run_squash * (absf(sin(stride)) * 2.0 - 1.0) * run
	hips.position.y = lerpf(hips.position.y, height, blend)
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


func pose_tuck(blend: float) -> void:
	for leg: Node3D in [left_leg, right_leg]:
		pose_leg(leg, 115.0, 125.0, blend)
	for arm: Node3D in [left_arm, right_arm]:
		pose_arm(arm, 50.0, 8.0, 50.0, blend)
	turn_joint(torso, Vector3(-40.0, 0.0, 0.0), blend)
	turn_joint(head, Vector3(-30.0, 0.0, 0.0), blend)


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


func _on_player_respawned() -> void:
	flip_left = 0.0
	land_left = 0.0
