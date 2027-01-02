extends MenuScene
## The first screen: a wave uncovers the logo, the camera flies around Ferry Steps, then swoops down to Dac and the main menu.

enum State { INTRO, TITLE, MENU, MOVING }
enum Idle { TOSS, PALMS, PERCH }

const Islander := preload("res://levels/islander.gd")
## The flight is a closed loop: camera position, then the point it looks at.
const FLIGHT: Array[Array] = [
	[Vector3(292, 21, -74), Vector3(190, 16, 0)],
	[Vector3(248, 17, -30), Vector3(196, 7, 4)],
	[Vector3(240, 22, 42), Vector3(165, 24, 20)],
	[Vector3(212, 52, 100), Vector3(108, 49, 62)],
	[Vector3(150, 62, 138), Vector3(80, 51, 84)],
	[Vector3(186, 84, 190), Vector3(66, 54, 52)],
	[Vector3(288, 112, 196), Vector3(24, 56, 6)],
	[Vector3(370, 84, 130), Vector3(40, 46, 0)],
	[Vector3(366, 34, -30), Vector3(110, 36, 0)],
]
## The swoop bends through here on its way to Dac, over open water beside the wharf.
const SWOOP_GATE := Vector3(226, 7.5, -3.2)
## Early morning in DayCycle's phases, when the sun lights Dac's face.
const MENU_PHASE: float = 0.945
## Levels of the wave that hide it below the screen and cover the whole screen.
const TIDE_OUT: float = -0.3
const TIDE_IN: float = 1.5

## Where a new game starts.
@export_file("*.tscn") var first_level: String = "res://levels/ferry_steps.tscn"
## Seconds for one lap around the island.
@export var flight_seconds: float = 64.0
## Seconds for one whole day.
@export var day_seconds: float = 64.0
@export var flight_fov: float = 55.0
## Seconds the camera takes to swoop from the flight down to Dac.
@export var swoop_seconds: float = 3.0
## Where the camera stands at the main menu.
@export var menu_position: Vector3 = Vector3(202.75, 1.45, -2.85)
@export var menu_pitch: float = -8.0
@export var menu_fov: float = 44.0
@export_range(4.0, 15.0) var play_seconds: float = 5.2
@export_range(0.1, 0.8) var hop_height: float = 0.38
@export_range(0.0, 1.5) var salamander_motion: float = 1.0

var state: State = State.INTRO
var flight_time: float = 0.0
## 0 follows the flight, 1 stands at the main menu.
var settle: float = 0.0
## Whether the player last used a gamepad, for the prompt.
var pad: bool = false
var motion: Tween
var remaining: Array[int] = []

@onready var play := CompanionPlay.new()
@onready var smile: Texture2D = character.resting_face
@onready var camera: Camera3D = $Camera
@onready var day: Node = $DayCycle
@onready var logo: Node2D = $Words/Logo
@onready var prompt: Label = $Words/Prompt
@onready var pages: Control = $Words/Pages
@onready var wheel: Node2D = $Words/Wheel
@onready var tide: ColorRect = $Screen/Tide


func _ready() -> void:
	super()
	character.rotation.y = atan2(-player.facing.x, -player.facing.z)
	play_with_salamander()
	day.setup(self)
	for node: Node in find_children("*", "Node3D", true, false):
		# From the air, landmarks must not pop in, and the islanders keep busy near the camera.
		if node is GeometryInstance3D:
			node.visibility_range_end = 0.0
		elif node is Islander:
			node.player = camera
	pad = not Input.get_connected_joypads().is_empty()
	pages.moved.connect(wheel.turn_to)
	pages.back_to_title.connect(leave_menu)
	pages.chosen.connect(start_game)
	get_viewport().size_changed.connect(lay_out)
	lay_out()
	open_with_tide()


func play_with_salamander() -> void:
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


func next_idle() -> void:
	if remaining.is_empty():
		remaining.assign(Idle.values())
		remaining.shuffle()
		# Only the first draw of a fresh shuffle can repeat the previous ending.
		if remaining.back() == play.idle:
			remaining.push_front(remaining.pop_back())
	play.idle = remaining.pop_back()


func lay_out() -> void:
	var size: Vector2 = get_viewport().get_visible_rect().size
	tide.material.set_shader_parameter("aspect", size.x / size.y)
	prompt.position = Vector2(size.x / 2 - prompt.size.x / 2, size.y * 0.80)
	wheel.position = Vector2(minf(size.x * 0.32, 410), size.y / 2)
	pages.position = wheel.position + Vector2(0, 8)
	logo.position = logo_home()


func logo_home() -> Vector2:
	var size: Vector2 = get_viewport().get_visible_rect().size
	return Vector2(size.x / 2, size.y * 0.37)


## A wave fills the screen, drains away, and leaves the letters bobbing.
func open_with_tide() -> void:
	day.phase = 0.02
	set_tide(TIDE_IN)
	for i: int in 3:
		logo.letters[i].position = logo.homes[i] + Vector2(0, 640)
		logo.letters[i].rotation = [0.5, -0.45, 0.6][i]
	logo.subtitle.scale = Vector2.ZERO
	motion = create_tween()
	motion.tween_interval(0.35)
	for i: int in 3:
		motion.parallel().tween_property(logo.letters[i], "position", logo.homes[i], 1.15).set_delay(0.3 + i * 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		motion.parallel().tween_property(logo.letters[i], "rotation", logo.TILTS[i], 1.9).set_delay(0.3 + i * 0.16).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	motion.parallel().tween_method(set_tide, TIDE_IN, TIDE_OUT, 1.7).set_delay(1.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	motion.parallel().tween_property(logo.subtitle, "scale", Vector2.ONE, 0.5).set_delay(2.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	motion.tween_callback(arrive)


func set_tide(level: float) -> void:
	tide.material.set_shader_parameter("level", level)


## The opening is over, or was skipped.
func arrive() -> void:
	motion.kill()
	state = State.TITLE
	logo.reset()
	logo.position = logo_home()
	set_tide(TIDE_OUT)


## One unbroken shot: swing around the island and land in front of Dac, while the letters sink and the wheel assembles.
func enter_menu() -> void:
	state = State.MOVING
	$Chime.play()
	# Go to the nearest morning, so a swoop at noon doesn't race through a whole night.
	var morning: float = roundf(day.phase - MENU_PHASE) + MENU_PHASE
	motion = create_tween()
	motion.tween_property(self, "settle", 1.0, swoop_seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	motion.parallel().tween_property(day, "phase", morning, swoop_seconds)
	motion.parallel().tween_property(logo, "position:y", logo_home().y + get_viewport().get_visible_rect().size.y, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	motion.parallel().tween_property(wheel, "assembled", 1.0, 1.3).set_delay(maxf(swoop_seconds - 1.3, 0.0))
	motion.tween_callback(func() -> void:
		state = State.MENU
		logo.hide()
		pages.open(pages.Page.MAIN))


func leave_menu() -> void:
	pages.close()
	state = State.MOVING
	logo.show()
	motion = create_tween()
	motion.tween_property(self, "settle", 0.0, swoop_seconds * 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	motion.parallel().tween_property(wheel, "assembled", 0.0, 0.5)
	motion.parallel().tween_property(logo, "position:y", logo_home().y, 0.9).set_delay(swoop_seconds * 0.8 - 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	motion.tween_callback(arrive)


## The wave comes back in and hides the wait while the level loads.
func start_game(slot: int, level: String) -> void:
	state = State.MOVING
	$Chime.play()
	var scene: String = first_level
	if level:
		Progress.select(slot)
		var saved: String = "res://levels/%s.tscn" % level
		# A level renamed since the save was made would leave it with nowhere to go.
		if ResourceLoader.exists(saved):
			scene = saved
	else:
		Progress.start_new(slot)
	motion = create_tween()
	motion.tween_property(wheel, "assembled", 0.0, 0.5)
	motion.parallel().tween_method(set_tide, TIDE_OUT, TIDE_IN, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	motion.parallel().tween_property($Music, "volume_linear", 0.0, 1.0)
	motion.tween_callback(get_tree().change_scene_to_file.bind(scene))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		pad = false
	elif event is InputEventJoypadButton:
		pad = true
	# The pause action is Start on a gamepad. On a keyboard it is Escape, which should not start the game.
	var go: bool = event.is_action_pressed("ui_accept") or (event is InputEventJoypadButton and event.is_action_pressed("pause"))
	go = go or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	if go:
		if state == State.INTRO:
			arrive()
		elif state == State.TITLE:
			enter_menu()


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


func _process(delta: float) -> void:
	if state == State.TITLE:
		day.phase += delta / day_seconds
	flight_time += delta
	var flight: Transform3D = fly(flight_time / flight_seconds)
	# Leave headroom for the salamander's leap onto Dac's hair.
	var widen: float = 0.0
	if play.idle == Idle.PERCH:
		widen = settle * (smoothstep(0.0, 0.23, play.phase) - smoothstep(0.8, 1.0, play.phase))
	camera.v_offset = 0.08 * widen
	# The angles are for 16:9. A squarer screen, such as an iPad's, sees more above and below, so Dac stays inside its sides.
	var size: Vector2 = get_viewport().get_visible_rect().size
	var tall: float = maxf(1.0, 16.0 / 9.0 * size.y / size.x)
	var angle: float = deg_to_rad(lerpf(flight_fov, menu_fov, settle) + 3.0 * widen)
	camera.fov = rad_to_deg(2.0 * atan(tan(angle / 2.0) * tall))
	if settle == 0.0:
		camera.transform = flight
	else:
		var view := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(menu_pitch)), menu_position)
		# A slow sway keeps the menu alive.
		view.origin.x += 0.05 * sin(time * 0.5)
		var gate := Transform3D(Basis.IDENTITY, SWOOP_GATE).looking_at(player.position + Vector3.UP)
		camera.transform = glide(flight, gate, settle).interpolate_with(gate.interpolate_with(view, settle), settle)

	prompt.text = "Press Start" if pad else ("Tap to Start" if DisplayServer.is_touchscreen_available() else "Press Space")
	var pulse: float = 0.72 + 0.28 * sin(time * 3.4)
	prompt.modulate.a = move_toward(prompt.modulate.a, pulse if state == State.TITLE else 0.0, delta * 3.0)
	if state != State.INTRO:
		for i: int in 3:
			logo.letters[i].position.y = logo.homes[i].y + 5.0 * sin(time * 1.7 + i * 1.1)


## Camera position on the flight, from 0 to 1 around the loop.
func fly(lap: float) -> Transform3D:
	var at: float = fposmod(lap, 1.0) * FLIGHT.size()
	var i: int = int(at)
	var points: Array[Vector3] = []
	for k: int in 2:
		var near: Array[Vector3] = []
		for j: int in 4:
			near.append(FLIGHT[posmod(i - 1 + j, FLIGHT.size())][k])
		points.append(near[1].cubic_interpolate(near[2], near[0], near[3], at - i))
	return Transform3D(Basis.IDENTITY, points[0]).looking_at(points[1])


## Moves around the island instead of through it: turns about the summit while the distance and height change.
func glide(a: Transform3D, b: Transform3D, t: float) -> Transform3D:
	var turn: float = lerp_angle(atan2(a.origin.z, a.origin.x), atan2(b.origin.z, b.origin.x), t)
	var reach: float = lerpf(Vector2(a.origin.x, a.origin.z).length(), Vector2(b.origin.x, b.origin.z).length(), t)
	var at := Vector3(cos(turn) * reach, lerpf(a.origin.y, b.origin.y, t), sin(turn) * reach)
	return Transform3D(Basis(a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), t)), at)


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
