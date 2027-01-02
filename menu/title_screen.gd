extends MenuScene
## The first screen. Dac plays with his companion until a level is chosen.

@export_range(4.0, 15.0) var play_seconds: float = 5.2
@export_range(0.1, 0.8) var hop_height: float = 0.38
@export_range(0.0, 1.5) var salamander_motion: float = 1.0
@export_range(0.0, 12.0) var drift_degrees: float = 6.0
@export_range(8.0, 60.0) var drift_seconds: float = 20.0

enum Idle { TOSS, PALMS, PERCH }

var remaining: Array[int] = []

@onready var play := CompanionPlay.new()
@onready var camera: Camera3D = $Camera
@onready var resting_view: Transform3D = camera.transform
@onready var resting_fov: float = camera.fov
@onready var smile: Texture2D = character.resting_face
@onready var new_game_button: Button = $Menu/Buttons/Row/NewGame


func _ready() -> void:
	super()
	character.rotation.y = atan2(-player.facing.x, -player.facing.z)
	play.hop_height = hop_height
	play.friend = character.find_child("Salamander", true, false)
	play.perch = play.friend.get_node("RightPerch").transform
	character.arms.get_skeleton().add_child(play)
	var rig: Skeleton3D = play.friend.find_child("Skeleton3D", true, false)
	var pose := SalamanderPose.new()
	pose.play = play
	pose.strength = salamander_motion
	rig.add_child(pose)
	pose.fit(rig, rig.get_child(0))
	next_idle()
	$Menu/Buttons/FerrySteps.pressed.connect(get_tree().change_scene_to_file.bind("res://levels/ferry_steps.tscn"))
	for i: int in levels.size():
		var button: Button = get_node("Menu/Buttons/Level%d" % (i + 1))
		button.pressed.connect(get_tree().change_scene_to_file.bind(levels[i]))
	new_game_button.pressed.connect(_on_new_game_pressed)
	new_game_button.focus_exited.connect(new_game_button.set_text.bind("New game"))
	$Menu/Buttons/Row/Quit.pressed.connect(get_tree().quit)
	$Menu/Buttons/Row/Quit.visible = not (OS.has_feature("web") or OS.has_feature("ios"))
	show_progress()


func next_idle() -> void:
	if remaining.is_empty():
		remaining.assign(Idle.values())
		remaining.shuffle()
		# Only the first draw of a fresh shuffle can repeat the previous ending.
		if remaining.back() == play.idle:
			remaining.push_front(remaining.pop_back())
	play.idle = remaining.pop_back()


func _physics_process(delta: float) -> void:
	super(delta)
	var phase := fmod(time / play_seconds, 1.0)
	if phase < play.phase:
		next_idle()
	play.phase = phase
	if play.idle == Idle.TOSS and phase >= 0.425 and phase < 0.535:
		character.resting_face = preload("res://menu/face_laugh.png")
	elif play.idle == Idle.PERCH and phase >= 0.58 and phase < 0.69:
		character.resting_face = preload("res://menu/face_laugh.png")
	elif phase >= 0.29 and phase < 0.79:
		character.resting_face = preload("res://player/face_jump.png")
	else:
		character.resting_face = smile


func _process(_delta: float) -> void:
	# Orbit Dac, keeping him in the same spot while the wharf moves behind him.
	var angle := deg_to_rad(drift_degrees) * sin(TAU * time / drift_seconds)
	var pivot := player.position
	camera.transform = resting_view.translated(-pivot).rotated(Vector3.UP, angle).translated(pivot)
	# Leave headroom for the leap onto Dac's hair.
	var widen := 0.0
	if play.idle == Idle.PERCH:
		widen = smoothstep(0.0, 0.23, play.phase) - smoothstep(0.8, 1.0, play.phase)
	camera.fov = resting_fov + 3.0 * widen
	camera.v_offset = 0.08 * widen


## Labels each level the player has reached with how much of it is collected.
func show_progress() -> void:
	for i: int in levels.size():
		var button: Button = get_node("Menu/Buttons/Level%d" % (i + 1))
		var level: String = levels[i].get_file().get_basename()
		var reached: bool = Progress.has_reached(level)
		button.visible = reached or i == 0
		if reached:
			button.text = "Level %d    %d / %d" % [i + 1, Progress.get_collected(level).size(), Progress.get_total(level)]
		else:
			button.text = "Level %d" % (i + 1)
	new_game_button.visible = Progress.has_reached("ferry_steps") or Progress.has_reached(levels[0].get_file().get_basename())
	$Menu/Buttons/FerrySteps.grab_focus()


func _on_new_game_pressed() -> void:
	# Erasing can't be undone, so ask for a second press.
	if new_game_button.text == "New game":
		new_game_button.text = "Erase all?"
	else:
		Progress.erase()
		show_progress()


## Release the shoulder grip and pose the companion in his own upright frame.
class SalamanderPose extends SkeletonModifier3D:
	var play: CompanionPlay
	var strength: float
	var standing: Array[Transform3D] = []
	var face := ShaderMaterial.new()

	func fit(rig: Skeleton3D, model: MeshInstance3D) -> void:
		# The imported rest pose hugs Dac. The skin's bind pose stands on four feet.
		standing.resize(rig.get_bone_count())
		for i: int in model.skin.get_bind_count():
			var bone := rig.find_bone(model.skin.get_bind_name(i))
			standing[bone] = model.skin.get_bind_pose(i).affine_inverse()
		for i: int in range(standing.size() - 1, 0, -1):
			standing[i] = standing[rig.get_bone_parent(i)].affine_inverse() * standing[i]

		# Keep the unposed face coordinates across UV seams and head turns.
		var arrays := model.mesh.surface_get_arrays(0)
		var colors := PackedColorArray()
		for point: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			colors.append(Color(point.x + 0.5, point.y + 0.5, point.z))
		arrays[Mesh.ARRAY_COLOR] = colors
		face.shader = preload("res://menu/salamander_face.gdshader")
		face.set_shader_parameter("skin", model.get_active_material(0).albedo_texture)
		model.mesh = ArrayMesh.new()
		model.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		model.material_override = face

	func _process_modification_with_delta(_delta: float) -> void:
		var rig := get_skeleton()
		for i: int in standing.size():
			rig.set_bone_pose(i, rig.get_bone_pose(i).interpolate_with(standing[i], play.free_weight))
		face.set_shader_parameter("blink", play.blink)
		face.set_shader_parameter("laugh", play.laughing)
		face.set_shader_parameter("surprise", smoothstep(0.18, 0.94, play.airborne))
		var beat := TAU * play.phase
		var spring := play.airborne - play.crouch
		var breath := sin(3.0 * beat)
		bend("chest", Vector3(-0.12 * spring - 0.05 * breath, 0, 0))
		bend("neck1", Vector3(0.26 * play.airborne + play.nod, play.peek, 0.12 * breath))
		bend("head", Vector3(0.11 * sin(5.0 * beat) + play.nod, 0, -0.35 * play.peek))
		for side: String in [".L", ".R"]:
			var spread := play.airborne if side == ".L" else -play.airborne
			bend("frontUpr" + side, Vector3(-1.14 * play.airborne - 0.58 * play.crouch, 0, 0.46 * spread))
			bend("rearUpr" + side, Vector3(play.airborne + 0.58 * play.crouch, 0, 0.35 * spread))
		# The wave reaches the curled tip last.
		var wave := 4.0 * beat
		for bone: String in ["hips", "tail1", "tail3", "tail4"]:
			bend(bone, Vector3(0.23 * sin(wave) - 0.22 * spring, 0.2 * cos(wave), 0))
			wave -= 0.85

	func bend(bone: String, angles: Vector3) -> void:
		var rig := get_skeleton()
		var index := rig.find_bone(bone)
		rig.set_bone_pose_rotation(index, Quaternion.from_euler(angles * strength) * rig.get_bone_pose_rotation(index))


## Every game starts and ends on the shoulder, layered over the normal idle.
class CompanionPlay extends SkeletonModifier3D:
	var idle: int = -1
	var phase: float
	var hop_height: float
	var friend: Node3D
	var perch: Transform3D
	var free_weight: float
	var blink: float
	var laughing: float
	var yaw: float
	var flip: float
	var airborne: float
	var crouch: float
	var nod: float
	var peek: float

	func _process_modification_with_delta(_delta: float) -> void:
		var reach := smoothstep(0.09, 0.21, phase) - smoothstep(0.85, 0.96, phase)
		var travel := clampf((phase - 0.21) / 0.08, 0, 1) - clampf((phase - 0.77) / 0.08, 0, 1)
		var arc := 4.0 * travel * (1.0 - travel)
		var pitch := 0.48 * arc * cos(PI * travel) * signf(phase - 0.5)
		free_weight = smoothstep(0.0, 1.0, travel)
		var landing := dip(0.29)
		airborne = arc
		crouch = dip(0.18) + landing + dip(0.74) + dip(0.85)
		nod = 0.0
		peek = 0.0
		flip = 0.0
		var skeleton := get_skeleton()
		var head := skeleton.find_bone("Head")
		var look := skeleton.get_bone_global_pose(head)
		var spine := skeleton.get_bone_global_pose(skeleton.find_bone("Spine"))
		var chest := Vector3(0.24, -0.08, 0.07)
		var target: Vector3
		if idle == Idle.PERCH:
			# Peek over the fringe and sway with Dac as he tries to look up.
			var sway := sin((phase - 0.29) * TAU * 2.5) * free_weight
			peek = 0.46 * sway
			laughing = smoothstep(0.48, 0.55, phase) - smoothstep(0.67, 0.73, phase)
			nod = laughing * (0.25 + 0.09 * sin(phase * TAU * 12.0))
			blink = blink_at(0.39) + blink_at(0.64)
			var glance := Vector3(0.28 + 0.12 * arc - 0.12 * landing, 0.3 * sway, -0.19 * sway)
			look.origin.y -= 0.04 * landing
			look.basis = look.basis.slerp(Basis.from_euler(glance), reach)
			skeleton.set_bone_global_pose(head, look)
			target = look * Vector3(0.04, 0.43, -0.12)
			yaw = -PI + 0.38 * sway
		elif idle == Idle.PALMS:
			# Cross in front of the chest, then spring back to the first hand.
			var cross := clampf((phase - 0.38) / 0.08, 0, 1) - clampf((phase - 0.60) / 0.08, 0, 1)
			var leap := 4.0 * cross * (1.0 - cross)
			airborne += leap
			crouch += dip(0.35) + dip(0.46) + dip(0.57) + dip(0.68)
			peek = 0.42 * (dip(0.34) - dip(0.56))
			blink = blink_at(0.47)
			laughing = smoothstep(0.46, 0.5, phase) - smoothstep(0.56, 0.6, phase)
			var right := Vector3(0.55, 0.64 - 0.065 * (landing + dip(0.68)), -0.44)
			var left := Vector3(-0.55, 0.67 - 0.065 * dip(0.46), -0.44)
			right.y += 0.045 * dip(0.36)
			left.y += 0.045 * dip(0.58)
			raise_hand("HandR", right, reach)
			raise_hand("HandL", left, reach)
			# Start tracking before takeoff and settle just after touchdown.
			var gaze := smoothstep(0.345, 0.475, phase) - smoothstep(0.565, 0.695, phase)
			var glance := Vector3(-0.51 + 0.48 * arc + 0.24 * leap, lerpf(-0.76, 0.76, gaze), 0.1 - 0.2 * gaze)
			look.origin.y += 0.07 * leap * leap
			look.basis = look.basis.slerp(Basis.from_euler(glance), reach)
			skeleton.set_bone_global_pose(head, look)
			# Hop to turn around rather than sliding planted feet across the palm.
			var turn := smoothstep(0.48, 0.57, phase) - smoothstep(0.69, 0.77, phase)
			var bounce := 4.0 * turn * (1.0 - turn)
			airborne += 0.45 * bounce
			pitch += 0.52 * leap * cos(PI * cross) * signf(phase - 0.5)
			target = right.lerp(left, cross) + Vector3(lerpf(-0.10, 0.10, cross), 0.19, -0.08)
			target.y += hop_height * (0.38 * leap + 0.2 * bounce)
			yaw = -1.78 - turn * 2.73
		else:
			target = toss_and_catch(look, head, reach, arc)

		# The companion's fitted perch is relative to the moving spine, not the wrist.
		target = (spine * chest).lerp(target, travel) + Vector3.UP * arc * hop_height
		if idle == Idle.PERCH:
			# Clear the ear on both sides of the jump.
			target.x += 0.24 * arc
		# Cancel the fitted shoulder tilt while away. Pitch along each jump arc.
		var upright := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch + flip)
		var released := spine.basis.inverse() * upright * perch.basis.orthonormalized().inverse()
		friend.basis = Basis.IDENTITY.slerp(released, free_weight)
		var pivot := chest.lerp(perch * Vector3(0, -0.25, 0.15), free_weight)
		target.y -= 0.035 * crouch * free_weight
		friend.position = spine.affine_inverse() * target - friend.basis * pivot

	func blink_at(start: float) -> float:
		return smoothstep(start, start + 0.012, phase) - smoothstep(start + 0.022, start + 0.04, phase)

	# Absorb the weight quickly, then take a little longer to recover.
	func dip(start: float) -> float:
		return smoothstep(start, start + 0.018, phase) - smoothstep(start + 0.018, start + 0.062, phase)

	func raise_hand(bone: String, wrist: Vector3, reach: float) -> void:
		var skeleton := get_skeleton()
		var hand := skeleton.find_bone(bone)
		var roll := 1.95 if bone == "HandR" else -1.95
		var raised := Transform3D(Basis.from_euler(Vector3(-1.9, 0, roll)), wrist)
		skeleton.set_bone_global_pose(hand, skeleton.get_bone_global_pose(hand).interpolate_with(raised, reach))

	func toss_and_catch(look: Transform3D, head: int, reach: float, arc: float) -> Vector3:
		# Bring them nose to nose. Dac rocks back with two little laughs.
		var nuzzle := smoothstep(0.33, 0.42, phase) - smoothstep(0.43, 0.51, phase)
		var laugh := smoothstep(0.42, 0.46, phase) - smoothstep(0.51, 0.56, phase)
		var chuckle := laugh * sin((phase - 0.42) * TAU * 13.0)
		# Dip before the toss and soften the catch with the same hand.
		var windup := smoothstep(0.54, 0.59, phase) - smoothstep(0.59, 0.625, phase)
		var toss := clampf((phase - 0.62) / 0.09, 0, 1)
		var flight := 4.0 * toss * (1.0 - toss)
		airborne += flight
		crouch += windup + dip(0.71)
		nod = -0.14 * free_weight + 0.1 * nuzzle - 0.12 * chuckle
		blink = blink_at(0.4) + blink_at(0.71)
		laughing = laugh * 0.88 + 0.12 * chuckle
		# Follow the idle pose so the two noses meet even as Dac shifts his weight.
		var wrist := Vector3(0.54, 1.15, -0.35).lerp(look.origin + Vector3(0.40, -0.465, -0.25), nuzzle)
		wrist.y += 0.025 * chuckle - 0.12 * windup - 0.08 * dip(0.71) - 0.05 * dip(0.29)
		raise_hand("HandR", wrist, reach)

		var pitch := -0.09 + arc * 0.3 + flight * 0.48 + laugh * 0.28 + chuckle * 0.09 - windup * 0.18
		var glance := Vector3(pitch, -0.75 + laugh * 0.44, -0.1 - 0.16 * nuzzle + 0.12 * chuckle)
		look.basis = look.basis.slerp(Basis.from_euler(glance), reach)
		look.origin += Vector3(0.05, 0, -0.04) * nuzzle + Vector3.UP * 0.025 * chuckle
		get_skeleton().set_bone_global_pose(head, look)
		yaw = -2.12 + 0.98 * nuzzle - 0.55 * laugh
		flip = -TAU * lerpf(toss, smoothstep(0.0, 1.0, toss), 0.5)
		var palm := Vector3(-0.07, 0.19, -0.08).lerp(Vector3(0, 0.15, -0.1), nuzzle)
		return wrist + palm + Vector3.UP * flight * hop_height
