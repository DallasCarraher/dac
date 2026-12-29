class_name ArmPoser
extends SkeletonModifier3D
## Points an arm somewhere and closes its hand, on top of whatever animation is playing.

## How long an arm takes to move into or out of its pose, in seconds.
@export var pose_lag: float = 0.06

# From the wrist to the middle of the palm, in hand-local meters.
const PALM_OFFSET: Vector3 = Vector3.UP * 0.1
const BONES: Dictionary[String, Array] = {
	"R": ["UpperArmR", "ForearmR", "HandR"],
	"L": ["UpperArmL", "ForearmL", "HandL"],
}

# Rotations of the finger and thumb bones in a closed fist, by bone.
var fist: Dictionary[int, Quaternion] = {}
# For each arm, where the upper arm and forearm point, in the character's directions.
var upper: Dictionary[String, Vector3] = {"R": Vector3.UP, "L": Vector3.UP}
var lower: Dictionary[String, Vector3] = {"R": Vector3.UP, "L": Vector3.UP}
var wanted: Dictionary[String, bool] = {"R": false, "L": false}
var weight: Dictionary[String, float] = {"R": 0.0, "L": 0.0}
var grip: Dictionary[String, Vector3] = {}
var grip_weight: Dictionary[String, float] = {"R": 0.0, "L": 0.0}


## Copies the closed hands out of a clip that has them, at `time` seconds.
func learn_fist(clip: Animation, time: float) -> void:
	for track: int in clip.get_track_count():
		var bone: String = clip.track_get_path(track).get_concatenated_subnames()
		if clip.track_get_type(track) == Animation.TYPE_ROTATION_3D and (bone.begins_with("Finger") or bone.begins_with("Thumb")):
			fist[get_skeleton().find_bone(bone)] = clip.rotation_track_interpolate(track, time)


## Holds an arm in a pose until `release` is called.
func point(side: String, upper_arm: Vector3, forearm: Vector3) -> void:
	wanted[side] = true
	grip.erase(side)
	upper[side] = upper_arm.normalized()
	lower[side] = forearm.normalized()


## Dac's floating palms can follow a handle beyond the reach of the arm bones.
func hold(side: String, handle: Vector3, amount: float) -> void:
	# Arc behind the ears instead of taking a straight line through the head.
	grip[side] = handle + Vector3.BACK * 0.8 * (1.0 - amount)
	grip_weight[side] = amount


## Gives both arms back to the animation.
func release(delta: float) -> void:
	for side: String in BONES:
		wanted[side] = false
		grip_weight[side] = move_toward(grip_weight[side], 0.0, delta / pose_lag)


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	for side: String in BONES:
		weight[side] = lerpf(weight[side], 1.0 if wanted[side] else 0.0, 1.0 - exp(-delta / pose_lag))
		var amount: float = weight[side]
		if amount < 0.01:
			continue
		aim(skeleton, BONES[side][0], upper[side], amount)
		aim(skeleton, BONES[side][1], lower[side], amount)
		# Straighten the wrist, so the hand carries on in line with the forearm.
		var hand: int = skeleton.find_bone(BONES[side][2])
		turn(skeleton, hand, skeleton.get_bone_rest(hand).basis.get_rotation_quaternion(), amount)
		var curl: float = amount
		if grip.has(side):
			# Keep the fingers loose on the reach and wrap them around the handle on contact.
			curl *= smoothstep(0.6, 1.0, grip_weight[side])
			var pose: Transform3D = skeleton.get_bone_global_pose(hand)
			var wrist: Vector3 = grip[side] - pose.basis * PALM_OFFSET
			pose.origin = pose.origin.lerp(wrist, grip_weight[side])
			skeleton.set_bone_global_pose(hand, pose)
		for bone: int in fist:
			if skeleton.get_bone_name(bone).ends_with(side):
				turn(skeleton, bone, fist[bone], curl)


# Bones point along their own Y axis.
func aim(skeleton: Skeleton3D, bone_name: String, direction: Vector3, amount: float) -> void:
	var bone: int = skeleton.find_bone(bone_name)
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	var swing := Quaternion(pose.basis.y.normalized(), direction)
	pose.basis = Basis(Quaternion.IDENTITY.slerp(swing, amount)) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)


func turn(skeleton: Skeleton3D, bone: int, rotation_wanted: Quaternion, amount: float) -> void:
	skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(rotation_wanted, amount))
