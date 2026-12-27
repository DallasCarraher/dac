class_name TrailingBone
extends SkeletonModifier3D
## Makes a bone of hair or cloth lag behind the character, on top of whatever animation is playing.
## How springy and heavy all of them feel is set on the Character.

var character: Character
var bone_name: String
## Length of the hair or cloth, in meters.
var length: float
## The side facing away from the body, in the bone's own directions. The bone resists swinging the other way,
## into the body. Zero lets it swing freely.
var outward: Vector3
## How far this bone swings compared to the others. Hair is stiffer than cloth.
var looseness: float

var tip_position: Vector3 = Vector3.INF
var tip_velocity: Vector3


func _init(for_character: Character, bone: String, bone_length: float, away: Vector3, loose: float) -> void:
	character = for_character
	bone_name = bone
	length = bone_length
	outward = away
	looseness = loose


func _process_modification_with_delta(delta: float) -> void:
	if delta <= 0.0:
		return
	var skeleton: Skeleton3D = get_skeleton()
	var bone: int = skeleton.find_bone(bone_name)
	# Where the animation alone would put the bone.
	var rigid: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(bone)
	var rigid_arm: Vector3 = rigid.basis.y.normalized() * length
	if not tip_position.is_finite() or tip_position.distance_to(rigid.origin) > length + 1.0:
		# Respawning moved him, so don't drag the bone across the level.
		tip_position = rigid.origin + rigid_arm
		tip_velocity = Vector3.ZERO

	# A spring pulls the tip home while the air holds it back. The faster he moves, the further it trails.
	tip_velocity += (rigid.origin + rigid_arm - tip_position) * character.trail_stiffness / looseness * delta
	tip_velocity = character.wind + (tip_velocity - character.wind) * exp(-character.trail_drag * delta)
	var arm: Vector3 = tip_position + tip_velocity * delta - rigid.origin

	var out: Vector3 = (rigid.basis * outward).normalized()
	arm -= out * minf((arm - rigid_arm).dot(out), 0.0)
	# Swing toward the tip, but never past the limit or longer than the bone really is.
	var from: Vector3 = rigid_arm / length
	var axis: Vector3 = from.cross(arm)
	var angle: float = minf(from.angle_to(arm), deg_to_rad(character.trail_angle) * looseness)
	var swing: Basis = Basis.IDENTITY if axis.is_zero_approx() else Basis(axis.normalized(), angle)

	var new_position: Vector3 = rigid.origin + swing * rigid_arm
	tip_velocity = (new_position - tip_position) / delta
	tip_position = new_position
	skeleton.set_bone_global_pose(bone, skeleton.global_transform.affine_inverse() * Transform3D(swing * rigid.basis, rigid.origin))
