extends Node3D
## Numa tide gates. Work in the plane of each gate, with +Z facing down the trail.

const GRANITE := Color("24a46a")
const SLATE := Color("086343")
const RECESS := Color("153220")
const GOLD := Color("ffd47a")
const IVORY := Color("ffe7b0")
const MOSS := Color("669436")
const LIGHT := Color("ff920c")
const BLOOM := Color("a6ef32")

var _stone := SurfaceTool.new()
var _inlay := SurfaceTool.new()
var saw: ArrayMesh
var puzzles: Dictionary[int, NumaGate] = {}
var patina := ShaderMaterial.new()
enum Mark { MOUTH, SOLAR, BLOOM, CURRENT, ANSWER }
var keys: Array[CylinderMesh] = []


func _init() -> void:
	for mark: int in Mark.values():
		var ink := ShaderMaterial.new()
		ink.shader = preload("res://levels/tide_key.gdshader")
		ink.set_shader_parameter("rock", preload("res://levels/saltstone.webp"))
		ink.set_shader_parameter("cuts", preload("res://levels/tide_keys.svg"))
		ink.set_shader_parameter("mark", mark)
		ink.set_shader_parameter("light_color", [IVORY, GOLD, BLOOM, Color("7affcc"), GOLD][mark])
		var key := CylinderMesh.new()
		key.radial_segments = 10
		key.height = 0.12
		key.top_radius = 0.46
		key.material = ink
		keys.append(key)


func _ready() -> void:
	var coast: Variant = get_parent()
	patina.shader = preload("res://levels/patina.gdshader")
	patina.set_shader_parameter("stone", preload("res://levels/sandstone.png"))
	patina.set_shader_parameter("moss", preload("res://levels/canopy.png"))
	_begin()
	_course(Vector3.FORWARD*0.12, 0.98, 0.98, 0.24, SLATE, true)
	_course(Vector3.BACK*0.12, 0.91, 0.87, 0.06, GOLD, true)
	_course(Vector3.BACK*0.18, 0.81, 0.78, 0.05, GRANITE, true)
	_course(Vector3.BACK*0.23, 0.42, 0.36, 0.09, IVORY, true)
	_course(Vector3.BACK*0.32, 0.31, 0.22, 0.14, LIGHT, true)
	for j: int in 18:
		var ray := Vector3.UP.rotated(Vector3.BACK, TAU*j/18)
		var edge := ray.cross(Vector3.BACK)*0.15
		_quad(ray*0.91-edge, ray*1.12+edge, ray+edge, ray*0.91+edge, IVORY)
		if j%3 == 0:
			var at := ray*0.59 + Vector3.BACK*0.24
			_quad(at-edge, at+ray*0.17, at+edge, at-ray*0.17, LIGHT)
	saw = _mesh()
	# Recessed jade sockets with a gold rim and four ivory stops.
	_begin()
	_course(Vector3.FORWARD*0.38, 0.95, 0.89, 0.4, SLATE, true)
	_course(Vector3.BACK*0.02, 0.89, 0.82, 0.09, GOLD, true)
	_course(Vector3.BACK*0.11, 0.78, 0.73, 0.06, RECESS, true)
	for j: int in 4:
		var axis := Vector3.UP.rotated(Vector3.BACK, j*PI/2)
		var wing := axis.cross(Vector3.BACK)
		var stop := axis*0.86 + Vector3.BACK*0.21
		_quad(stop-wing*0.17, stop+axis*0.16, stop+wing*0.17, stop-axis*0.14, LIGHT if j == 0 else IVORY)
	var socket := _mesh()
	# Two swept shells cradle the loose core, like the split Numa relics.
	_begin()
	for side: int in [-1, 1]:
		for j: int in 12:
			var a := Vector3.RIGHT.rotated(Vector3.BACK, (j-6)*0.2)*side
			var b := a.rotated(Vector3.BACK, 0.2)
			var lip := Vector3.BACK*0.12
			var trim := IVORY if j in [5, 6] else GOLD
			_quad(a*0.72, b*0.72, b*0.59+lip, a*0.59+lip, GRANITE)
			_quad(a*0.59+lip, b*0.59+lip, b*0.37+lip, a*0.37+lip, trim if j in [4, 7] else SLATE)
			_quad(a*0.37+lip, b*0.37+lip, b*0.31, a*0.31, trim)
		var tip := Vector3(0, 0.84, 0.18)
		var edge := Vector3(0.43*side, 0.38, 0.14)
		var keel := Vector3(0, 0.43, 0.24)
		var inset := Vector3(0.29*side, 0.36, 0.19)
		var peak := Vector3(0, 0.73, 0.21)
		_quad(tip, edge, inset, peak, IVORY)
		_quad(peak, inset, inset*0.88, keel, LIGHT)
	var rotor := _mesh()
	# Number of surviving arch stones on each bank, from the spring line up.
	var gates := {11: [7, 7], 24: [1, 4], 49: [5, 0], 51: [2, 0], 75: [5, 1],
		77: [0, 3], 112: [3, 1], 150: [2, 6], 188: [0, 5], 198: [4, 0],
		201: [7, 7], 203: [1, 5], 222: [6, 2], 250: [0, 4], 291: [7, 7], 294: [3, 1]}
	for i: int in gates:
		var gate := Node3D.new()
		gate.name = "TideGate%d" % i
		gate.transform = Transform3D(coast.heading(i), coast.path[i])
		add_child(gate)
		# Keep the lagoon's inland dial clear of the grassy bank.
		var span := 3.35 if i == 11 else minf(5.5, coast.widths[i] - 0.12)
		if i == 150:
			# Keep the seaward foot planted and clear the porch beneath the blue awning.
			gate.translate_object_local(Vector3.RIGHT*(span-3.0))
			span = 3.0
		var rise := 4.25 if i == 11 else 4.8
		coast.grove.overgrow(gate.transform, span, rise, gates[i])
		for side: int in [-1, 1]:
			var count: int = gates[i][0 if side < 0 else 1]
			var foot := Vector3.RIGHT * span * side
			if count > 0:
				var pillar := _module(gate, preload("res://levels/ruin_pillar.glb"), foot)
				pillar.scale.y = rise / 4.25
				_arch(gate, span, rise, side, count)
			if count == 0 or (count < 3 and coast.widths[i] > 7.6):
				var wall := _module(gate, preload("res://levels/ruin_wall.glb"), foot + Vector3(side*0.55, -0.24, 1.82 if count else 0.0))
				wall.rotation.y = -side * 0.47
				wall.scale = Vector3.ONE * (0.87 if count else 1.0)
		if gates[i][0] == 7:
			var crown := _seal(gate, Vector3.UP * (rise + span))
			if i in [11, 201]:
				var puzzle := NumaGate.new()
				gate.add_child(puzzle)
				puzzle.setup(coast, span, crown, i == 201, socket, rotor)
				# Cross perpendicular to the shoreline, just beyond the right pillar.
				var shore: Vector3 = coast.profile(i)[6].lerp(coast.profile(i+1)[6], 0.65)
				var outward := shore.slide(Vector3.UP).normalized()
				puzzle.crossing.global_transform = Transform3D(Basis.looking_at(outward), shore)
				puzzle.build_crossing(coast)
				puzzles[i] = puzzle
	# A line of drowned tide wheels survives beyond the stilt houses.
	for j: int in 3:
		_begin()
		var radius := 4.8 - 0.65*j
		_crest(Vector3.ZERO)
		for k: int in 3:
			var ray := Vector3.UP.rotated(Vector3.BACK, 0.22+k*0.55)
			var w := ray.cross(Vector3.BACK)*0.24
			_quad(ray-w, ray+w, ray*radius+w, ray*radius-w, SLATE)
			_trailing_moss(ray*radius + Vector3.BACK*0.81)
		var tilt := Basis(Vector3.UP, -0.85) * Basis(Vector3.BACK, -0.32+j*0.22)
		var wheel := _finish("DrownedWheel%d" % j, Transform3D(tilt, Vector3(209+j*2, -0.42, -28-j*14)))
		_arch(wheel, radius, 0, -1, 7)
		_arch(wheel, radius, 0, 1, 5-j)
	# Match the frames in ferry_coast.landmark(); all collision stays there.
	for i: int in [154, 214, 256]:
		_begin()
		var base: Vector3 = coast.path[i].lerp(coast.loop_point(i), 0.5)
		var facing: Basis = coast.heading(i)
		if i == 214:
			_shrine()
			_seal(self, base + Vector3.UP*9.7).basis = facing
		else:
			_dial(i == 256, facing)
		_finish("LandmarkRelief%d" % i, Transform3D(facing, base), BLOOM if i == 256 else LIGHT)


## The carved face points up, with the top of the mark toward local -Z.
func inlay(parent: Node3D, mark: Mark, frame: Transform3D, diameter: float) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = keys[mark]
	piece.transform = frame.scaled_local(Vector3.ONE * diameter)
	piece.visibility_range_end = 44.0
	parent.add_child(piece)
	return piece


func _begin() -> void:
	for batch: SurfaceTool in [_stone, _inlay]:
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		batch.set_smooth_group(-1)


func _mesh(power := LIGHT) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for batch: SurfaceTool in [_stone, _inlay]:
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		if batch == _inlay:
			mat.emission_enabled = true
			mat.emission = power
			mat.vertex_color_use_as_albedo = false
			mat.albedo_color = power
			mat.emission_energy_multiplier = 0.85
		batch.set_material(mat)
		batch.generate_normals()
		batch.index()
		batch.commit(mesh)
		batch.clear()
	return mesh


func _finish(label: String, frame: Transform3D, power := LIGHT) -> MeshInstance3D:
	var gate := MeshInstance3D.new()
	gate.name = label
	gate.mesh = _mesh(power)
	gate.set_surface_override_material(0, patina)
	gate.transform = frame
	gate.visibility_range_end = 140.0
	add_child(gate)
	return gate


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	var batch := _inlay if color == LIGHT else _stone
	batch.set_color(color)
	for v: Vector3 in [a, b, c, a, c, d]:
		batch.add_vertex(v)


# A lathed course, also used on its side for the round seal over the arch.
func _course(base: Vector3, r1: float, r2: float, height: float, color: Color, seal := false) -> void:
	var axis := Vector3.BACK if seal else Vector3.UP
	var top := base + axis * height
	var steps := 24 if seal else 8
	for j: int in steps:
		var a := Vector3.RIGHT.rotated(axis, TAU * (j + 0.5) / steps)
		var b := Vector3.RIGHT.rotated(axis, TAU * (j + 1.5) / steps)
		_quad(base + a*r1, top + a*r2, top + b*r2, base + b*r1, color)
		var batch := _inlay if color == LIGHT else _stone
		for v: Vector3 in [base, base + a*r1, base + b*r1, top, top + b*r2, top + a*r2]:
			batch.add_vertex(v)


func _module(parent: Node3D, scene: PackedScene, at: Vector3, finish: Material = patina) -> Node3D:
	var piece := scene.instantiate() as Node3D
	piece.position = at
	parent.add_child(piece)
	for part: MeshInstance3D in piece.get_children():
		part.visibility_range_end = 140.0
		part.material_override = finish
	return piece


func _seal(parent: Node3D, at: Vector3) -> Node3D:
	var seal := _module(parent, preload("res://levels/ruin_seal.glb"), at)
	seal.get_node("Core").material_override = preload("res://levels/amber.tres")
	return seal


func _arch(parent: Node3D, span: float, rise: float, side: int, count: int) -> void:
	# Each stone covers 12 degrees at a five-metre radius. Leave the apex open for the seal.
	for j: int in count:
		var wedge := _module(parent, preload("res://levels/ruin_wedge.glb"), Vector3.UP * rise)
		var angle := PI * (j + 0.5) / 15
		wedge.rotation.z = angle if side > 0 else PI - angle
		wedge.scale = Vector3(span / 5.0, span / 5.0, 1.0)


func _trailing_moss(at: Vector3) -> void:
	for j: int in 3:
		var p := at + Vector3((j-1)*0.36, 0, 0.12*j)
		var links := 7 + roundi(4.0*sin(j*2.1 + at.x))
		for k: int in links:
			var tip := p + Vector3(0.08*sin(k+j), -0.31, 0.018)
			var stem := Vector3.RIGHT*0.029
			_quad(p-stem, p+stem, tip+stem, tip-stem, Color("374e32"))
			var reach := Vector3(0.36 if k%2 else -0.36, -0.38, 0.16)* (1.0-0.52*k/links)
			var mid := p + reach*0.42
			var wing := Vector3(reach.y, -reach.x, 0.12)*0.33
			_quad(p, mid-wing, p+reach, mid+wing, MOSS if (j+k)%3 else Color("2c7448"))
			p = tip


func _crest(at: Vector3) -> void:
	var crown := at + Vector3.BACK*0.88
	for j: int in 7:
		var v := Vector3.UP.rotated(Vector3.BACK, (j-3)*0.41)
		var w := v.cross(Vector3.BACK)*0.36
		var length := 2.45 if j == 3 else 2.16 - absf(j-3)*0.13
		_quad(crown + v*0.85, crown + v*1.21 + w, crown + v*length, crown + v*1.21 - w, GOLD)
	_course(at - Vector3.BACK*0.9, 1.33, 1.33, 1.8, GRANITE, true)
	_course(at + Vector3.BACK*0.9, 1.21, 1.12, 0.15, GOLD, true)
	_course(at + Vector3.BACK*1.05, 1.03, 1.03, 0.06, RECESS, true)
	_spiral(at + Vector3.BACK*1.13, 0.95)


func _spiral(center: Vector3, radius: float) -> void:
	_course(center - Vector3.BACK*0.13, radius, radius, 0.13, RECESS, true)
	var p := center + Vector3(-0.15, -0.15, 0.02)*radius
	for j: int in 8:
		var direction := Vector3.RIGHT.rotated(Vector3.BACK, j*PI/2)
		var end := p + direction*radius*0.3*(1+floori(j/2.0))
		var edge := direction.cross(Vector3.BACK)*radius*0.09
		var tail := p - direction*radius*0.09
		_quad(tail-edge, tail+edge, end+edge, end-edge, GOLD)
		p = end


func _shrine() -> void:
	for tier: int in 5:
		var half := (7.4 - tier*1.35)*0.5
		var count := 7 - tier
		var block := 2.0*half/count
		for side: int in 4:
			var out := Vector3.BACK.rotated(Vector3.UP, side*PI/2)
			var right := Vector3.UP.cross(out)
			var center := Vector3.UP*(1.675 + tier*1.35) + out*half
			for j: int in count:
				var face := center + right*((j+0.5)*block - half) + out*0.07
				var x := right*(block*0.5 - 0.025)
				var y := Vector3.UP*0.46
				var tint := GRANITE.lerp(SLATE, 0.3*((tier+j)%3))
				_quad(face-x-y, face-x+y, face+x+y, face+x-y, tint)
				for edge: Vector3 in [face-x, face+x]:
					_quad(edge-y, edge+y, edge+y-out*0.08, edge-y-out*0.08, SLATE)
				if (j+tier)%2:
					var gem := face + out*0.025
					_quad(gem-y, gem-x*0.8, gem+y, gem+x*0.8, RECESS)
					gem += out*0.02
					_quad(gem-y*0.6, gem-x*0.4, gem+y*0.6, gem+x*0.4, LIGHT)
			var span := right*(half+0.08)
			for sign_y: int in [-1, 1]:
				var lip := center + Vector3.UP*sign_y*0.46 + out*0.08
				var bevel := lip + Vector3.UP*sign_y*0.15 - out*0.08
				_quad(lip-span, lip+span, bevel+right*half, bevel-right*half, GOLD if sign_y < 0 else MOSS)
		_trailing_moss(Vector3(half-0.44, 2.25+tier*1.35, half+0.11))
	_course(Vector3.UP*7.75, 1.0, 0.68, 0.42, RECESS)


func _dial(garden: bool, facing: Basis) -> void:
	for j: int in 4:
		var foot := Vector3.UP*(1.0+j)
		var r := 2.42 - j*0.43
		_course(foot, r, r-0.29, 0.65, GRANITE if j%2 else SLATE)
		_course(foot+Vector3.UP*0.65, r-0.29, r-0.26, 0.1, GOLD)
		_course(foot+Vector3.UP*0.75, r-0.26, r-0.4, 0.25, RECESS)
	_course(Vector3.UP*5, 0.77, 1.52, 0.66, GOLD)
	_course(Vector3.UP*5.66, 1.52, 1.45, 0.18, LIGHT)
	_course(Vector3.UP*5.84, 1.45, 1.9, 0.52, RECESS)
	var hub := Vector3.UP*8
	_course(hub+Vector3.BACK*1.1, 1.26, 1.07, 0.57, GOLD, true)
	_course(hub+Vector3.BACK*1.67, 1.03, 1.03, 0.07, RECESS, true)
	_spiral(hub+Vector3.BACK*1.76, 0.96)
	# Hour marks follow the plane of each hoop, even on the tilted outer dial.
	for j: int in 3:
		var tilt := Basis(Vector3.RIGHT, 0.18 if garden else 1.05+j*0.5)
		var center := hub + Vector3.UP*(j*2 if garden else 0)
		var r := 3.16 + j*0.86
		for k: int in 24:
			var ray := tilt * Vector3.BACK.rotated(Vector3.UP, k*TAU/24)
			var major := k%3 == 0 and j == 2
			var wing := ray.cross(tilt.y)*(0.38 if major else 0.14)
			var root := center + ray*r
			var tip := root + ray*(1.24 if major else 0.44)
			var ridge := root + tilt.y*0.26
			for flank: Vector3 in [root-wing, root+wing]:
				_quad(root-ray*0.42, flank, tip, ridge, GOLD if major else GRANITE)
			_quad(root-wing*0.65, ridge, root+wing*0.65, root-tilt.y*0.26, LIGHT)
	if garden:
		# The eight floating islands use world axes, not the trail's heading.
		for j: int in 8:
			var radial := facing.inverse() * Vector3.RIGHT.rotated(Vector3.UP, j*PI/4)
			var at := hub + radial*5 + Vector3.UP*(j%3)*2
			_course(at-Vector3.UP*0.78, 0.96, 1.25, 0.38, GOLD)
			_course(at-Vector3.UP*0.4, 1.25, 1.46, 0.35, MOSS)
			_trailing_moss(at + Vector3.BACK*1.39)
			var bud := at + Vector3.UP*0.45
			_course(bud, 0.36, 0.18, 0.62, LIGHT)
			for k: int in 12:
				var leaf := Vector3.RIGHT.rotated(Vector3.UP, k*TAU/12)
				var edge := leaf.cross(Vector3.UP)*0.34
				var mid := bud + leaf*0.54 + Vector3.UP*0.24
				var tip := bud + leaf*(1.46 if k%2 else 0.82) + Vector3.UP*(0.55 if k%2 else 1.13)
				var tint := Color("398862") if k%2 else Color("ff7865")
				_quad(bud, mid-edge, tip, mid+edge, tint)
