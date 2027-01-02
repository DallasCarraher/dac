class_name FreedCrab
extends FreedAnimal
## The real crab. Pops out dizzy, gets its old shell dropped on its head, throws that off, then stays to wave at Dac.

## How long it runs in circles under the lid, in seconds.
@export var blind_time: float = 1.5

enum Mood { DIZZY, BLIND, PEEKING, HAPPY }

# Where the lid sits on the crab's head.
const LID_ON: Vector3 = Vector3(0.0, 0.34, 0.0)
const LID_SCALE: float = 0.85

var mood: Mood = Mood.DIZZY


func pop_out(from: Vector3, to: Vector3, broken: Node3D) -> void:
	super(from, to, broken)
	part.scale = Vector3.ONE * LID_SCALE
	var story: Tween = create_tween()
	story.tween_method(fly.bind(part, from, to + LID_ON, part_height), 0.0, 1.0, part_time)
	story.parallel().tween_property(part, "rotation:x", TAU * 2.0, part_time)
	story.tween_callback(bonk)
	story.tween_interval(0.5)
	story.tween_callback(set.bind("mood", Mood.BLIND))
	story.tween_method(circle, 0.0, 1.0, blind_time)
	story.tween_callback(set.bind("mood", Mood.PEEKING))
	# Lift the front of the lid to peek out, then toss it.
	story.tween_property(part, "rotation:x", TAU * 2.0 + 0.6, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	story.parallel().tween_property(part, "position:y", LID_ON.y + 0.16, 0.25)
	story.tween_interval(0.8)
	story.tween_callback(set.bind("mood", Mood.HAPPY))
	story.tween_method(toss, 0.0, 1.0, 0.6)
	story.tween_callback(part.queue_free)


func _physics_process(delta: float) -> void:
	super(delta)
	var crab: CrabModel = model
	match mood:
		Mood.DIZZY:
			crab.walk(0.0)
			crab.pose_eyes(Vector3(sin(age * 11.0), 0.0, cos(age * 11.0)) * 0.4)
			crab.pose_claws(-0.5, 0.2, sin(age * 5.0) * 0.2)
			crab.rotation.z = sin(age * 5.0) * 0.16
		Mood.BLIND:
			crab.walk(delta * 2.5)
			crab.pose_claws(-0.3, 0.9, sin(age * 20.0) * 0.3)
			crab.rotation.z = 0.0
		Mood.PEEKING:
			face_player(delta)
			crab.walk(0.0)
			crab.pose_claws(0.1, 0.0)
			crab.pose_eyes(Vector3(0.0, 0.0, sin(age * 9.0) * 0.3))
		Mood.HAPPY:
			greet(delta)
			crab.walk(0.0)
			crab.pose_eyes(Vector3.ZERO)
			crab.pose_claws(0.0, 0.0, sin(age * 10.0) * 0.45 if player_near() else 0.0)


func bonk() -> void:
	$BonkSound.play()
	part.position = LID_ON
	var crab: CrabModel = model
	crab.rotation.z = 0.0
	crab.pose_claws(-0.3, 0.9)
	squash()


## Two small laps around where it stands, turning as it goes.
func circle(along: float) -> void:
	var angle: float = along * TAU * 2.0
	global_position = home + Vector3(sin(angle), 0.0, cos(angle) - 1.0) * 0.3
	rotation.y += 0.12


## Throws the lid back over its shoulder. It shrinks away before it lands.
func toss(along: float) -> void:
	part.position = Vector3(0.0, LID_ON.y + 0.16 + 5.0 * along * (1.0 - along), 1.6 * along)
	part.rotation.x = TAU * 2.0 + 0.6 + along * 7.0
	part.scale = Vector3.ONE * LID_SCALE * maxf(1.0 - along ** 3, 0.01)
