class_name FreedBoar
extends FreedAnimal
## The real boar. Pops out dizzy, gets its old iron snout stuck on its nose, sneezes it off,
## then stays to wag its tail at Dac.

## How long it tries to shake the snout off, in seconds.
@export var shake_time: float = 1.0
## How long the sneeze builds up, in seconds.
@export var sneeze_time: float = 1.3
## How far the sneeze shoots the snout, in meters.
@export var sneeze_distance: float = 9.0

enum Mood { DIZZY, STUCK, SNEEZING, SHOCKED, HAPPY }

var mood: Mood = Mood.DIZZY
# Seconds since the mood began.
var mood_age: float = 0.0

# On the nose, and moves with the head.
@onready var nose: Node3D = $Nose/Snout


func pop_out(from: Vector3, to: Vector3, broken: Node3D) -> void:
	super(from, to, broken)
	part.scale = Vector3.ONE * nose.global_basis.get_scale().x
	var story: Tween = create_tween()
	story.tween_method(drop.bind(from), 0.0, 1.0, part_time)
	story.tween_callback(bonk)
	story.tween_interval(shake_time)
	story.tween_callback(feel.bind(Mood.SNEEZING))
	story.tween_interval(sneeze_time)
	story.tween_callback(sneeze)
	story.tween_interval(0.9)
	story.tween_callback(feel.bind(Mood.HAPPY))


func feel(next: Mood) -> void:
	mood = next
	mood_age = 0.0


func _physics_process(delta: float) -> void:
	super(delta)
	mood_age += delta
	var boar: BoarModel = model
	var head: Vector3 = Vector3.ZERO
	var ears: float = 0.0
	var lean: float = 0.0
	match mood:
		Mood.DIZZY:
			boar.brace(0.3, 0.3)
			head = Vector3(0.2 * cos(age * 9.0), 0.0, 0.3 * sin(age * 9.0))
			ears = 0.5
		Mood.STUCK:
			face_player(delta)
			boar.brace(0.3, 0.3)
			head = Vector3(0.1, 0.5 * sin(mood_age * 24.0), 0.0)
			ears = 0.8 * sin(mood_age * 24.0)
		Mood.SNEEZING:
			# Three breaths, each deeper than the last: ah, ah, AH...
			var breath: float = mood_age / sneeze_time * 3.0
			var depth: float = (floorf(breath) + smoothstep(0.0, 0.5, fposmod(breath, 1.0))) / 3.0
			head.x = -0.6 * depth + 0.03 * sin(mood_age * 60.0) * depth
			lean = -0.14 * depth
			ears = 0.9 * depth
			boar.brace(0.0, 0.0)
		Mood.SHOCKED:
			var fade: float = 1.0 - smoothstep(0.15, 0.5, mood_age)
			head.x = 0.6 * fade
			lean = 0.14 * fade
			ears = -0.5
			boar.brace(0.5 * fade, -0.3 * fade)
		Mood.HAPPY:
			greet(delta)
			boar.walk(0.0)
			if player_near():
				head = Vector3(-0.12, 0.0, 0.15 * sin(age * 5.0))
				ears = 0.35 * sin(age * 10.0)
	boar.turn("Head", head)
	boar.pose_ears(ears)
	boar.turn("Tail", Vector3(0.0, 0.0, 0.6 * sin(age * 18.0)) if mood == Mood.HAPPY else Vector3.ZERO)
	boar.rotation.x = lean


## The snout tumbles down toward the nose, wherever the dizzy head has moved it.
func drop(along: float, from: Vector3) -> void:
	fly(along, part, from, nose.global_position, part_height)
	part.global_rotation = nose.global_rotation + Vector3(TAU * 2.0 * along, 0.0, 0.0)


func bonk() -> void:
	part.reparent(nose)
	part.transform = Transform3D.IDENTITY
	$BonkSound.play()
	squash()
	feel(Mood.STUCK)


func sneeze() -> void:
	feel(Mood.SHOCKED)
	$SneezeSound.play()
	$Nose/Puff.restart()
	squash()
	part.reparent(get_parent())
	var from: Vector3 = part.global_position
	var ahead: Vector3 = -global_basis.z
	var shot: Tween = part.create_tween()
	shot.tween_method(fly.bind(part, from, from + ahead * sneeze_distance, 1.6), 0.0, 1.0, 0.8)
	shot.parallel().tween_property(part, "rotation:x", part.rotation.x + TAU * 3.0, 0.8)
	shot.parallel().tween_property(part, "scale", Vector3.ONE * 0.01, 0.2).set_delay(0.6)
	shot.tween_callback(part.queue_free)
