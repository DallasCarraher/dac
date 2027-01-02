extends "res://levels/level.gd"

const Coast := preload("res://levels/ferry_coast.gd")
@export var bridge_rise_time: float = 0.65
@onready var coast: Coast = $Platforms
@onready var hint: Label = $HUD/Hint
var targets: Dictionary[int, Array] = {}
var nearest := 0
var checkpoint := 0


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
			var pad: Area3D = preload("res://checkpoint/checkpoint.tscn").instantiate()
			pad.position = coast.path[i] + Vector3.UP * 0.05
			pad.basis = coast.heading(i)
			var area := BoxShape3D.new()
			area.size = Vector3(coast.widths[i]*2, 6, 1.5)
			pad.get_node("Collision").shape = area
			# Keep the trigger and respawn on the trail, with the lamp off to one side.
			pad.get_node("Mesh").hide()
			var lamp := MeshInstance3D.new()
			lamp.name = "Lantern"
			lamp.mesh = coast.ruins.lantern
			lamp.set_surface_override_material(1, coast.ruins.unlit)
			lamp.position.x = -1.8 if i in Coast.SHOALS else -2.4
			lamp.visibility_range_end = 75.0
			pad.add_child(lamp)
			pad.body_entered.connect(reach_pad.bind(i, pad))
			add_child(pad)
	super()
	player.camera_arm.rotation_degrees.x = -15.0
	player.respawned.connect(reset_view)
	goal.position = coast.path[Coast.FINISH]
	goal.basis = coast.heading(Coast.FINISH)
	goal.get_node("Mesh").hide()


func reach_pad(body: Node3D, i: int, pad: Area3D) -> void:
	if body == player and i > checkpoint:
		checkpoint = i
		var lamp: MeshInstance3D = pad.get_node("Lantern")
		lamp.set_surface_override_material(1, null)
		var glow := OmniLight3D.new()
		glow.position.y = 1.55
		glow.light_color = coast.ruins.LIGHT
		glow.omni_range = 4.2
		glow.light_energy = 5.0
		lamp.add_child(glow)
	elif body == player:
		# Don't let a previously skipped pad replace a later save on the way down.
		pad.active = true


func reset_view() -> void:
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


func _physics_process(_delta: float) -> void:
	if finished:
		hint.hide()
		return
	var pos := player.position
	for i: int in range(maxi(0, nearest-2), mini(nearest+3, Coast.FINISH+1)):
		if pos.distance_squared_to(coast.path[i]) < pos.distance_squared_to(coast.path[nearest]):
			nearest = i
	if pos.y < coast.path[nearest].y - 4.0:
		player.respawn()
		return
	for i: int in targets.keys():
		# Earlier targets may already have been freed while the player lines up a shot.
		if targets[i].any(func(enemy: Variant) -> bool: return is_instance_valid(enemy) and enemy.is_in_group("enemies")):
			continue
		targets.erase(i)
		var rise := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		rise.tween_property(coast.bridges[i], "position:y", coast.path[i].y, bridge_rise_time)
	hint.text = lesson()


func lesson() -> String:
	var touch: bool = $HUD/TouchControls.visible
	for i: int in targets:
		if nearest >= i-1 and nearest <= i+1:
			if touch and player.marked_enemy:
				return "Tap Throw to hit the dummies and raise the bridge"
			return "Click  /  B   •   Shoot the dummies to raise the bridge" if player.marked_enemy else "Move closer and face the dummies"
	if nearest == 0:
		if touch and collected < total:
			return "Drag the left stick to collect gold Whorls"
		return "WASD  /  Left stick   •   Collect the gold Whorls" if collected < total else "Follow the trail to the beacon"
	if nearest == 1:
		if touch:
			return "Hold Jump to get up the ledge"
		return "Hold Space  /  A   •   Jump up the ledge"
	if nearest in [6, 7]:
		if touch:
			return "Swipe on the right to turn the camera"
		return "Mouse  /  Right stick   •   Turn with the trail"
	if nearest in [8, 9]:
		return "Jump over the spikes   •   Aim for the Whorl" if $Collectibles.has_node("Trail9") else "Jump over the spikes"
	for start: int in Coast.FORKS:
		if nearest in [start-1, start]:
			return "%s   •   Cave ahead or bonus rocks to the right" % Coast.FORKS[start]
	if nearest in [39, 40]:
		return "Jump from the edge   •   Land on the grass"
	if nearest in [49, 50]:
		return "Leap over the hot vents"
	if nearest >= Coast.FINISH-2:
		return "Through the gold ring!"
	if nearest % Coast.LENGTH < 2:
		return Coast.SECTIONS[nearest / Coast.LENGTH]
	return ""


func _on_goal_reached() -> void:
	super()
	message_label.text = "Ferry Steps   •   %d/%d Whorls\nJump to replay" % [collected, total]


func _unhandled_input(event: InputEvent) -> void:
	if can_continue and event.is_action_pressed("jump"):
		get_tree().reload_current_scene()
