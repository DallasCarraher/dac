extends Node
## Runs the island from day through sunset and night to dawn. Lights the solar lanterns up the trail after dark.

## Each row: phase, sky top, horizon, light color, light energy, light pitch, light yaw, ambient color,
## ambient energy, water tint, cloud tint, night. The light goes out between rows that swap sun and moon.
const HOURS: Array[Array] = [
	[0.00, Color("1256c3"), Color("abe5ef"), Color("ffe6bd"), 1.30, -42.0, 48.0, Color("bddbff"), 0.49, Color.WHITE, Color.WHITE, 0.0],
	[0.24, Color("1f5cc0"), Color("c9e4e2"), Color("ffdba3"), 1.30, -32.0, 62.0, Color("c6d5f5"), 0.49, Color("fff6ea"), Color("fff4e6"), 0.0],
	[0.38, Color("4a3f9c"), Color("ff9d63"), Color("ff9a4d"), 1.45, -14.0, 78.0, Color("c79bc4"), 0.50, Color("d99ba8"), Color("ffad9a"), 0.15],
	[0.48, Color("1b1f63"), Color("8a4c86"), Color("ff7d5c"), 0.00, -6.0, 84.0, Color("6a66b4"), 0.52, Color("55608f"), Color("7d6a9c"), 0.7],
	[0.50, Color("121a55"), Color("5b4a86"), Color("8fb6ff"), 0.00, -48.0, 30.0, Color("5565b8"), 0.52, Color("445488"), Color("5f5f98"), 0.8],
	[0.58, Color("060d38"), Color("1f4f86"), Color("8fb6ff"), 0.55, -48.0, 30.0, Color("4564bd"), 0.50, Color("2c4a7c"), Color("3b4f88"), 1.0],
	[0.72, Color("081243"), Color("2a5f92"), Color("8fb6ff"), 0.50, -44.0, 20.0, Color("4a69bf"), 0.50, Color("2f4f80"), Color("42578f"), 1.0],
	[0.79, Color("1c2f74"), Color("b4708c"), Color("8fb6ff"), 0.00, -40.0, 20.0, Color("7b7cbd"), 0.50, Color("6d719f"), Color("a07d9f"), 0.6],
	[0.80, Color("203680"), Color("d3808a"), Color("ffb27a"), 0.00, -3.0, -72.0, Color("8a82bd"), 0.50, Color("7d78a4"), Color("b58aa2"), 0.5],
	[0.88, Color("2f6cc4"), Color("ffcfa0"), Color("ffc58c"), 1.20, -13.0, -72.0, Color("cdbfe0"), 0.52, Color("e6cfcb"), Color("ffd9c2"), 0.05],
	[1.00, Color("1256c3"), Color("abe5ef"), Color("ffe6bd"), 1.30, -42.0, 48.0, Color("bddbff"), 0.49, Color.WHITE, Color.WHITE, 0.0],
]
const WARM := Color("ffb45a")

## Time of day, from 0 (noon) through 0.38 (sunset) and 0.6 (night) to 0.88 (dawn).
var phase: float = 0.0
var environment: Environment
var sun: DirectionalLight3D
var sky: ProceduralSkyMaterial
var water: ShaderMaterial
var clouds: StandardMaterial3D
var islands: StandardMaterial3D
var lights: Array[OmniLight3D] = []
var beams := Node3D.new()
var beam_paint := ShaderMaterial.new()
var halos: Dictionary[Color, ShaderMaterial] = {}


func setup(world: Node3D) -> void:
	environment = world.get_node("Environment").environment
	sun = world.get_node("Sun")
	sky = environment.sky.sky_material
	# From this far out, the level's haze would wash out the mountain.
	environment.fog_density = 0.0011
	# Ambient light is a flat color here, so the sky never needs its reflections rebuilt.
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	sky.sky_cover = stars()
	var horizon: Node3D = world.get_node("Horizon")
	water = horizon.get_node("Lagoon").mesh.material
	clouds = horizon.get_node("Clouds").mesh.surface_get_material(0)
	islands = horizon.get_node("Archipelago").mesh.surface_get_material(0)
	light_trail(world.get_node("Platforms"))
	apply()


func _process(delta: float) -> void:
	if sun:
		beams.rotation.y += delta * 0.7
		apply()


func apply() -> void:
	var at: float = fposmod(phase, 1.0)
	var i: int = 0
	while HOURS[i + 1][0] < at:
		i += 1
	var t: float = inverse_lerp(HOURS[i][0], HOURS[i + 1][0], at)
	var now: Array = []
	for k: int in HOURS[i].size():
		now.append(lerp(HOURS[i][k], HOURS[i + 1][k], t))
	sky.sky_top_color = now[1]
	for part: String in ["sky_horizon_color", "ground_horizon_color", "ground_bottom_color"]:
		sky.set(part, now[2])
	environment.fog_light_color = now[2]
	sun.light_color = now[3]
	sun.light_energy = now[4]
	# The sky draws a dim sun as a dark disc, so shrink it away first.
	sky.sun_angle_max = 16.0 * smoothstep(0.55, 1.1, now[4])
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY if now[4] > 0.56 else DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	sun.rotation_degrees = Vector3(now[5], now[6], 0)
	environment.ambient_light_color = now[7]
	environment.ambient_light_energy = now[8]
	water.set_shader_parameter("tint", Vector3(now[9].r, now[9].g, now[9].b))
	clouds.albedo_color = now[10]
	islands.albedo_color = now[10]
	var night: float = now[11]
	sky.sky_cover_modulate = Color(1, 1, 1, night)
	beam_paint.set_shader_parameter("strength", 0.6 * night)
	for color: Color in halos:
		halos[color].set_shader_parameter("strength", night)
	beams.visible = night > 0.05
	for light: OmniLight3D in lights:
		light.visible = night > 0.02
		light.light_energy = night * light.get_meta("energy")


func stars() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var image := Image.create(2048, 1024, false, Image.FORMAT_RGB8)
	for i: int in 1500:
		var glow := Color(0.8, 0.9, 1.0) * rng.randf_range(0.2, 1.0)
		image.set_pixel(rng.randi_range(0, 2046), rng.randi_range(0, 500), glow)
	return ImageTexture.create_from_image(image)


func light_trail(coast: Node3D) -> void:
	for i: int in range(3, 300, 4):
		# The same lanterns Dac lights in the level, already open.
		var post: Node3D = preload("res://levels/solar_lantern.glb").instantiate()
		var edge: PackedVector3Array = coast.profile(i)
		post.position = coast.path[i].lerp(edge[6], 0.8)
		for part: MeshInstance3D in post.get_children():
			part.material_override = preload("res://levels/quay.tres")
		post.get_node("Canopy").position.y = 2.07
		post.get_node("Core").material_override = preload("res://levels/amber.tres")
		coast.add_child(post)
		add_halo(coast, post.position + Vector3.UP * 1.55, coast.ruins.GOLD, 7.0)
		if i % 8 == 3:
			add_light(coast, post.position + Vector3.UP * 2.6, coast.ruins.GOLD, 11.0, 3.2)
	# Porch lamps for the cliff village, then the wharf.
	for i: int in [136, 139, 142, 145, 149, 153, 157, 161, 164]:
		var out: Vector3 = coast.path[i].slide(Vector3.UP).normalized()
		add_light(coast, coast.path[i] - out * 5.6 + Vector3.UP * 3.6, WARM, 15.0, 9.0)
		add_halo(coast, coast.path[i] - out * 7.0 + Vector3.UP * 3.0, WARM, 8.0)
	for at: Vector3 in [Vector3(201, 3.0, -12.2), Vector3(209.6, 3.0, -7.4), Vector3(205, 3.2, 8.5)]:
		add_light(coast, at, WARM, 10.0, 3.6)
	# A lantern beside the camera, so Dac's face stays readable at night.
	add_light(coast, Vector3(202.6, 2.3, -3.4), WARM, 5.5, 1.5)
	add_halo(coast, coast.path[301] + Vector3.UP * 11.5, WARM, 16.0)
	# Two soft beams turning at the summit.
	beam_paint.shader = preload("res://menu/beam.gdshader")
	beams.position = coast.path[301] + Vector3.UP * 11.5
	coast.add_child(beams)
	for side: int in [-1, 1]:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.8
		cone.bottom_radius = 9.0
		cone.height = 130.0
		cone.cap_top = false
		cone.cap_bottom = false
		cone.material = beam_paint
		var beam := MeshInstance3D.new()
		beam.mesh = cone
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.rotation.z = side * PI / 2
		beam.position.x = side * 65.0
		beams.add_child(beam)


func add_light(parent: Node3D, at: Vector3, color: Color, reach: float, energy: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.omni_range = reach
	light.set_meta("energy", energy)
	parent.add_child(light)
	lights.append(light)


## A soft glow that always faces the camera, so a small lamp still reads from across the lagoon.
func add_halo(parent: Node3D, at: Vector3, color: Color, size: float) -> void:
	if not halos.has(color):
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://menu/halo.gdshader")
		paint.set_shader_parameter("color", color)
		halos[color] = paint
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = halos[color]
	var halo := MeshInstance3D.new()
	halo.mesh = quad
	halo.position = at
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(halo)
