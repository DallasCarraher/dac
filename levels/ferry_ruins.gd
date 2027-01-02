extends Node3D
## Numa tide gates. Work in the plane of each gate, with +Z facing down the trail.

const IVORY := Color("ffeabb")
const SANDSTONE := Color("d6b484")
const JADE := Color("265862")
const GOLD := Color("e9ac4b")
const MOSS := Color("719f36")
const LIGHT := Color("58ffea")

var _stone := SurfaceTool.new()
var _inlay := SurfaceTool.new()
var lantern: ArrayMesh
var unlit := StandardMaterial3D.new()


func _ready() -> void:
	var coast: Variant = get_parent()
	unlit.albedo_color = Color("609b93")
	unlit.cull_mode = BaseMaterial3D.CULL_DISABLED
	_begin()
	_course(Vector3.DOWN*0.38, 0.57, 0.51, 0.58, JADE)
	_course(Vector3.UP*0.2, 0.52, 0.39, 0.13, SANDSTONE)
	_course(Vector3.UP*0.33, 0.36, 0.29, 0.6, IVORY)
	_course(Vector3.UP*0.93, 0.31, 0.51, 0.18, JADE)
	_course(Vector3.UP*1.11, 0.51, 0.49, 0.08, GOLD)
	_course(Vector3.UP*1.19, 0.38, 0.38, 0.72, LIGHT)
	for j: int in 4:
		var post := Vector3(0.29, 1.19, 0.29).rotated(Vector3.UP, j*PI/2)
		_course(post, 0.06, 0.06, 0.72, JADE)
	_course(Vector3.UP*1.91, 0.59, 0.59, 0.08, GOLD)
	_course(Vector3.UP*1.99, 0.59, 0.22, 0.24, JADE)
	_course(Vector3.UP*2.23, 0.21, 0.08, 0.2, GOLD)
	_course(Vector3(0, 0.64, 0.26), 0.29, 0.27, 0.11, JADE, true)
	_spiral(Vector3(0, 0.64, 0.38), 0.24)
	lantern = _mesh()
	# Number of surviving arch stones on each bank, from the spring line up.
	# Keep a separate batch per gate so the far side of the island culls away.
	var gates := {11: [7, 7], 75: [5, 1], 150: [2, 6], 198: [4, 0],
		201: [7, 7], 203: [1, 5], 222: [6, 2], 250: [0, 4], 291: [7, 7], 294: [3, 1]}
	for i: int in gates:
		_begin()
		var span := minf(5.5, coast.widths[i] - 0.12)
		var rise := 4.25 if i == 11 else 4.8
		for side: int in [-1, 1]:
			var count: int = gates[i][0 if side < 0 else 1]
			_pier(Vector3(side * span, 0, 0), rise if count else 1.6)
			_arch(span, rise, side, count)
			if coast.widths[i] > 7.6:
				_pier(Vector3(side * (span + 2.1), 0, 0.6), 2.1 + count * 0.81)
		if gates[i][0] == 7:
			_crest(Vector3.UP * (rise + span))
		_finish("TideGate%d" % i, Transform3D(coast.heading(i), coast.path[i]))
	# Match the frames in ferry_coast.landmark(); all collision stays there.
	for i: int in [154, 214, 256]:
		_begin()
		var base: Vector3 = coast.path[i].lerp(coast.loop_point(i), 0.5)
		var facing: Basis = coast.heading(i)
		if i == 214:
			_shrine()
		else:
			_dial(i == 256, facing)
		_finish("LandmarkRelief%d" % i, Transform3D(facing, base))


func _begin() -> void:
	for batch: SurfaceTool in [_stone, _inlay]:
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		batch.set_smooth_group(-1)


func _mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for batch: SurfaceTool in [_stone, _inlay]:
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		if batch == _inlay:
			mat.emission_enabled = true
			mat.emission = LIGHT
			mat.emission_energy_multiplier = 1.6
		batch.set_material(mat)
		batch.generate_normals()
		batch.index()
		batch.commit(mesh)
		batch.clear()
	return mesh


func _finish(label: String, frame: Transform3D) -> void:
	var gate := MeshInstance3D.new()
	gate.name = label
	gate.mesh = _mesh()
	gate.transform = frame
	gate.visibility_range_end = 140.0
	add_child(gate)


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


func _pier(base: Vector3, height: float) -> void:
	_course(base + Vector3.DOWN * 1.8, 1.19, 1.06, 2.27, JADE)
	_course(base + Vector3.UP * 0.47, 1.09, 0.88, 0.28, SANDSTONE)
	var drums := ceili(height / 1.3)
	var step := (height - 1.27) / drums
	for j: int in drums:
		var foot := base + Vector3.UP * (0.75 + step*j)
		var radius := 0.85 + 0.035*cos(base.x + j*3.0)
		_course(foot, radius - 0.08, radius, 0.06, SANDSTONE)
		_course(foot + Vector3.UP*0.06, radius, radius - 0.03, step - 0.06, IVORY.lerp(SANDSTONE, 0.25*(j%3)))
	var cap := base + Vector3.UP * height
	_course(cap - Vector3.UP*0.52, 0.86, 0.96, 0.13, GOLD)
	_course(cap - Vector3.UP*0.39, 0.96, 0.96, 0.26, JADE)
	_course(cap - Vector3.UP*0.31, 0.98, 0.98, 0.10, LIGHT)
	_course(cap - Vector3.UP*0.13, 0.96, 1.17, 0.22, IVORY)
	_course(cap + Vector3.UP*0.09, 1.17, 1.03, 0.15, MOSS)
	if height > 3.0:
		var center := base + Vector3(0, height*0.54, 0.78)
		_course(center, 0.66, 0.57, 0.14, GOLD, true)
		_course(center + Vector3.BACK*0.14, 0.55, 0.55, 0.05, JADE, true)
		_spiral(center + Vector3.BACK*0.20, 0.49)
	_trailing_moss(cap + Vector3(signf(base.x)*0.34, 0.17, 1.07))


func _arch(span: float, rise: float, side: int, count: int) -> void:
	var center := Vector3.UP * rise
	for j: int in count:
		var start := PI * j / 15 + 0.003
		var end := PI * (j+1) / 15 - 0.003
		var a := Vector3(side*cos(start), sin(start), 0)
		var b := Vector3(side*cos(end), sin(end), 0)
		var inner := span - 0.63
		var outer := span + 0.68 + 0.09*sin(j*4.1 + side)
		var tint := IVORY.lerp(SANDSTONE, 0.45 + 0.4*cos(j*2.36 + side))
		var front := center + Vector3.BACK*0.71
		var rear := center - Vector3.BACK*0.71
		for v: Vector3 in [a, b]:
			_quad(rear + v*inner, rear + v*outer, front + v*outer, front + v*inner, SANDSTONE)
		_quad(front + a*inner, front + b*inner, rear + b*inner, rear + a*inner, JADE)
		_quad(front + a*outer, front + b*outer, rear + b*outer, rear + a*outer, MOSS if j%3 else tint)
		for face: Vector3 in [front, rear]:
			_quad(face + a*inner, face + a*outer, face + b*outer, face + b*inner, tint)
			var relief := (face - center).normalized() * 0.025
			for stripe: Array in [[-0.45, -0.34, GOLD], [-0.22, 0.22, JADE], [-0.07, 0.07, LIGHT]]:
				face += relief
				var lo: float = span + stripe[0]
				var hi: float = span + stripe[1]
				_quad(face + a*lo, face + a*hi, face + b*hi, face + b*lo, stripe[2])
		if j%3 == 2:
			_trailing_moss(front + (a + b)*0.5*outer + Vector3.BACK*0.09)


func _trailing_moss(at: Vector3) -> void:
	for j: int in 5:
		var p := at + Vector3.RIGHT * (j-2)*0.12
		var tip := p + Vector3(0.04, -0.68 - 0.49*sin(j*2.1 + at.x), 0.045)
		_quad(p - Vector3.RIGHT*0.09, p + Vector3.RIGHT*0.09, tip + Vector3.RIGHT*0.02, tip, MOSS if j%2 else Color("488648"))


func _crest(at: Vector3) -> void:
	var crown := at + Vector3.BACK*0.88
	for j: int in 7:
		var v := Vector3.UP.rotated(Vector3.BACK, (j-3)*0.41)
		var w := v.cross(Vector3.BACK)*0.36
		var length := 2.45 if j == 3 else 2.16 - absf(j-3)*0.13
		_quad(crown + v*0.85, crown + v*1.21 + w, crown + v*length, crown + v*1.21 - w, GOLD)
	_course(at - Vector3.BACK*0.9, 1.33, 1.33, 1.8, IVORY, true)
	_course(at + Vector3.BACK*0.9, 1.21, 1.12, 0.15, GOLD, true)
	_course(at + Vector3.BACK*1.05, 1.03, 1.03, 0.06, JADE, true)
	_spiral(at + Vector3.BACK*1.13, 0.95)


func _spiral(center: Vector3, radius: float) -> void:
	var a := center
	var b := center
	for j: int in 41:
		var v := Vector3.UP.rotated(Vector3.BACK, j*0.26) * radius
		var p := center + v * (0.03 + j*0.019)
		var q := center + v * (0.18 + j*0.020)
		if j > 0:
			_quad(a, b, q, p, LIGHT)
		a = p
		b = q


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
				var tint := IVORY.lerp(SANDSTONE, 0.3*((tier+j)%3))
				_quad(face-x-y, face-x+y, face+x+y, face+x-y, tint)
				for edge: Vector3 in [face-x, face+x]:
					_quad(edge-y, edge+y, edge+y-out*0.08, edge-y-out*0.08, SANDSTONE)
				if (j+tier)%2:
					var gem := face + out*0.025
					_quad(gem-y, gem-x*0.8, gem+y, gem+x*0.8, JADE)
					gem += out*0.02
					_quad(gem-y*0.6, gem-x*0.4, gem+y*0.6, gem+x*0.4, LIGHT)
			var span := right*(half+0.08)
			for sign_y: int in [-1, 1]:
				var lip := center + Vector3.UP*sign_y*0.46 + out*0.08
				var bevel := lip + Vector3.UP*sign_y*0.15 - out*0.08
				_quad(lip-span, lip+span, bevel+right*half, bevel-right*half, GOLD if sign_y < 0 else MOSS)
		_trailing_moss(Vector3(half-0.44, 2.25+tier*1.35, half+0.11))
	_course(Vector3.UP*7.75, 1.0, 0.68, 0.42, JADE)
	_crest(Vector3.UP*10)


func _dial(garden: bool, facing: Basis) -> void:
	for j: int in 4:
		var foot := Vector3.UP*(1.0+j)
		var r := 2.42 - j*0.43
		_course(foot, r, r-0.29, 0.65, IVORY if j%2 else SANDSTONE)
		_course(foot+Vector3.UP*0.65, r-0.29, r-0.26, 0.1, GOLD)
		_course(foot+Vector3.UP*0.75, r-0.26, r-0.4, 0.25, JADE)
	_course(Vector3.UP*5, 0.77, 1.52, 0.66, GOLD)
	_course(Vector3.UP*5.66, 1.52, 1.45, 0.18, LIGHT)
	_course(Vector3.UP*5.84, 1.45, 1.9, 0.52, JADE)
	var hub := Vector3.UP*8
	_course(hub+Vector3.BACK*1.1, 1.26, 1.07, 0.57, GOLD, true)
	_course(hub+Vector3.BACK*1.67, 1.03, 1.03, 0.07, JADE, true)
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
				_quad(root-ray*0.42, flank, tip, ridge, GOLD if major else IVORY)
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
