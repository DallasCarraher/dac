class_name GruntPoser
extends SkeletonModifier3D
## Points an automaton's cannon arms at a target on top of his walk, and kicks one up when it fires.
## It also lifts his face toward the target, so his hat never hides his eyes from the camera.

## How long the arm takes to come up or drop, in seconds.
@export var pose_lag: float = 0.12
## How long the kick from a shot takes to settle, in seconds.
@export var recoil_time: float = 0.25
## How far a shot kicks the arm up, in degrees.
@export var recoil_angle: float = 22.0
## How far above level he holds his face, in degrees. The camera looks down on him from behind the player.
@export var face_angle: float = 8.0

# The node at the end of each cannon, by side: "Left" or "Right".
var muzzles: Dictionary[String, Node3D] = {}
# From the wrist bone to the end of the barrel, in meters.
var barrel_length: float
var target: Vector3
var wanted: bool = false
var weight: float = 0.0
var watching: bool = false
var face_weight: float = 0.0
# Where a punching right arm points, in the model's own directions, and how much it takes over from the walk.
var fist_direction: Vector3 = Vector3.BACK
var fist_weight: float = 0.0
var recoil: Dictionary[String, float] = {"Left": 0.0, "Right": 0.0}


func aim(point: Vector3, raised: bool, watch: bool) -> void:
	target = point
	wanted = raised
	watching = watch


func _process_modification_with_delta(delta: float) -> void:
	weight = lerpf(weight, 1.0 if wanted else 0.0, 1.0 - exp(-delta / pose_lag))
	var skeleton: Skeleton3D = get_skeleton()
	# Aim from the middle of the shoulders, so a pair of cannons points side by side instead of crossing.
	var middle: Vector3 = Vector3.ZERO
	for side: String in muzzles:
		middle += skeleton.get_bone_global_pose(skeleton.find_bone("mixamorig_%sArm" % side)).origin / muzzles.size()
	var forward: Vector3 = middle.direction_to(skeleton.to_local(target))
	for side: String in muzzles:
		recoil[side] = move_toward(recoil[side], 0.0, delta / recoil_time)
		var shoulder: int = skeleton.find_bone("mixamorig_%sArm" % side)
		var elbow: int = skeleton.find_bone("mixamorig_%sForeArm" % side)
		var wrist: int = skeleton.find_bone("mixamorig_%sHand" % side)
		var direction: Vector3 = forward.slerp(Vector3.UP, recoil[side] * recoil_angle / 90.0)
		point_bone(skeleton, shoulder, elbow, direction, weight)
		point_bone(skeleton, elbow, wrist, direction, weight)
		var hand: Vector3 = skeleton.get_bone_global_pose(wrist).origin
		var barrel: Vector3 = skeleton.get_bone_global_pose(elbow).origin.direction_to(hand)
		muzzles[side].global_position = skeleton.to_global(hand + barrel * barrel_length)

	if fist_weight > 0.0:
		var bones: Array[int] = []
		for bone: String in ["Arm", "ForeArm", "Hand"]:
			bones.append(skeleton.find_bone("mixamorig_Right" + bone))
		point_bone(skeleton, bones[0], bones[1], fist_direction, fist_weight)
		point_bone(skeleton, bones[1], bones[2], fist_direction, fist_weight)

	# The model faces +Z.
	face_weight = lerpf(face_weight, 1.0 if watching else 0.0, 1.0 - exp(-delta / pose_lag))
	var head: int = skeleton.find_bone("mixamorig_Head")
	var ahead: Vector3 = skeleton.to_local(target) - skeleton.get_bone_global_pose(head).origin
	ahead.y = 0.0
	ahead = ahead.normalized() + Vector3.UP * tan(deg_to_rad(face_angle))
	var level: Quaternion = Basis.looking_at(ahead, Vector3.UP, true).get_rotation_quaternion()
	var neck: Quaternion = skeleton.get_bone_global_pose(skeleton.get_bone_parent(head)).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(head, skeleton.get_bone_pose_rotation(head).slerp(neck.inverse() * level, face_weight))


func point_bone(skeleton: Skeleton3D, bone: int, tip: int, direction: Vector3, amount: float) -> void:
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	var current: Vector3 = pose.origin.direction_to(skeleton.get_bone_global_pose(tip).origin)
	var turn: Quaternion = Quaternion.IDENTITY.slerp(Quaternion(current, direction), amount)
	var parent: Quaternion = skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(bone, parent.inverse() * turn * pose.basis.get_rotation_quaternion())
