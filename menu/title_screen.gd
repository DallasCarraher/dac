extends MenuScene
## The first screen. Dac plays with his companion until a level is chosen.

@export_range(4.0, 15.0) var play_seconds: float = 5.2
@export_range(0.1, 0.8) var hop_height: float = 0.38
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
	character.arms.get_skeleton().add_child(play)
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


## Every game starts and ends on the shoulder, layered over the normal idle.
class CompanionPlay extends SkeletonModifier3D:
	var idle: int = -1
	var phase: float
	var hop_height: float
	var friend: Node3D

	func _process_modification_with_delta(_delta: float) -> void:
		var reach := smoothstep(0.09, 0.21, phase) - smoothstep(0.85, 0.96, phase)
		var travel := clampf((phase - 0.21) / 0.08, 0, 1) - clampf((phase - 0.77) / 0.08, 0, 1)
		var arc := 4.0 * travel * (1.0 - travel)
		var turn_weight := smoothstep(0.0, 1.0, travel)
		var landing := dip(0.29)
		var skeleton := get_skeleton()
		var head := skeleton.find_bone("Head")
		var look := skeleton.get_bone_global_pose(head)
		var spine := skeleton.get_bone_global_pose(skeleton.find_bone("Spine"))
		var chest := Vector3(0.24, -0.08, 0.07)
		var target: Vector3
		if idle == Idle.PERCH:
			# Peek over the fringe and sway with Dac as he tries to look up.
			var sway := sin((phase - 0.29) * TAU * 2.5) * turn_weight
			var glance := Vector3(0.28 + 0.12 * arc - 0.12 * landing, 0.3 * sway, -0.19 * sway)
			look.origin.y -= 0.04 * landing
			look.basis = look.basis.slerp(Basis.from_euler(glance), reach)
			skeleton.set_bone_global_pose(head, look)
			target = look * Vector3(0.04, 0.43, -0.12)
			friend.rotation = Vector3(-0.3, 0.48 + sway * 0.45, 0.6 - sway * 0.18) * turn_weight
		elif idle == Idle.PALMS:
			# Cross in front of the chest, then spring back to the first hand.
			var cross := clampf((phase - 0.38) / 0.08, 0, 1) - clampf((phase - 0.60) / 0.08, 0, 1)
			var leap := 4.0 * cross * (1.0 - cross)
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
			target = right.lerp(left, cross) + Vector3(0, 0.15 + leap * hop_height * 0.38, -0.1)
			var turn := smoothstep(0.48, 0.57, phase) - smoothstep(0.69, 0.77, phase)
			friend.rotation = Vector3(0, 2.15 - turn * 3.1, 0.68) * turn_weight
		else:
			target = toss_and_catch(look, head, reach, turn_weight, arc)

		# The companion's fitted perch is relative to the moving spine, not the wrist.
		target = (spine * chest).lerp(target, travel) + Vector3.UP * arc * hop_height
		if idle == Idle.PERCH:
			# Clear the ear on both sides of the jump.
			target.x += 0.24 * arc
		friend.position = spine.affine_inverse() * target - friend.basis * chest

	# Absorb the weight quickly, then take a little longer to recover.
	func dip(start: float) -> float:
		return smoothstep(start, start + 0.018, phase) - smoothstep(start + 0.018, start + 0.062, phase)

	func raise_hand(bone: String, wrist: Vector3, reach: float) -> void:
		var skeleton := get_skeleton()
		var hand := skeleton.find_bone(bone)
		var roll := 1.95 if bone == "HandR" else -1.95
		var raised := Transform3D(Basis.from_euler(Vector3(-1.9, 0, roll)), wrist)
		skeleton.set_bone_global_pose(hand, skeleton.get_bone_global_pose(hand).interpolate_with(raised, reach))

	func toss_and_catch(look: Transform3D, head: int, reach: float, travel: float, arc: float) -> Vector3:
		# Bring them nose to nose. Dac rocks back with two little laughs.
		var nuzzle := smoothstep(0.33, 0.42, phase) - smoothstep(0.43, 0.51, phase)
		var laugh := smoothstep(0.42, 0.46, phase) - smoothstep(0.51, 0.56, phase)
		var chuckle := laugh * sin((phase - 0.42) * TAU * 13.0)
		# Dip before the toss and soften the catch with the same hand.
		var windup := smoothstep(0.54, 0.59, phase) - smoothstep(0.59, 0.625, phase)
		var toss := clampf((phase - 0.62) / 0.09, 0, 1)
		var flight := 4.0 * toss * (1.0 - toss)
		# Follow the idle pose so the two noses meet even as Dac shifts his weight.
		var wrist := Vector3(0.54, 1.15, -0.35).lerp(look.origin + Vector3(0.40, -0.465, -0.25), nuzzle)
		wrist.y += 0.025 * chuckle - 0.12 * windup - 0.08 * dip(0.71) - 0.05 * dip(0.29)
		raise_hand("HandR", wrist, reach)

		var pitch := -0.09 + arc * 0.3 + flight * 0.48 + laugh * 0.28 + chuckle * 0.09 - windup * 0.18
		var glance := Vector3(pitch, -0.75 + laugh * 0.44, -0.1 - 0.16 * nuzzle + 0.12 * chuckle)
		look.basis = look.basis.slerp(Basis.from_euler(glance), reach)
		look.origin += Vector3(0.05, 0, -0.04) * nuzzle + Vector3.UP * 0.025 * chuckle
		get_skeleton().set_bone_global_pose(head, look)
		friend.rotation = Vector3(0, 2.15, 0.68 - nuzzle * 0.27 + windup * 0.22) * travel
		friend.rotate_object_local(Vector3.FORWARD, TAU * lerpf(toss, smoothstep(0.0, 1.0, toss), 0.3))
		return wrist + Vector3(0, 0.15 + flight * hop_height, -0.1)
