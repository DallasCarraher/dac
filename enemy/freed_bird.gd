class_name FreedBird
extends FreedAnimal
## The real bird. Pops out flapping wildly, forgets to flap, drops like a stone, and its old iron head bounces off its own.
## Then it remembers how to fly, does a lap of honor around Dac and stays to greet him.

## How high above the floor it flaps, in meters.
@export var flap_height: float = 1.9
## How long it flaps before it forgets to, in seconds.
@export var flap_time: float = 1.0
## How long it hangs in the air before it drops, in seconds.
@export var hang_time: float = 0.55
## How long it is dizzy after the iron head hits it, in seconds.
@export var dizzy_time: float = 1.2
## How long its lap around Dac takes, in seconds.
@export var lap_time: float = 1.9

enum Mood { FLAPPING, HANGING, FALLING, DIZZY, FLYING, HAPPY }

# How high the top of its head is, in meters.
const HEAD_HEIGHT: float = 0.8

var mood: Mood = Mood.FLAPPING
var lap_center: Vector3


func pop_out(from: Vector3, to: Vector3, broken: Node3D) -> void:
	super(from, to + Vector3.UP * flap_height, broken)
	home = to
	part.scale = Vector3.ONE * 0.85
	var story: Tween = create_tween()
	story.tween_interval(POP_TIME + flap_time)
	story.tween_callback(set.bind("mood", Mood.HANGING))
	story.tween_interval(hang_time)
	story.tween_callback(set.bind("mood", Mood.FALLING))
	story.tween_property(self, "global_position", home, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	story.tween_callback(land)
	story.tween_interval(0.45)
	story.tween_callback(bonk)
	story.tween_interval(dizzy_time)
	story.tween_callback(take_off)
	story.tween_method(lap, 0.0, 1.0, lap_time)
	story.tween_callback(set.bind("mood", Mood.HAPPY))
	story.tween_callback(squash)
	# The iron head goes up out of sight, and comes down just after the bird has landed.
	var falling: float = POP_TIME + flap_time + hang_time + 0.28 + 0.45
	create_tween().tween_method(fly.bind(part, from, home + Vector3.UP * HEAD_HEIGHT, part_height), 0.0, 1.0, falling)
	part.create_tween().tween_property(part, "rotation:x", TAU * 3.0, falling)


func _physics_process(delta: float) -> void:
	super(delta)
	var bird: BirdModel = model
	var head: Vector3 = Vector3.ZERO
	var lean: float = 0.0
	var roll: float = 0.0
	match mood:
		Mood.FLAPPING:
			bird.pose_wings(0.5 + 1.0 * sin(age * 50.0))
			bird.pose_legs(0.6 * sin(age * 30.0))
			head.y = 0.4 * sin(age * 12.0)
		Mood.HANGING:
			# Wings out and quite still: first it looks at Dac, then down.
			face_player(delta)
			bird.pose_wings(0.45)
			bird.pose_legs(0.0)
			head.x = 0.55
		Mood.FALLING:
			bird.pose_wings(1.5)
			bird.pose_legs(-0.5)
			head.x = -0.4
		Mood.DIZZY:
			bird.pose_wings(-0.15)
			bird.pose_legs(0.0)
			head = Vector3(0.25 * cos(age * 9.0), 0.0, 0.35 * sin(age * 9.0))
			roll = 0.12 * sin(age * 4.5)
		Mood.FLYING:
			bird.pose_wings(0.4 + 0.7 * sin(age * 28.0))
			bird.pose_legs(0.8)
			lean = 0.5
			head.x = -0.35
			roll = -0.25
		Mood.HAPPY:
			greet(delta)
			bird.pose_legs(0.0)
			if player_near():
				bird.pose_wings(0.35 + 0.45 * sin(age * 16.0))
				head.z = 0.2 * sin(age * 5.0)
			else:
				bird.pose_wings(-0.1)
	bird.turn("Head", head)
	bird.turn("Crest", Vector3(0.15 * sin(age * 8.0), 0.0, 0.0))
	bird.turn("Tail", Vector3(0.0, 0.3 * sin(age * 12.0) if mood == Mood.HAPPY else 0.0, 0.0))
	bird.rotation.x = lean
	bird.rotation.z = roll


func land() -> void:
	mood = Mood.DIZZY
	$BonkSound.play()
	squash()


func bonk() -> void:
	$BonkSound.play()
	squash()
	drop_part(HEAD_HEIGHT)


func take_off() -> void:
	mood = Mood.FLYING
	$HopSound.play()
	lap_center = player.global_position if player_near() else home + global_basis.x * 1.5


## One circle around the lap's center. It starts and ends at home.
func lap(along: float) -> void:
	var out: Vector3 = home - lap_center
	out.y = 0.0
	var radius: float = lerpf(out.length(), 1.6, sin(PI * along))
	var round_it: Vector3 = (out.normalized() if out.length() > 0.1 else Vector3.BACK).rotated(Vector3.UP, TAU * along) * radius
	var next: Vector3 = Vector3(lap_center.x, home.y + 2.0 * sin(PI * along), lap_center.z) + round_it
	var ahead: Vector3 = next - global_position
	if Vector2(ahead.x, ahead.z).length() > 0.005:
		rotation.y = lerp_angle(rotation.y, atan2(-ahead.x, -ahead.z), 0.3)
	global_position = next
