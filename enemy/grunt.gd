class_name Grunt
extends Automaton
## The sorcerer's foot soldier, twice as tall as Dac. Walks up to a set distance, stops there and fires discs from his blaster arm.
## Enough hits damage him: he staggers, leaks Numa and limps on, still firing.

## Average limping speed in meters per second.
@export var damaged_speed: float = 0.6

@export_group("Shooting")
## He stops walking this close to the player, in meters. The player's basic throw reaches 5.5.
@export var stop_distance: float = 4.5
## How much further away the player must get before he follows again, in meters.
@export var follow_margin: float = 1.0

@export_group("Model")
## How fast each walk covers the ground at normal playback, in meters per second. Measured from the clips, so his boots don't slide.
@export var clip_speeds: Dictionary[StringName, float] = {&"Walk": 1.77, &"Limp": 0.73}
## From the wrist bone to the end of the cannon, in meters.
@export var barrel_length: float = 0.3

var walking: bool = true
# At the edge of his platform, with nowhere left to walk.
var blocked: bool = false
var pace: float = 0.0
var toes_before: Array[Vector3] = []

@onready var animations: AnimationPlayer = $Visual/Model/AnimationPlayer
@onready var skeleton: Skeleton3D = $Visual/Model/Armature/Skeleton3D
@onready var poser: GruntPoser = GruntPoser.new()


func _ready() -> void:
	super()
	muzzles["Left"] = $Visual/Muzzle
	# Step by hand, so he freezes with his physics and moves exactly as far as his boots push.
	animations.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for clip: StringName in animations.get_animation_list():
		animations.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_PHYSICS
	poser.muzzles = muzzles
	poser.barrel_length = barrel_length
	skeleton.add_child(poser)


func _physics_process(delta: float) -> void:
	animate(delta)
	super(delta)
	if state != State.CHASE:
		walking = state != State.ALERT
		blocked = false
	poser.aim(player.global_position + Vector3.UP * 0.9, aiming(), aiming() or state == State.ALERT or stagger_left > 0.0)


## Whether his cannon arm points at the player.
func aiming() -> bool:
	return state == State.CHASE and stagger_left <= 0.0


func walk_speed() -> float:
	return pace


## His stomach is out of Dac's reach, so punches and kicks land on his long legs.
func melee_point() -> Vector3:
	return global_position + Vector3.UP * 1.1


func chase(delta: float) -> void:
	var gap: Vector3 = player.global_position - global_position
	gap.y = 0.0
	if gap.length() <= stop_distance:
		walking = false
	elif gap.length() > stop_distance + follow_margin:
		walking = true
	if walking:
		walk_toward(player.global_position, pace, delta)
		blocked = velocity.length() < pace * 0.15
	else:
		velocity = Vector3.ZERO
		face(gap, delta)
	reload(delta)


func fire() -> void:
	super()
	poser.recoil[cannon] = 1.0


## Plays the clip for what he is doing, and sets `pace` to how fast his planted boot pushes him along.
func animate(delta: float) -> void:
	var speed: float = damaged_speed if damaged else (chase_speed if state == State.CHASE else patrol_speed)
	var stepping: bool = walking and stagger_left <= 0.0 and not blocked
	var clip: StringName = &"Limp" if damaged else &"Walk"
	var rate: float = speed / clip_speeds[clip] if stepping else 1.0
	if not stepping:
		clip = &"LimpStand" if damaged else &"Stand"
	if animations.current_animation != clip:
		animations.play(clip, 0.25 * rate)
	animations.advance(delta * rate)

	var toes: Array[Vector3] = []
	for bone: String in ["mixamorig_LeftToeBase", "mixamorig_RightToeBase"]:
		toes.append(skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin)
	pace = speed
	if stepping and toes_before:
		var planted: int = 0 if toes[0].y < toes[1].y else 1
		pace = clampf((toes_before[planted].z - toes[planted].z) / delta, 0.0, speed * 1.8)
	toes_before = toes


func hit(direction: Vector3, damage: int = 1) -> void:
	super(direction, damage)
	if health <= 0:
		$Solid/Collision.set_deferred("disabled", true)
