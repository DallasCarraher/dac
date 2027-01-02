extends "res://levels/level.gd"

const Coast := preload("res://levels/ferry_coast.gd")
const Greeting := preload("res://levels/greeting.gd")
@export var bridge_rise_time: float = 0.65
@export var greeting_distance: float = 2.65
@export var greeting_duration: float = 4.0
@onready var coast: Coast = $Platforms
@onready var fish: ReefFish = $ReefFish
var hand_spray: Dictionary[String, CPUParticles3D] = {}
var ripple_age := 1.0
@onready var dialogue: RichTextLabel = $HUD/Dialogue
@onready var villagers := get_tree().get_nodes_in_group("villagers")
var speaker: Greeting
var visit_position: Vector3
var visit_time := 0.0
var targets: Dictionary[int, Array] = {}
var nearest := 0
var checkpoint := 0
var reveal: Camera3D


func _ready() -> void:
	# Give generated pickups stable names before the level restores the save.
	for i: int in range(1, Coast.FINISH):
		if Coast.BRIDGES.has(i):
			training(i, Coast.BRIDGES[i])
		if i in Coast.FORKS:
			var stones := coast.detours[i]
			for j: int in range(0, stones.size(), 2):
				place_whorl(i, stones[j] + Vector3.UP * 0.9, "Rock%d" % j)
		if i in Coast.SPIKES or i in Coast.VENTS:
			place_whorl(i, coast.path[i].lerp(coast.path[i+1], 0.5) + Vector3.UP * 2.4)
		elif i in Coast.STEPS:
			place_whorl(i, coast.path[i] + Vector3.UP * 1.5)
		elif i <= 3 or i % 3 == 1:
			place_whorl(i, coast.path[i] + Vector3.UP * 0.9)
		var landing := i in Coast.FORKS or i in Coast.SHOALS
		var on_trail := i not in Coast.BRIDGES and i-1 not in Coast.BRIDGES and i not in Coast.STEPS
		if landing or (on_trail and (i % 9 == 0 or i+1 in Coast.BRIDGES) and i-1 not in Coast.SHOALS and i-2 not in Coast.SHOALS):
			var pad: Checkpoint = preload("res://checkpoint/checkpoint.tscn").instantiate()
			pad.position = coast.path[i] + Vector3.UP * 0.05
			pad.basis = coast.heading(i)
			pad.lantern_offset = -1.8 if i in Coast.SHOALS else -2.4
			add_child(pad)
			for part: MeshInstance3D in pad.get_node("Lantern").get_children():
				if part != pad.core:
					part.material_override = preload("res://levels/quay.tres")
			var frame := Transform3D(Basis(Vector3.RIGHT, PI/2), Vector3(0,1.18,0.67))
			var badge := coast.ruins.inlay(pad.get_node("Lantern"), coast.ruins.Mark.MOUTH, frame, 0.56)
			pad.activated.connect(func() -> void:
				checkpoint = i
				badge.mesh = coast.ruins.keys[coast.ruins.Mark.ANSWER]
			)
	for i: int in coast.ruins.puzzles:
		place_whorl(i, coast.ruins.puzzles[i].crossing.to_global(Vector3(0, 1.1, -15.25)), "Numa")
	super()
	for i: int in coast.ruins.puzzles:
		var puzzle := coast.ruins.puzzles[i]
		puzzle.restore($Collectibles.get_node("Trail%dNuma" % i))
		puzzle.powered.connect(show_crossing.bind(puzzle))
	player.camera_arm.rotation_degrees.x = -15.0
	player.respawned.connect(reset_view)
	player.character.splash.connect(splash)
	for side: String in ["L", "R"]:
		var drops: CPUParticles3D = $Spray.duplicate()
		drops.name = "HandSpray" + side
		drops.amount = 13
		drops.lifetime = 0.35
		drops.initial_velocity_max = 3.1
		drops.scale_amount_max = 0.078
		add_child(drops)
		hand_spray[side] = drops
	goal.position = coast.path[Coast.FINISH]
	goal.basis = coast.heading(Coast.FINISH)
	goal.get_node("Mesh").hide()


func splash(at: Vector3, entering: bool) -> void:
	var palms := player.character.arms.palms
	if not entering and player.swimming and not palms.is_empty():
		# Leave the ripples at the catch, independent of subsequent turns and kicks.
		ripple_age = 0.0
		$Horizon.waves.set_shader_parameter("catch_points", Vector4(palms.L.x, palms.L.z, palms.R.x, palms.R.z))
		for side: String in hand_spray:
			var drops := hand_spray[side]
			var outward := player.character.basis.x if side == "R" else -player.character.basis.x
			drops.global_position = Vector3(palms[side].x, player.water_level + 0.12, palms[side].z)
			drops.direction = Vector3.UP + outward * 0.55 - player.facing * 0.35
			drops.restart()
	else:
		var spray: CPUParticles3D = $Spray
		spray.global_position = Vector3(at.x, player.water_level + 0.08, at.z)
		spray.amount = 46 if entering else 15
		spray.direction = Vector3.UP if entering else Vector3.UP - player.facing * 0.45
		spray.initial_velocity_max = 5.2 if entering else 3.6
		spray.restart()
	var sound: AudioStreamPlayer = $Splash if entering else $Stroke
	sound.pitch_scale = randf_range(0.89, 1.12)
	sound.play()


func reset_view() -> void:
	fish.retreat(player)
	end_reveal()
	nearest = checkpoint
	player.camera_arm.rotation.y = coast.heading(checkpoint).get_euler().y
	player.camera_arm.rotation_degrees.x = -15.0


func place_whorl(i: int, at: Vector3, suffix: String = "") -> void:
	var item: Collectible = preload("res://collectible/collectible.tscn").instantiate()
	item.name = "Trail%d" % i + suffix
	if i in Coast.CLEARINGS:
		at = coast.loop_point(i) + Vector3.UP*1.12
	item.position = at
	$Collectibles.add_child(item)


func training(i: int, count: int) -> void:
	targets[i] = []
	var frame := coast.bridges[i].basis
	for n: int in count:
		var dummy: Enemy = preload("res://enemy/enemy.tscn").instantiate()
		dummy.position = coast.path[i] + frame * Vector3((n - (count-1)*0.5)*2.25, 0.5, -1.65)
		dummy.basis = frame
		dummy.monitoring = false
		add_child(dummy)
		dummy.set_physics_process(false)
		targets[i].append(dummy)
		for part: MeshInstance3D in dummy.visual.get_children().filter(func(node: Node) -> bool: return node is MeshInstance3D):
			part.hide()
		var body := dummy.visual
		coast.box(body, Vector3(0, -0.4, 0), Vector3(0.24, 2.8, 0.26), Color("905126"))
		coast.box(body, Vector3(0, 0.18, 0), Vector3(1.95, 0.21, 0.25), Color("bf7c39"))
		coast.column(Vector3(0, 0.63, 0), 0.35, 0.35, 0.58, Coast.CREAM, body)
		coast.column(Vector3(0, 1.18, 0), 0.57, 0.16, 0.35, Coast.GOLD, body)
		for side: int in [-1, 1]:
			coast.box(body, Vector3(0.14*side, 0.93, 0.33), Vector3(0.06, 0.15, 0.05), Coast.TEAL)
		for disk: int in 4:
			var r := 0.74 - disk * 0.19
			var face := coast.column(Vector3.BACK * (0.2 + disk * 0.07), r, r, 0.08, Coast.CORAL if disk % 2 else Coast.CREAM, body)
			face.rotation.x = PI/2


func show_crossing(puzzle: NumaGate) -> void:
	# Don't take the camera from a player running or jumping past the puzzle.
	if finished or not player.is_on_floor() or not player.move_input().is_zero_approx() or player.position.distance_to(puzzle.global_position) > 18.0:
		return
	var camera := Camera3D.new()
	reveal = camera
	camera.name = "CrossingReveal"
	puzzle.crossing.add_child(camera)
	var shot := camera.create_tween()
	var start := Vector3(0 if puzzle.linked else -4.5, 5.2, 3.0)
	var approach := func(t: float) -> void:
		camera.position = start.lerp(Vector3(0, 3.1, -2), t)
		camera.look_at(puzzle.crossing.to_global(Vector3(0, 1.0+t, -6.0-t*6)))
		camera.fov = lerpf(62.0, 45.0, t)
	approach.call(0.0)
	camera.make_current()
	shot.tween_method(approach, 0.0, 1.0, 2.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	# Cut inside once the seal has cleared the doorway.
	shot.tween_callback(func() -> void:
		camera.position = Vector3(0, 2.35, -12.6)
		camera.rotation = Vector3.ZERO
	)
	shot.tween_property(camera, "position:z", -13.15, 1.15).set_trans(Tween.TRANS_SINE)
	shot.tween_callback(end_reveal)


func end_reveal() -> void:
	if reveal:
		player.camera_arm.camera.make_current()
		reveal.queue_free()
		reveal = null


func _physics_process(delta: float) -> void:
	if reveal and (not player.move_input().is_zero_approx() or not player.is_on_floor()):
		end_reveal()
	_greet(delta)
	if finished:
		return
	var pos := player.position
	for i: int in range(maxi(0, nearest-2), mini(nearest+3, Coast.FINISH+1)):
		if pos.distance_squared_to(coast.path[i]) < pos.distance_squared_to(coast.path[nearest]):
			nearest = i
	# Only the starting lagoon is swimmable. Keep the original fall limits uphill.
	var lagoon := nearest <= 5 or fish.visible or player.swimming
	player.water_level = $Horizon.SEA_LEVEL if lagoon else -INF
	if not player.swimming and (pos.y < coast.path[nearest].y - 4.0 or (not lagoon and pos.y < -0.8)):
		player.respawn()
		return
	if player.swimming or fish.visible:
		fish.follow(player, delta)
	var moving := Vector2(player.velocity.x, player.velocity.z) / player.swim_speed
	var at_surface := (player.swimming or player.wading > 0.0) and player.visible and player.submerged < 0.4
	var swimmer := Vector4(pos.x, pos.z, moving.x, moving.y) if at_surface else Vector4(10000, 10000, 0, 0)
	$Horizon.waves.set_shader_parameter("swimmer", swimmer)
	var palms := player.character.arms.palms
	var contact := at_surface and player.swimming and not palms.is_empty()
	$Horizon.waves.set_shader_parameter("palm_contact", 1.0 - smoothstep(0.0, 0.4, player.submerged) if contact else 0.0)
	if contact:
		$Horizon.waves.set_shader_parameter("palms", Vector4(palms.L.x, palms.L.z, palms.R.x, palms.R.z))
	if ripple_age < 1.0:
		ripple_age = minf(1.0, ripple_age + delta / 0.65)
		$Horizon.waves.set_shader_parameter("ripple_age", ripple_age)
	$Horizon.dive_view(player)
	for i: int in targets.keys():
		# Earlier targets may already have been freed while the player lines up a shot.
		if targets[i].any(func(enemy: Variant) -> bool: return is_instance_valid(enemy) and enemy.is_in_group("enemies")):
			continue
		targets.erase(i)
		var rise := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		rise.tween_property(coast.bridges[i], "position:y", coast.path[i].y, bridge_rise_time)


func _greet(delta: float) -> void:
	# A courier walking past a stationary Dac shouldn't restart the conversation.
	if speaker and (finished or reveal or player.global_position.distance_to(visit_position) > greeting_distance):
		speaker.speaking = false
		speaker = null
		visit_time = 0.0
		dialogue.hide()
	if speaker:
		visit_time += delta
		if speaker.speaking and visit_time >= greeting_duration:
			speaker.speaking = false
			dialogue.hide()
		return
	if finished or reveal or not player.is_on_floor() or not player.move_input().is_zero_approx():
		visit_time = 0.0
		return
	visit_time += delta
	if visit_time < 0.2:
		return
	var radius := greeting_distance
	for villager: Greeting in villagers:
		var rig := villager.get_skeleton()
		# Pip and Vela walk away from their scene origins.
		var offset := rig.to_local(player.global_position) - rig.get_bone_pose_position(villager.head)
		offset.y += 1.2
		if offset.length() < radius:
			# Stop just short of the resident's own collision shape.
			var eye := player.global_position + Vector3.UP*1.2
			var head := rig.to_global(rig.get_bone_pose_position(villager.head))
			var sight := PhysicsRayQueryParameters3D.create(eye, head.move_toward(eye, 0.45), 1, [player.get_rid()])
			if not player.get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
				continue
			speaker = villager
			radius = offset.length()
	if speaker:
		visit_position = player.global_position
		visit_time = 0.0
		speaker.speaking = true
		dialogue.text = speaker.speak()
		dialogue.show()


func _on_goal_reached() -> void:
	super()
	message_label.text = "Ferry Steps   •   %d/%d Whorls\nJump to replay" % [collected, total]


func _unhandled_input(event: InputEvent) -> void:
	if reveal and (event.is_action_pressed("jump") or event.is_action_pressed("attack") or event.is_action_pressed("punch") or event.is_action_pressed("spin")):
		end_reveal()
	if can_continue and event.is_action_pressed("jump"):
		get_tree().reload_current_scene()
