class_name Character
extends Node3D
## The player's visible body. It picks an animation from what the player is doing and never affects movement.

signal splash(at: Vector3, entering: bool)

## How far the player runs during one loop of the run, which is two steps, in meters. Lower means quicker feet.
@export var stride_length: float = 3.2
## The same for the walk, in meters.
@export var walk_stride_length: float = 1.6
## Breaststroke cycles per second at normal and fast swim speeds.
@export var stroke_rate: float = 1.0
@export var fast_stroke_rate: float = 1.35
@export var swim_turn_degrees: float = 540.0
@export var swim_lag: float = 0.18
## Forward lean at full speed, in degrees from upright.
@export_range(0.0, 90.0) var swim_lean: float = 69.0
## Below this share of full speed he walks instead of running, from 0 to 1.
@export var walk_below: float = 0.5
## How far one full cycle of sidesteps carries him while locked on, in meters. Lower means quicker feet.
@export var shuffle_stride: float = 1.5
## How far each foot swings from its place in a sidestep, in meters.
@export var shuffle_reach: float = 0.24
## How high each foot lifts in a sidestep, in meters.
@export var shuffle_lift: float = 0.2
## How far he leans into a sidestep, in degrees.
@export var shuffle_lean: float = 9.0
## How long turning toward a new direction takes to catch up, in seconds.
@export var turn_lag: float = 0.04
## Limit the first frame of a sharp reversal so the body turns instead of snapping.
@export var turn_degrees_per_second: float = 1350.0
## How long leaning along the tether takes to catch up, in seconds. Higher looks softer.
@export var pose_lag: float = 0.04
## How long one animation takes to blend into the next, in seconds.
@export var blend_time: float = 0.085
## Seconds to grab the folded glider, lift it and spread the sail. Braking starts immediately.
@export_range(0.1, 0.8, 0.01) var glide_open_time: float = 0.56
## How strongly the wings snap out and flex past level as the sail catches air.
@export_range(0.0, 1.0, 0.05) var glide_snap: float = 1.0
## Seconds to fold the sail, tuck it into the strap and let go.
@export_range(0.1, 0.8, 0.01) var glide_stow_time: float = 0.42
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
## Seconds for the punch sparks to spread and fade, excluding hit stop.
@export_range(0.08, 0.4, 0.01) var impact_time: float = 0.18

# The height he turns around in a somersault or roll, in meters above the feet.
const TUCK_PIVOT: Vector3 = Vector3(0.0, 0.95, 0.0)
# Clips that fill the whole body, one at a time.
const BODY_CLIPS: Array[StringName] = [&"Idle", &"Walk", &"Run", &"JumpRise", &"Fall", &"Glide", &"Tuck", &"Land"]
const LOOPING_CLIPS: Array[StringName] = [&"Idle", &"Walk", &"Run", &"Fall", &"Glide", &"Tuck"]

var clip: StringName = &""
# Sidestepping or backing away while locked on. `shuffle_phase` counts cycles of the feet.
var shuffling: bool = false
var shuffle_weight: float = 0.0
var shuffle_phase: float = 0.0
# The way he moves compared to the way he faces. Only differs from forward while locked on.
var travel: Vector3 = Vector3.FORWARD
var flip_left: float = 0.0
var glide_draw: float = 0.0
var snap_weight: float = 0.0
var bounce: float = 0.0
var land_left: float = 0.0
var roll_left: float = 0.0
var was_on_floor: bool = true
# Set by the results screen when a level is complete.
var celebrating: bool = false
var cheer_time: float = 0.0
var stroke := 0.0
var swim_effort := 0.0
var swim_weight := 0.0
var was_swimming := false
var dive_pitch := 0.0
var below_surface := false
var wade_distance := 0.0
# Sits in the palm of the right hand. The energy tether starts here.
var right_hand: Node3D
var arms: ArmPoser
var face: StandardMaterial3D
var resting_face: Texture2D
var fists: MeshInstance3D
var hands: Array[MeshInstance3D]

@onready var player: Player = get_parent()
@onready var model: Node3D = $Model
@onready var crescent: MeshInstance3D = $KickTrail
@onready var sail: Node3D = $Sail
@onready var canopy: MeshInstance3D = $Sail/DayFerry
@onready var streaks: MultiMeshInstance3D = $Sail/WindStreaks
@onready var animations: AnimationPlayer = $Model/AnimationPlayer
@onready var tree: AnimationTree = AnimationTree.new()


func _ready() -> void:
	player.jumped.connect(_on_player_jumped)
	player.landed.connect(_on_player_landed)
	player.respawned.connect(_on_player_respawned)
	player.punch_connected.connect(_on_punch_connected)

	# Each strip starts in sail space. The shader gives it a path by instance ID.
	for i: int in streaks.multimesh.instance_count:
		streaks.multimesh.set_instance_transform(i, Transform3D.IDENTITY)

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
	right_hand.position = ArmPoser.PALM_OFFSET
	hand.add_child(right_hand)
	# RightPerch in the companion rig already contains the fitted Spine-local pose.
	var perch := BoneAttachment3D.new()
	skeleton.add_child(perch)
	perch.bone_name = "Spine"
	var companion: AnimationPlayer = $Salamander/AnimationPlayer
	$Salamander.reparent(perch, false)
	companion.get_animation(&"HoldOn").loop_mode = Animation.LOOP_LINEAR
	companion.play(&"HoldOn")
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
	arms.player = player
	skeleton.add_child(arms)
	# The hand is closed at the windup and opens on release.
	arms.learn_fist(animations.get_animation(&"Throw"), 0.10)
	skeleton.add_child(TrailingBone.new(self, "Hair", 0.18, Vector3.FORWARD, hair_looseness))
	# The short crest springs back first. The long swept lock follows a beat later.
	skeleton.add_child(TrailingBone.new(self, "Crest", 0.20, Vector3.ZERO, hair_looseness * 0.65))
	skeleton.add_child(TrailingBone.new(self, "SweepL", 0.31, Vector3.ZERO, hair_looseness * 1.15))
	skeleton.add_child(TrailingBone.new(self, "SweepR", 0.24, Vector3.ZERO, hair_looseness * 0.85))
	skeleton.add_child(TrailingBone.new(self, "Fringe", 0.25, Vector3.ZERO, hair_looseness * 0.8))


## Body clips cross-fade into each other and play at `speed`.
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

	graph.connect_node(&"output", 0, &"speed")

	tree.tree_root = graph
	# Pose in step with the player, so the tether finds the hand where this tick put it.
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	add_child(tree)
	tree.anim_player = tree.get_path_to(animations)
	tree.active = true


func _physics_process(delta: float) -> void:
	var blend: float = 1.0 - exp(-delta / pose_lag)
	var facing_angle: float = atan2(-player.facing.x, -player.facing.z)
	var turn_step := deg_to_rad(swim_turn_degrees if player.swimming else turn_degrees_per_second) * delta
	var yaw := angle_difference(rotation.y, facing_angle) * (1.0 - exp(-delta / turn_lag))
	rotation.y += clampf(yaw, -turn_step, turn_step)
	var swinging: bool = player.energy_ball.state == EnergyBall.State.HOOKED
	var throwing: bool = player.attack == Player.Attack.THROW or player.charge > 0.2
	var melee: bool = player.attack in Player.MELEE
	if throwing or melee or player.swimming:
		flip_left = 0.0
		roll_left = 0.0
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
	arms.release(delta)
	var ground: Vector3 = Vector3(player.velocity.x, 0.0, player.velocity.z)
	travel = Vector3.FORWARD
	if player.locking and ground.length() > 0.3:
		travel = ground.normalized().rotated(Vector3.UP, -facing_angle)
	shuffling = false
	var depth := 1.0 if player.swimming else player.wading
	swim_weight = move_toward(swim_weight, depth, delta / swim_lag)
	var vertical := player.velocity.y / player.dive_speed if player.swimming else 0.0
	dive_pitch = lerpf(dive_pitch, vertical, 1.0 - exp(-delta * 1.6 / swim_lag))
	if player.swimming and (not was_swimming or (below_surface and player.submerged < 0.2)):
		splash.emit(global_position, true)
	below_surface = player.submerged >= 0.2
	was_swimming = player.swimming
	if depth > 0.0:
		var pace := Vector2(player.velocity.x, player.velocity.z).length()
		var effort := smoothstep(0.0, player.swim_speed, maxf(pace, -vertical * player.swim_speed))
		swim_effort = lerpf(swim_effort, effort, 1.0 - exp(-delta / swim_lag))
		var previous := stroke
		var boost := smoothstep(player.swim_speed, player.fast_swim_speed, pace)
		var cadence := lerpf(stroke_rate, fast_stroke_rate, boost)
		stroke = fmod(stroke + lerpf(0.38, cadence, swim_effort) * delta, 1.0)
		if player.swimming:
			wade_distance = 0.0
			if player.visible and not below_surface and pace > 1.0 and previous < 0.29 and stroke >= 0.29:
				splash.emit(to_global(Vector3(0, 0, -0.55)), false)
		else:
			wade_distance += pace * delta
			if wade_distance >= stride_length * 0.5:
				wade_distance -= stride_length * 0.5
				splash.emit(global_position, false)
	if player.swimming:
		play(&"Idle")
	elif player.attack == Player.Attack.UPPERCUT:
		play(&"JumpRise")
	elif melee:
		play(&"Idle")
	elif roll_left > 0.0 or flipping:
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
		if shuffling:
			shuffle_phase = fposmod(shuffle_phase + ground.length() * delta / shuffle_stride, 1.0)
	elif player.gliding and flip_left <= 0.0:
		play(&"Glide")
	else:
		play(&"JumpRise" if player.velocity.y > 0.0 else &"Fall")
	shuffle_weight = move_toward(shuffle_weight, 1.0 if shuffling else 0.0, delta / 0.1)
	if player.swimming or melee or swinging or flipping or roll_left > 0.0 or celebrating:
		# These actions need both hands immediately.
		glide_draw = 0.0
		sail.hide()
	elif clip == &"Glide" or glide_draw > 0.0:
		pose_glider(delta, throwing)
	tree.set(&"parameters/speed/scale", speed)
	var running: bool = melee or (clip == &"Run" and swim_weight < 0.15 and not throwing and glide_draw <= 0.0)
	if fists.visible != running:
		fists.visible = running
		for hand in hands:
			hand.visible = not running

	# The throw takes priority even in midair. Squint only on impact, not through recovery.
	var expression: Texture2D = resting_face
	if throwing or melee:
		expression = preload("res://player/face_throw.png")
	elif bounce < -0.18:
		expression = preload("res://player/face_land.png")
	elif clip == &"JumpRise" and not swinging:
		expression = preload("res://player/face_jump.png")
	if face.albedo_texture != expression:
		face.albedo_texture = expression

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
	var tip: Vector3 = Vector3.UP.cross(travel)
	var turn := Basis(tip, TAU * turned + deg_to_rad(shuffle_lean) * shuffle_weight)
	# Keep the soles anchored. The first pulse reverses briefly as he settles.
	var stretch: float = squash * bounce * cos((1.0 - absf(bounce)) * PI)
	var t: float = player.phase
	crescent.visible = player.attack == Player.Attack.KICK and t > 0.16 and t < 0.94
	if crescent.visible:
		crescent.rotation.y = player.kick_angle()
		crescent.set_instance_shader_parameter(&"phase", t)
	if player.attack == Player.Attack.KICK:
		turn = Basis(Vector3.UP, player.kick_angle()) * Basis(Vector3.BACK, 0.39 * sin(PI * t))
		lift = 0.22 * sin(PI * t)
	elif player.attack == Player.Attack.UPPERCUT:
		# Coil down, then unwind once around the raised fist.
		turn = Basis(Vector3.UP, TAU * smoothstep(0.05, 0.75, t))
		stretch += 0.2 * sin(PI * minf(t / 0.6, 1.0))
	elif swim_weight > 0.0 and not throwing and not melee:
		var lean := swim_effort * smoothstep(0.34, 1.0, swim_weight)
		# Breathe on the pull, then lower the chest into the glide.
		var breath := smoothstep(0.04, 0.39, stroke) * (1.0 - smoothstep(0.39, 0.72, stroke))
		var pitch := (-deg_to_rad(swim_lean) - 0.10 + 0.31 * breath + 0.65 * dive_pitch) * lean
		turn = Basis(Vector3.RIGHT, pitch)
		lift = (0.16 + 0.105 * breath) * lean + 0.035 * sin(TAU * stroke) * swim_weight
	elif player.attack == Player.Attack.PUNCH:
		var drive: float = smoothstep(0.16, 0.34, t) * (1.0 - smoothstep(0.56, 1.0, t))
		var coil: float = sin(PI * minf(t / 0.3, 1.0))
		turn = Basis(Vector3.UP, 0.45 * drive - 0.58 * coil) * Basis(Vector3.RIGHT, 0.18 * coil - 0.34 * drive)
		stretch += 0.08 * drive - 0.17 * coil
	elif player.attack == Player.Attack.THROW and glide_draw <= 0.0:
		var twist: float = (smoothstep(0.02, 0.68, t) - 0.5) * (1.0 - smoothstep(1.0, 1.7, t))
		if not player.chaining and t < 0.22:
			twist *= smoothstep(0.0, 0.22, t)
		turn = Basis(Vector3.UP, twist * (-0.94 if player.backhand else 0.94))
		lift = -0.11 * sin(PI * minf(t, 1.0))
	bounce = move_toward(bounce, 0.0, delta * 4.0)
	model.transform = Transform3D(turn, TUCK_PIVOT - turn * TUCK_PIVOT + Vector3.UP * lift)
	model.scale = Vector3(1.0 - stretch * 0.5, 1.0 + stretch, 1.0 - stretch * 0.5)


## Follow one path in either direction, even if the player changes their mind mid-draw.
func pose_glider(delta: float, throwing: bool) -> void:
	if clip == &"Glide":
		glide_draw = minf(1.0, glide_draw + delta / glide_open_time)
	else:
		glide_draw = maxf(0.0, glide_draw - delta / glide_stow_time)
	# Blend out the opening accent on a reversal. Stowing from full span stays gentle.
	if glide_draw >= 1.0:
		snap_weight = 0.0
	else:
		snap_weight = move_toward(snap_weight, glide_snap if clip == &"Glide" else 0.0, delta / 0.08)
	var grab: float = smoothstep(0.0, 0.33, glide_draw)
	var bundle: float = smoothstep(0.26, 0.42, glide_draw)
	var pull_back: float = smoothstep(0.36, 0.56, glide_draw)
	var overhead: float = smoothstep(0.72, 1.0, glide_draw)
	var settle: float = smoothstep(0.83, 1.0, glide_draw)
	# Lift the folded sail first. The grips spread just ahead of the tips, which
	# sweep below level and spring back as the frame takes Dac's weight.
	var lift: float = lerpf(smoothstep(0.41, 0.81, glide_draw), smoothstep(0.41, 0.68, glide_draw), snap_weight)
	var spread: float = lerpf(smoothstep(0.59, 0.94, glide_draw), smoothstep(0.71, 0.87, glide_draw), snap_weight)
	var unfold: float = lerpf(smoothstep(0.65, 0.93, glide_draw), smoothstep(0.75, 0.87, glide_draw), snap_weight)
	var catch: float = snap_weight * smoothstep(0.77, 0.87, glide_draw) * (1.0 - smoothstep(0.87, 1.0, glide_draw))
	sail.visible = bundle > 0.0
	if glide_draw <= 0.0:
		return
	# Unpack away from the grasping palm so the handle doesn't slide through it.
	var strap_x: float = 0.04 + 0.49 * 0.25 * (1.0 - bundle)
	sail.position = Vector3(strap_x, 1.04, 0.22).lerp(Vector3(0.0, 1.92, 0.22), lift)
	sail.position.z += 0.36 * pull_back - 0.58 * overhead
	sail.position.y += 0.10 * catch - 0.12 * settle
	sail.rotation.x = 0.85 * (1.0 - lift)
	sail.scale = Vector3(0.25, 0.14, 0.16).lerp(Vector3.ONE, spread) * maxf(bundle, 0.01)
	sail.scale.x *= 1.0 + 0.12 * catch
	canopy.set_instance_shader_parameter(&"fold", 1.0 - unfold - 0.23 * catch)
	# Keep the streams off the fabric until the wings settle into their flight shape.
	streaks.visible = glide_draw > 0.9
	streaks.set_instance_shader_parameter(&"airflow", smoothstep(0.9, 1.0, glide_draw))

	# Let the throwing hand stay free. The other hand can draw the sail alone.
	if not throwing:
		arms.point("R", Vector3(1.0, 0.8, 0.0), Vector3(0.4, 1.0, 0.0))
		arms.hold("R", sail.transform * Vector3(0.49, 0.08, 0.0), grab)
	arms.point("L", Vector3(-1.0, 0.8, 0.0), Vector3(-0.4, 1.0, 0.0))
	var catch_up: float = grab if throwing else smoothstep(0.29, 0.61, glide_draw)
	arms.hold("L", sail.transform * Vector3(-0.49, 0.08, 0.0), catch_up)


## Picks standing, walking or running, and returns how fast to play it so the feet keep up with the floor.
func move_on_ground() -> float:
	var run: float = run_amount()
	# Keep the stride through the brief zero-speed point of a running pivot.
	if clip == &"Run" and run < walk_below and -basis.z.dot(player.facing) < 0.95:
		run = walk_below
	if run < 0.05:
		if land_left <= 0.0:
			play(&"Idle")
		return 1.0
	# There is no sidestep clip, so the feet are placed by `ArmPoser`. Forward still uses the run.
	if player.locking and travel.z > -0.75:
		shuffling = true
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
	if player.water_jump:
		splash.emit(global_position, true)
	bounce = 1.0
	flip_left = flip_delay + flip_time if chain == 3 and flip_time > 0.0 else 0.0
	play(&"JumpRise", true)


func _on_player_landed(fall_speed: float) -> void:
	bounce = -clampf(fall_speed / 10.0, 0.0, 1.0)
	var drop: float = fall_speed * fall_speed / (2.0 * player.fall_gravity)
	if drop >= roll_min_drop and run_amount() >= 0.5:
		roll_left = roll_time


func _on_punch_connected(contact: Vector3) -> void:
	# A lunge can catch more than one enemy. Leave each burst at its own contact point.
	var flash := MeshInstance3D.new()
	flash.mesh = preload("res://player/punch_flash.tres")
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flash.top_level = true
	add_child(flash)
	flash.global_position = contact
	var tween: Tween = flash.create_tween()
	tween.tween_method(func(age: float) -> void: flash.set_instance_shader_parameter(&"age", age), 0.0, 1.0, impact_time)
	tween.tween_callback(flash.queue_free)


func _on_player_respawned() -> void:
	glide_draw = 0.0
	sail.hide()
	bounce = 0.0
	roll_left = 0.0
	flip_left = 0.0
	land_left = 0.0
