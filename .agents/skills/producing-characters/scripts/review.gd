extends SceneTree
## Renders a review reel for one or more GLBs: a turntable, then every animation clip.
## Run it through review_model, which records the reel. Arguments after "--":
##   <title> <with_dac: 0|1> <flip: 0|1> <glb> [<glb> ...]
## Meshy models face +Z, toward the camera. flip turns models that face -Z (Godot's forward, like Dac).
## Prints "STAT ..." lines with triangles, height, bones, clips and texture sizes.
## Loads files at runtime, so GLBs under concept_art/ or build/ (not imported) work too.

const FPS := 30.0
const SPIN_SECONDS := 6.0
const CLIP_MIN := 2.0
const CLIP_MAX := 4.0
const DAC := "res://player/island_hero.glb"

var models: Array[Node3D] = []
var steps: Array[Dictionary] = []  # {label, seconds, clip}
var step := -1
var step_time := 0.0
var caption: Label
var pivot: Node3D
var facing := 0.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 4:
		push_error("Usage: -- <title> <with_dac 0|1> <flip 0|1> <glb> [<glb> ...]")
		quit(1)
		return
	var title := args[0]
	var with_dac := args[1] == "1"
	facing = PI if args[2] == "1" else 0.0
	pivot = Node3D.new()
	root.add_child(pivot)

	var x := 0.0
	var tallest := 0.0
	var clip_names: Array[String] = []
	for path in args.slice(3):
		var model := _load(path)
		if model == null:
			quit(1)
			return
		var box := _bounds(model)
		# Stand each model on the floor, side by side in the order given, turning about its own center.
		var holder := Node3D.new()
		holder.position.x = x + box.size.x / 2.0
		pivot.add_child(holder)
		holder.add_child(model)
		model.position = Vector3(-box.get_center().x, -box.position.y, -box.get_center().z)
		x += box.size.x + 0.25 * max(box.size.y, 0.5)
		tallest = max(tallest, box.size.y)
		models.append(model)
		_report(path, model, box)
		_clay(model)
		for player: AnimationPlayer in model.find_children("*", "AnimationPlayer", true, false):
			for clip in player.get_animation_list():
				if clip != "RESET" and not clip_names.has(clip):
					clip_names.append(clip)
	var width := x
	pivot.position.x = -width / 2.0

	if with_dac:
		var dac: Node3D = (load(DAC) as PackedScene).instantiate()
		root.add_child(dac)
		var dac_box := _bounds(dac)
		dac.position = Vector3(-width / 2.0 - dac_box.size.x - 0.3, -dac_box.position.y, 0)
		# Dac faces -Z, so turn him toward the camera.
		dac.rotation.y = PI * 1.15
		width += 2.0 * (dac_box.size.x + 0.3)
		tallest = max(tallest, dac_box.size.y)
		print("STAT dac height %.2f m" % dac_box.size.y)

	_stage(width, tallest)
	caption = Label.new()
	caption.position = Vector2(24, 18)
	caption.add_theme_font_size_override("font_size", 30)
	caption.add_theme_color_override("font_color", Color.BLACK)
	var layer := CanvasLayer.new()
	layer.add_child(caption)
	root.add_child(layer)

	steps.append({"label": title + "  turntable", "seconds": SPIN_SECONDS, "clip": ""})
	for clip in clip_names:
		var length := _clip_length(clip)
		steps.append({"label": "%s  %s  (%.1f s)" % [title, clip, length],
			"seconds": clamp(length, CLIP_MIN, CLIP_MAX), "clip": clip})
	_next()


func _process(delta: float) -> bool:
	if step >= steps.size():
		return true
	step_time += delta
	if steps[step]["clip"] == "":
		_turn(TAU * step_time / SPIN_SECONDS)
	if step_time >= steps[step]["seconds"]:
		_next()
	return step >= steps.size()


func _next() -> void:
	step += 1
	step_time = 0.0
	if step >= steps.size():
		return
	caption.text = steps[step]["label"]
	# Clips play from the three-quarter front view.
	_turn(0.0 if steps[step]["clip"] == "" else PI * 0.2)
	for model in models:
		for player: AnimationPlayer in model.find_children("*", "AnimationPlayer", true, false):
			var clip: String = steps[step]["clip"]
			if clip != "" and player.has_animation(clip):
				player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
				player.play(clip)
			else:
				player.stop()


func _turn(angle: float) -> void:
	for model in models:
		(model.get_parent() as Node3D).rotation.y = facing + angle


func _load(path: String) -> Node3D:
	var absolute := path if path.is_absolute_path() or path.begins_with("res://") else ProjectSettings.globalize_path("res://").path_join(path)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var error := doc.append_from_file(absolute, state)
	if error != OK:
		push_error("Could not load %s (error %d). Check the path and Git LFS." % [path, error])
		return null
	return doc.generate_scene(state) as Node3D


func _bounds(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var piece := _relative_transform(node, mesh) * mesh.get_aabb()
		box = piece if first else box.merge(piece)
		first = false
	return box


func _relative_transform(ancestor: Node3D, node: Node3D) -> Transform3D:
	var result := Transform3D.IDENTITY
	var current: Node = node
	while current != ancestor and current is Node3D:
		result = (current as Node3D).transform * result
		current = current.get_parent()
	return result


func _report(path: String, model: Node3D, box: AABB) -> void:
	var triangles := 0
	var textures := {}
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			triangles += (indices.size() if indices.size() > 0 else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
			var material := mesh.get_active_material(surface) as BaseMaterial3D
			if material and material.albedo_texture:
				var size := material.albedo_texture.get_size()
				textures["%dx%d" % [size.x, size.y]] = true
	var bones := 0
	for skeleton: Skeleton3D in model.find_children("*", "Skeleton3D", true, false):
		bones += skeleton.get_bone_count()
	var clips: Array[String] = []
	for player: AnimationPlayer in model.find_children("*", "AnimationPlayer", true, false):
		for clip in player.get_animation_list():
			clips.append("%s %.2fs" % [clip, player.get_animation(clip).length])
	print("STAT %s: %d triangles, height %.2f m, width %.2f m, %d bones, albedo %s" % [
		path.get_file(), triangles, box.size.y, box.size.x, bones, ", ".join(textures.keys()) if textures else "none"])
	print("STAT %s clips: %s" % [path.get_file(), ", ".join(clips) if clips else "none"])


## Untextured Meshy shapes come back nearly black; show them in light clay so the form reads.
func _clay(model: Node3D) -> void:
	var clay := StandardMaterial3D.new()
	clay.albedo_color = Color(0.86, 0.8, 0.72)
	clay.roughness = 0.8
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface) as BaseMaterial3D
			if material == null or material.albedo_texture == null or material.albedo_texture.get_width() < 8:
				mesh.set_surface_override_material(surface, clay)


func _clip_length(clip: String) -> float:
	for model in models:
		for player: AnimationPlayer in model.find_children("*", "AnimationPlayer", true, false):
			if player.has_animation(clip):
				return player.get_animation(clip).length
	return CLIP_MIN


func _stage(width: float, height: float) -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.82, 0.84, 0.86)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.75, 0.75, 0.78)
	environment.ambient_light_energy = 0.6
	var world := WorldEnvironment.new()
	world.environment = environment
	root.add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 30, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	root.add_child(sun)

	var floor := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(width + height * 4.0, width + height * 4.0)
	floor.mesh = plane
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color(0.7, 0.72, 0.7)
	floor.material_override = floor_material
	root.add_child(floor)

	var camera := Camera3D.new()
	camera.fov = 35.0
	# Leave headroom for raised arms and jumps.
	var fit: float = max(height * 1.35, width * 720.0 / 1280.0) * 1.2
	var distance := fit / (2.0 * tan(deg_to_rad(camera.fov / 2.0)))
	root.add_child(camera)
	# Nodes are not inside the tree yet during _initialize, so set the transform instead of calling look_at.
	var eye := Vector3(0, height * 0.6 + distance * 0.12, distance)
	camera.transform = Transform3D(Basis.looking_at(Vector3(0, height * 0.55, 0) - eye), eye)
	camera.current = true
