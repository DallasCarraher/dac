extends StaticBody3D
## The wharf and each outlying group bake to a single vertex-painted mesh.

const IRONWOOD := Color("572f38")
const TEAK := Color("975032")
const CEDAR := Color("cf7843")
const ROPE := Color("f2be74")
const STRAW := Color("ffce59")
const SHELL := Color("fff2cd")
const INK := Color("153449")
const JADE := Color("00978b")
const POPPY := Color("ed4131")
const INDIGO := Color("395595")
const SEA := -0.65
const Islander := preload("res://levels/islander.gd")
const Job := Islander.Job

enum House { HOME, MARKET, LOOKOUT, WORKSHOP }
enum Stitch { FISH, GUAVA, HAMMER, COMPASS }
enum Crown { PROW, BEACON, SHELL, SPIRE, SADDLE, FAN }
# Roof shape, rise, sideways lean, dye. Keep the skyline deliberate along the climb.
const ROOFS := {
	136: [Crown.SHELL, 3.6, -0.8, Color("b14531")],
	139: [Crown.SADDLE, 3.9, 0.3, Color("376479")],
	142: [Crown.SPIRE, 5.9, 1.8, Color("378673")],
	145: [Crown.FAN, 3.6, -1.7, Color("b94932")],
	149: [Crown.SHELL, 4.8, 1.1, Color("308786")],
	153: [Crown.PROW, 3.3, 0.0, Color("a73b54")],
	157: [Crown.SPIRE, 5.4, -1.6, Color("585296")],
	161: [Crown.FAN, 4.4, 1.5, Color("368251")],
	164: [Crown.SADDLE, 4.9, -0.6, Color("b35a2d")],
}
const BERRY := Color("c52a63")
const LEAF := Color("83ae3a")

var _surface := SurfaceTool.new()
var _cloth_faces := SurfaceTool.new()
var _frame := Transform3D.IDENTITY


func _ready() -> void:
	_cloth_faces.begin(Mesh.PRIMITIVE_TRIANGLES)
	var coast: Variant = get_parent() as Node3D
	var rim: Vector3 = coast.profile(1)[6]
	# Overlap the sand, with a flush collision surface even between individual boards.
	_begin()
	var start := rim.x - 2.5
	_deck(Vector3(start, rim.y, -7.5), 221 - start, 3, true)
	_deck(Vector3(198, rim.y, -14), 6, 6.5, false, true)
	_deck(Vector3(195, rim.y, -26), 12, 12, false)
	_deck(Vector3(209, rim.y, -23), 12, 15.5, false)
	_room(Transform3D(Basis.IDENTITY, Vector3(201, rim.y, -20.2)), JADE, House.MARKET)
	_room(Transform3D(Basis.IDENTITY, Vector3(215, rim.y, -16.9)), INDIGO, House.LOOKOUT)
	_frame = Transform3D.IDENTITY
	_bunting(Vector3(194, 3.4, -7.4), Vector3(198.2, 3.75, -12.3))
	_catch(Vector3(197.4, 0, -14.85))
	var fishing_spot := Vector3(198.5, 0, -10.95)
	_solid(fishing_spot + Vector3.UP*0.72, Vector3(0.52, 1.44, 0.44))
	_solid(Vector3(220.5, 0.72, -5.5), Vector3(0.52, 1.44, 0.44))
	_crate(Vector3(205, 0, -14.8))
	_crate(Vector3(210.1, 0, -8.1))
	_finish("FishMarket")
	_neighbor(preload("res://levels/miri.glb"), Transform3D(Basis(Vector3.UP, -PI/2), fishing_spot), &"Fishing")
	# The two walking clips travel along local X. Aim that axis through the door.
	var delivery := Transform3D(Basis(Vector3.UP, PI/2), Vector3(202, 0, -15.7))
	_neighbor(preload("res://levels/pip.glb"), delivery, &"Deliver")
	_current_engine(self, delivery * Vector3(-2.48,0,0.7), true)
	_neighbor(preload("res://levels/vela.glb"), Transform3D(Basis(Vector3.UP, PI/2), Vector3(216, 0, -12.95)), &"Lookout")
	_resident(Transform3D(Basis(Vector3.UP, PI/2), Vector3(220.5, 0, -5.5)), Job.FISH, JADE, 2)
	_fishing_ground(Vector3(195.4, SEA, -10))
	_fishing_ground(Vector3(223.6, SEA, -5.5))

	# Separate moorings keep the channels open beside the first jump and bridge.
	_begin()
	_stilts(Vector3(205, 0.55, 4), -2.45, INDIGO)
	_stilts(Vector3(198, 0.85, -34), -0.85, POPPY)
	_stilts(Vector3(204, 0.25, -40), -1.2, JADE)
	_stilts(Vector3(188, 1.0, -65), -0.4, INDIGO)
	_stilts(Vector3(197, 0.5, -63), -0.75, POPPY)
	_finish("StiltHouses")

	_begin()
	_canoe(220, 1, -1.32, 1.35, POPPY)
	_canoe(217, -29, -0.95, 1.5, JADE)
	_canoe(193, -48, -0.8, 1.1, POPPY)
	_canoe(204, -54, 0.9, 0.8, INDIGO)
	_canoe(182, -84, 0.3, 1.4, JADE)
	_canoe(170, -108, -0.9, 1.15, POPPY)
	_finish("FishingFleet")
	_begin()
	for i: int in 16:
		var at := Vector3.RIGHT.rotated(Vector3.UP, i * 0.39 + 0.1) * (242 + 22 * sin(i * 7.5))
		_canoe(at.x, at.z, i * 1.7, 1.7 + 0.5 * sin(i), [POPPY, INDIGO, JADE][i % 3])
	_finish("TradeWinds")
	# Rest the lower porches on the hillside; brace the upper lanes into the rock.
	for i: int in [136, 139, 142, 145, 149, 153, 157, 161, 164]:
		_begin()
		var foot: Vector3 = coast.path[i]
		var out := foot.slide(Vector3.UP).normalized()
		var yaw := atan2(out.x, out.z)
		var lane := Transform3D(Basis(Vector3.UP, yaw), foot - out*10.8 + Vector3.UP*0.85)
		_frame = lane
		_deck(Vector3(-8.7, 0, -8.5), 14.7, 14, false)
		for side: int in [-1, 1]:
			_beam(Vector3(4.7*side, -3, -1), Vector3(4.7*side, -0.3, 4.8), 0.31, IRONWOOD)
		var shop := House.WORKSHOP if i in [139, 145, 157] else House.HOME
		var house := lane.translated_local(Vector3(0, 0, -2.7))
		_room(house, CEDAR if shop == House.WORKSHOP else [POPPY, JADE, INDIGO][i%3], shop, i%2 == 1, i)
		if i%2 == 1:
			_frame = lane.translated_local(Vector3.UP*6.8)
			_deck(Vector3(-6.9, 0, -8.5), 12.9, 13, false)
			for side: int in [-1, 1]:
				var leg := Vector3(side*5.1, 0, 3.6)
				_beam(leg, leg + Vector3.DOWN*6.8, 0.37, TEAK)
			_room(house.translated_local(Vector3.UP*6.8), ROOFS[i][3], House.HOME, false, i)
			_frame = lane
			for j: int in 6:
				# Meet the upper floor flush so the last sideways step needs no jump.
				var step := Vector3(-7.8, (j+1)*6.8/6.0 - 0.12, 4.0-j*0.97)
				_block(step, Vector3(1.8, 0.24, 1.2), CEDAR)
				_beam(step, Vector3(step.x, 0, step.z), 0.24, TEAK)
		_frame = house
		var work := house.translated_local(Vector3(2.3, 0, -1.8))
		var job := Job.WATCH
		if shop == House.WORKSHOP:
			job = Job.MEND
			var bench := Vector3(2.3, 0.68, -1.04)
			_solid(bench + Vector3.DOWN*0.295, Vector3(2.1, 0.77, 0.64))
			_box(bench, Vector3(2.1, 0.18, 0.64), TEAK)
			for side: int in [-1, 1]:
				_box(bench + Vector3(0.82*side, -0.34, 0), Vector3(0.18, 0.68, 0.53), IRONWOOD)
				_box(bench + Vector3(0.5*side, 0.13, 0), Vector3(0.93, 0.09, 0.42), CEDAR, Basis(Vector3.UP, side*0.13))
			for k: int in 4:
				var shard := Vector3(3.6+0.16*k, 0, 2.2)
				_triangle(shard, shard+Vector3(0.3, 0, 0.12), shard+Vector3(0.4*cos(k), 0.6+0.35*sin(k), 0), Color("c768ff"))
			_box(Vector3(4.57, 1.26, 2.2), Vector3(0.16, 2.65, 0.37), CEDAR, Basis(Vector3.BACK, -0.26))
		elif i in [142, 149, 161]:
			job = Job.DELIVER
			work = house.translated_local(Vector3(1, 0, 4.6)).rotated_local(Vector3.UP, -PI/2)
			_crate(Vector3(3.48, 0, 2.62))
		else:
			_crate(Vector3(3.58, 0, 3.18))
		_finish("CliffTerrace%d" % i)
		if i == 139:
			_neighbor(preload("res://levels/bram.glb"), work, &"Mend")
			_workshop(house.translated_local(Vector3(-3.55, 0, -3.18)))
		else:
			_resident(work, job, [JADE, POPPY, INDIGO, STRAW][i%4], i)
		if i in [136, 164]:
			_garden(lane.translated_local(Vector3(-3.45, 0, 3.42)))
		if i%2 == 1:
			_resident(house.translated_local(Vector3(1.6, 6.8, 1.8)), Job.WATCH, [JADE, STRAW, POPPY][i%3], i+1)

	var fabric := StandardMaterial3D.new()
	fabric.albedo_texture = preload("res://levels/quay_cloth.webp")
	fabric.cull_mode = BaseMaterial3D.CULL_DISABLED
	fabric.roughness = 1.0
	_cloth_faces.set_material(fabric)
	_cloth_faces.generate_normals()
	var hangings := MeshInstance3D.new()
	hangings.name = "HarbourWeaving"
	hangings.mesh = _cloth_faces.commit()
	add_child(hangings)
	# The mill and summit beacon share the same timber galleries and shutters.
	for i: int in [58, 301]:
		_begin()
		var mill := i == 58
		var base: Vector3 = coast.path[i].lerp(coast.loop_point(i), 0.5) if mill else coast.path[i]
		var tower := Transform3D(coast.heading(i), base)
		var height := 5.6 if mill else 10.4
		var radius := 2.7 if mill else 2.36
		for j: int in 24:
			_frame = tower * Transform3D(Basis(Vector3.UP, j*TAU/24), Vector3.ZERO)
			var post := Vector3(0, height, radius)
			_box(post + Vector3.FORWARD*0.46, Vector3(radius*0.28, 0.17, 1.12), CEDAR if j%2 else TEAK)
			_beam(post, post + Vector3.UP, 0.09, IRONWOOD)
			_box(post + Vector3.UP, Vector3(radius*0.28, 0.12, 0.14), ROPE)
			if j%3 == 0:
				_beam(post, post + Vector3(0, -1.25, -0.92), 0.17, IRONWOOD)
				var pane := Vector3(0, 3.2, 2.34 if mill else 1.92)
				_box(pane, Vector3(0.79, 1.17, 0.15), TEAK)
				_box(pane + Vector3.BACK*0.08, Vector3(0.59, 0.97, 0.08), INK)
				_box(pane + Vector3.BACK*0.14, Vector3(0.08, 1.0, 0.08), STRAW)
		_finish("MillGallery" if mill else "BeaconGallery")


func _machine(label: String, frame: Transform3D, mesh: Mesh) -> MeshInstance3D:
	var device := MeshInstance3D.new()
	device.name = label
	device.transform = frame
	device.mesh = mesh
	device.visibility_range_end = 72.0
	add_child(device)
	return device


func _neighbor(model: PackedScene, home: Transform3D, routine: StringName) -> void:
	var neighbor := model.instantiate() as Node3D
	neighbor.name = model.resource_path.get_file().get_basename().capitalize()
	neighbor.transform = home
	add_child(neighbor)
	var animation := neighbor.get_node("AnimationPlayer") as AnimationPlayer
	animation.play(routine)
	animation.advance(0)
	var greeting := preload("res://levels/greeting.gd").new()
	greeting.player = $"../../Player"
	neighbor.get_node("Skeleton3D").add_child(greeting)
	greeting.add_to_group("villagers")
	var head := neighbor.get_node("Skeleton3D/head") as MeshInstance3D
	var portrait := head.get_active_material(0) as StandardMaterial3D
	var face := ShaderMaterial.new()
	face.shader = preload("res://levels/villager_face.gdshader")
	face.set_shader_parameter("portrait", portrait.albedo_texture)
	face.set_shader_parameter("resting", load(model.resource_path.get_basename() + "_rest.png"))
	face.set_shader_parameter("eyes", load(model.resource_path.get_basename() + "_eyes.png"))
	if routine == &"Lookout":
		face.set_shader_parameter("iris", Color("27bfe4"))
	face.set_shader_parameter("blink", 0.0)
	head.material_override = face
	greeting.face = face
	greeting.animation = animation
	# Offset blinks so a group never blinks in unison. Occasionally blink twice.
	var blink := head.create_tween().set_loops()
	for pause: float in [randf_range(0.5, 2.1), 3.1, 0.15, 4.3, 2.6]:
		blink.tween_interval(pause)
		blink.tween_property(face, "shader_parameter/blink", 1.0, 0.05)
		blink.tween_interval(0.085)
		blink.tween_property(face, "shader_parameter/blink", 0.0, 0.07)


func _current_engine(parent: Node3D, at: Vector3, lift := false) -> Node3D:
	var engine := preload("res://levels/current_engine.glb").instantiate() as Node3D
	engine.position = at
	parent.add_child(engine)
	engine.get_node("Core").material_override = preload("res://levels/amber.tres")
	for part: MeshInstance3D in engine.get_children():
		part.visibility_range_end = 72.0
		if part.name != &"Core":
			part.material_override = preload("res://levels/quay.tres")
	var rotor := engine.get_node("Rotor") as Node3D
	var ruins: Node3D = get_parent().ruins
	if lift:
		ruins._module(engine, preload("res://levels/lift_cradle.glb"), Vector3.ZERO, preload("res://levels/quay.tres"))
	for side: int in [-1, 1]:
		var rim := Transform3D(Basis(Vector3.UP, PI if side < 0 else 0.0), Vector3(0,0.17,side*0.88))
		ruins.inlay(engine, ruins.Mark.CURRENT, rim, 0.45)
	rotor.create_tween().set_loops().tween_property(rotor, "rotation:y", TAU, 4.8).as_relative()
	return engine


func _fishing_ground(at: Vector3) -> void:
	var current := _current_engine(self, at)
	_begin()
	# Keep the fish just above the water around the outer rim.
	for j: int in 7:
		var turn := Basis(Vector3.UP, j*TAU/7.0)
		var radius := 1.18 + 0.23*(j%3)
		_frame = Transform3D(turn, turn*Vector3(0, 0.03+0.085*sin(j*2.5), radius))
		var tint := POPPY if j%2 else STRAW
		var nose := Vector3.RIGHT*0.32
		for k: int in 8:
			var a := Vector3.UP.rotated(Vector3.RIGHT, k*PI/4)*0.16
			var b := a.rotated(Vector3.RIGHT, PI/4)
			_triangle(a, b, nose, tint)
			_triangle(a, b, -nose, tint)
		_triangle(-nose*0.76, -nose*1.5+Vector3.UP*0.18, -nose*1.5-Vector3.UP*0.18, POPPY)
		_box(Vector3(0.12, 0.095, 0), Vector3(0.07, 0.07, 0.18), INK)
		for k: int in 4:
			var trail := Vector3(-0.54-k*0.09, -0.06*(j%2), 0.06*sin(k*2))
			_box(trail, Vector3.ONE*(0.08-k*0.014), SHELL)
	_finish("Shoal", current)
	var shoal: Node3D = current.get_node("Shoal")
	shoal.create_tween().set_loops().tween_property(shoal, "rotation:y", TAU, 6.4).as_relative()
	var swell := shoal.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	swell.tween_property(shoal, "position:y", -0.15, 1.2)
	swell.tween_property(shoal, "position:y", 0.025, 1.2)


func _workshop(frame: Transform3D) -> void:
	_frame = frame
	_begin()
	_box(Vector3(0, 0.6, -0.28), Vector3(0.58, 1.2, 0.45), IRONWOOD)
	for side: int in [-1, 1]:
		_beam(Vector3(side*0.79, 0, -0.3), Vector3(0, 1.28, -0.3), 0.19, CEDAR)
		_box(Vector3(0, 0.54+0.13*side, 0.27), Vector3(1.94, 0.11, 0.25), ROPE)
	_box(Vector3(0, 0.34, 0.32), Vector3(2.1, 0.22, 0.36), TEAK)
	_finish("TimberMill")
	var wheel := _machine("SolarSaw", frame.translated_local(Vector3.UP*1.16), get_parent().ruins.saw)
	var ruins: Node3D = get_parent().ruins
	wheel.set_surface_override_material(0, ruins.patina)
	var axle := frame.translated_local(Vector3(0,1.16,0.47)).rotated_local(Vector3.RIGHT, PI/2)
	ruins.inlay(self, ruins.Mark.SOLAR, axle, 0.86)
	wheel.create_tween().set_loops().tween_property(wheel, "rotation:z", -TAU, 3.8).as_relative()


func _garden(frame: Transform3D) -> void:
	var spring := preload("res://levels/bloom_core.glb").instantiate() as Node3D
	spring.transform = frame.translated_local(Vector3.UP*0.42)
	add_child(spring)
	spring.get_node("Core").material_override = preload("res://levels/amber.tres")
	for part: MeshInstance3D in spring.get_children():
		part.visibility_range_end = 72.0
		if part.name != &"Core":
			part.material_override = preload("res://levels/quay.tres")
	_frame = frame
	_begin()
	_box(Vector3.UP*0.2, Vector3(3.7, 0.42, 1.39), IRONWOOD)
	for side: int in [-1, 1]:
		_box(Vector3(0, 0.31, side*0.71), Vector3(3.82, 0.44, 0.12), CEDAR)
		_box(Vector3(side*1.84, 0.31, 0), Vector3(0.14, 0.44, 1.4), ROPE)
		for j: int in 5:
			var root := Vector3(side*(0.58+0.25*j), 0.42, 0.39*cos(j*3.0))
			for k: int in 8:
				var ray := Vector3.RIGHT.rotated(Vector3.UP, k*PI/4+j)
				var mid := root+ray*0.25+Vector3.UP*0.33
				var w := ray.cross(Vector3.UP)*0.15
				_quad(root, mid+w, root+ray*0.49+Vector3.UP*(0.23+0.43*(k%2)), mid-w, Color("76b831") if k%2 else Color("20824a"))
	_finish("LeafBeds")
	var ruins: Node3D = get_parent().ruins
	var rail := frame.translated_local(Vector3(0,0.36,0.83)).rotated_local(Vector3.RIGHT, PI/2)
	ruins.inlay(self, ruins.Mark.BLOOM, rail, 0.74)
	for side: int in [-1, 1]:
		ruins.inlay(self, ruins.Mark.ANSWER, rail.translated_local(Vector3(side*1.63,0,0)), 0.38)
	_begin()
	_frame = Transform3D.IDENTITY
	_box(Vector3(0, -0.02, 0.784), Vector3(3.6, 0.07, 0.045), SHELL)
	for j: int in 7:
		_box(Vector3(-1.5+j*0.5, -0.1, 0.784), Vector3(0.06, 0.19, 0.04), SHELL)
	_finish("Roots", spring)
	var roots: MeshInstance3D = spring.get_node("Roots")
	var sap := StandardMaterial3D.new()
	sap.albedo_color = get_parent().ruins.BLOOM
	sap.emission_enabled = true
	sap.emission = sap.albedo_color
	roots.material_override = sap
	for side: int in [-1, 1]:
		_begin()
		for j: int in 3:
			var bud := Vector3(side*(0.71+j*0.45), 0.89-0.12*j, 0.17*cos(3*j))
			_beam(bud*Vector3(1,0,1), bud, 0.06, Color("92bf32"))
			_round(bud, 0.16, 0.11, 0.13, STRAW)
			for k: int in 7:
				var ray := Vector3.RIGHT.rotated(Vector3.UP, k*TAU/7)
				var w := ray.cross(Vector3.UP)*0.15
				var mid := bud+ray*0.19
				_quad(bud, mid+w, bud+ray*0.35+Vector3.UP*0.15, mid-w, Color("ff6553") if j%2 else SHELL)
		var flowers := Node3D.new()
		spring.add_child(flowers)
		_finish("Blossoms", flowers)
		var grow := flowers.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		grow.tween_property(flowers, "scale:y", 0.21, 2.0+0.25*side)
		grow.tween_property(flowers, "scale:y", 1.0, 1.6)
		grow.tween_interval(1.4)


func _begin() -> void:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_surface.set_smooth_group(-1)


func _finish(label: String, parent: Node3D = self) -> void:
	_surface.set_material(preload("res://levels/quay.tres"))
	_surface.generate_normals()
	var group := MeshInstance3D.new()
	group.name = label
	group.mesh = _surface.commit()
	parent.add_child(group)
	_surface.clear()


func _triangle(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	_surface.set_color(color)
	_surface.add_vertex(_frame * a)
	_surface.add_vertex(_frame * b)
	_surface.add_vertex(_frame * c)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_triangle(a, b, c, color)
	if c != d:
		_triangle(a, c, d, color)


func _box(center: Vector3, size: Vector3, color: Color, axes := Basis.IDENTITY) -> void:
	var x := axes.x * size.x * 0.5
	var y := axes.y * size.y * 0.5
	var z := axes.z * size.z * 0.5
	for sign_x: int in [-1, 1]:
		var p := center + x * sign_x
		_quad(p-y-z, p-y+z, p+y+z, p+y-z, color)
		p = center + y * sign_x
		_quad(p-x-z, p+x-z, p+x+z, p-x+z, color)
		p = center + z * sign_x
		_quad(p-x-y, p-x+y, p+x+y, p+x-y, color)


func _beam(a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var axis := (b-a).normalized()
	var up := Vector3.RIGHT if absf(axis.y) > 0.99 else Vector3.UP
	_box((a+b)*0.5, Vector3(width, width, a.distance_to(b)), color, Basis.looking_at(axis, up))


func _solid(center: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.transform = _frame.translated_local(center)
	add_child(collision)


func _deck(corner: Vector3, width: float, depth: float, across: bool, landing := false) -> void:
	var length := width if across else depth
	var span := depth if across else width
	var forward := Vector3.RIGHT if across else Vector3.BACK
	var side := Vector3.BACK if across else Vector3.RIGHT
	var count := ceili(length / 0.42)
	var step := length / count
	_solid(corner + Vector3(width, -0.28, depth)*0.5, Vector3(width, 0.28, depth))
	for i: int in count:
		var center := corner + forward * (i+0.5)*step + side * span*0.5
		if across:
			center.y += 0.012
		var size := forward * (step-0.016) + side * (span + 0.14*sin(i*7.1))
		var grain := CEDAR.lerp(ROPE, 0.26+0.2*sin(i*4.2))
		_box(center - Vector3.UP*0.1, size + Vector3.UP*0.2, grain)
		for s: int in [-1, 1]:
			var pin := center + side*s*(span*0.5-0.32) + Vector3.UP*0.006
			_quad(pin-forward*0.045, pin+side*0.045, pin+forward*0.045, pin-side*0.045, IRONWOOD)
			var split := pin + forward*(0.1*sin(i*1.7)) + side*s*0.23
			_triangle(split-forward*0.022, split+forward*0.022, split-side*s*(0.42+0.28*cos(i*3.5)), grain.darkened(0.38))
	for edge: float in [0.18, span-0.18]:
		var foot := corner + side*edge
		_beam(foot + Vector3.DOWN*0.3, foot + forward*length + Vector3.DOWN*0.3, 0.26, IRONWOOD)
		var bays := ceili(length / 3.2)
		for i: int in bays+1:
			var p := foot + forward * (0.18 + (length-0.36)*i/bays)
			if landing and i == bays:
				var ruins: Node3D = get_parent().ruins
				var post: Node3D = ruins._module(self, preload("res://levels/landing_post.glb"), p, preload("res://levels/quay.tres"))
				ruins.inlay(post, ruins.Mark.ANSWER, Transform3D(Basis(Vector3.RIGHT, PI/2), Vector3(0,0.34,0.25)), 0.42)
				continue
			if across and (p.x < 193 or (edge < 1 and (p.x > 198 and p.x < 204 or p.x > 207))):
				continue
			# Weather-darkened piles, with a bleached cut end and two turns of rope.
			var cap := p + Vector3.UP*(0.49+0.08*sin(i*4.3+edge))
			_beam(p + Vector3.DOWN*2.6, p, 0.33, IRONWOOD)
			_round(p, 0.19, 0.156, cap.y-p.y, TEAK, 6)
			_round(cap, 0.129, 0.123, 0.012, ROPE, 6)
			for drop: float in [0.13, 0.21]:
				_round(cap-Vector3.UP*drop, 0.192, 0.184, 0.067, ROPE if drop < 0.2 else CEDAR, 6)


func _block(center: Vector3, size: Vector3, color: Color) -> void:
	_box(center, size, color)
	_solid(center, size)


func _weave(at: Vector3, size: Vector2, motif: Stitch, tilt := Basis.IDENTITY) -> void:
	# Keep the sampling footprint inside the matching quarter of the cloth sheet.
	var tile := Vector2(motif%2, motif/2)*0.5
	for uv: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
		_cloth_faces.set_uv(tile + Vector2.ONE*0.006 + uv*0.488)
		var xy := (uv-Vector2.ONE*0.5)*size
		_cloth_faces.add_vertex(_frame * (at + tilt * Vector3(xy.x, -xy.y, 0)))


func _planter(at: Vector3, dye: Color) -> void:
	_round(at, 0.19, 0.34, 0.31, dye)
	_round(at+Vector3.UP*0.29, 0.37, 0.37, 0.07, ROPE)
	var root := at+Vector3.UP*0.35
	for i: int in 11:
		var dir := Vector3.BACK.rotated(Vector3.UP, i*2.4)
		var bend := root+dir*0.29+Vector3.UP*(0.34+0.12*sin(i))
		var wing := dir.cross(Vector3.UP)*0.13
		var tip := root+dir*(0.51+0.15*sin(i*3))+Vector3.UP*(0.07+0.42*cos(i*4))
		_quad(root, bend-wing, tip, bend+Vector3.UP*0.07, LEAF)
		_quad(root, bend+wing, tip, bend+Vector3.UP*0.07, Color("26794a"))
		if i%3 == 0:
			_round(bend, 0.035, 0.12, 0.17, POPPY if i%2 else STRAW, 5)


func _bay(side: int, paint: Color, style: int) -> void:
	# The wall bows out over the deck. The sill and hood follow the same arc.
	var center := Vector3(side*3.85, 0, 4.76)
	var depth := [0.62, 0.94, 0.46, 0.78][style] as float
	var prev := center+Vector3.LEFT*1.4
	for j: int in range(1, 13):
		var angle := PI*j/12
		var p := center+Vector3(-1.4*cos(angle), 0, depth*sin(angle))
		_quad(prev, p, p+Vector3.UP*4.85, prev+Vector3.UP*4.85, paint.lightened(0.035*(j%2)))
		for h: float in [0.23,1.31,3.8,4.78]:
			_beam(prev+Vector3.UP*h, p+Vector3.UP*h, 0.12, TEAK if h < 3.8 else IRONWOOD)
		var lip := Vector3(0,-0.39,0.45)
		var a := prev+Vector3.UP*4.22
		var b := p+Vector3.UP*4.22
		_quad(a,b,b+lip,a+lip, ROPE if j%2 else CEDAR)
		_quad(a+lip,b+lip,b+lip-Vector3.UP*0.11,a+lip-Vector3.UP*0.11,IRONWOOD)
		_triangle(center+Vector3.UP*4.85, prev+Vector3.UP*4.85, p+Vector3.UP*4.85, TEAK)
		prev = p
	if style == 1:
		# Folded wooden shutters instead of a second matching porthole.
		var pane := center+Vector3(0,2.54,depth+0.03)
		_box(pane, Vector3(1.55,2.03,0.36), IRONWOOD)
		for j: int in 8:
			_box(pane+Vector3(0,0.22*(j-3.5),0.21), Vector3(1.33,0.23,0.14), CEDAR, Basis(Vector3.RIGHT,-0.44))
		for s: int in [-1,1]:
			_box(pane+Vector3(0,s*0.99,0.17), Vector3(1.93,0.16,0.36), ROPE)
		return
	var eye := center+Vector3(0,2.54,depth+0.035)
	var size := Vector3(1.08 if style == 2 else 0.9, 0.63 if style == 2 else 1.0, 0)
	for i: int in 24:
		var a := Vector3.UP.rotated(Vector3.BACK,i*TAU/24)*size
		var b := Vector3.UP.rotated(Vector3.BACK,(i+1)*TAU/24)*size
		_triangle(eye, eye+a, eye+b, INK)
		_quad(eye+a,eye+b,eye+b+Vector3.FORWARD*0.47,eye+a+Vector3.FORWARD*0.47,TEAK)
		_beam(eye+a,eye+b,0.15,ROPE if i%6 else STRAW)
		if i%(4 if style == 2 else 6) == 0:
			_beam(eye,eye+a,0.061,CEDAR)
	if style == 0:
		_compass(eye+Vector3.BACK*0.042)
	else:
		_box(eye,Vector3.ONE*0.21,STRAW,Basis(Vector3.BACK,PI/4))
		_planter(center+Vector3(0,0.92,depth+0.22), TEAK)
		_box(center+Vector3(0,0.84,depth+0.12),Vector3(1.37,0.16,0.69),IRONWOOD)


func _room(frame: Transform3D, color: Color, kind: House, upstairs := false, plot := 0) -> void:
	# Local +Z faces the pier. The deck is also the floor, so there is no sill to catch a foot on.
	_frame = frame
	var plaster := SHELL.lerp(color, 0.09)
	var trim := STRAW if kind in [House.WORKSHOP, House.LOOKOUT] else SHELL
	var motif := Stitch.COMPASS
	if kind == House.HOME:
		match plot:
			136, 145: motif = Stitch.GUAVA
			139, 142: motif = Stitch.HAMMER
			149, 153: motif = Stitch.COMPASS if upstairs else Stitch.FISH
			157: motif = Stitch.COMPASS
			161: motif = Stitch.FISH if upstairs else Stitch.GUAVA
			164: motif = Stitch.FISH
	for side: int in [-1, 1]:
		var paint := BERRY if kind == House.MARKET and side > 0 else color
		_block(Vector3(side*3.85, 2.5, 4.65), Vector3(2.9, 5, 0.3), paint)
		for x: float in [2.51, 5.1]:
			var post := Vector3(side*x, 0, 4.65)
			_box(post+Vector3.UP*2.5, Vector3(0.22, 5, 0.55), IRONWOOD)
			for h: float in [0.28, 0.4, 3.62, 3.74, 4.65]:
				_box(post+Vector3.UP*h, Vector3(0.26, 0.085, 0.59), ROPE)
		for h: float in [0.38, 1.06, 3.94, 4.78]:
			_box(Vector3(side*3.84, h, 4.65), Vector3(2.6, 0.13, 0.42), TEAK)
		for j: int in 5:
			var p := Vector3(side*3.83+(j-2)*0.44, 0.73, 4.82)
			_box(p, Vector3(0.23, 0.23, 0.06), trim, Basis(Vector3.BACK, PI/4))
		# Keep the approved wall collider. The fixed low rail and mullions frame a view, not a passage.
		_solid(Vector3(side*5.15, 2.5, 0), Vector3(0.3, 5, 9))
		_frame = frame.rotated_local(Vector3.UP, -side*PI/2)
		_box(Vector3(0, 0.59, -5.15), Vector3(9, 1.18, 0.3), paint)
		_box(Vector3(0, 4.5, -5.15), Vector3(9, 1, 0.3), plaster)
		for end: int in [-1, 1]:
			_box(Vector3(end*3.6, 2.59, -5.15), Vector3(1.8, 2.82, 0.3), plaster)
			_box(Vector3(end*2.7, 2.5, -5.15), Vector3(0.2, 5, 0.52), TEAK)
			_box(Vector3(end*0.9, 2.6, -5.15), Vector3(0.105, 2.9, 0.16), IRONWOOD)
			_beam(Vector3(end*2.7, 3.32, -5), Vector3(end*2.04, 4, -5), 0.14, TEAK)
			for slat: int in 8:
				_box(Vector3(end*3.46, 1.4+slat*0.33, -5.39), Vector3(1.25, 0.32, 0.09), paint.lightened(0.06*(slat%2)), Basis(Vector3.RIGHT, 0.34))
		for h: float in [0.18, 1.16, 4.0]:
			_box(Vector3(0, h, -5.15), Vector3(9, 0.17, 0.64), TEAK)
		_box(Vector3(0, 1.28, -5.15), Vector3(5.6, 0.08, 0.66), ROPE)
		_frame = frame
		_block(Vector3(side*3.65, 2.5, -4.65), Vector3(3.3, 5, 0.3), plaster)
		_box(Vector3(side*4.88, 4.82, 0), Vector3(0.24, 0.36, 9), TEAK)
		_box(Vector3(side*4.85, 2.5, -4.39), Vector3(0.29, 5, 0.29), TEAK)
		_box(Vector3(side*2.04, 2.5, -4.48), Vector3(0.18, 5, 0.34), TEAK)
		for j: int in 5:
			_box(Vector3(side*3.45, 0.14+j*0.27, -4.46), Vector3(2.7, 0.255, 0.1), paint.lightened(j%2*0.08))
		_box(Vector3(side*3.46, 1.42, -4.32), Vector3(2.75, 0.14, 0.48), CEDAR)
		if kind == House.MARKET:
			var emblem := Stitch.FISH if side < 0 else Stitch.GUAVA
			_weave(Vector3(side*3.8, 2.56, 4.83), Vector2.ONE*2.07, emblem)
			_weave(Vector3(side*3.44, 2.98, -4.39), Vector2.ONE*2.14, emblem)
		elif kind == House.WORKSHOP:
			for cross: int in [-1, 1]:
				_beam(Vector3(side*3.8+cross, 1.19, 4.88), Vector3(side*3.8-cross, 3.77, 4.88), 0.25, IRONWOOD)
				for h: float in [1.26,3.7]:
					_box(Vector3(side*3.8+cross, h, 5.03), Vector3.ONE*0.155, STRAW, Basis(Vector3.BACK, PI/4))
			if side == (-1 if plot == 139 else 1):
				var hub := Vector3(side*3.8, 2.48, 5.11)
				_compass(hub)
				for tooth: int in 12:
					var axes := Basis(Vector3.BACK, tooth*TAU/12)
					_box(hub+axes.y*0.78, Vector3(0.21,0.26,0.19), STRAW, axes)
		elif kind == House.HOME or (kind == House.LOOKOUT and side < 0):
			var style := (ROOFS.keys().find(plot)+int(upstairs)*2+int(side > 0))%4 if plot else 0
			if side > 0 and motif == Stitch.FISH:
				_weave(Vector3(3.81,2.52,4.86),Vector2(2.16,2.34),motif)
				for k: int in 7:
					var end := Vector3(2.87+k*0.31,1.37,4.9)
					_beam(end,end-Vector3.UP*(0.29+0.12*cos(k*2)),0.047,ROPE)
			else:
				_bay(side, paint, style)
			if side < 0 and motif == Stitch.GUAVA:
				for j: int in 3:
					var pot := Vector3(-4.72+j*0.86,2.3+0.48*sin(j*2),6.1)
					_beam(pot,Vector3(pot.x,4.42,5.26),0.038,ROPE)
					_planter(pot, BERRY if j == 1 else TEAK)
		# Bent knees and a laminated arch carry the lintel outside the clear entrance.
		var spring := 2.55+0.3*motif
		var previous := Vector3(side*2.53, spring, 5.04)
		for segment: int in range(1, 9):
			var angle := segment*PI/16
			var curve := sin(angle) if motif != Stitch.HAMMER else minf(1.0,1.75*(1.0-cos(angle)))
			var tip := Vector3(side*2.53*cos(angle), spring+(4.18-spring)*curve, 5.04)
			_beam(previous, tip, 0.29, IRONWOOD)
			_beam(previous+Vector3.BACK*0.15, tip+Vector3.BACK*0.15, 0.084, trim)
			_quad(previous, tip, Vector3(tip.x,4.63,4.93), Vector3(previous.x,4.63,4.93), paint)
			previous = tip
		var hook := Vector3(side*2.75, 3.7, 5.47)
		_beam(hook,Vector3(side*2.5,4.12,4.68),0.1,TEAK)
		_beam(hook,hook-Vector3.UP*0.52,0.036,ROPE)
		_round(hook-Vector3.UP*0.93,0.14,0.24,0.42,STRAW,8)
		_round(hook-Vector3.UP*0.52,0.29,0.08,0.15,IRONWOOD,8)
		_round(hook-Vector3.UP*1.02,0.1,0.2,0.1,TEAK,8)
	_block(Vector3(0, 4.45, 4.65), Vector3(4.8, 1.1, 0.3), TEAK)
	_box(Vector3(0, 4.91, 4.77), Vector3(10.75, 0.26, 0.56), IRONWOOD)
	_box(Vector3(0, 4.75, 4.99), Vector3(10.62, 0.09, 0.14), trim)
	# A high open transom frames the view without leaving a player-sized escape route.
	_block(Vector3(0, 0.7, -4.65), Vector3(4, 1.4, 0.3), plaster)
	_block(Vector3(0, 3.95, -4.65), Vector3(4, 2.1, 0.3), plaster)
	_box(Vector3(0, 2.95, -4.65), Vector3(4.2, 0.15, 0.54), TEAK)
	_box(Vector3(0, 0.16, -4.47), Vector3(10, 0.32, 0.17), TEAK)
	_box(Vector3(0, 4.65, -4.47), Vector3(10, 0.28, 0.26), IRONWOOD)
	_box(Vector3(0, 1.4, -4.65), Vector3(4.3, 0.15, 0.65), TEAK)
	_block(Vector3(0, 5.12, 0), Vector3(10.6, 0.24, 9.6), CEDAR)
	for z: int in [-4, 0, 4]:
		_box(Vector3(0, 4.85, z), Vector3(10, 0.3, 0.27), TEAK)
		for side: int in [-1,1]:
			_beam(Vector3(side*5,3.65,z), Vector3(side*3.86,4.8,z),0.21,IRONWOOD)
	if upstairs:
		# Exposed ribs carry the projecting balcony instead of a solid storey of wood.
		for j: int in 9:
			var rib := Vector3((j-4)*1.24, 5.31, 4.65)
			_beam(rib, rib+Vector3(0, 1.26, 2.42), 0.23, IRONWOOD)
			_box(rib+Vector3(0, 1.17, 1.51), Vector3(0.29, 0.25, 2.37), CEDAR)
			_box(rib+Vector3(0, 1.17, 2.66), Vector3(0.32, 0.32, 0.12), STRAW)
		for j: int in 4:
			_box(Vector3(0, 5.42+j*0.32, 0), Vector3(10.3, 0.31, 9.24), color if j%2 else TEAK)
		if plot in [145,149,161]:
			# Shade the bench with a side sail, leaving the stairs and doorway open.
			var side := -1 if plot == 145 else 1
			for i: int in 10:
				var a := Vector3(side*(1.46+i*0.37),5.46,5.11)
				var b := a+Vector3.RIGHT*side*0.37
				var edge := Vector3(0,-1.18,2.11)
				var seam := edge*0.5-Vector3.UP*0.3
				var dye := SHELL if i%3 == 0 else color
				_quad(a,b,b+seam,a+seam,dye)
				_quad(a+seam,b+seam,b+edge,a+edge,dye)
				_triangle(a+edge,b+edge,(a+b)*0.5+edge-Vector3.UP*0.31,dye)
			_beam(Vector3(side*1.46,4.28,7.22),Vector3(side*5.16,4.28,7.22),0.13,IRONWOOD)
			_beam(Vector3(side*1.46,4.28,7.22),Vector3(side*1.46,6.45,7.16),0.055,ROPE)
			_beam(Vector3(side*5.16,4.28,7.22),Vector3(side*5.1,3.48,6.3),0.14,TEAK)
	else:
		if kind == House.MARKET:
			_canopy(Crown.PROW, 3.2, 0.0, JADE)
		elif kind == House.LOOKOUT:
			_canopy(Crown.BEACON, 3.7, 0.0, INDIGO)
		else:
			var roof: Array = ROOFS[plot]
			_canopy(roof[0], roof[1], roof[2], roof[3])
	_frame = frame
	match kind:
		House.MARKET:
			_block(Vector3(2.25, 0.42, 1.95), Vector3(2.8, 0.84, 0.94), TEAK)
			_box(Vector3(2.25, 0.49, 2.43), Vector3(2.79, 0.53, 0.04), LEAF)
			for i: int in 3:
				var basket := Vector3(2.55+i*0.87, 1.49, -4.24)
				_round(basket, 0.22, 0.35, 0.34, ROPE)
				for j: int in 3:
					_round(basket+Vector3.UP*(0.05+j*0.12), 0.26+j*0.045, 0.27+j*0.045, 0.04, BERRY if j == 1 else TEAK)
					_guava(basket+Vector3((j-1)*0.18, 0.39, 0.08 if j == 1 else -0.06), i+j)
			for i: int in 7:
				var cork := Vector3(-3.8+(i-3)*0.35, 1.25+0.045*(i-3)**2, 4.98)
				_beam(cork, Vector3(cork.x, 1.98, 4.84), 0.025, ROPE)
				_round(cork, 0.07, 0.14, 0.13, POPPY)
				_round(cork+Vector3.UP*0.13, 0.14, 0.07, 0.13, SHELL)
			_crate(Vector3(3, 0.84, 1.95))
			_catch(Vector3(-3.25, 0, -3.4))
			_frame = frame.translated_local(Vector3(0, 1.45, 2.5)).scaled_local(Vector3(1.25, 1, 1))
			_market_canvas()
		House.LOOKOUT:
			_block(Vector3(2.2, 0.5, 2.4), Vector3(1.1, 1, 2.4), TEAK)
			_box(Vector3(2.2, 1.02, 2.4), Vector3(0.94, 0.04, 1.7), SHELL)
			_weave(Vector3(3.8, 2.53, 4.83), Vector2.ONE*2.12, Stitch.COMPASS)
			_weave(Vector3(0, 0.025, -0.8), Vector2.ONE*3.45, Stitch.COMPASS, Basis(Vector3.RIGHT, -PI/2))
			for side: int in [-1, 1]:
				_compass(Vector3(side*3.4, 3.24, -4.44))
				for i: int in 5:
					var roll := Vector3(side*(2.53+i*0.32), 1.49, -4.24)
					_round(roll, 0.12, 0.12, 0.66+0.19*sin(i*4), SHELL)
					_round(roll+Vector3.UP*0.31, 0.13, 0.13, 0.1, INDIGO)
			for i: int in 7:
				_box(Vector3(2.18+0.21*sin(i), 1.046, 1.76+0.2*i), Vector3(0.12, 0.01, 0.09), JADE, Basis(Vector3.UP, i))
			var mast := Vector3.UP*11.65
			_beam(mast, mast+Vector3.UP*1.72, 0.11, IRONWOOD)
			_round(mast+Vector3.UP*1.66, 0.14, 0.03, 0.25, STRAW)
			for i: int in 5:
				var a := mast+Vector3(i*0.36, 1.57-i*0.045, sin(i)*0.24)
				var b := mast+Vector3((i+1)*0.36, 1.57-(i+1)*0.045, sin(i+1)*0.24)
				_quad(a, b, b+Vector3.DOWN*(4-i)*0.13, a+Vector3.DOWN*(5-i)*0.13, SHELL if i == 1 else POPPY)
		House.WORKSHOP:
			_weave(Vector3(-3.43, 3.15, -4.39), Vector2.ONE*2.23, Stitch.HAMMER)
			_weave(Vector3(0, 4.32, 4.85), Vector2(1.07, 0.82), Stitch.HAMMER)
			_tool_rack(Vector3(3.5, 2.95, -4.48))
			for i: int in 6:
				var spool := Vector3(2.37+0.41*i, 1.49, -4.27)
				_round(spool, 0.15, 0.15, 0.41, IRONWOOD)
				_round(spool+Vector3.UP*0.06, 0.18, 0.18, 0.29, STRAW if i%2 else CEDAR)
		House.HOME:
			_block(Vector3(-3.8, 0.4, -1), Vector3(1.5, 0.8, 3.2), TEAK)
			_block(Vector3(3.7, 0.45, 0), Vector3(1.6, 0.9, 2.4), CEDAR)
			_box(Vector3(-3.8, 0.83, -1), Vector3(1.48, 0.1, 3.18), SHELL)
			_box(Vector3(-3.8, 0.96, -2.15), Vector3(1.13, 0.19, 0.58), ROPE, Basis(Vector3.UP, 0.09))
			_box(Vector3(-3.8, 0.9, -0.52), Vector3(1.54, 0.08, 2.16), color)
			for z: float in [-1.38, -1.21, 0.34]:
				_box(Vector3(-3.8, 0.95, z), Vector3(1.54, 0.03, 0.07), SHELL)
			_weave(Vector3(-3.44, 2.97, -4.38), Vector2.ONE*2.05, motif)
			match motif:
				Stitch.FISH:
					for j: int in 5:
						var buoy := Vector3(2.48+j*0.47,2.39+0.3*cos(j*1.5),-4.25)
						_beam(buoy,Vector3(buoy.x,4.61,-4.4),0.04,ROPE)
						_round(buoy,0.08,0.2,0.29,POPPY)
						_round(buoy+Vector3.UP*0.29,0.2,0.07,0.24,SHELL)
				Stitch.COMPASS:
					_compass(Vector3(3.46, 2.84, -4.42))
				Stitch.HAMMER:
					_tool_rack(Vector3(3.5, 2.77, -4.46))
				Stitch.GUAVA:
					for i: int in 3:
						_planter(Vector3(2.58+0.86*i,1.49,-4.19),color)
			_weave(Vector3(-1.41, 0.025, -0.68), Vector2.ONE*2.54, motif, Basis(Vector3.RIGHT, -PI/2))
			_round(Vector3(3.75, 0.9, -0.45), 0.22, 0.45, 0.21, TEAK)
			for i: int in 4:
				_guava(Vector3(3.75+0.21*cos(i*1.57), 1.19, -0.45+0.21*sin(i*1.57)), i)
	_frame = frame


func _stilts(at: Vector3, yaw: float, color: Color) -> void:
	_frame = Transform3D(Basis(Vector3.UP, yaw), at)
	_deck(Vector3(-3, 0, -3), 6, 7, false)
	for x: int in [-1, 1]:
		_beam(Vector3(x*2.8, -1.8, 3.8), Vector3(0, -0.32, 3.8), 0.18, TEAK)
		_beam(Vector3(x*2.8, -1.8, 3.8), Vector3(x*2.8, -0.32, 1.4), 0.2, CEDAR)
		_beam(Vector3(x*2.8, 0, 3.8), Vector3(x*2.8, 1.1, 3.8), 0.18, TEAK)
		_beam(Vector3(x*2.8, 1, 3.8), Vector3(x*2.28, 1, 2.1), 0.14, ROPE)
	# Only the remote stilt houses without a landing are solid scenery.
	_solid(Vector3(0, 1.6, 0), Vector3(4.6, 3.2, 4.2))
	_box(Vector3(0,2.71,0), Vector3(4.62,0.09,4.22), TEAK)
	for angle: float in [0.0, PI/2, PI, -PI/2]:
		_frame.basis = Basis(Vector3.UP, yaw+angle)
		var face := 2.1 if angle == 0 or angle == PI else 2.3
		var half := 4.4 - face
		for i: int in 9:
			var base := Vector3(0, i*0.3, face)
			var edge := Vector3.RIGHT*half
			var lip := Vector3(0, 0.3, -0.035)
			var paint := color.lightened(0.065*(i%3)) if i > 0 else TEAK
			_quad(base-edge, base+edge, base+edge+lip, base-edge+lip, paint)
			_quad(base-edge, base+edge, base+edge+Vector3.FORWARD*0.035, base-edge+Vector3.FORWARD*0.035, IRONWOOD)
		_beam(Vector3(half, 0, face), Vector3(half, 3.02, face), 0.24, IRONWOOD)
		_beam(Vector3(half, 2.68, face), Vector3(half+0.59, 3.01, face+0.52), 0.16, TEAK)
		for s: int in [-1, 1]:
			_beam(Vector3(s*half, 1.98, face+0.04), Vector3(s*(half-0.64), 2.7, face+0.04), 0.14, TEAK)
		_box(Vector3(0, 0.25, face), Vector3(half*2, 0.21, 0.13), ROPE)
		_box(Vector3(0, 2.64, face), Vector3(half*2, 0.22, 0.2), IRONWOOD)
		var window := Vector3(1 if angle == 0 else 0, 1.64, face+0.03)
		_box(window, Vector3(1.35, 1.16, 0.08), INK)
		for s: int in [-1, 1]:
			_box(window + Vector3(0, s*0.58, 0), Vector3(1.6, 0.14, 0.29), CEDAR)
			_box(window + Vector3(s*0.27, 0, 0.06), Vector3(0.06, 1.1, 0.06), ROPE)
			for slat: int in 5:
				var p := window + Vector3(s*0.94, slat*0.21-0.51, 0.16)
				var slant := Vector3(0, 0.21, -0.12)
				var x := Vector3.RIGHT*0.21
				_quad(p-x, p+x, p+x+slant, p-x+slant, TEAK if slat%2 else CEDAR)
		_box(window + Vector3.BACK*0.1, Vector3(1.4, 0.08, 0.09), ROPE)
		for j: int in 7:
			if angle == 0 and j < 4:
				continue
			var p := Vector3((j-3)*0.54, 0.58, face+0.01)
			_quad(p+Vector3.LEFT*0.26, p+Vector3.UP*0.19, p+Vector3.RIGHT*0.26, p+Vector3.DOWN*0.19, SHELL)
			_triangle(p+Vector3.LEFT*0.26, p+Vector3.UP*0.19, p+Vector3(-0.21,0.19,0), STRAW)
	_frame.basis = Basis(Vector3.UP, yaw)
	_box(Vector3(-0.95, 1.14, 2.15), Vector3(1.45, 2.28, 0.14), IRONWOOD)
	for i: int in 5:
		_box(Vector3(-1.47+i*0.26, 1.07, 2.24), Vector3(0.24, 2.14, 0.08), CEDAR)
	for y: float in [0.36, 1.81]:
		_box(Vector3(-0.95, y, 2.29), Vector3(1.29, 0.12, 0.05), TEAK)
		for side: int in [-1, 1]:
			_box(Vector3(-0.95+side*0.52, y, 2.33), Vector3.ONE*0.068, IRONWOOD, Basis(Vector3.BACK, PI/4))
	for side: int in [-1, 1]:
		var jamb := Vector3(-0.95+side*0.73, 0, 2.22)
		_round(jamb, 0.106, 0.084, 2.29, TEAK, 6)
		for y: float in [0.2, 0.27, 1.93, 2.0, 2.07]:
			_round(jamb+Vector3.UP*y, 0.116, 0.117, 0.052, ROPE, 6)
	_box(Vector3(-0.56, 0.97, 2.34), Vector3.ONE*0.14, STRAW)
	var rise := 2.38 + 0.32*sin(at.x+at.z)
	_thatch(color, rise)


func _compass(center: Vector3) -> void:
	for i: int in 16:
		var a := Vector3.UP.rotated(Vector3.BACK, i*TAU/16)
		var b := Vector3.UP.rotated(Vector3.BACK, (i+1)*TAU/16)
		_triangle(center, center+a*0.71, center+b*0.71, INK)
		var rim := center+Vector3.BACK*0.13
		_quad(center+a*0.71, center+b*0.71, rim+b*0.64, rim+a*0.64, TEAK)
		_quad(rim+a*0.64, rim+b*0.64, rim+b*0.56, rim+a*0.56, STRAW if i%2 else ROPE)
		var tip := rim+(a if i%2 == 0 else b)*(0.53 if i%4 in [0,3] else 0.34)
		_triangle(rim, tip, rim+(b if i%2 == 0 else a)*0.15, SHELL if i%2 else STRAW)


func _tool_rack(center: Vector3) -> void:
	_box(center+Vector3(0,0.18,0.11), Vector3(1.55,0.15,0.14), TEAK)
	for i: int in 3:
		var p := center+Vector3((i-1)*0.47,0.19,0.22)
		_beam(p+Vector3.UP*0.16, p+Vector3.DOWN*(0.49+0.1*sin(i)), 0.084, ROPE)
		if i == 1:
			_box(p+Vector3.UP*0.16, Vector3(0.39,0.23,0.22), CEDAR)
		else:
			var tip := p+Vector3.DOWN*(0.44+0.1*sin(i))
			_quad(tip+Vector3.LEFT*0.05, tip+Vector3.RIGHT*0.05, tip+Vector3(0.13,-0.18,0), tip+Vector3(-0.13,-0.18,0), Color("95c7ce"))


func _market_canvas() -> void:
	for side: int in [-1,1]:
		_beam(Vector3(side*2.1, 1.86, 2.1), Vector3(side*2.1, 2.41, 3.91), 0.092, TEAK)
	_beam(Vector3(-2.33,2.41,3.91), Vector3(2.33,2.41,3.91), 0.1, IRONWOOD)
	for i: int in 11:
		var p := Vector3((i-5)*0.4, 2.48, 3.99)
		var x := Vector3.RIGHT*0.2
		var dye := POPPY if i%2 == 0 else SHELL
		var seam := p+Vector3(0,-0.035,-0.56)
		var top := p+Vector3(0,0.22,-1.69)
		_quad(top-x, top+x, seam+x, seam-x, dye)
		_quad(seam-x, seam+x, p+x, p-x, dye)
		var hem := p+Vector3(0,-0.22,0.07)
		_quad(p-x, p+x, hem+x, hem-x, dye)
		_triangle(hem-x, hem+x, hem+Vector3.DOWN*0.12, dye)


func _canopy(shape: Crown, rise: float, lean: float, dye: Color) -> void:
	# Loft overlapping courses from a soft-cornered eave to a round or boat-shaped ridge.
	var courses := ceili(rise*1.5)+1
	var last := PackedVector3Array()
	for row: int in courses+1:
		var t := float(row)/courses
		var ring := PackedVector3Array()
		var radius := 1.0-t
		if shape == Crown.SHELL:
			radius = sqrt(1.0-t*t)
		elif shape in [Crown.SPIRE, Crown.BEACON]:
			radius = pow(1.0-t, 1.7)
		for j: int in 64:
			var a := TAU*j/64
			var x := sin(a)
			var z := cos(a)
			var corner := pow(pow(x, 6)+pow(z, 6), -1.0/6.0)
			var width := 6.04*lerpf(corner, 1.0, t)*radius
			var p := Vector3(x*width, 5.11+rise*t, z*width*0.93)
			p.x += lean*t*t
			p.y += (0.23*cos(4*a)+0.08*sin(7*a))*radius
			match shape:
				Crown.PROW:
					p.x += 4.1*x*t
					p.y += 1.72*pow(x, 4)*t+0.5*x*x
				Crown.SADDLE:
					p.z += 3.2*z*t
					p.y += z*z*(0.42+1.18*t)
				Crown.FAN:
					p.x += 2.55*x*t
					p.y += x*lean*0.68*t+0.45*sin(3*a)*radius
				Crown.BEACON:
					p += Vector3(x,0,z)*1.44*t
			ring.append(p)
		if row > 0:
			for j: int in 64:
				var k := (j+1)%64
				var lip := Vector3(sin(j*TAU/64),0,cos(j*TAU/64))*0.28
				var a := last[j]+lip
				var b := last[k]+lip.rotated(Vector3.UP, TAU/64)
				var mid := (a+b)*0.5+Vector3.DOWN*(0.09+0.055*sin(j*37+row))
				var top := (ring[j]+ring[k])*0.5
				var reed := CEDAR.lerp(STRAW, 0.36+0.4*t)
				if row == 1 or row == courses or (row == 3 and shape != Crown.PROW):
					reed = dye
				reed = reed.lightened(0.08+0.085*cos(j*4.67+row))
				_quad(last[j], last[k], b, a, IRONWOOD)
				_triangle(a, b, mid, TEAK)
				_quad(a, mid, top, ring[j], reed)
				_quad(mid, b, ring[k], top, reed.darkened(0.14))
				if row == 1:
					var seat := Vector3(0.8,0,0.79)
					_quad(last[j],last[k],last[k]*seat+Vector3.UP*4.93,last[j]*seat+Vector3.UP*4.93,TEAK)
					if j%4 == 0:
						_beam(last[j]*seat+Vector3.UP*4.84, a, 0.16, IRONWOOD)
		last = ring
	var peak := Vector3(lean, 5.11+rise, 0)
	if shape == Crown.BEACON:
		_round(peak-Vector3.UP*0.18, 1.62, 1.57, 0.32, TEAK, 16)
		_round(peak, 1.29, 1.29, 1.62, STRAW, 16)
		for j: int in 12:
			var post := peak+Vector3.BACK.rotated(Vector3.UP, TAU*j/12)*1.36
			_beam(post, post+Vector3.UP*1.65, 0.15, IRONWOOD)
		_round(peak+Vector3.UP*1.55, 1.94, 1.94, 0.17, ROPE, 16)
		_round(peak+Vector3.UP*1.72, 2.08, 0.19, 1.38, dye, 16)
	elif shape in [Crown.SHELL, Crown.SPIRE]:
		_round(peak-Vector3.UP*0.12, 0.53, 0.23, 0.48, TEAK)
		_round(peak+Vector3.UP*0.36, 0.32, 0.04, 0.86, STRAW)
	else:
		for j: int in range(32) if shape == Crown.SADDLE else range(16,48):
			_beam(last[j], last[j+1], 0.28, ROPE if j%4 == 0 else IRONWOOD)


func _thatch(color: Color, rise: float) -> void:
	# Each course curls up at the hips. Its projecting hem folds back to the
	# preceding course so the roof stays closed even looking up from the dock.
	var corners := [Vector3(-1,0,1), Vector3(1,0,1), Vector3(1,0,-1), Vector3(-1,0,-1)]
	for tier: int in 4:
		for k: int in 4:
			var a: Vector3 = corners[k]
			var b: Vector3 = corners[(k+1)%4]
			var strips := 14 if k%2 == 0 else 10
			var foot := _roof_point(a, tier*0.25, rise)
			var lip := foot+a*0.26+Vector3.UP*0.17
			var crown := _roof_point(a, (tier+1)*0.25, rise)
			for j: int in range(1, strips+1):
				var dir := a.lerp(b, float(j)/strips)
				var next := _roof_point(dir, tier*0.25, rise)
				var tip := next+dir*0.26+Vector3.UP*(0.17+0.065*sin(j*PI*1.5) if j < strips else 0.17)
				var ridge := _roof_point(dir, (tier+1)*0.25, rise)
				var shade := CEDAR.lerp(STRAW, 0.38+tier*0.15+0.18*cos(j*2.3+tier))
				_quad(foot, next, tip, lip, TEAK if j%2 else IRONWOOD)
				_quad(lip, tip, ridge, crown, shade)
				foot = next
				lip = tip
				crown = ridge
	var peak := Vector3.UP*(2.55+rise)
	_beam(peak+Vector3.LEFT, peak+Vector3.RIGHT, 0.32, IRONWOOD)
	for s: int in [-1, 1]:
		var elbow := peak+Vector3(s*1.76,0.21,0)
		_beam(peak+Vector3.RIGHT*s*0.95, elbow, 0.32, color)
		_beam(elbow, elbow+Vector3(s*0.48,0.46,0), 0.29, color)
		_beam(elbow+Vector3(s*0.38,0.36,0), elbow+Vector3(s*0.52,0.5,0), 0.33, STRAW)


func _roof_point(dir: Vector3, t: float, rise: float) -> Vector3:
	var flare := 0.45*pow(dir.x*dir.z, 2)*(1.0-t)
	var y := 2.55+rise*(0.52*t+0.48*t*t)+flare
	return Vector3(dir.x*(3.02-1.68*t), y, dir.z*2.8*(1-t))


func _bunting(a: Vector3, b: Vector3) -> void:
	for p: Vector3 in [a, b]:
		_beam(Vector3(p.x, -1.2, p.z), p, 0.13, TEAK)
	var last := a
	for i: int in 9:
		var t := (i+1)/9.0
		var point := a.lerp(b, t) + Vector3.DOWN*0.64*sin(t*PI)
		_beam(last, point, 0.034, IRONWOOD)
		var tip := last.lerp(point, 0.5) + Vector3(0.13, -0.56, 0)
		_triangle(last, point, tip, [POPPY, STRAW, JADE, SHELL][i%4])
		last = point


func _catch(at: Vector3) -> void:
	for s: int in [-1, 1]:
		_beam(at + Vector3.RIGHT*s, at + Vector3(s, 1.91, 0), 0.11, TEAK)
	_beam(at + Vector3(-1.2, 1.73, 0), at + Vector3(1.2, 1.73, 0), 0.1, ROPE)
	for i: int in 5:
		var p := at + Vector3((i-2)*0.37, 1.4 + sin(i)*0.13, 0)
		_beam(p, Vector3(p.x, 1.73, p.z), 0.023, ROPE)
		var scales := Color("4797ad") if i%2 else Color("65bfba")
		_round(p+Vector3.DOWN*0.56, 0.028, 0.118, 0.17, SHELL)
		_round(p+Vector3.DOWN*0.39, 0.118, 0.104, 0.14, scales)
		_round(p+Vector3.DOWN*0.25, 0.104, 0.029, 0.19, scales.darkened(0.18))
		for side: int in [-1, 1]:
			_triangle(p+Vector3.DOWN*0.12, p+Vector3(0.13*side, 0.06, 0), p, POPPY)
			_triangle(p+Vector3.DOWN*0.36, p+Vector3(0.16*side, -0.22, 0), p+Vector3.DOWN*0.25, STRAW)
			_box(p + Vector3(0, -0.43, 0.09*side), Vector3.ONE*0.048, INK, Basis(Vector3.BACK, PI/4))
	_box(at + Vector3.UP*0.26, Vector3(1.75, 0.52, 0.76), CEDAR)
	for s: int in [-1, 1]:
		_box(at + Vector3(s*0.68, 0.26, 0), Vector3(0.12, 0.55, 0.8), IRONWOOD)
	_solid(at + Vector3.UP*0.88, Vector3(2, 1.76, 0.76))


func _crate(at: Vector3) -> void:
	_box(at + Vector3.UP*0.26, Vector3(0.94, 0.52, 0.73), TEAK)
	for j: int in 3:
		_box(at + Vector3.UP*(0.12+j*0.19), Vector3(1, 0.15, 0.77), CEDAR)
	for side: int in [-1,1]:
		_box(at + Vector3(side*0.39,0.31,0), Vector3(0.085,0.61,0.8), IRONWOOD)
		_box(at + Vector3(0,0.58,side*0.35), Vector3(1.03,0.1,0.09), ROPE)
	for j: int in 6:
		var fruit := at + Vector3((j%3-1)*0.29, 0.68, (j/3-0.5)*0.32)
		_guava(fruit, j)


func _guava(at: Vector3, index: int) -> void:
	var color := POPPY if index%2 else STRAW
	_round(at-Vector3.UP*0.13, 0.075, 0.14, 0.13, color.darkened(0.19))
	_round(at, 0.14, 0.085, 0.11, color)
	var stem := at + Vector3.UP*0.11
	var tip := Vector3.BACK.rotated(Vector3.UP, index*2.4)*0.19 + Vector3.UP*0.12
	var wing := tip.cross(Vector3.UP)*0.37
	_quad(stem, stem+tip*0.42+wing, stem+tip, stem+tip*0.5-wing, Color("78b732"))


func _round(base: Vector3, bottom: float, top: float, height: float, color: Color, sides := 10) -> void:
	var cap := base + Vector3.UP*height
	for i: int in sides:
		var a := Vector3.BACK.rotated(Vector3.UP, TAU*(i-0.5)/sides)
		var b := Vector3.BACK.rotated(Vector3.UP, TAU*(i+0.5)/sides)
		_quad(base+a*bottom, cap+a*top, cap+b*top, base+b*bottom, color)
		_triangle(cap, cap+a*top, cap+b*top, color)
		_triangle(base, base+b*bottom, base+a*bottom, color)


func _resident(home: Transform3D, job: Islander.Job, color: Color, variant: int) -> void:
	var porch := Node3D.new()
	porch.transform = home
	add_child(porch)
	var person := Islander.new()
	person.job = job
	person.clock = variant*1.37
	person.player = $"../../Player"
	porch.add_child(person)
	person.add_child(person.body)
	var skin: Color = [Color("b65a35"), Color("e39355"), Color("92412a")][variant%3]
	var hair := IRONWOOD if variant%3 else Color("3a2935")
	_frame = Transform3D.IDENTITY
	_begin()
	_round(Vector3.DOWN*0.24, 0.39, 0.3, 0.6, color)
	_round(Vector3.DOWN*0.15, 0.39, 0.38, 0.09, SHELL)
	_round(Vector3.UP*0.28, 0.36, 0.21, 0.12, STRAW)
	_round(Vector3.UP*0.37, 0.22, 0.35, 0.25, skin)
	_round(Vector3.UP*0.62, 0.35, 0.32, 0.29, skin)
	_round(Vector3.UP*0.81, 0.36, 0.28, 0.19, hair)
	for side: int in [-1, 1]:
		_box(Vector3(side*0.35, 0.62, 0), Vector3(0.1, 0.14, 0.09), skin)
		_box(Vector3(side*0.36, 0.54, 0.04), Vector3.ONE*0.09, STRAW)
	if job in [Job.FISH, Job.DELIVER]:
		_round(Vector3.UP*0.89, 0.61, 0.33, 0.13, STRAW)
		_round(Vector3.UP*1.02, 0.34, 0.3, 0.1, color)
		_round(Vector3.UP*1.12, 0.3, 0.09, 0.14, ROPE)
	else:
		_round(Vector3.UP*0.83, 0.38, 0.36, 0.12, color)
		_round(Vector3(0, 0.95, -0.12), 0.24, 0.16, 0.25, hair)
	_finish("Tunic", person.body)
	_begin()
	for side: int in [-1, 1]:
		_box(Vector3(side*0.13, 0, 0.32), Vector3(0.085, 0.13, 0.053), INK)
		_box(Vector3(side*0.13, 0.03, 0.35), Vector3.ONE*0.034, SHELL)
	_finish("Eyes", person.body)
	person.eyes = person.body.get_node("Eyes")
	person.eyes.position.y = 0.68
	if job == Job.DELIVER:
		var lift := _current_engine(porch, Vector3.RIGHT*2.48, true)
		person.basket = Node3D.new()
		lift.add_child(person.basket)
		var carrier := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.rings = 24
		ring.ring_segments = 6
		ring.inner_radius = 0.33
		ring.outer_radius = 0.41
		carrier.mesh = ring
		carrier.material_override = preload("res://levels/amber.tres")
		person.basket.add_child(carrier)
		_begin()
		_round(Vector3.ZERO, 0.29, 0.41, 0.29, CEDAR)
		for k: int in 16:
			var ray := Vector3.BACK.rotated(Vector3.UP, k*TAU/16)
			_beam(ray*0.29,ray*0.41+Vector3.UP*0.29,0.034,TEAK)
		_round(Vector3.UP*0.27, 0.43, 0.43, 0.06, ROPE)
		for j: int in 5:
			var fruit := Vector3.UP*0.31 + Vector3.BACK.rotated(Vector3.UP, j*TAU/5)*0.23
			_guava(fruit+Vector3.UP*0.06, j)
		_finish("Fruit", person.basket)
	for side: int in [-1, 1]:
		var foot := Node3D.new()
		foot.position.x = side*0.17
		person.add_child(foot)
		person.feet.append(foot)
		_begin()
		_round(Vector3.UP*0.09, 0.115, 0.14, 0.44, INK)
		_box(Vector3(0, 0.085, 0.06), Vector3(0.25, 0.17, 0.36), IRONWOOD)
		_finish("Boot", foot)
		var arm := Node3D.new()
		arm.position = Vector3(side*0.31, 0.25, 0)
		person.body.add_child(arm)
		person.arms.append(arm)
		_begin()
		var hand := Vector3(0, -0.14, 0.46)
		if job == Job.FISH:
			hand.x = -side*0.25
			if side == 1:
				var tip := Vector3(-0.31, 1.24, 2.7)
				var hook := Vector3(-0.31, SEA-0.87, 3.1)
				_beam(hand, tip, 0.055, TEAK)
				_beam(tip, hook, 0.016, SHELL)
				_box(hook, Vector3.ONE*0.18, POPPY)
		elif job == Job.MEND and side == 1:
			_beam(hand, hand+Vector3.BACK*0.41, 0.075, TEAK)
			_box(hand+Vector3.BACK*0.39, Vector3(0.2, 0.27, 0.15), INK)
		elif job == Job.WATCH:
			if side == -1:
				hand = Vector3(0.18, 0.32, 0.55)
				_box(hand+Vector3(0, 0.1, 0.1), Vector3(0.2, 0.2, 0.69), TEAK)
				_box(hand+Vector3(0, 0.1, 0.44), Vector3(0.26, 0.26, 0.12), STRAW)
				_box(hand+Vector3(0, 0.1, 0.51), Vector3(0.18, 0.18, 0.03), INK)
			else:
				hand = Vector3(0.1, -0.5, 0.06)
		_beam(Vector3.ZERO, hand, 0.15, skin)
		_beam(Vector3.ZERO, hand*0.42, 0.2, color)
		_box(hand, Vector3.ONE*0.18, skin)
		_finish("Hand", arm)


func _canoe(x: float, z: float, yaw: float, size: float, color: Color) -> void:
	_frame = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE*size), Vector3(x, SEA, z))
	for s: int in [-1, 1]:
		var last := Vector3(-3.6, 1.17, 0)
		for i: int in range(1, 13):
			var t := i/6.0-1.0
			var p := Vector3(3.6*t, 0.54+0.63*pow(t, 4), s*0.86*(1-t*t))
			var keel := Vector3(0.78, 0, 0.5)
			_quad(last, p, p*keel+Vector3.DOWN*0.45, last*keel+Vector3.DOWN*0.45, color)
			_quad(last, p, p+Vector3.UP*0.13, last+Vector3.UP*0.13, SHELL)
			_quad(last, p, p*Vector3(1, 1, 0), last*Vector3(1, 1, 0), TEAK)
			last = p
		_beam(Vector3(s*1.3, 0.64, 0), Vector3(s*1.3, 0.12, 2.1), 0.12, ROPE)
	_beam(Vector3(-2.38, 0.1, 2.1), Vector3(2.38, 0.1, 2.1), 0.25, CEDAR)
	_beam(Vector3(-1, 0.5, 0), Vector3(-1, 6.7, 0), 0.13, IRONWOOD)
	_beam(Vector3(-1, 1, 0), Vector3(3, 1.5, 0), 0.11, CEDAR)
	_triangle(Vector3(-1, 6.7, 0), Vector3(-1, 6.2, 0), Vector3(-2.3, 6.6, 0), POPPY)
	# Billowing triangular sail, with a woven diamond border between two stripes.
	for row: int in 10:
		for col: int in 8:
			var a := _cloth(col, row)
			var b := _cloth(col+1, row)
			var c := _cloth(col+1, row+1)
			var d := _cloth(col, row+1)
			if row == 1:
				_triangle(a, (a+b)/2, (d+a)/2, SHELL)
				_triangle(b, (b+c)/2, (a+b)/2, SHELL)
				_triangle(c, (c+d)/2, (b+c)/2, SHELL)
				_triangle(d, (d+a)/2, (c+d)/2, SHELL)
				_quad((a+b)/2, (b+c)/2, (c+d)/2, (d+a)/2, color)
			else:
				_quad(a, b, c, d, color if row in [0, 2, 6, 7, 9] else SHELL)


func _cloth(col: int, row: int) -> Vector3:
	var u := col / 8.0
	var v := row / 10.0
	return Vector3(-1+4*u*(1-v), 1+5.2*v+0.5*u*(1-v), 0.76*sin(u*PI)*(1-v))
