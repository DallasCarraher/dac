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


func _ready() -> void:
	var coast: Variant = get_parent()
	# Number of surviving arch stones on each bank, from the spring line up.
	# Keep a separate batch per gate so the far side of the island culls away.
	var gates := {11: [7, 7], 75: [5, 1], 150: [2, 6], 198: [4, 0],
		201: [7, 7], 203: [1, 5], 222: [6, 2], 250: [0, 4], 291: [7, 7], 294: [3, 1]}
	for i: int in gates:
		for batch: SurfaceTool in [_stone, _inlay]:
			batch.begin(Mesh.PRIMITIVE_TRIANGLES)
			batch.set_smooth_group(-1)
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
		_finish_gate(i, Transform3D(coast.heading(i), coast.path[i]))


func _finish_gate(i: int, frame: Transform3D) -> void:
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
	var gate := MeshInstance3D.new()
	gate.name = "TideGate%d" % i
	gate.mesh = mesh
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
