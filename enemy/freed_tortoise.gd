class_name FreedTortoise
extends FreedAnimal
## The real tortoise. Lands on its back and can't get up, until its old iron dome lands on its belly and flips it over.
## Then it hides in its shell, peeks out, and stays to greet Dac.

## How long it hides, in seconds.
@export var hide_time: float = 0.9
## How long it peeks out, in seconds.
@export var peek_time: float = 1.0

enum Mood { FLIPPED, FLIPPING, HIDING, PEEKING, HAPPY }

# From its feet to the top of its shell, in meters. On its back it rests on that.
const HEIGHT: float = 0.65

var mood: Mood = Mood.FLIPPED
# How far it is rolled over. PI is upside down.
var roll: float = PI
var tucked: float = 0.0

# A dark opening with eyes in it, shown while its head is in.
@onready var hole: Node3D = $Model/Hole
@onready var eyes: Node3D = $Model/Hole/Eyes


func pop_out(from: Vector3, to: Vector3, broken: Node3D) -> void:
	super(from, to, broken)
	part.scale = Vector3.ONE * model_size.y
	var story: Tween = create_tween()
	story.tween_method(fly.bind(part, from, to + Vector3.UP * HEIGHT, part_height), 0.0, 1.0, part_time)
	story.parallel().tween_property(part, "rotation:x", TAU * 2.0, part_time)
	story.tween_callback(bonk)
	story.tween_method(flip, 0.0, 1.0, 0.5)
	story.tween_callback(land)
	story.tween_interval(hide_time)
	story.tween_callback(set.bind("mood", Mood.PEEKING))
	story.tween_interval(peek_time)
	story.tween_callback(set.bind("mood", Mood.HAPPY))


func _physics_process(delta: float) -> void:
	super(delta)
	var tortoise: TortoiseModel = model
	var head: Vector3 = Vector3.ZERO
	var tilt: float = 0.0
	var hidden: float = 0.0
	match mood:
		Mood.FLIPPED:
			# Paddles its legs and rocks, which only turns it slowly around.
			for i: int in tortoise.LEGS.size():
				tortoise.turn(tortoise.LEGS[i], Vector3(0.7 * sin(age * 14.0 + i * 1.7), 0.0, 0.0))
			# Upside down, lowering the head lifts it off the floor.
			head = Vector3(0.4, 0.5 * sin(age * 5.0), 0.0)
			tilt = 0.22 * sin(age * 6.0)
			rotation.y += delta * 0.8
		Mood.FLIPPING:
			tortoise.walk(0.0)
		Mood.HIDING:
			face_player(delta)
			tortoise.walk(0.0)
			hidden = 1.0
			tilt = 0.04 * sin(age * 50.0)
		Mood.PEEKING:
			# Only the head comes out, and looks left and right.
			face_player(delta)
			hidden = 1.0
			head.y = 0.45 * sin(age * 7.0)
		Mood.HAPPY:
			greet(delta)
			tortoise.walk(0.0)
			if player_near():
				head = Vector3(0.2 * sin(age * 9.0), 0.0, 0.18 * sin(age * 4.5))
	tucked = move_toward(tucked, hidden, delta / 0.2)
	tortoise.tuck(tucked, minf(tucked, 0.35) if mood == Mood.PEEKING else tucked)
	tortoise.turn("Head", head)
	hole.visible = mood == Mood.HIDING and tucked > 0.8
	# Two quick blinks.
	eyes.scale.y = 0.1 if fposmod(age * 2.2, 1.0) < 0.2 else 1.0
	tortoise.turn("Tail", Vector3(0.0, 0.5 * sin(age * 16.0) if mood == Mood.HAPPY else 0.0, 0.0))
	tortoise.rotation.z = roll + tilt
	# Roll around its middle instead of its feet, and sink to the floor while its legs are in.
	tortoise.position.y = HEIGHT / 2.0 * (1.0 - cos(roll)) - 0.14 * tucked


func bonk() -> void:
	$BonkSound.play()
	squash()
	mood = Mood.FLIPPING
	drop_part(HEIGHT)


func flip(along: float) -> void:
	fly(along, self, home, home, 0.9)
	roll = lerpf(PI, TAU, smoothstep(0.0, 1.0, along))


func land() -> void:
	roll = 0.0
	mood = Mood.HIDING
	$BonkSound.play()
	squash()
