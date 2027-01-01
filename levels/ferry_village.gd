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

var rim := Vector3(193, 0, -6)
var _surface := SurfaceTool.new()
var _frame := Transform3D.IDENTITY


func _ready() -> void:
	# Overlap the sand, with a flush collision surface even between individual boards.
	_begin()
	var start := rim.x - 2.5
	_deck(Vector3(start, rim.y, -7.5), 213 - start, 3, true)
	_deck(Vector3(198, rim.y, -21), 6, 13.5, false)
	_deck(Vector3(207, rim.y, -14), 6, 6.5, false)
	_hut(Vector3(201, rim.y, -17.6), 0, JADE)
	_hut(Vector3(210, rim.y, -11), 0, POPPY)
	_frame = Transform3D.IDENTITY
	_bunting(Vector3(194, 3.4, -7.4), Vector3(198.2, 3.75, -12.3))
	_bunting(Vector3(203.8, 3.75, -12.3), Vector3(207.2, 3.4, -7.4))
	_catch(Vector3(201.7, 0, -13.5))
	_fisher(Vector3(198.5, 0, -10), -PI / 2, POPPY)
	_fisher(Vector3(212.5, 0, -5.5), PI / 2, JADE)
	_finish("FishMarket")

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
	_canoe(215, -23, -0.95, 1.5, JADE)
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


func _begin() -> void:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_surface.set_smooth_group(-1)


func _finish(label: String) -> void:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_surface.set_material(paint)
	_surface.generate_normals()
	var group := MeshInstance3D.new()
	group.name = label
	group.mesh = _surface.commit()
	add_child(group)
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


func _deck(corner: Vector3, width: float, depth: float, across: bool) -> void:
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
		var size := forward * (step-0.016) + side * (span + 0.07*sin(i*7.1))
		_box(center - Vector3.UP*0.1, size + Vector3.UP*0.2, CEDAR.lerp(ROPE, 0.26+0.2*sin(i*4.2)))
		for s: int in [-1, 1]:
			_box(center + side*s*(span*0.5-0.32), Vector3(0.055, 0.01, 0.055), IRONWOOD)
	for edge: float in [0.18, span-0.18]:
		var foot := corner + side*edge
		_beam(foot + Vector3.DOWN*0.3, foot + forward*length + Vector3.DOWN*0.3, 0.26, IRONWOOD)
		var bays := ceili(length / 3.2)
		for i: int in bays+1:
			var p := foot + forward * (0.18 + (length-0.36)*i/bays)
			if across and (p.x < 193 or (edge < 1 and (p.x > 198 and p.x < 204 or p.x > 207))):
				continue
			_beam(p + Vector3.DOWN*2.6, p + Vector3.UP*0.54, 0.29, TEAK)
			_box(p + Vector3.UP*0.39, Vector3(0.33, 0.13, 0.33), ROPE)


func _stilts(at: Vector3, yaw: float, color: Color) -> void:
	_frame = Transform3D(Basis(Vector3.UP, yaw), at)
	_deck(Vector3(-3, 0, -3), 6, 7, false)
	for x: int in [-1, 1]:
		_beam(Vector3(x*2.8, -1.8, 3.8), Vector3(0, -0.32, 3.8), 0.18, TEAK)
	_hut(at, yaw, color)


func _hut(at: Vector3, yaw: float, color: Color) -> void:
	_frame = Transform3D(Basis(Vector3.UP, yaw), at)
	_solid(Vector3(0, 1.6, 0), Vector3(4.6, 3.2, 4.2))
	for i: int in 10:
		_box(Vector3(0, 0.15+i*0.3, 0), Vector3(4.6, 0.3, 4.2), color.lightened(0.09*(i%3)))
	for angle: float in [0.0, PI/2, PI, -PI/2]:
		_frame.basis = Basis(Vector3.UP, yaw+angle)
		var face := 2.1 if angle == 0 or angle == PI else 2.3
		var half := 4.4 - face
		for s: int in [-1, 1]:
			_beam(Vector3(s*half, 0, face), Vector3(s*half, 3, face), 0.19, IRONWOOD)
		_box(Vector3(0, 0.25, face), Vector3(half*2, 0.21, 0.13), ROPE)
		_box(Vector3(0, 2.64, face), Vector3(half*2, 0.22, 0.2), IRONWOOD)
		var window := Vector3(0.95 if angle == 0 else 0.0, 1.64, face+0.03)
		_box(window, Vector3(1.35, 1.16, 0.08), INK)
		for s: int in [-1, 1]:
			_box(window + Vector3(0, s*0.58, 0), Vector3(1.6, 0.14, 0.29), CEDAR)
			_box(window + Vector3(s*0.27, 0, 0.06), Vector3(0.06, 1.1, 0.06), ROPE)
	_frame.basis = Basis(Vector3.UP, yaw)
	_box(Vector3(-0.95, 1.14, 2.15), Vector3(1.45, 2.28, 0.14), IRONWOOD)
	for i: int in 5:
		_box(Vector3(-1.47+i*0.26, 1.07, 2.24), Vector3(0.24, 2.14, 0.08), CEDAR)
	_box(Vector3(-0.56, 0.97, 2.34), Vector3.ONE*0.14, STRAW)
	# Four overlapping courses of palm leaves. The hip narrows to a raised ridge.
	for tier: int in 4:
		var y := 2.58 + tier*0.59
		var w := 3.22 - tier*0.42
		var d := 3.05 - tier*0.71
		var corners := [Vector3(-w, y, d), Vector3(w, y, d), Vector3(w, y, -d), Vector3(-w, y, -d)]
		for k: int in 4:
			var a: Vector3 = corners[k]
			var b: Vector3 = corners[(k+1)%4]
			var tuck := Vector3((w-0.6)/w, 1, (d-0.92)/d)
			_quad(a+Vector3.DOWN*0.28, b+Vector3.DOWN*0.28, b*tuck+Vector3.UP*0.64, a*tuck+Vector3.UP*0.64, TEAK)
			var strips := ceili(a.distance_to(b)/0.44)
			for j: int in strips:
				var left := a.lerp(b, float(j)/strips)
				var right := a.lerp(b, float(j+1)/strips)
				var tip := Vector3.DOWN * (0.12 + 0.1*sin(j*4.2+tier))
				var shade := CEDAR.lerp(STRAW, 0.38 + tier*0.15 + 0.12*cos(j*2.3))
				_quad(left+tip, right+tip, right*tuck+Vector3.UP*0.8, left*tuck+Vector3.UP*0.8, shade)
				_quad(left+tip, right+tip, right+Vector3.DOWN*0.28, left+Vector3.DOWN*0.28, TEAK)
	_beam(Vector3(-1.45, 5.12, 0), Vector3(1.45, 5.12, 0), 0.31, IRONWOOD)
	for s: int in [-1, 1]:
		_beam(Vector3(s*1.3, 5.12, 0), Vector3(s*2.05, 5.52, 0), 0.26, color)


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
		_box(p, Vector3(0.19, 0.19, 0.08), POPPY, Basis(Vector3.BACK, PI/4))
		_box(p + Vector3.DOWN*0.32, Vector3(0.19, 0.48, 0.14), Color("7acddd"))
		_box(p + Vector3(0, -0.44, 0.08), Vector3.ONE*0.06, INK)
	_box(at + Vector3.UP*0.26, Vector3(1.75, 0.52, 0.76), CEDAR)
	for s: int in [-1, 1]:
		_box(at + Vector3(s*0.68, 0.26, 0), Vector3(0.12, 0.55, 0.8), IRONWOOD)
	_solid(at + Vector3.UP*0.88, Vector3(2, 1.76, 0.76))


func _fisher(at: Vector3, yaw: float, color: Color) -> void:
	_frame = Transform3D(Basis(Vector3.UP, yaw), at)
	var skin := Color("ac5f3e")
	for s: int in [-1, 1]:
		_beam(Vector3(0.14*s, 0, 0), Vector3(0.14*s, 0.54, 0), 0.18, INK)
		_beam(Vector3(0.27*s, 0.87, 0), Vector3(0.06*s, 0.73, 0.45), 0.13, skin)
	_box(Vector3(0, 0.68, 0), Vector3(0.58, 0.61, 0.42), color)
	_box(Vector3(0, 0.95, 0), Vector3(0.61, 0.12, 0.45), SHELL)
	_box(Vector3(0, 1.23, 0), Vector3(0.51, 0.49, 0.5), skin)
	for s: int in [-1, 1]:
		_box(Vector3(0.13*s, 1.21, 0.26), Vector3(0.06, 0.09, 0.04), INK)
	for i: int in 5:
		var radius := 0.54-i*0.09
		_box(Vector3(0, 1.46+i*0.08, 0), Vector3(radius*2, 0.09, radius*2), STRAW if i != 1 else color, Basis(Vector3.UP, PI/4))
	var tip := Vector3(0, 2.16, 2.7)
	_beam(Vector3(0, 0.6, 0.32), tip, 0.06, TEAK)
	_beam(tip, Vector3(0, SEA, 3.1), 0.018, SHELL)
	_box(Vector3(0, SEA+0.06, 3.1), Vector3.ONE*0.18, POPPY)
	_solid(Vector3(0, 0.72, 0), Vector3(0.52, 1.44, 0.44))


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
