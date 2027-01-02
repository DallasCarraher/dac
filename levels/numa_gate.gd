class_name NumaGate
extends Node3D
## An arrow turns clockwise on impact. A paired gear also drives its neighbour.

signal powered

enum Face { FLOOR, WALL, INSCRIPTION, VAULT, RIB }

class Dial extends AttackTarget:
	signal struck
	var arrow := Node3D.new()
	var turns := 0
	var aligned: bool:
		get: return turns % 4 == 0
	var rotation_tween: Tween
	var channel: MeshInstance3D

	func center() -> Vector3:
		return global_position

	func hit(_direction: Vector3, _damage: int = 1) -> void:
		if is_in_group("attack_targets"):
			struck.emit()

	func turn() -> void:
		turns += 1
		if rotation_tween:
			rotation_tween.kill()
		rotation_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		rotation_tween.tween_property(arrow, "rotation:z", -turns * PI/2, 0.18)
		channel.visible = aligned


var dials: Array[Dial] = []
var linked: bool
var seal: Node3D
var crossing := Node3D.new()
var slabs: Array[AnimatableBody3D] = []
var door := AnimatableBody3D.new()
var reward: Collectible
var solved := false
var mechanism := AudioStreamPlayer.new()
var stone := ShaderMaterial.new()
var lining_material := StandardMaterial3D.new()
var chips := RandomNumberGenerator.new()
var dust: CPUParticles3D


func setup(coast: Node3D, span: float, crown: Node3D, paired: bool, socket: Mesh, rotor: Mesh) -> void:
	seal = crown
	linked = paired
	mechanism.bus = &"Effects"
	mechanism.volume_db = -4.0
	mechanism.stream = preload("res://levels/numa_latch.wav")
	add_child(mechanism)
	add_child(crossing)
	for side: int in [-1, 1]:
		var dial := Dial.new()
		dial.position = Vector3(side * (span - 0.54), 1.42, 1.14)
		dial.monitoring = false
		add_child(dial)
		dials.append(dial)
		var collision := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = 0.72
		collision.shape = sphere
		dial.add_child(collision)
		var bed := MeshInstance3D.new()
		bed.mesh = socket
		bed.set_surface_override_material(0, coast.ruins.patina)
		dial.add_child(bed)
		dial.add_child(dial.arrow)
		dial.arrow.position.z = 0.23
		var shell := MeshInstance3D.new()
		shell.mesh = rotor
		shell.set_surface_override_material(0, coast.ruins.patina)
		dial.arrow.add_child(shell)
		var core := MeshInstance3D.new()
		core.mesh = SphereMesh.new()
		core.scale = Vector3.ONE * 0.54
		core.position.z = 0.12
		core.material_override = preload("res://levels/amber.tres")
		dial.arrow.add_child(core)
		dial.channel = coast.box(dial, Vector3(0, 1.79, -0.04), Vector3(0.12, 2.0, 0.09), Color.WHITE)
		dial.channel.material_override = core.material_override
		dial.struck.connect(_turn.bind(dial))


## Dress a collision surface with chipped capstones. XY is the stone face;
## the extra UVs keep a single carving aligned across the broken wall.
func _masonry(parent: Node3D, at: Vector3, widths: Array, height: float, courses: int, face := Face.FLOOR) -> MeshInstance3D:
	var batch := SurfaceTool.new()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	batch.set_smooth_group(-1)
	var breadth: float = widths.reduce(func(a: float, b: float) -> float: return a+b, 0.0)
	for row: int in courses:
		var x := -breadth/2
		for width: float in widths:
			var y := (row - (courses-1)*0.5)*height
			var center := Vector3(x+width/2, y, chips.randf_range(0.0, 0.027 if face == Face.FLOOR else 0.08))
			x += width
			var rim := PackedVector3Array()
			for corner: Vector2 in [Vector2.ONE, Vector2(-1,1), -Vector2.ONE, Vector2(1,-1)]:
				var half := Vector2(width, height)*0.5 - Vector2.ONE*0.013
				var chip := chips.randf_range(0.04, 0.28)*minf(1.0, width)
				var a := Vector2(half.x-chip, half.y)*corner
				var b := Vector2(half.x, half.y-chip*0.8)*corner
				if corner.x == corner.y:
					var swap := a
					a = b
					b = swap
				rim.append(Vector3(a.x,a.y,0))
				rim.append(Vector3(b.x,b.y,0))
			var tint := Color("92bba0") if face != Face.FLOOR or width < 1 else Color("ffe4ae")
			if face == Face.RIB:
				tint = Color("f6cf90")
			tint = tint.darkened(chips.randf_range(0,0.14))
			var offset := Vector2(chips.randf(),chips.randf())
			for k: int in rim.size():
				var a := rim[k]
				var b := rim[(k+1)%rim.size()]
				var c := a*0.89
				var d := b*0.89
				a.z = -0.09
				b.z = -0.09
				var low := a + Vector3.FORWARD*0.5
				var end := b + Vector3.FORWARD*0.5
				for v: Vector3 in [Vector3.ZERO,d,c, c,d,b, c,b,a, a,b,end, a,end,low]:
					var p := center+v
					batch.set_color(tint.darkened(clampf(-v.z*1.4,0,0.62)))
					batch.set_uv(Vector2(p.x+v.z*0.55,p.y-v.z)*0.4 + offset)
					var ink := Vector2.ZERO
					if face == Face.INSCRIPTION:
						ink = Vector2(0.5,0.25) + Vector2(p.x,-p.y)/breadth
					if face == Face.VAULT or face == Face.RIB:
						# After rotation local +Z points down into the room.
						p.z += 0.083*p.x*p.x
					batch.set_uv2(ink)
					batch.add_vertex(p)
	batch.generate_normals()
	batch.index()
	var tiles := MeshInstance3D.new()
	tiles.mesh = batch.commit()
	tiles.material_override = stone
	tiles.position = at
	if face == Face.FLOOR:
		tiles.rotation.x = -PI/2
	elif face == Face.VAULT or face == Face.RIB:
		tiles.rotation.x = PI/2
	tiles.visibility_range_end = 92
	parent.add_child(tiles)
	return tiles


func _motes(at: Vector3, volume: Vector3, count: int, tint: Color, burst := false) -> CPUParticles3D:
	var cloud := CPUParticles3D.new()
	cloud.emitting = false
	cloud.position = at
	cloud.amount = count
	cloud.lifetime = 1.25 if burst else 5.0
	cloud.one_shot = burst
	cloud.explosiveness = 0.75 if burst else 0.0
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	cloud.emission_box_extents = volume
	cloud.direction = Vector3.UP
	cloud.gravity = Vector3.ZERO
	cloud.spread = 65 if burst else 25
	cloud.initial_velocity_min = 0.42 if burst else 0.19
	cloud.initial_velocity_max = 1.6 if burst else 0.61
	cloud.scale_amount_min = 1.0 if burst else 0.08
	cloud.scale_amount_max = 2.4 if burst else 0.42
	cloud.color_ramp = Gradient.new()
	cloud.color_ramp.offsets = PackedFloat32Array([0,0.16,0.58,1])
	cloud.color_ramp.colors = PackedColorArray([Color.TRANSPARENT,Color.WHITE,Color.WHITE,Color.TRANSPARENT])
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://levels/numa_motes.gdshader")
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("dust", burst)
	cloud.mesh = QuadMesh.new()
	cloud.mesh.material = mat
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.visibility_range_end = 50
	crossing.add_child(cloud)
	cloud.emitting = not burst
	return cloud


func build_crossing(coast: Node3D) -> void:
	lining_material.albedo_texture = preload("res://levels/saltstone.webp")
	lining_material.uv1_triplanar = true
	lining_material.uv1_scale = Vector3.ONE*0.38
	lining_material.albedo_color = Color("78a78b")
	chips.seed = 217 if linked else 43
	stone.shader = preload("res://levels/saltstone.gdshader")
	stone.set_shader_parameter("rock", preload("res://levels/saltstone.webp"))
	stone.set_shader_parameter("growth", preload("res://levels/canopy.png"))
	stone.set_shader_parameter("marks", preload("res://levels/tide_marks.svg"))
	stone.set_shader_parameter("row", 0.5 if linked else 0.0)
	var glow := Color("9cff58") if linked else Color("ffad32")
	stone.set_shader_parameter("glow", glow)
	dust = _motes(Vector3(0,0.18,-10.96), Vector3(2,0.19,0.44), 48, Color("dbb580"), true)
	_motes(Vector3(0,1.2,-16.4), Vector3(3.6,1.15,1.1), 68, glow)
	_motes(Vector3(0,0.2,-14), Vector3(3.7,0.8,2.0), 39, Color("60ffd1"))
	# Local -Z runs out to sea. Deck tops and threshold share the bank's height.
	for j: int in 6:
		var slab := AnimatableBody3D.new()
		slab.position.z = -0.25 - 2.0*j
		crossing.add_child(slab)
		slabs.append(slab)
		var footing := BoxShape3D.new()
		footing.size = Vector3(3.8,0.66,1.98)
		coast.solid(slab, footing, Vector3.DOWN*0.33)
		var split := chips.randf_range(1.02,1.78)
		_masonry(slab, Vector3.ZERO, [chips.randf_range(0.51,0.85),split,2.84-split,chips.randf_range(0.51,0.85)], 2.0, 1)
		for side: int in [-1, 1]:
			for slot: int in [-1,1]:
				var mark: MeshInstance3D = coast.box(slab,Vector3(side*1.72,0.02,slot*0.1),Vector3(0.29,0.035,0.065),coast.ruins.GOLD)
				mark.material_override = preload("res://levels/amber.tres")
	var room := StaticBody3D.new()
	room.position.z = -11.25
	crossing.add_child(room)
	var ruins: Node3D = coast.ruins
	_block(coast, room, Vector3(0,-0.55,-4), Vector3(10,1.1,8))
	_masonry(room, Vector3(0,0.014,-4), [1.5,1.7,1.5,1.8,1.5,2.0], 1.6, 5)
	_block(coast, room, Vector3(0,2.5,-7.8), Vector3(10,5,0.6))
	_masonry(room, Vector3(0,2.27,-7.21), [1.18,1.45,2.92,1.18,1.67], 2.26, 2, Face.INSCRIPTION)
	_block(coast, room, Vector3(0,5,-4), Vector3(10.5,0.9,8.7))
	var vault := [0.91,1.15,1.44,1.1,1.1,1.44,1.15,0.91]
	_masonry(room, Vector3(0,4.48,-3.7), vault, 1.6, 5, Face.VAULT)
	for depth: float in [-0.17,-3.76,-6.85]:
		_masonry(room, Vector3(0,4.22,depth), vault, 0.62, 1, Face.RIB)
	_masonry(room, Vector3(0,4.88,0.53), [1.35,2.1,1.1,1.92,2.3,1.6], 1.16, 1, Face.WALL)
	_masonry(room, Vector3(0,4.63,0.71), [2.05], 1.04, 1, Face.INSCRIPTION)
	var grove: Node3D = coast.grove
	var previous_state: int = grove.rng.state
	var center := room.to_global(Vector3(0,0,-4))
	grove.rock(center - Vector3.UP*(center.y+5), center-Vector3.UP*0.8, Vector3(10,1,8), Color("8c5747"))
	for side: int in [-1, 1]:
		_block(coast, room, Vector3(side*4.7,2.4,-4), Vector3(0.6,4.8,8))
		_block(coast, room, Vector3(side*3.5,2.4,-0.4), Vector3(3,4.8,0.8))
		var lining := _masonry(room, Vector3(side*4.32,1.73,-4), [1.55,1.82,1.34,1.82,1.47], 1.18, 3, Face.WALL)
		lining.rotation.y = -side*PI/2
		var jamb := _masonry(room, Vector3(side*1.91,2.1,-0.4), [0.95], 1.05, 4, Face.WALL)
		jamb.rotation.y = -side*PI/2
		var reveal := _masonry(room, Vector3(side*3.18,1.95,-0.9), [1.22,1.21], 1.3, 3, Face.WALL)
		reveal.rotation.y = PI
		grove.vines(room.to_global(Vector3(side*1.66,4.35,0.49)), room.global_basis.x, 2, 6)
		grove.vines(room.to_global(Vector3(side*2.64,3.72,-5.4+side)), room.global_basis.x, 2, 7)
		ruins._module(room, preload("res://levels/ruin_pillar.glb"), Vector3(side*3.15,0,0)).scale.y = 1.1
		var relief: Node3D = ruins._module(room, preload("res://levels/ruin_wall.glb"), Vector3(side*3.88,0,-3.1))
		relief.rotation.y = -side*PI/2
		var spall := room.to_global(Vector3(side*4.6,-2.2,0.22))
		for k: int in 6:
			var ledge := spall + Vector3.UP*1.14 + room.global_basis.z*chips.randf_range(-0.46,0.34)
			grove.rock(spall-Vector3.UP*0.32, ledge, Vector3.ONE*chips.randf_range(1.24,1.95), Color("7b5847"))
			grove.rosette(ledge+room.global_basis.z,0.68, k == 3)
			spall = ledge
		for j: int in 4:
			var base := room.to_global(Vector3(side*(5.3 if j == 0 else 6.9),-1.7,-j*2.2))
			var top := base + Vector3.UP*(6.4+sin(j+side))
			grove.rock(base.lerp(center, 0.25)-Vector3.UP*3, top, Vector3.ONE*2.3, Color("945945"))
			grove.rock(top-Vector3.UP*0.45, top+Vector3.UP*0.18, Vector3.ONE*1.9, Color("56883b"))
			grove.rosette(top, 1.5, j == 1)
		for j: int in 9:
			var rubble := room.to_global(Vector3(side*chips.randf_range(1.7,3.8),0,-6.95+chips.randf_range(0,0.68)))
			grove.rock(rubble-Vector3.UP*0.22, rubble+Vector3.UP*chips.randf_range(0.1,0.64), Vector3.ONE*0.55, Color("686147"))
			grove.rosette(rubble, chips.randf_range(0.28,0.9), linked and j==2)
			grove.rosette(room.to_global(Vector3(side*(2.1+j*0.35),4.96,0.58)),chips.randf_range(0.5,1.0),false)
	grove.rock(center+Vector3.UP*5.3, center+Vector3.UP*6.1, Vector3(6.8,1,5.2), Color("4f893d"))
	grove.palm(center+Vector3.UP*6, room.global_basis.x, 4.1)
	grove.finish(140.0)
	grove.rng.state = previous_state
	room.add_child(door)
	_block(coast, door, Vector3(0,2.3,-0.35), Vector3(4,4.6,0.7))
	_masonry(door, Vector3(0,2.3,0.04), [0.78,2.44,0.78], 1.52, 3, Face.WALL)
	ruins._seal(door, Vector3(0,2.3,0.16))
	var plinth := Vector3(3.28 if linked else -3.28,0,-5.65)
	_block(coast, room, plinth+Vector3.UP*0.42, Vector3(1.65,0.84,1.55))
	coast.column(plinth+Vector3.UP*0.84, 0.86, 0.94, 0.1, ruins.GOLD, room)
	if linked:
		var bloom := preload("res://levels/bloom_core.glb").instantiate() as Node3D
		bloom.position = plinth+Vector3.UP*0.94
		bloom.scale = Vector3.ONE*1.35
		bloom.get_node("Core").material_override = preload("res://levels/amber.tres")
		room.add_child(bloom)
	else:
		var sun := MeshInstance3D.new()
		sun.mesh = ruins.saw
		sun.set_surface_override_material(0, ruins.patina)
		sun.position = plinth+Vector3.UP*1.86
		sun.rotation.y = 0.46
		sun.scale = Vector3.ONE * 0.85
		room.add_child(sun)
	coast.column(Vector3(0,0,-4), 1.3, 1.1, 0.07, ruins.GOLD, room)
	var dais: MeshInstance3D = coast.column(Vector3(0,0.07,-4), 0.96, 0.94, 0.03, ruins.SLATE, room)
	dais.material_override = lining_material
	var light := OmniLight3D.new()
	light.position = Vector3(0,2.8,-4)
	light.light_color = Color("ffd888") if not linked else Color("acff88")
	light.omni_range = 7.5
	light.light_energy = 2.4
	room.add_child(light)


func _block(coast: Node3D, body: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var block: MeshInstance3D = coast.box(body, at, size, Color.WHITE)
	block.material_override = lining_material
	var shape := BoxShape3D.new()
	shape.size = size
	coast.solid(body, shape, at)


func restore(whorl: Collectible) -> void:
	# The level has already queued previously collected Whorls for deletion.
	solved = whorl.is_queued_for_deletion()
	if solved:
		door.position.y = -4.7
		return
	for slab: AnimatableBody3D in slabs:
		slab.hide()
		slab.position.y = -5.0
	reward = whorl
	reward.monitoring = false
	reward.hide()
	seal.get_node("Core").hide()
	for dial: Dial in dials:
		dial.add_to_group("attack_targets")
		dial.turns = 1 if linked else 2
		if dial == dials[1]:
			dial.turns += 1
		dial.arrow.rotation.z = -dial.turns * PI/2
		dial.channel.hide()


func _turn(dial: Dial) -> void:
	dial.turn()
	if linked and dial == dials[1]:
		dials[0].turn()
	if not dials[0].aligned or not dials[1].aligned:
		mechanism.play()
		return
	solved = true
	mechanism.stream = preload("res://levels/numa_wake.wav")
	mechanism.play()
	var flow := create_tween().set_parallel()
	for stone: Dial in dials:
		stone.remove_from_group("attack_targets")
		var pulse := MeshInstance3D.new()
		pulse.mesh = SphereMesh.new()
		pulse.scale = Vector3.ONE * 0.64
		pulse.material_override = preload("res://levels/amber.tres")
		add_child(pulse)
		var start := stone.position + Vector3.UP*0.76
		var finish := seal.position + Vector3.BACK * 1.15
		var bend := Vector3(start.x, finish.y, finish.z)
		flow.tween_method(func(t: float) -> void: pulse.position = start.bezier_interpolate(bend, bend, finish, t), 0.0, 1.0, 0.85)
		flow.tween_callback(pulse.queue_free).set_delay(0.85)
	await flow.finished
	seal.get_node("Core").show()
	powered.emit()
	var lift := create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	lift.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for j: int in slabs.size():
		lift.tween_callback(slabs[j].show).set_delay(j*0.18)
		lift.tween_property(slabs[j], "position:y", 0.0, 0.72).set_delay(j*0.18)
	lift.tween_callback(dust.restart).set_delay(1.38)
	lift.tween_property(door, "position:y", -4.7, 1.05).set_delay(0.95)
	await lift.finished
	reward.show()
	reward.monitoring = true
