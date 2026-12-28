class_name Character
extends Node3D
## The player's visible body. It picks an animation from what the player is doing and never affects movement.

## How far the player runs during one loop of the run, which is two steps, in meters. Lower means quicker feet.
@export var stride_length: float = 3.2
## The same for the walk, in meters.
@export var walk_stride_length: float = 1.6
## Below this share of full speed he walks instead of running, from 0 to 1.
@export var walk_below: float = 0.5
## How long turning toward a new direction takes to catch up, in seconds.
@export var turn_lag: float = 0.06
## How long leaning along the tether takes to catch up, in seconds. Higher looks softer.
@export var pose_lag: float = 0.04
## How long one animation takes to blend into the next, in seconds.
@export var blend_time: float = 0.12
## How long to hold the spread jump pose before the third jump's somersault, in seconds.
@export_range(0.0, 0.4) var flip_delay: float = 0.22
## How long the somersault on the third chained jump lasts, in seconds. 0 turns it off.
@export var flip_time: float = 0.38
## Stretch on takeoff and squash on impact, without changing the collision shape.
@export_range(0.0, 0.3) var squash: float = 0.2
## Landing at a run from at least this high ends in a forward roll, in meters.
@export var roll_min_drop: float = 3.2
## How long the landing roll lasts, in seconds. 0 turns it off.
@export var roll_time: float = 0.38
## How far the curled-up body sinks so it rolls along the floor, in meters.
@export var roll_sink: float = 0.31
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
## Maximum swing in degrees, scaled by hair looseness. 0 leaves only the animation.
@export var trail_angle: float = 80.0
## Seconds to soften abrupt changes in swing at footfalls and landings.
@export_range(0.0, 0.2, 0.005) var trail_smoothing: float = 0.05
## How far hair swings compared to cloth, from just above 0 to 1. Lower is stiffer.
@export var hair_looseness: float = 0.3
## Wind blowing through his hair and clothes, in meters per second.
@export var wind: Vector3 = Vector3.ZERO

# From the wrist to the middle of the hand, in meters.
const PALM_DISTANCE: float = 0.1
# The height he turns around in a somersault or roll, in meters above the feet.
const TUCK_PIVOT: Vector3 = Vector3(0.0, 0.95, 0.0)
# Clips that fill the whole body, one at a time.
const BODY_CLIPS: Array[StringName] = [&"Idle", &"Walk", &"Run", &"JumpRise", &"Fall", &"Glide", &"Tuck", &"Land"]
const LOOPING_CLIPS: Array[StringName] = [&"Idle", &"Walk", &"Run", &"Fall", &"Glide", &"Tuck"]
# The throw only moves the bones above these, so he can throw while running or in the air.
const LOWER_BODY: Array[String] = ["Root", "Hips", "Thigh", "Shin", "Foot", "Toe", "Flap"]

var clip: StringName = &""
var flip_left: float = 0.0
var bounce: float = 0.0
var land_left: float = 0.0
var roll_left: float = 0.0
var was_on_floor: bool = true
var was_throwing: bool = false
# Set by the results screen when a level is complete.
var celebrating: bool = false
var cheer_time: float = 0.0
# Sits in the palm of the right hand. The energy tether starts here.
var right_hand: Node3D
var arms: ArmPoser
var face: StandardMaterial3D
var resting_face: Texture2D
var fists: MeshInstance3D
var hands: Array[MeshInstance3D]

@onready var player: Player = get_parent()
@onready var model: Node3D = $Model
@onready var sail: Node3D = $Sail
@onready var animations: AnimationPlayer = $Model/AnimationPlayer
@onready var tree: AnimationTree = AnimationTree.new()


func _ready() -> void:
	player.jumped.connect(_on_player_jumped)
	player.landed.connect(_on_player_landed)
	player.respawned.connect(_on_player_respawned)

	var skeleton: Skeleton3D = model.find_child("Skeleton3D")
	fists = skeleton.get_node("Fists")
	fists.hide()
	hands = [skeleton.get_node("HandMeshR"), skeleton.get_node("HandMeshL")]
	var head: MeshInstance3D = skeleton.get_node("HeadMesh")
	face = head.get_active_material(0).duplicate()
	resting_face = face.albedo_texture
	head.material_override = face
	var hand := BoneAttachment3D.new()
	skeleton.add_child(hand)
	hand.bone_name = "HandR"
	right_hand = Node3D.new()
	right_hand.position = Vector3.UP * PALM_DISTANCE
	hand.add_child(right_hand)
	add_modifiers(skeleton)

	for looping: StringName in LOOPING_CLIPS:
		animations.get_animation(looping).loop_mode = Animation.LOOP_LINEAR
	build_tree()
	play(&"Idle")


## These change the pose after the animation.
func add_modifiers(skeleton: Skeleton3D) -> void:
	# Pose in step with the player, like the animation tree.
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_PHYSICS
	arms = ArmPoser.new()
	skeleton.add_child(arms)
	# The hand is closed at the windup and opens on release.
	arms.learn_fist(animations.get_animation(&"Throw"), 0.10)
	skeleton.add_child(TrailingBone.new(self, "Hair", 0.18, Vector3.FORWARD, hair_looseness))
	# The short crest springs back first. The long swept lock follows a beat later.
	skeleton.add_child(TrailingBone.new(self, "Crest", 0.20, Vector3.ZERO, hair_looseness * 0.65))
	skeleton.add_child(TrailingBone.new(self, "SweepL", 0.31, Vector3.ZERO, hair_looseness * 1.15))
	skeleton.add_child(TrailingBone.new(self, "SweepR", 0.24, Vector3.ZERO, hair_looseness * 0.85))
	skeleton.add_child(TrailingBone.new(self, "Fringe", 0.25, Vector3.ZERO, hair_looseness * 0.8))


## Body clips cross-fade into each other and play at `speed`. The throw is layered on top of the upper body.
func build_tree() -> void:
	var graph := AnimationNodeBlendTree.new()
	var body := AnimationNodeTransition.new()
	body.xfade_time = blend_time
	graph.add_node(&"body", body)
	for i: int in BODY_CLIPS.size():
		var node := AnimationNodeAnimation.new()
		node.animation = BODY_CLIPS[i]
		graph.add_node(BODY_CLIPS[i], node)
		body.add_input(BODY_CLIPS[i])
		graph.connect_node(&"body", i, BODY_CLIPS[i])
	graph.add_node(&"speed", AnimationNodeTimeScale.new())
	graph.connect_node(&"speed", 0, &"body")

	var throw := AnimationNodeOneShot.new()
	throw.fadein_time = 0.05
	throw.fadeout_time = 0.15
	throw.filter_enabled = true
	var throw_clip: Animation = animations.get_animation(&"Throw")
	for track: int in throw_clip.get_track_count():
		var path: NodePath = throw_clip.track_get_path(track)
		var bone: String = path.get_subname(0)
		if not LOWER_BODY.any(func(part: String) -> bool: return bone.begins_with(part)):
			throw.set_filter_path(path, true)
	var throw_node := AnimationNodeAnimation.new()
	throw_node.animation = &"Throw"
	graph.add_node(&"throw_clip", throw_node)
	graph.add_node(&"throw", throw)
	graph.connect_node(&"throw", 0, &"speed")
	graph.connect_node(&"throw", 1, &"throw_clip")
	graph.connect_node(&"output", 0, &"throw")

	tree.tree_root = graph
	# Pose in step with the player, so the tether finds the hand where this tick put it.
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	add_child(tree)
	tree.anim_player = tree.get_path_to(animations)
	tree.active = true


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
		if not was_on_floor and roll_left <= 0.0 and run_amount() < walk_below:
			# At a run he keeps running. The landing clip ends standing still.
			land_left = animations.get_animation(&"Land").length
			play(&"Land", true)
	else:
		land_left = 0.0
	was_on_floor = on_floor
	flip_left = maxf(flip_left - delta, 0.0)
	land_left = maxf(land_left - delta, 0.0)
	roll_left = maxf(roll_left - delta, 0.0)

	var speed: float = 1.0
	var lift: float = 0.0
	var flipping: bool = flip_left > 0.0 and flip_left <= flip_time
	arms.release()
	if roll_left > 0.0 or flipping:
		# A jump during the roll starts right away, and he finishes turning in the air.
		play(&"Tuck")
	elif swinging:
		play(&"JumpRise")
		# Hang from the right arm and let the left one drag behind.
		var reach: Vector3 = to_local(player.energy_ball.global_position) - Vector3(0.16, 1.33, 0.0)
		arms.point("R", reach, reach)
		arms.point("L", Vector3(-0.8, -0.6, 0.3), Vector3(-0.5, -0.8, -0.1))
	elif on_floor and celebrating:
		lift = cheer(delta)
	elif on_floor:
		speed = move_on_ground()
	elif player.gliding and flip_left <= 0.0:
		play(&"Glide")
		# Hold the two low edges of the sail, clear of the hair.
		if not throwing:
			arms.point("R", Vector3(1.0, 0.8, 0.0), Vector3(0.4, 1.0, 0.0))
		arms.point("L", Vector3(-1.0, 0.8, 0.0), Vector3(-0.4, 1.0, 0.0))
	else:
		play(&"JumpRise" if player.velocity.y > 0.0 else &"Fall")
	tree.set(&"parameters/speed/scale", speed)
	if throwing and not was_throwing and roll_left <= 0.0:
		tree.set(&"parameters/throw/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	was_throwing = throwing

	# Keep articulated hands for the entire throw, including the release while running.
	var casting: bool = tree.get(&"parameters/throw/active") or tree.get(&"parameters/throw/request") == AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE
	var running: bool = clip == &"Run" and not casting
	if fists.visible != running:
		fists.visible = running
		for hand in hands:
			hand.visible = not running

	# The throw takes priority even in midair. Squint only on impact, not through recovery.
	var expression: Texture2D = resting_face
	if casting:
		expression = preload("res://player/face_throw.png")
	elif bounce < -0.18:
		expression = preload("res://player/face_land.png")
	elif clip == &"JumpRise" and not swinging:
		expression = preload("res://player/face_jump.png")
	if face.albedo_texture != expression:
		face.albedo_texture = expression

	# A somersault finishes before the sail opens, so the sail never turns upside down.
	var open: float = 1.0 if player.gliding and flip_left <= 0.0 and roll_left <= 0.0 else 0.0
	sail.scale = Vector3.ONE * maxf(lerpf(sail.scale.x, open, blend), 0.01)
	sail.visible = sail.scale.x > 0.05

	# Forward somersault or roll. Both end on a full turn, which looks the same as no turn.
	var turned: float = 0.0
	if roll_left > 0.0:
		turned = 1.0 - roll_left / roll_time
		# Sink while curled up and rise again at the end, so he rolls on the floor instead of spinning above it.
		lift = -roll_sink * sin(PI * turned) if on_floor else 0.0
	elif flipping:
		turned = 1.0 - flip_left / flip_time
	# Gather into the tuck, turn fastest in the middle, then open up to land.
	turned = smoothstep(0.0, 1.0, turned)
	var turn := Basis(Vector3.RIGHT, -TAU * turned)
	# Keep the soles anchored. The first pulse reverses briefly as he settles.
	var stretch: float = squash * bounce * cos((1.0 - absf(bounce)) * PI)
	bounce = move_toward(bounce, 0.0, delta * 4.0)
	model.transform = Transform3D(turn, TUCK_PIVOT - turn * TUCK_PIVOT + Vector3.UP * lift)
	model.scale = Vector3(1.0 - stretch * 0.5, 1.0 + stretch, 1.0 - stretch * 0.5)


## Picks standing, walking or running, and returns how fast to play it so the feet keep up with the floor.
func move_on_ground() -> float:
	var run: float = run_amount()
	if run < 0.05:
		if land_left <= 0.0:
			play(&"Idle")
		return 1.0
	var walking: bool = run < walk_below
	play(&"Walk" if walking else &"Run")
	var loop: float = animations.get_animation(clip).length
	# Tie the legs to distance covered instead of time, so the feet don't slide at any speed.
	return run * player.speed * loop / (walk_stride_length if walking else stride_length)


## Two hops with both fists thrown up, then the right one held high, over and over. Returns how high he is off the floor.
func cheer(delta: float) -> float:
	cheer_time = fposmod(cheer_time + delta, cheer_hop_time * 2.0 + cheer_hold_time)
	if cheer_time >= cheer_hop_time * 2.0:
		play(&"Idle")
		var pump: float = 0.2 * sin((cheer_time - cheer_hop_time * 2.0) * 9.0)
		arms.point("R", Vector3(0.85, 1.0, -0.1), Vector3(0.5 + pump, 1.0, -0.15))
		return 0.0
	var hop: float = fposmod(cheer_time, cheer_hop_time) / cheer_hop_time
	if hop < 0.3:
		# Crouching first makes the hop look like effort instead of floating.
		play(&"Land")
		return 0.0
	var air: float = (hop - 0.3) / 0.7
	play(&"JumpRise")
	arms.point("R", Vector3(0.6, 1.0, 0.0), Vector3(0.3, 1.0, 0.0))
	arms.point("L", Vector3(-0.6, 1.0, 0.0), Vector3(-0.3, 1.0, 0.0))
	return cheer_height * 4.0 * air * (1.0 - air)


## Cross-fades the body to `next`. `restart` plays it from the start even if it is already playing.
func play(next: StringName, restart: bool = false) -> void:
	if next == clip and not restart:
		return
	clip = next
	tree.set(&"parameters/body/transition_request", next)


## 0 standing still, 1 at full running speed.
func run_amount() -> float:
	return clampf(Vector2(player.velocity.x, player.velocity.z).length() / player.speed, 0.0, 1.0)


## Hides the body but keeps its shadow, for when the camera is inside it.
func show_only_shadow(only_shadow: bool) -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if only_shadow
			else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		)


func _on_player_jumped(chain: int) -> void:
	bounce = 1.0
	flip_left = flip_delay + flip_time if chain == 3 and flip_time > 0.0 else 0.0
	play(&"JumpRise", true)


func _on_player_landed(fall_speed: float) -> void:
	bounce = -clampf(fall_speed / 10.0, 0.0, 1.0)
	var drop: float = fall_speed * fall_speed / (2.0 * player.gravity)
	if drop >= roll_min_drop and run_amount() >= 0.5:
		roll_left = roll_time


func _on_player_respawned() -> void:
	bounce = 0.0
	roll_left = 0.0
	flip_left = 0.0
	land_left = 0.0
