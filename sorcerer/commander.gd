class_name Commander
extends Sorcerer
## The sorcerer himself. Adds a talking face, footwork and five attacks to the sorcerer's clips.
## Each attack is a clip plus the moment in it when the magic leaves his stone hand.

## How far his head can turn to follow the player, in degrees.
@export_range(0.0, 90.0) var look_angle: float = 50.0
## How quickly his head turns. Higher is snappier.
@export var look_speed: float = 5.0

@export_group("Footwork")
## Running speed in meters per second. The player runs at 6.
@export var run_speed: float = 8.5
## How far a dodge carries him, in meters.
@export var dodge_distance: float = 5.0
## How long a dodge takes, in seconds.
@export var dodge_time: float = 0.4
## He stays this close to where the fight began, in meters.
@export var arena_radius: float = 14.5

@export_group("Attacks")
## How much faster than recorded his attack clips play. The fight raises it in every stage.
@export var attack_speed: float = 1.5
## How long he stands still after an attack, in seconds. This is when he can be hit.
@export var recover_time: float = 0.9
@export var disc: PackedScene
## Discs fired in one blast, spread out like a fan.
@export var blast_discs: int = 3
## Degrees between two discs of a blast.
@export var blast_angle: float = 20.0
@export var disc_speed: float = 13.0
@export var ring: PackedScene
@export var ring_speed: float = 9.0
@export var wave: PackedScene
@export var wave_speed: float = 12.0
@export var glob: PackedScene
## How many globs fall. The first one is aimed right at the player.
@export var globs: int = 6
## How far from the player the other globs can land, in meters.
@export var bombard_spread: float = 4.0
## Seconds between two globs.
@export var bombard_gap: float = 0.15
## Seconds for a glob to fall.
@export var glob_time: float = 1.1

@export_group("Rush")
## Speed of his rush at the player, in meters per second.
@export var rush_speed: float = 17.0
## How long he draws back before it, in seconds. This is the player's warning.
@export var rush_warning: float = 0.6
## He stops aiming this long before he takes off, in seconds, so a sidestep at the last moment works.
@export var rush_commit: float = 0.16
## The rush carries him this far past where the player stood, in meters.
@export var rush_overshoot: float = 4.0
## How close the rush must come to hurt, in meters.
@export var rush_reach: float = 1.35

# When the magic is released, in seconds into each clip at normal speed. Slow windups start partway in.
const BLAST_AT: float = 0.95
const SLAM_FROM: float = 0.5
const SLAM_AT: float = 1.87
const SLASHES_AT: Array[float] = [1.13, 2.0]
const BOMBARD_FROM: float = 1.5
const BOMBARD_AT: float = 3.55
const SKY: float = 11.0
# The speed at which the Run clip's feet don't slide, in meters per second.
const RUN_PACE: float = 9.71
# How long a dodge clip is meant to take while it covers ground, in seconds.
const DODGE_CLIP_TIME: float = 0.75
# How far the head bone leans forward: meters down per meter ahead.
const HEAD_LEAN: float = 0.31

# 1 when he watches the player, 0 when the animation alone moves his head.
var look_weight: float = 1.0
var attacking: bool = false
# True right after an attack, while he catches his breath.
var recovering: bool = false
# Counts up with every attack and interruption, so an attack that was broken off knows that it has to stop.
var current_attack: int = 0
# True while he moves too fast to touch.
var dashing: bool = false
# Which way he circles the player: 1 or -1.
var circling: float = 1.0
# The middle of the arena. Set when the fight begins.
var middle: Vector3
var gaze: LookAtModifier3D
var gaze_target: Node3D = Node3D.new()

@onready var face: CommanderFace = $Face
@onready var arm: Lightning = $ArmLightning
@onready var calm_strands: int = arm.strands
@onready var streak: CPUParticles3D = $Streak
@onready var solid: AnimatableBody3D = $Solid
@onready var player: Player = get_tree().get_first_node_in_group("player")


func _ready() -> void:
	super()
	# Turns the head after the animation has posed it, so he keeps an eye on the player in every clip.
	gaze = LookAtModifier3D.new()
	arm.rig.add_child(gaze)
	gaze.bone_name = "Head"
	gaze.forward_axis = SkeletonModifier3D.BONE_AXIS_PLUS_Z
	gaze.primary_rotation_axis = Vector3.AXIS_Y
	gaze.use_angle_limitation = true
	gaze.primary_limit_angle = deg_to_rad(look_angle * 2.0)
	gaze.secondary_limit_angle = deg_to_rad(look_angle * 2.0)
	add_child(gaze_target)
	middle = global_position
	gaze.target_node = gaze.get_path_to(gaze_target)


func _process(delta: float) -> void:
	# The head bone leans forward, so it has to aim below the player's eyes for the face to meet them.
	var distance: float = global_position.distance_to(player.global_position)
	gaze_target.global_position = player.global_position + Vector3.UP * (1.5 - HEAD_LEAN * distance)
	# His attacks throw the whole body around, so the head follows those.
	var goal: float = 0.0 if attacking else look_weight
	gaze.influence = lerpf(gaze.influence, goal, 1.0 - exp(-look_speed * delta))


## Turns toward a spot on the floor.
func turn_to(spot: Vector3, seconds: float = 0.4) -> void:
	var to: Vector3 = spot - global_position
	var angle: float = rotation.y + wrapf(atan2(-to.x, -to.z) - rotation.y, -PI, PI)
	var tween: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(self, "rotation:y", angle, seconds)
	await tween.finished


## Runs around the player for this long, easing toward this distance from him in meters.
func circle(distance: float, seconds: float) -> void:
	var this_attack: int = current_attack
	animations.play(&"Run", 0.15, run_speed / RUN_PACE)
	while seconds > 0.0:
		await get_tree().physics_frame
		if this_attack != current_attack:
			return
		var delta: float = get_physics_process_delta_time()
		seconds -= delta
		var away: Vector3 = (global_position - player.global_position).slide(Vector3.UP)
		var out: Vector3 = away.normalized()
		var way: Vector3 = (out.cross(Vector3.UP) * circling + out * clampf((distance - away.length()) / 2.0, -1.5, 1.5)).normalized()
		var moved: Vector3 = move(way * run_speed * delta)
		if moved.length() < run_speed * delta * 0.5:
			# The edge of the arena is in the way.
			circling = -circling
		rotation.y = lerp_angle(rotation.y, atan2(-way.x, -way.z), 1.0 - exp(-12.0 * delta))


## Moves him, but never out of the arena. Returns how far he really got.
func move(step: Vector3) -> Vector3:
	var before: Vector3 = global_position
	global_position = middle + (before + step - middle).limit_length(arena_radius)
	return global_position - before


func aim() -> void:
	await turn_to(player.global_position, 0.16)


## Leaps in this direction, too fast to be hit.
func dodge(way: Vector3) -> void:
	break_off()
	var this_attack: int = current_attack
	var to_player: Vector3 = (player.global_position - global_position).slide(Vector3.UP).normalized()
	rotation.y = atan2(-to_player.x, -to_player.z)
	animations.play(&"DodgeRight" if way.dot(global_basis.x) > 0.0 else &"DodgeLeft", 0.08, DODGE_CLIP_TIME / dodge_time)
	set_dashing(true)
	var age: float = 0.0
	while age < dodge_time:
		await get_tree().physics_frame
		if this_attack != current_attack:
			return
		var before: float = age
		age = minf(age + get_physics_process_delta_time(), dodge_time)
		# Fast at first, and slower as he lands.
		move(way * dodge_distance * (ease(age / dodge_time, 0.5) - ease(before / dodge_time, 0.5)))
	set_dashing(false)


func set_dashing(on: bool) -> void:
	dashing = on
	streak.emitting = on


func _physics_process(_delta: float) -> void:
	# He passes through the player while he dashes, and only gets solid again once they are clear of each other.
	var apart: float = (player.global_position - global_position).slide(Vector3.UP).length()
	if dashing:
		solid.collision_layer = 0
	elif apart > 1.5:
		solid.collision_layer = 2


func face_player() -> void:
	var to: Vector3 = player.global_position - global_position
	rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-9.0 * get_physics_process_delta_time()))


## Plays a gesture once and then stands still again.
func gesture(clip: StringName) -> void:
	play(clip)
	animations.queue(&"Idle")


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false, true).timeout


## Waits for a moment in an attack. Returns false if the attack was broken off meanwhile.
func reach(seconds: float) -> bool:
	var this_attack: int = current_attack
	await wait(seconds)
	return this_attack == current_attack


func hand() -> Vector3:
	return arm.rig.global_transform * arm.rig.get_bone_global_pose(arm.rig.find_bone("LeftHand")).origin


## Fires a fan of discs. Sidestep or jump them.
func blast() -> void:
	await aim()
	start_attack(&"Cast")
	if not await reach(BLAST_AT / attack_speed):
		return
	var to: Vector3 = (player.global_position + Vector3.UP * 0.9 - hand()).normalized()
	for i: int in blast_discs:
		var shot: EnergyDisc = disc.instantiate()
		shot.direction = to.rotated(Vector3.UP, deg_to_rad((i - (blast_discs - 1) / 2.0) * blast_angle))
		shot.speed = disc_speed
		add_sibling(shot)
		shot.global_position = hand()
	await end_attack()


## Punches the floor and sends out a ring. Jump it.
func slam() -> void:
	await aim()
	start_attack(&"Slam", SLAM_FROM)
	if not await reach((SLAM_AT - SLAM_FROM) / attack_speed):
		return
	var spread: SlamRing = ring.instantiate()
	spread.max_radius = 16.0
	spread.speed = ring_speed
	add_sibling(spread)
	spread.global_position = Vector3(hand().x, global_position.y, hand().z)
	player.camera_arm.shake()
	await end_attack()


## Swings twice, and each swing sends a low crescent along the floor. Jump both or step around them.
func slash() -> void:
	await aim()
	start_attack(&"Slash")
	var before: float = 0.0
	for moment: float in SLASHES_AT:
		if not await reach((moment - before) / attack_speed):
			return
		before = moment
		var low: NumaWave = wave.instantiate()
		low.direction = (player.global_position - global_position).slide(Vector3.UP).normalized()
		low.speed = wave_speed
		low.position = position + low.direction * 1.2 + Vector3.UP * 0.25
		add_sibling(low)
	await end_attack()


## Raises his fist and pulls globs out of the sky. Keep moving, out of the markers.
func bombard() -> void:
	await aim()
	start_attack(&"Bombard", BOMBARD_FROM)
	if not await reach((BOMBARD_AT - BOMBARD_FROM) / attack_speed):
		return
	var floor_height: float = global_position.y
	for i: int in globs:
		var spot: Vector3 = player.global_position
		if i > 0:
			spot += Vector3.FORWARD.rotated(Vector3.UP, TAU * i * 0.382) * randf_range(0.45, 1.0) * bombard_spread
		var drop: Glob = glob.instantiate()
		drop.target = Vector3(spot.x, floor_height, spot.z)
		drop.flight_time = glob_time
		# They come straight down, already falling fast.
		drop.gravity_pull = 2.0
		add_sibling(drop)
		drop.launch_from(drop.target + Vector3.UP * SKY)
		if not await reach(bombard_gap):
			return
	await end_attack()


## Draws his fist back, then races through the spot where the player stands. Sidestep it.
func rush() -> void:
	await aim()
	start_attack(&"Slam")
	var this_attack: int = current_attack
	arm.strands = calm_strands * 6
	var way: Vector3 = (player.global_position - global_position).slide(Vector3.UP)
	var left: float = rush_warning
	while left > 0.0:
		await get_tree().physics_frame
		if this_attack != current_attack:
			return
		left -= get_physics_process_delta_time()
		if left > rush_commit:
			face_player()
			way = (player.global_position - global_position).slide(Vector3.UP)
	left = way.length() + rush_overshoot
	way = way.normalized()
	rotation.y = atan2(-way.x, -way.z)
	animations.play(&"Run", 0.1, rush_speed / RUN_PACE)
	set_dashing(true)
	while left > 0.0:
		await get_tree().physics_frame
		if this_attack != current_attack:
			return
		var step: float = rush_speed * get_physics_process_delta_time()
		left -= step
		if move(way * step).length() < step * 0.5:
			left = 0.0
		if (player.global_position - global_position).slide(Vector3.UP).length() < rush_reach:
			player.take_hit()
	set_dashing(false)
	animations.play(&"Battle", 0.2)
	turn_to(player.global_position, 0.3)
	await end_attack()


func start_attack(clip: StringName, from: float = 0.0) -> void:
	current_attack += 1
	attacking = true
	face.expression = &"Furious"
	# The arm crackles harder, which warns the player that something is coming.
	arm.strands = calm_strands * 3
	animations.play(clip, 0.12, attack_speed)
	animations.seek(from)
	# The globs can keep falling after the clip has ended.
	animations.queue(&"Battle")


## Catches his breath.
func end_attack() -> void:
	arm.strands = calm_strands
	face.expression = &"Weary"
	recovering = true
	if await reach(recover_time):
		recovering = false
		attacking = false
		face.expression = &"Stern"


## Stops whatever he is doing. Magic that already left his hand keeps going.
func break_off() -> void:
	current_attack += 1
	attacking = false
	recovering = false
	set_dashing(false)
	arm.strands = calm_strands
