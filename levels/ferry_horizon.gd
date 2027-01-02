extends Node3D
## Decorative scenery, in island-local coordinates. Bake each layer into one draw.

const SEA_LEVEL := -0.65
const HAZE := Color("abe5ef")
@export var underwater: Environment
var _rng := RandomNumberGenerator.new()
var _surface := SurfaceTool.new()
var waves := ShaderMaterial.new()


func _ready() -> void:
	var world: WorldEnvironment = $"../Environment"
	var env := world.environment
	var daylight := ProceduralSkyMaterial.new()
	daylight.sky_top_color = Color("1256c3")
	daylight.sky_horizon_color = HAZE
	daylight.sky_curve = 0.28
	daylight.ground_horizon_color = HAZE
	daylight.ground_bottom_color = HAZE
	daylight.sun_angle_max = 16.0
	daylight.sun_curve = 0.08
	env.sky = Sky.new()
	env.sky.sky_material = daylight
	env.background_mode = Environment.BG_SKY
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.00165
	env.fog_height = 4.0
	env.fog_height_density = 0.013
	env.fog_sun_scatter = 0.28
	env.fog_light_color = HAZE
	env.fog_sky_affect = 0.0

	var ocean := PlaneMesh.new()
	ocean.size = Vector2(5000, 5000)
	waves.shader = preload("res://levels/lagoon.gdshader")
	ocean.material = waves
	_show_mesh(ocean, "Lagoon").position.y = SEA_LEVEL

	_rng.seed = 8152
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 19:
		_cloud_bank(i * TAU / 19, _rng.randf_range(2100, 2520), _rng.randf_range(180, 610))
	_finish_layer("Clouds", true)
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 17:
		_archipelago((i + 0.4) * TAU / 17, _rng.randf_range(1150, 1650), _rng.randf_range(60, 235))
	for i: int in 9:
		_archipelago((i + 0.63) * TAU / 9, _rng.randf_range(475, 740), _rng.randf_range(34, 110))
	_finish_layer("Archipelago", false)
	if not underwater:
		return
	var bed := PlaneMesh.new()
	bed.size = Vector2(180, 180)
	var sand := ShaderMaterial.new()
	sand.shader = preload("res://levels/seabed.gdshader")
	bed.material = sand
	_show_mesh(bed, "Seabed").position = Vector3(191, -6.8, -3)
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 390:
		var rock := Vector3(_rng.randf_range(138, 244), -6.82, _rng.randf_range(-56, 50))
		var size := _rng.randf_range(0.35, 1.2)
		_puff(rock, Vector3(1.5, 0.74, 1.1)*size, Color("143459"), Color("3faaa0"), 7)
		var tip: Color = [Color("ff6474"), Color("ffac49"), Color("98e06c"), Color("bc81fa")][i%4]
		for j: int in 7:
			var branch := Vector3.RIGHT.rotated(Vector3.UP, j*2.4)*size*0.54
			var root := rock + branch + Vector3.UP*size*0.55
			var crown := root + branch*0.6 + Vector3.UP*_rng.randf_range(0.19, 0.78)
			for k: int in 5:
				var a := Vector3.RIGHT.rotated(Vector3.UP, TAU*k/5)
				var b := Vector3.RIGHT.rotated(Vector3.UP, TAU*(k+1)/5)
				_strip(root, 0.06, crown, 0.12, a, b, Color("224168"), tip)
				_strip(crown, 0.12, crown + Vector3.UP*0.04, 0.0, a, b, tip, tip.darkened(0.65))
	_finish_layer("Coral", false)
	$Coral.hide()
	$Seabed.hide()


func dive_view(player: Player) -> void:
	var depth := player.submerged
	waves.set_shader_parameter("immersion", smoothstep(0.05, 0.8, depth))
	$Coral.visible = depth > 0.0
	$Seabed.visible = depth > 0.0
	var camera: Camera3D = player.camera_arm.camera
	var below := depth > 0.0 and camera.global_position.y < SEA_LEVEL
	$Clouds.visible = not below
	camera.environment = underwater if below else null
	$Bubbles.emitting = depth > 0.55 and player.visible
	$Bubbles.global_position = player.global_position + Vector3.UP * 1.15 + player.facing * 0.54


func _show_mesh(mesh: Mesh, label: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _finish_layer(label: String, no_fog: bool) -> void:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.disable_fog = no_fog
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_surface.set_material(paint)
	_show_mesh(_surface.commit(), label)
	_surface.clear()


func _cloud_bank(angle: float, distance: float, altitude: float) -> void:
	var outward := Vector3.FORWARD.rotated(Vector3.UP, angle)
	var side := outward.cross(Vector3.UP)
	var base := outward * distance + Vector3.UP * altitude
	var width := _rng.randf_range(210, 485)
	_puff(base + outward * width * 0.52, Vector3(width * 1.15, width * 0.14, width * 1.15), Color("a3cfee"), Color("cde6fa"), 10)
	for i: int in 12:
		var offset := _rng.randf_range(-1.0, 1.0)
		var size := width * _rng.randf_range(0.17, 0.57) * (1.2 - absf(offset) * 0.7)
		var center := base + side * offset * width + outward * _rng.randf_range(-240, 60)
		center.y += size * 0.55
		_puff(center, Vector3(size * 1.15, size * 0.8, size * 1.15), Color("a3cfee"), Color("fffef0"), 12)


func _archipelago(angle: float, distance: float, height: float) -> void:
	var outward := Vector3.FORWARD.rotated(Vector3.UP, angle)
	var side := outward.cross(Vector3.UP)
	var base := outward * distance
	var width := height * _rng.randf_range(0.66, 1.37)
	_puff(base, Vector3(width * 1.28, height * 0.12, width * 0.7), Color("316176"), Color("aada65"), 10)
	for i: int in 6:
		var offset := _rng.randf_range(-1, 1) if i else 0.0
		var foot := base + side * width * offset - outward * width * i * 0.072
		var rise := height * (_rng.randf_range(0.3, 1.0) - absf(offset) * 0.23) if i else height
		var radius := width * _rng.randf_range(0.15, 0.42)
		var lean := side * _rng.randf_range(-0.26, 0.26) * rise
		var peak := foot + Vector3.UP * rise + lean
		var top := radius * _rng.randf_range(0.24, 0.85)
		var rim := PackedVector3Array()
		for j: int in 9:
			rim.append(Vector3.FORWARD.rotated(Vector3.UP, j * TAU / 9) * _rng.randf_range(0.76, 1.18))
		for j: int in 9:
			var a := rim[j]
			var b := rim[(j + 1) % 9]
			var rock := Color("285075").lerp(Color("89b8b2"), 0.46 + a.x * 0.31 + _rng.randf_range(-0.14, 0.14))
			var ledge := foot.lerp(peak, 0.38)
			_strip(foot + Vector3.DOWN * 4, radius * 1.53, ledge, radius * 0.81, a, b, Color("18516a"), rock)
			_strip(ledge, radius * 0.81, peak, top, a, b, rock, rock.lightened(0.12))
		_puff(peak, Vector3(top * 1.36, top * 0.55, top * 1.36), Color("075965"), Color("94d852"), 8)
		for j: int in 5:
			var canopy := peak + rim[j * 2] * top * 0.79
			var size := top * _rng.randf_range(0.26, 0.55)
			_puff(canopy + Vector3.UP * size * 0.51, Vector3(size, size * 1.46, size), Color("0c5552"), Color("8dd83f"), 5)


func _puff(center: Vector3, size: Vector3, shade: Color, light: Color, sides: int) -> void:
	var rings := ceili(sides * 0.5)
	for i: int in rings:
		var lo := PI * i / rings - PI / 2
		var hi := lo + PI / rings
		var low := center + Vector3.UP * size.y * sin(lo)
		var high := center + Vector3.UP * size.y * sin(hi)
		var bottom := shade.lerp(light, smoothstep(-0.65, 0.63, sin(lo)))
		var top := shade.lerp(light, smoothstep(-0.65, 0.63, sin(hi)))
		for j: int in sides:
			var a := Vector3.FORWARD.rotated(Vector3.UP, j * TAU / sides) * size
			var b := Vector3.FORWARD.rotated(Vector3.UP, (j + 1) * TAU / sides) * size
			_strip(low, cos(lo), high, cos(hi), a, b, bottom, top)


func _strip(low: Vector3, r: float, high: Vector3, s: float, a: Vector3, b: Vector3, bottom: Color, top: Color) -> void:
	_surface.set_color(bottom)
	_surface.add_vertex(low + a * r)
	_surface.add_vertex(low + b * r)
	_surface.set_color(top)
	_surface.add_vertex(high + a * s)
	_surface.add_vertex(high + a * s)
	_surface.add_vertex(high + b * s)
	_surface.set_color(bottom)
	_surface.add_vertex(low + b * r)
