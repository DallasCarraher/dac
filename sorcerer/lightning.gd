class_name Lightning
extends MeshInstance3D
## Strands of lightning that crackle along a chain of bones, such as an arm from the shoulder to the hand.

## The bones the lightning runs along, in order.
@export var bones: PackedStringArray
## The skeleton those bones belong to.
@export var rig: Skeleton3D
## How many strands crackle at once.
@export var strands: int = 3
## How far the strands stray from the bones, in meters.
@export var spread: float = 0.13
## Half the width of a strand, in meters.
@export var thickness: float = 0.045
## Seconds before the strands jump to a new shape. Lower looks more violent.
@export var jump_time: float = 0.07

const KINKS: int = 12

var offsets: Array[PackedVector3Array] = []
var time_left: float = 0.0
var ribbon := ImmediateMesh.new()


func _ready() -> void:
	mesh = ribbon
	# The strands are built in world space, where the bones and the camera are.
	top_level = true
	global_transform = Transform3D.IDENTITY


func _process(delta: float) -> void:
	time_left -= delta
	if time_left <= 0.0:
		time_left = jump_time
		jump()
	draw()


func jump() -> void:
	offsets.clear()
	for strand: int in strands:
		var points := PackedVector3Array()
		for i: int in KINKS + 1:
			# The ends stay close to the bones, so a strand always looks attached.
			var stray: float = spread * sin(PI * clampf(float(i) / KINKS, 0.08, 0.92))
			points.append(Vector3(randfn(0.0, 0.6), randfn(0.0, 0.6), randfn(0.0, 0.6)).limit_length() * stray)
		offsets.append(points)


func draw() -> void:
	ribbon.clear_surfaces()
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or bones.size() < 2:
		return
	var path := Curve3D.new()
	for bone: String in bones:
		path.add_point(rig.global_transform * rig.get_bone_global_pose(rig.find_bone(bone)).origin)
	for points: PackedVector3Array in offsets:
		ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var previous: Vector3 = path.sample_baked(0.0) + points[0]
		for i: int in KINKS + 1:
			var along: float = float(i) / KINKS
			var point: Vector3 = path.sample_baked(along * path.get_baked_length()) + points[i]
			var next: Vector3 = point
			if i < KINKS:
				next = path.sample_baked((along + 1.0 / KINKS) * path.get_baked_length()) + points[i + 1]
			# Turn the flat strip to face the camera.
			var side: Vector3 = (next - previous).cross(camera.global_position - point).normalized() * thickness
			for edge: float in [0.0, 1.0]:
				ribbon.surface_set_uv(Vector2(edge, along))
				ribbon.surface_set_color(Color.WHITE)
				ribbon.surface_add_vertex(point + side * (edge * 2.0 - 1.0))
			previous = point
		ribbon.surface_end()
