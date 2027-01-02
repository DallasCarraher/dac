extends Node3D
## The trail is measured in six-metre stretches. Each row is one section of the climb.

const SECTIONS := [
	"Ferry Lagoon", "Needle Point", "Jungle Basin", "The Old Quay",
	"Sunberry Grove", "The Hot Springs", "Windward Village", "Kite Ridge",
	"Orchard Ruins", "Ember Pass", "Cloud Gardens", "Beacon Head",
]
const LENGTH := 25
const FINISH := LENGTH * 12
# Both trails meet again ten stretches after each fork.
const FORKS := {25: "Tideglass Grotto", 114: "Amber Falls", 263: "Cloudspring Cavern"}
const SHOALS := [40, 96, 174, 280]
# Signed offsets from the shortcut to the longer walk around each landmark.
const CLEARINGS := {58: 15.0, 103: -13.0, 154: 17.0, 214: -15.0, 256: 14.0}
var loops := PackedFloat32Array()
var detours: Dictionary[int, PackedVector3Array]
# Index of first missing stretch and number of dummies needed to raise its bridge.
const BRIDGES := {4: 1, 37: 1, 79: 2, 94: 2, 128: 1, 172: 3, 206: 2, 244: 3, 284: 3}
const STEPS := [2, 15, 18, 22, 44, 53, 55, 64, 68, 89, 104, 110, 113, 120, 137, 151, 154, 157, 164, 167, 181, 189, 196, 214, 219, 221, 238, 254, 257, 260, 270, 277, 292, 295]
const SPIKES := [9, 26, 30, 33, 47, 59, 73, 85, 87, 100, 116, 133, 148, 160, 178, 183, 192, 199, 211, 224, 232, 242, 251, 266, 268, 274, 289, 297]
const VENTS := [50, 62, 71, 91, 106, 108, 123, 125, 135, 140, 142, 145, 162, 186, 194, 202, 216, 227, 229, 234, 236, 248, 262, 272, 279, 287]
const CREAM := Color("fff1be")
const CORAL := Color("ef4934")
const GOLD := Color("ffba26")
const TEAL := Color("164356")
const TURF := [Color("f6ce82"), Color("a6d94b"), Color("7aca58"), Color("efc67c"),
	Color("8ac44c"), Color("e9b675"), Color("b2d849"), Color("8ec76a"),
	Color("67b767"), Color("ce8762"), Color("96d575"), Color("b2dc54")]

var path: PackedVector3Array
var widths: PackedFloat32Array
var bridges: Dictionary[int, StaticBody3D]
var terrain := SurfaceTool.new()
var faces := PackedVector3Array()
var materials: Dictionary[Color, StandardMaterial3D]
var ruins := preload("res://levels/ferry_ruins.gd").new()
var grove := preload("res://levels/ferry_grove.gd").new()


func _ready() -> void:
	# Equal areas per turn leave room between switchbacks even near the summit.
	var angle := 0.0
	var height := 0.0
	for i: int in FINISH + 3:
		var radius := sqrt(185.0 * 185.0 - 110.0 * i)
		var bend := smoothstep(5, 18, i) * (6.0 * sin(i * 0.21) + 3.0 * sin(i * 0.47))
		# Cut into the shoreline behind the reef, then turn inland below the falls.
		var bay := smoothstep(6, 14, i) * (1.0 - smoothstep(14, 24, i))
		# Level the approach too: the lift bridge overlaps the bank by 90 cm.
		var climb := i - clampi(i-78, 0, 3)
		var basin := smoothstep(44, 65, i) * (1.0 - smoothstep(68, 90, climb))
		bend -= 14.0*bay + 21.0*basin
		if i >= 130 and i <= 171:
			bend = lerpf(bend, 9.0*sin((i-130)*0.16), smoothstep(130, 136, i)*(1.0-smoothstep(164, 171, i)))
		var loop := 0.0
		for center: int in CLEARINGS:
			# Long approaches to the ridge and shrine, a short turn off the raft at Sunberry.
			var reach := 5
			if center == 154:
				reach = 8 if i < center else 6
			elif center == 214 or center == 103:
				reach = 4 if i < center else 8
			if absi(i-center) < reach:
				loop = CLEARINGS[center] * (1.0 - smoothstep(0.0, reach, absi(i-center)))
		loops.append(loop)
		var point := Vector3.RIGHT.rotated(Vector3.UP, angle) * (radius + bend - loop*0.44)
		point.y = height - 17.0*basin
		path.append(point)
		widths.append(5.0 + 1.5 * sin(i * 0.35) + 3.0 * maxf(0, cos(i * TAU / LENGTH)) + 3.5*bay + 2.5*basin)
		angle += 6.0 / radius
		if i >= 18 and not BRIDGES.has(i) and not BRIDGES.has(i - 1):
			height += 0.27 + 0.22 * sin(i * 0.16)
		if i + 1 in STEPS:
			height += 1.1
	for start: int in SHOALS:
		# Stagger the inner landings, leaving the banks where they were.
		for j: int in [1, 2]:
			path[start+j] += heading(start+j).x * (1.1 if j == 1 else -1.1)
	terrain.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://levels/trail.gdshader")
	mat.set_shader_parameter("dirt", preload("res://levels/ochre.png"))
	mat.set_shader_parameter("grass", preload("res://levels/meadow.png"))
	mat.set_shader_parameter("stone", preload("res://levels/sandstone.png"))
	terrain.set_material(mat)
	add_child(grove)
	grove.reef()
	grove.basin(path)
	var previous := profile(0)
	for v: int in previous.size():
		previous[v].z += 10.0
	previous[4].z = 6.0
	previous[5].z = 6.0
	beach(previous)
	var corner := previous[3] + Vector3.RIGHT*5 + Vector3.DOWN*0.35
	quad(previous[3], corner, corner + Vector3.UP*7, previous[1], Color("995f46"), true)
	for i: int in path.size():
		var edge := profile(i)
		var zone := mini(i / LENGTH, SECTIONS.size() - 1)
		var grass: Color = TURF[zone]
		var rock := Color("a96f53") if zone < 6 else Color("687381")
		var gap := BRIDGES.has(i - 1) or BRIDGES.has(i - 2) or i-1 in SHOALS or i-2 in SHOALS or i-3 in SHOALS
		if gap:
			quad(previous[3], edge[3], edge[3]+Vector3.DOWN*8, previous[3]+Vector3.DOWN*8, rock, true)
		var cave := false
		for start: int in FORKS:
			if i >= start+2 and i <= start+8:
				cave = true
				grass = Color("273859")
				rock = Color("20273e")
		var low := Vector3.DOWN * (1.1 if i in STEPS else 0.0)
		var colors := [Color("76ac3f"), Color("48813c"), rock, grass, grass, grass, grass.darkened(0.17), rock.lightened(0.26), rock]
		for j: int in colors.size():
			# The beach replaces the outer shoulder up to the foot of the first step.
			if (j < 3 or not gap) and not (i <= 2 and j >= 5):
				var trail := j >= 3 and j <= 5 and not cave
				# Swimmers can reach the outside of the raised banks by the first bridge.
				var solid_face := j >= 2 and (j <= 5 or i <= 7)
				quad(previous[j], previous[j+1], edge[j+1] + low, edge[j] + low, colors[j], solid_face, j-3 if trail else -1, i)
			if i in STEPS:
				quad(edge[j]+low, edge[j+1]+low, edge[j+1], edge[j], rock, j >= 3 and j <= 5)
			if j >= 3 and j <= 5 and (BRIDGES.has(i) or BRIDGES.has(i-2) or i in SHOALS or i-3 in SHOALS):
				quad(edge[j], edge[j+1], edge[j+1]+Vector3.DOWN*8, edge[j]+Vector3.DOWN*8, rock, true)
		if i < FINISH and not gap and not cave:
			grove.plant(i, path[i], edge, previous, low, i not in FORKS and i not in SHOALS and i not in BRIDGES)
		previous = edge
		if i in FORKS:
			grotto(i)
		if i in SHOALS:
			for j: int in 4:
				if i in [96, 280] and j == 2:
					var raft: AnimatableBody3D = preload("res://moving_platform/moving_platform.tscn").instantiate()
					var drift := heading(i+j).x * 1.6
					raft.position = path[i+j] - drift * 0.5
					raft.travel = drift
					raft.get_node("Mesh").hide()
					var deck := BoxShape3D.new()
					deck.size = Vector3(4.2, 0.5, 4.2)
					raft.get_node("Collision").shape = deck
					ruins._module(raft, preload("res://levels/reef_raft.glb"), Vector3.ZERO, preload("res://levels/quay.tres"))
					ruins.inlay(raft, ruins.Mark.CURRENT, Transform3D(heading(i+j), Vector3.DOWN*0.06), 1.65)
					add_child(raft)
				else:
					islet(path[i+j], 2.55 if j in [0, 3] else 2.25)
		if BRIDGES.has(i):
			bridge(i)
		if i in SPIKES or i in VENTS:
			hazard(i)
		if i in CLEARINGS:
			landmark(i)
	grove.finish()
	grove.cove(corner)
	terrain.generate_normals()
	var mountain := MeshInstance3D.new()
	mountain.mesh = terrain.commit()
	add_child(mountain)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	solid(self, shape, Vector3.ZERO)
	lighthouse()
	add_child(ruins)
	add_child(preload("res://levels/ferry_village.gd").new())


func beach(rear: PackedVector3Array) -> void:
	var step := profile(2)
	var foot := step[6] - Vector3.UP*1.1
	# Each inland anchor pairs with a point below the surf. The longer arc around
	# the palm forms a spit, with shallow scoops on either side of it.
	var inland := PackedVector3Array([rear[3], rear[4], rear[5], profile(0)[5], profile(1)[5], step[5] - Vector3.UP*1.1])
	var sea := PackedVector3Array([Vector3(176,-1,15), Vector3(184,-1,10.8),
		Vector3(193,-1,14), Vector3(193,-1,1), Vector3(196,-1,-6), foot + Vector3(2,-1,0)])
	for i: int in range(inland.size()-1):
		var a := inland[i]
		var b := sea[i]
		var inner := a.lerp(b, 0.48).slide(Vector3.UP)
		for j: int in range(1, 17):
			var t := j/16.0
			var d := inland[i].lerp(inland[i+1], t)
			var c := sea[i].cubic_interpolate(sea[i+1], sea[maxi(0,i-1)], sea[mini(i+2,sea.size()-1)], t)
			var ripple := 0.34*sin(c.x*1.4 + c.z) + 0.15*sin(c.z*2.4 - c.x*2.1)
			c += (c-d).slide(Vector3.UP).normalized()*ripple*sin(PI*t)
			# Keep dry sand level until the last few metres, including under the pier.
			var next := d.lerp(c, 0.48).slide(Vector3.UP)
			if i == inland.size()-2:
				next = next.lerp(foot, smoothstep(0.55, 1.0, t))
			quad(a, inner, next, d, TURF[0], true, 1)
			quad(inner, b, c, next, TURF[0], true, 1)
			# Continue below foot depth so a returning swimmer meets a slope, not a lip.
			var seabed := b + (b-inner).slide(Vector3.UP).normalized()*3.0 + Vector3.DOWN*1.5
			var next_bed := c + (c-next).slide(Vector3.UP).normalized()*3.0 + Vector3.DOWN*1.5
			quad(b, seabed, next_bed, c, TURF[0], true, 1)
			quad(seabed, seabed + Vector3.DOWN*5, next_bed + Vector3.DOWN*5, next_bed, TURF[0], true, 1)
			inner = next
			a = d
			b = c


func heading(i: int) -> Basis:
	var forward := path[i+1] - path[i]
	forward.y = 0
	return Basis.looking_at(forward)


func loop_point(i: int) -> Vector3:
	return path[i] + path[i].slide(Vector3.UP).normalized() * loops[i]


func profile(i: int) -> PackedVector3Array:
	var p := path[i]
	var right := Vector3(p.x, 0, p.z).normalized()
	# Undulating shoulders framing the flat landing strip; keep the outer jump line intact.
	var cliff := p - right * (widths[i] + 1.1 + sin(i*1.63) - minf(0, loops[i]))
	var village := smoothstep(130, 135, i) * (1.0 - smoothstep(165, 171, i))
	# Leave room for the rear walls and the trees growing against the rock.
	cliff -= right * (22.0*village)
	cliff.y += 0.27 + 0.25*sin(i*1.14)
	var rim := p + right * (widths[i] + maxf(0, loops[i]))
	var top := cliff + Vector3.UP * (6.3 + 3.0 * sin(i * 0.49) + 1.2*cos(i*1.8)) - right * (2.7+sin(i))
	top.y += 15.0*village + 17.0*smoothstep(45, 60, i)*(1.0-smoothstep(74, 94, i))
	var ledge := rim + Vector3.DOWN * (0.42 + sin(i*2.2)*0.14)
	var bank := ledge + right * (1.35*sin(i*1.32)-0.5) + Vector3.DOWN * (2.2+0.85*sin(i))
	if i < 18:
		bank = rim + right * (3.0 + sin(i*2.3)) + Vector3.DOWN * (rim.y + 1.35)
	return [top - right * minf(65, cliff.length()), top, top + Vector3.DOWN * 1.2, cliff,
		p - right * (1.9 + sin(i) * 0.32), p + right * (1.95 + cos(i) * 0.27), rim,
		ledge, bank, Vector3(rim.x, -7 if i < 10 else -4, rim.z)]


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, collision: bool, lane: int = -1, row: int = 0) -> void:
	var points := PackedVector3Array([a, d, b, b, d, c])
	if collision:
		faces.append_array(points)
	terrain.set_color(color.srgb_to_linear())
	for point: Vector3 in points:
		# Signed distance across the track lets the shader blend a meandering dirt path.
		var u := 2.0*lane - (3.0 if point == a or point == d else 1.0)
		terrain.set_uv(Vector2(u, 1.0 if lane >= 0 else 0.0))
		var i := row if point == c or point == d else maxi(0, row-1)
		var offset := point - path[i]
		var lateral := Vector2(offset.x, offset.z).length() * signf(u)
		terrain.set_uv2(Vector2(lateral, loops[i]))
		terrain.add_vertex(point)


func islet(at: Vector3, radius: float) -> void:
	var shape := CylinderShape3D.new()
	shape.height = 2.0
	shape.radius = radius
	solid(self, shape, at + Vector3.DOWN)
	# Keep the jump surface round; erode the lip and flare the rock below it.
	var rim := PackedVector3Array()
	var lip := PackedVector3Array()
	for j: int in 16:
		var dir := Vector3.RIGHT.rotated(Vector3.UP, TAU*j/16)
		var variation := sin(j*2.1+at.x)
		rim.append(at + dir * (radius + 0.08*variation))
		lip.append(at + dir * (radius + 0.18*variation) - Vector3.UP*(0.38+0.17*variation))
	for j: int in 16:
		var k := (j+1)%16
		var a := at.lerp(rim[j], 0.38) - Vector3.UP*6
		var b := at.lerp(rim[k], 0.38) - Vector3.UP*6
		# A constant grass lane keeps the dirt path from repeating on every wedge.
		terrain.set_color(Color("97ce48").srgb_to_linear())
		terrain.set_uv(Vector2(2.0, 1.0))
		terrain.set_uv2(Vector2.ZERO)
		terrain.add_vertex(at)
		terrain.add_vertex(rim[k])
		terrain.add_vertex(rim[j])
		quad(rim[j], lip[j], lip[k], rim[k], Color("579034"), false)
		quad(lip[j], a, b, lip[k], Color("876156"), false)


func grotto(start: int) -> void:
	# Sample by distance so a bend in the coastline never leaves an impossible jump.
	var bypass := Curve3D.new()
	for j: int in 11:
		var i := start+j
		var rim := profile(i)[6]
		var outward := (rim-path[i]).normalized()
		bypass.add_point(rim + outward * (12.0 * sin(PI*j/10.0) - 0.8))
	var count := ceili(bypass.get_baked_length() / 6.0)
	var stones := PackedVector3Array()
	for j: int in count+1:
		var at := bypass.sample_baked(j * bypass.get_baked_length() / count)
		at.y = lerpf(path[start].y, path[start+10].y, float(j)/count) + sin(PI*j/count) * 1.25
		stones.append(at)
		islet(at, 2.2)
	detours[start] = stones

	var glow := Color("ffad42") if start == 114 else Color("30e6e2")
	var last := PackedVector3Array()
	for i: int in range(start+2, start+9):
		var p := path[i]
		var right := (profile(i)[6]-p).normalized()
		var side := right * widths[i]
		var roof := p + Vector3.UP * (7.8 + sin(i*1.7))
		var arch := PackedVector3Array([p-side, p-side*0.9+Vector3.UP*4.2,
			roof-side*0.55, roof+side*0.45, p+side*0.93+Vector3.UP*4.5, p+side])
		if not last.is_empty():
			for k: int in 5:
				# Leave windows in the seaward wall for curtains of water.
				if k == 4 and i-start in [3, 6]:
					waterfall(last[5], arch[5], right)
				else:
					quad(last[k], last[k+1], arch[k+1], arch[k], Color("17223b").lightened(0.035 * ((i+k)%3)), true)
		last = arch
		var crown := oval(roof, Vector3(widths[i]+2, 2.1, 5.6), Color("544566"))
		crown.rotation.y = atan2(-right.z, right.x)
		oval(roof + Vector3.UP*1.2, Vector3(widths[i]+1, 1.5, 5.3), Color("619649")).rotation.y = crown.rotation.y
		for sign_x: int in [-1, 1]:
			var foot := p + side * sign_x
			oval(foot + Vector3.UP*3.5, Vector3(1.5, 5.5, 2.2), Color("403953"))
			for j: int in 3:
				var base := foot - right * sign_x * (1.15 + 0.28*j)
				var gem := column(base, 0.32, 0.04, 2.5 - j*0.6, glow)
				gem.rotation.z = sin(i+j*2.3)*0.4
				gem.material_override.emission_enabled = true
				gem.material_override.emission = glow * 0.65
		if i % 2 == 0:
			var light := OmniLight3D.new()
			light.position = p + Vector3.UP*2.5 - side*0.55
			light.light_color = glow
			light.omni_range = 9.0
			light.light_energy = 3.0
			add_child(light)


func waterfall(a: Vector3, b: Vector3, outward: Vector3, rise := 5.5) -> void:
	var height := a.y + rise + 1.5
	var center := a.lerp(b, 0.5) + outward*0.45
	var sheet := box(self, center + Vector3.UP*(rise-height/2), Vector3(a.distance_to(b), height, 0.38), TEAL)
	sheet.basis = Basis.looking_at(Vector3(b.x-a.x, 0, b.z-a.z)).rotated(Vector3.UP, PI/2)
	var water := ShaderMaterial.new()
	water.shader = preload("res://levels/cascade.gdshader")
	water.set_shader_parameter("splash_height", center.y)
	sheet.material_override = water
	var spray := CPUParticles3D.new()
	spray.position = center - outward*0.7
	spray.basis = sheet.basis
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spray.emission_box_extents = Vector3(a.distance_to(b)*0.44, 0.1, 0.16)
	spray.direction = Vector3.UP
	spray.amount = 50
	spray.lifetime = 0.85
	spray.initial_velocity_min = 2.5
	spray.initial_velocity_max = 4.0
	spray.scale_amount_min = 0.035
	spray.scale_amount_max = 0.12
	var drop := SphereMesh.new()
	drop.radial_segments = 5
	drop.rings = 2
	spray.mesh = drop
	add_child(spray)
	for j: int in 13:
		var foam := a.lerp(b, j/12.0) - outward * (0.18 + 0.25*sin(j*2.1))
		oval(foam, Vector3(0.64, 0.36+0.17*cos(j*2.7), 0.61), Color("c0fffa"))
		oval(foam+Vector3.UP*(rise-0.15), Vector3(0.95, 0.74, 0.95), Color("536078"))


func bridge(i: int) -> void:
	var deck := StaticBody3D.new()
	deck.position = path[i].lerp(path[i+2], 0.5) - Vector3.UP * 6
	deck.basis = Basis.looking_at(path[i+2] - path[i])
	add_child(deck)
	bridges[i] = deck
	var length := path[i].distance_to(path[i+2]) + 1.8
	var shape := BoxShape3D.new()
	shape.size = Vector3(4.6, 0.38, length)
	solid(deck, shape, Vector3.DOWN * 0.19)
	for j: int in 22:
		var z := length * ((j + 0.5) / 22.0 - 0.5)
		box(deck, Vector3(0, -0.19, z), Vector3(4.7 + 0.12*sin(j), 0.38, length/22 - 0.025), Color("be7345") if j % 2 else Color("e99c58"))
		if j % 4 == 0:
			for side: int in [-1, 1]:
				var post := Vector3(side * 2.25, -0.8, z)
				column(post, 0.14, 0.14, 1.5, TEAL, deck)
				column(post + Vector3.UP * 1.5, 0.16, 0.16, 0.1, GOLD, deck)


func hazard(i: int) -> void:
	var strip: Area3D = preload("res://hazard/hazard.tscn").instantiate()
	strip.position = path[i].lerp(path[i+1], 0.5)
	strip.basis = heading(i)
	var width := minf(widths[i], widths[i+1]) * 1.85
	var spikes := i in SPIKES
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, 0.72 if spikes else 0.34, 0.85 if spikes else 1.55)
	strip.get_node("Collision").shape = shape
	strip.get_node("Collision").position.y = shape.size.y / 2
	strip.get_node("Mesh").hide()
	add_child(strip)
	box(strip, Vector3.ZERO, Vector3(width, 0.29, shape.size.z), TEAL if spikes else CORAL)
	for j: int in int(width * 2):
		var point := Vector3(-width / 2 + 0.25 + j * 0.5, 0.13, 0)
		if spikes:
			column(point, 0.25, 0.12, 0.42, CORAL, strip)
			column(point + Vector3.UP * 0.42, 0.12, 0, 0.38, CREAM, strip)
		else:
			box(strip, point, Vector3(0.32, 0.1, 1.45), GOLD if j % 2 else Color("ff6523"))


func solid(parent: Node3D, shape: Shape3D, at: Vector3) -> void:
	var body := parent as StaticBody3D
	if not body:
		body = StaticBody3D.new()
		parent.add_child(body)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = at
	body.add_child(collision)


func box(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return piece(parent, mesh, at, color)


func landmark(i: int) -> void:
	var base := path[i].lerp(loop_point(i), 0.5)
	var plinth := CylinderShape3D.new()
	plinth.radius = 3.5
	plinth.height = 3.0
	solid(self, plinth, base + Vector3.DOWN*0.5)
	column(base - Vector3.UP*2, 3.85, 3.5, 2.75, Color("975633") if i == 103 else ruins.SLATE)
	column(base + Vector3.UP*0.75, 3.6, 3.6, 0.25, Color("85bd34") if i == 103 else GOLD)
	if i != 214:
		var core := CylinderShape3D.new()
		core.radius = 2.45 if i == 58 else 1.9
		core.height = 8.0 if i in [58, 103] else 4.0
		solid(self, core, base + Vector3.UP*(1.0 + core.height*0.5))
	var hub := base + Vector3.UP*8
	match i:
		58: # Sail mill overlooking the falls.
			column(base + Vector3.UP, 2.6, 1.6, 8, CREAM)
			for tier: int in 5:
				var radius := 2.48 - tier*0.46
				column(base + Vector3.UP*(8.8 + tier*0.64), radius, radius-0.62, 0.82, CORAL.lightened(0.055*tier))
			oval(base + Vector3.UP*12.15, Vector3.ONE*0.33, GOLD)
			var rotor := Node3D.new()
			rotor.basis = heading(i)
			rotor.position = hub + rotor.basis.z*2.85
			add_child(rotor)
			for j: int in 4:
				var angle := j*PI/2
				var axis := Vector3.UP.rotated(Vector3.BACK, angle)
				box(rotor, axis*3.2, Vector3(0.22, 6.4, 0.25), TEAL).rotation.z = angle
				for k: int in 9:
					var width := 0.78 + 0.11*k
					var center := axis*(2.1+k*0.5) + axis.cross(Vector3.BACK)*width*0.5
					var cloth := CREAM if k in [1, 6, 7] else (CORAL if j%2 else GOLD)
					box(rotor, center, Vector3(width, 0.49, 0.12), cloth).rotation.z = angle
			oval(rotor.position, Vector3.ONE*0.64, GOLD)
			rotor.create_tween().set_loops().tween_property(rotor, "rotation:z", TAU, 16.0).as_relative()
		103: # Sunberry's oldest fruit tree.
			column(base + Vector3.UP, 2.1, 0.95, 8, Color("793e32"))
			for j: int in 9:
				var branch := Vector3.RIGHT.rotated(Vector3.UP, j*2.4)
				var crown := hub + branch*3.1 + Vector3.UP*(j%3)*1.75
				oval(crown, Vector3(4, 3, 4), Color("bd3741") if j%2 else Color("f47334"))
				oval(crown + branch*2.5 - Vector3.UP*2, Vector3.ONE*0.77, GOLD)
		214: # Stepped shrine in the orchard.
			var shrine := StaticBody3D.new()
			shrine.position = base
			shrine.basis = heading(i)
			add_child(shrine)
			for j: int in 5:
				var width := 7.4 - j*1.35
				var step := BoxShape3D.new()
				step.size = Vector3(width, 1.35, width)
				var at := Vector3.UP*(1.675+j*1.35)
				box(shrine, at, step.size, ruins.SLATE if j%2 else ruins.RECESS)
				solid(shrine, step, at)
		154, 256: # A tilted sun dial and its floating garden counterpart.
			var garden := i == 256
			column(base + Vector3.UP, 2.2, 0.6, 4, ruins.SLATE)
			oval(hub, Vector3.ONE*1.65, ruins.BLOOM if garden else GOLD)
			for j: int in 3:
				var hoop := TorusMesh.new()
				hoop.inner_radius = 3.0 + j*0.86
				hoop.outer_radius = hoop.inner_radius + 0.32
				var ring := piece(self, hoop, hub + Vector3.UP*(j*2 if garden else 0), GOLD if j%2 else ruins.GRANITE)
				ring.basis = heading(i) * Basis(Vector3.RIGHT, 0.18 if garden else 1.05+j*0.5)
			if garden:
				for j: int in 8:
					var at := hub + Vector3.RIGHT.rotated(Vector3.UP, j*PI/4)*5 + Vector3.UP*(j%3)*2
					column(at - Vector3.UP*2, 0.1, 1.3, 2, Color("556079"))
					oval(at, Vector3(1.45, 0.5, 1.45), Color("8eca39"))


func lighthouse() -> void:
	var base := path[FINISH+1]
	var tower := CylinderShape3D.new()
	tower.radius = 1.95
	tower.height = 10
	solid(self, tower, base + Vector3.UP * 5)
	for i: int in 5:
		column(base + Vector3.UP * i * 2, 2.1 - i * 0.16, 1.94 - i * 0.16, 2, CREAM if i % 2 == 0 else CORAL)
		oval(base + Vector3(0, 1 + 2 * i, 2 - i * 0.16), Vector3(0.34, 0.5, 0.18), TEAL)
	column(base + Vector3.UP * 10, 1.7, 2.1, 0.5, TEAL)
	column(base + Vector3.UP * 10.5, 1.2, 1.2, 2, GOLD)
	for i: int in 8:
		column(base + Vector3.UP * 10.5 + Vector3.BACK.rotated(Vector3.UP, i * PI / 4) * 1.2, 0.1, 0.1, 2, TEAL)
	column(base + Vector3.UP * 12.5, 2, 0.12, 1.7, CORAL)
	oval(base + Vector3.UP * 14.2, Vector3.ONE * 0.35, GOLD)
	var portal := TorusMesh.new()
	portal.inner_radius = 1.36
	portal.outer_radius = 1.64
	var ring := piece($"../Goal", portal, Vector3.UP * 1.5, GOLD)
	ring.rotation.x = PI / 2
	ring.material_override = ring.material_override.duplicate()
	ring.material_override.emission_enabled = true
	ring.material_override.emission = Color(1, 0.45, 0.03)


func column(base: Vector3, bottom: float, top: float, height: float, color: Color, parent: Node3D = self) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	mesh.radial_segments = 32 if bottom > 3 else 12
	return piece(parent, mesh, base + Vector3.UP * height / 2, color)


func oval(at: Vector3, radii: Vector3, color: Color) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 8
	sphere.rings = 4
	var node := piece(self, sphere, at, color)
	node.scale = radii * 2
	return node


func piece(parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	if not materials.has(color):
		materials[color] = StandardMaterial3D.new()
		materials[color].albedo_color = color
	node.material_override = materials[color]
	node.visibility_range_end = 120.0
	node.mesh = mesh
	node.position = at
	parent.add_child(node)
	return node
