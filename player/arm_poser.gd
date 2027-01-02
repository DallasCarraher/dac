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
var player: Player
var palms: Dictionary[String, Vector3] = {}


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
	var depth := player.character.swim_weight
	var blend := smoothstep(0.12, 0.65, depth)
	if blend > 0.0 and player.attack == Player.Attack.NONE:
		# The feet find the sand first. Keep the hands out for balance until knee depth.
		var afloat := smoothstep(0.64, 1.0, depth)
		var effort := player.character.swim_effort * afloat
		var surface := 1.0 - smoothstep(0.0, 0.8, player.submerged)
		var to_model := player.character.model.transform.affine_inverse()
		var head := skeleton.find_bone("Head")
		var look := Quaternion(Vector3.RIGHT, -player.character.model.rotation.x * lerpf(0.32, 0.83, surface) * blend)
		skeleton.set_bone_pose_rotation(head, look * skeleton.get_bone_pose_rotation(head))
		# Both hands sweep out and back, fold in, then shoot forward as the feet kick.
		var phase := player.character.stroke
		var sweep := smoothstep(0.0, 0.28, phase) - smoothstep(0.28, 0.53, phase)
		var pull := smoothstep(0.06, 0.42, phase) - smoothstep(0.47, 0.76, phase)
		var tuck := smoothstep(0.24, 0.53, phase) - smoothstep(0.53, 0.76, phase)
		var spread := smoothstep(0.43, 0.65, phase) - smoothstep(0.65, 0.87, phase)
		for side: String in BONES:
			var sign_x := 1.0 if side == "R" else -1.0
			var t := TAU * phase + (PI if side == "L" else 0.0)
			var scull := Vector3(sign_x * (0.74 + 0.11 * sin(t)), 1.0 + 0.08 * sin(t), -0.16 - 0.25 * cos(t))
			# Skim the water even as the chest lifts. Underwater, follow the dive angle instead.
			var width := sign_x * (0.22 + 0.74 * sweep)
			var reach := Vector3(width, 2.05 - 0.96 * pull, -0.32 - 0.19 * pull + 0.19 * sweep)
			var skim := Vector3(width, player.swim_depth + 0.06 + 0.11 * sweep - 0.21 * pull, -1.14 + 0.89 * pull)
			reach = reach.lerp(to_model * skim, surface)
			place(skeleton, "Hand" + side, scull.lerp(reach, effort), blend, 1.0, sign_x * sweep * effort)
			var wrist := skeleton.get_bone_global_pose(skeleton.find_bone("Hand" + side))
			palms[side] = skeleton.to_global(wrist * PALM_OFFSET)
			var kick := Vector3(sign_x * (0.16 + 0.37 * spread), 0.03 + 0.47 * tuck, 0.1 + 0.12 * tuck)
			var tread := Vector3(sign_x * 0.23, 0.22 + 0.15 * cos(t), 0.24 * sin(t))
			place(skeleton, "Foot" + side, tread.lerp(kick, player.character.swim_effort), afloat)
	else:
		pose_shuffle(skeleton)
		pose_attack(skeleton)


## Quick sidesteps with the hands up. Each foot stays planted while the body moves over it, then lifts and catches up.
func pose_shuffle(skeleton: Skeleton3D) -> void:
	var character: Character = player.character
	var amount: float = character.shuffle_weight
	if amount <= 0.0:
		return
	for side: String in ["R", "L"]:
		var out: float = 1.0 if side == "R" else -1.0
		var cycle: float = TAU * (character.shuffle_phase + (0.0 if side == "R" else 0.5))
		var foot: Vector3 = Vector3(0.29 * out, 0.24, 0.0) + character.travel * character.shuffle_reach * cos(cycle)
		foot.y += character.shuffle_lift * maxf(0.0, -sin(cycle))
		place(skeleton, "Foot" + side, foot, amount)
		aim(skeleton, "Hand" + side, Vector3(-0.25 * out, 0.8, -0.55).normalized(), amount)
		place(skeleton, "Hand" + side, Vector3(0.5 * out, 0.98 + 0.04 * sin(cycle * 2.0), -0.36), amount)


# The floating limbs have no elbows or knees to constrain their reach.
func pose_attack(skeleton: Skeleton3D) -> void:
	var t: float = player.phase
	match player.attack:
		Player.Attack.PUNCH:
			var weight_in: float = smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.62, 1.0, t))
			var drive: float = smoothstep(0.16, 0.34, t) * (1.0 - smoothstep(0.52, 0.88, t))
			var fist_at := Vector3(0.64, 1.08, 0.39).lerp(Vector3(0.72, 1.32, -1.1), drive)
			place(skeleton, "HandR", fist_at, weight_in, 1.0 + 0.68 * drive)
			place(skeleton, "HandL", Vector3(-0.5, 0.89, -0.54 + drive), weight_in)
			place(skeleton, "FootR", Vector3(0.13, 0.28, 0.51), weight_in)
			place(skeleton, "FootL", Vector3(-0.16, 0.22 + 0.19 * drive, -0.55), weight_in)
		Player.Attack.UPPERCUT:
			var drive: float = smoothstep(0.0, 0.28, t)
			var amount: float = 1.0 - smoothstep(0.75, 1.0, t)
			place(skeleton, "HandR", Vector3(0.45, 0.65, -0.35).lerp(Vector3(0.22, 2.15, -0.3), drive), amount, 1.0 + 0.7 * drive)
			place(skeleton, "HandL", Vector3(-0.52, 0.72, 0.1), amount)
			place(skeleton, "FootR", Vector3(0.17, 0.62, -0.28), amount * drive)
			place(skeleton, "FootL", Vector3(-0.14, 0.1, 0.16), amount * drive)
		Player.Attack.KICK:
			var extend: float = smoothstep(0.06, 0.25, t) * (1.0 - smoothstep(0.74, 0.96, t))
			place(skeleton, "FootR", Vector3(1.24, 0.13, -0.22), extend, 1.35, -1.4)
			place(skeleton, "FootL", Vector3(-0.19, 0.35, 0.23), extend)
			place(skeleton, "HandL", Vector3(-0.88, 1.35, 0.21), extend)
			place(skeleton, "HandR", Vector3(0.34, 1.18, -0.45), extend)
		Player.Attack.THROW:
			# Each follow-through sets up the next stroke on the opposite side.
			var sweep: float = smoothstep(0.0, 0.82, t)
			var side: float = (1.0 - 2.0 * sweep) * (-1.0 if player.backhand else 1.0)
			var reach: float = sin(PI * sweep)
			var amount: float = 1.0 - smoothstep(1.0, 1.7, t)
			if not player.chaining:
				amount *= smoothstep(0.0, 0.23, t)
			# Lead with the fingertips rather than carrying the idle wrist through the arc.
			aim(skeleton, "HandR", Vector3(0.65 * side, 0.18, -1.0).normalized(), amount)
			place(skeleton, "HandR", Vector3(0.18 + side * 0.59, 1.06 + side * 0.2, -0.39 - 0.57 * reach), amount)
			if player.character.glide_draw <= 0.0:
				place(skeleton, "HandL", Vector3(-0.62, 0.78, -0.34 * side), amount)
				if player.is_on_floor() and player.character.clip == &"Idle" and not player.character.shuffling:
					place(skeleton, "FootL", Vector3(-0.32, 0.24, -0.24), amount)
					place(skeleton, "FootR", Vector3(0.31, 0.24, 0.19), amount)
		Player.Attack.NONE:
			if player.charge > 0.2:
				var gather: float = smoothstep(0.2, 0.65, player.charge)
				aim(skeleton, "HandR", Vector3.FORWARD, gather)
				place(skeleton, "HandR", Vector3(0.6, 0.96, 0.16), gather)


func place(skeleton: Skeleton3D, bone: String, at: Vector3, amount: float, size: float = 1.0, yaw: float = 0.0) -> void:
	var index: int = skeleton.find_bone(bone)
	var pose: Transform3D = skeleton.get_bone_global_pose(index)
	pose.origin = pose.origin.lerp(at, amount)
	pose.basis = Basis(Vector3.UP, yaw * amount) * pose.basis.scaled(Vector3.ONE * lerpf(1.0, size, amount))
	skeleton.set_bone_global_pose(index, pose)


# Bones point along their own Y axis.
func aim(skeleton: Skeleton3D, bone_name: String, direction: Vector3, amount: float) -> void:
	var bone: int = skeleton.find_bone(bone_name)
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	var swing := Quaternion(pose.basis.y.normalized(), direction)
	pose.basis = Basis(Quaternion.IDENTITY.slerp(swing, amount)) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)


func turn(skeleton: Skeleton3D, bone: int, rotation_wanted: Quaternion, amount: float) -> void:
	skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(rotation_wanted, amount))
