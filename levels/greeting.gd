extends SkeletonModifier3D
## Layer a glance toward Dac over the villager's work animation.

const LINES := {
	"Miri": [
		"Shh, Dac. I’ve nearly got him. Or he’s got me.",
		"That float you made me? Still crooked. Still lucky.",
		"Vela spotted the ferry first. I owe her breakfast.",
		"Pip fed the fish guava. Now they spit out worms.",
		"Feel that, Dac? Something’s tapping under the pier.",
	],
	"Pip": [
		"Half a guava each. Little guy gets the bigger half.",
		"I can beat the fruit lift uphill. With a full basket!",
		"I made it down the steps before Bram’s second knock!",
		"Bram lets me win. Don’t tell him I know.",
		"The fruit lift went down empty. It came back wet.",
	],
	"Bram": [
		"Morning, Dac. I know that landing anywhere.",
		"If you must jump off my roof, use the new plank.",
		"Two knocks on the rail. That’s how we welcome a ferry.",
		"I don’t knock twice till I see Pip’s feet on that step.",
		"I put my hammer down, Dac. Who knocked back?",
	],
	"Vela": [
		"When I sail out, you’ll watch for me, won’t you?",
		"Your little friend can be captain. On the way back.",
		"Miri had both bowls out before I saw the ferry.",
		"See that speck? I’d know that crooked mast anywhere.",
		"Dac… how’s the tide going both ways?",
	],
}

# The floating heads and torsos are sibling bones. Match a point on the
# collar to one under the skull, independent of hair, hats and backpacks.
const COLLAR := {
	"Vela": Vector3(-0.076, 0.21, 0.0),
	"Bram": Vector3(0.0, 0.31, 0.0),
	"Pip": Vector3(0.0, 0.17, 0.053),
	"Miri": Vector3(0.0, 0.21, 0.0),
}
const NECK := {
	"Vela": Vector3(0.0, -0.327, 0.17),
	"Bram": Vector3(0.0, -0.45, 0.075),
	"Pip": Vector3(0.0, -0.36, 0.04),
	"Miri": Vector3(0.0, -0.43, 0.055),
}

var player: Node3D
var face: ShaderMaterial
var animation: AnimationPlayer
var elapsed := 0.0
var speaking := false:
	set(value):
		speaking = value
		# Keep the courier from walking back outside halfway through a greeting.
		if who == &"Pip":
			animation.speed_scale = 0.0 if value else 1.0
var next_line := 0
var attention := 0.0
var gaze := Vector2.ZERO
@onready var head := get_skeleton().find_bone("headJoint")
@onready var glass := get_skeleton().find_bone("GlassJoint")
@onready var torso := get_skeleton().find_bone("torsoJoint")
@onready var who := get_skeleton().get_parent().name
@onready var grip := get_skeleton().find_bone("right_handJoint")
@onready var wave := get_skeleton().find_bone("left_handJoint")


func speak() -> String:
	elapsed = 0.0
	var line: String = LINES[who][next_line]
	next_line = (next_line + 1) % LINES[who].size()
	return "[color=#ffcb67][b]%s[/b][/color]\n%s" % ["Auntie Miri" if who == &"Miri" else who, line]


func _process_modification_with_delta(delta: float) -> void:
	var rig := get_skeleton()
	var origin := rig.get_bone_pose_position(head)
	var chest := rig.get_bone_pose_rotation(torso)
	var collar: Vector3 = rig.get_bone_pose_position(torso) + chest * COLLAR[who]
	var lift := 0.0
	if glass >= 0:
		# Height relative to the animated head ignores the bounce in her steps.
		lift = smoothstep(-0.52, -0.06, rig.get_bone_pose_position(glass).y - origin.y)
	attention = move_toward(attention, 1.0 if speaking and lift == 0.0 else 0.0, delta * 3.5)
	elapsed += delta
	# The last line in each set is the first hint of trouble at sea.
	var warmth := attention if next_line != 0 else 0.0
	var work := animation.current_animation_position
	var grin := 0.0
	match who:
		&"Miri":
			# A laugh at Dac, or a tug on the line.
			grin = maxf(warmth * _beat(elapsed, 0.32, 0.98), _beat(work, 4.58, 5.69) * (1.0 - attention))
		&"Pip":
			grin = warmth * _beat(elapsed, 0.22, 1.55)
			face.set_shader_parameter("wink", warmth * _beat(elapsed, 0.68, 1.08))
		&"Bram":
			grin = warmth * _beat(elapsed, 0.62, 1.36)
			face.set_shader_parameter("brow", maxf(attention * _beat(elapsed, 0.15, 0.86), _beat(work, 2.77, 3.78)))
		&"Vela":
			grin = maxf(warmth * _beat(elapsed, 0.21, 1.22), _beat(work, 5.73, 7.18) * (1.0 - attention))
			face.set_shader_parameter("wink", smoothstep(0.7, 0.95, lift))
	face.set_shader_parameter("grin", grin)

	var dac := rig.to_local(player.global_position + Vector3.UP * 1.18)
	var toward := dac - origin
	var heading := chest.get_euler().y
	var turn := wrapf(atan2(toward.x, toward.z) - heading, -PI, PI)
	var yaw := heading + clampf(turn, -1.05, 1.05)
	var pitch := clampf(-atan2(toward.y, Vector2(toward.x, toward.z).length()), -0.35, 0.35)
	if glass >= 0 and attention > 0.0:
		var swivel := Quaternion(Vector3.UP, clampf(turn * 0.63, -0.95, 0.95) * attention)
		# Keep the wave out to the side so it doesn't cross her face.
		for joint: int in [torso, glass, wave, grip]:
			var offset := rig.get_bone_pose_position(joint) - collar
			var arc := swivel.slerp(Quaternion.IDENTITY, smoothstep(0.0, 0.38, offset.y)) if joint == wave else swivel
			rig.set_bone_pose_position(joint, collar + arc * offset)
			rig.set_bone_pose_rotation(joint, swivel * rig.get_bone_pose_rotation(joint))
		yaw = heading + clampf(turn * 0.82, -1.32, 1.32)
	var target := Quaternion.from_euler(Vector3(pitch, yaw, 0.0))
	var facing := rig.get_bone_pose_rotation(head).slerp(target, attention)
	rig.set_bone_pose_rotation(head, facing)
	var centered: Vector3 = collar - facing * NECK[who]
	rig.set_bone_pose_position(head, centered)
	# Notice Dac before he stops to talk. Follow only the angle the head
	# hasn't already turned through, and let the spyglass take priority.
	var local := facing.inverse() * (dac - centered)
	var direction := local.normalized()
	var interest := (1.0 - smoothstep(2.7, 4.3, local.length())) * smoothstep(-0.15, 0.3, direction.z)
	var glance := Vector2(direction.x, -direction.y).limit_length(0.8)
	gaze = gaze.move_toward(glance * Vector2(0.8, 0.5) * interest, delta * 6.0)
	face.set_shader_parameter("gaze", gaze * (1.0 - lift))
	if lift > 0.0:
		# The baked pose aims at her brow. Lower the barrel and hand together.
		var adjustment := centered - origin + facing * Vector3.DOWN * 0.05
		for joint: int in [glass, grip]:
			rig.set_bone_pose_position(joint, rig.get_bone_pose_position(joint) + adjustment * lift)


func _beat(time: float, start: float, end: float) -> float:
	return smoothstep(start, start + 0.08, time) * (1.0 - smoothstep(end - 0.1, end, time))
