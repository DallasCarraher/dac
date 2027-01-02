class_name Drone
extends Automaton
## The sorcerer's lookout. Hovers out of punching range, swings around the player and stops in the air to lob a glob at the floor under him.
## His last hit point leaves him sputtering, low enough to punch. Only his shots hurt: his collision mask is empty,
## so the player can jump at him safely.

@export_group("Flying")
## How far from the player he hovers, in meters across the floor. The player's basic throw reaches 5.5.
@export var hover_distance: float = 3.8
## How far around the player he swings between shots, in degrees.
@export var swing_angle: float = 55.0
## How far he strays from where he is placed, in meters. He doesn't check for walls, so leave this much room.
@export var leash: float = 1.8
## The same once he is damaged. Keep it short, so a punch at him doesn't carry the player off the floor.
@export var damaged_leash: float = 1.0
## How far he sinks once he is damaged, in meters.
@export var damaged_sink: float = 1.1
## How high he bobs, in meters.
@export var bob_height: float = 0.1
## Platforms he doesn't watch. He leaves the player alone there, so he can't join another enemy's fight.
@export var ignored_platforms: Array[Node3D] = []
## How far he leans into his flight, in degrees for each meter per second.
@export var lean: float = 5.0
## How fast his propeller turns, in turns per second.
@export var propeller_speed: float = 4.0

@export_group("Model")
## From the shoulder to the end of the cannon, in meters.
@export var barrel_length: float = 0.72
## How far a shot pushes the cannon back, in meters.
@export var recoil_distance: float = 0.18

var age: float = 0.0
var spot: Vector3
var swing_side: float = 1.0
# The last bit of floor under the player. Globs land here, even while he jumps over a gap.
var floor_point: Vector3
var floor_platform: Object
var aim_weight: float = 0.0
var recoil: Dictionary[String, float] = {"Left": 0.0, "Right": 0.0}

@onready var model: Node3D = $Visual/Model
@onready var model_height: float = model.position.y
@onready var rotor: Node3D = model.find_child("Rotor")
@onready var arms: Dictionary[String, Node3D] = {"Left": model.find_child("LeftArm"), "Right": model.find_child("RightArm")}
# How the arms hang when he isn't aiming.
@onready var arm_rest: Dictionary[String, Transform3D] = {"Left": arms["Left"].transform, "Right": arms["Right"].transform}


func _ready() -> void:
	super()
	floor_point = player.global_position
	muzzles = {"Left": $Visual/LeftMuzzle, "Right": $Visual/RightMuzzle}


func _physics_process(delta: float) -> void:
	find_floor()
	super(delta)
	# `start` sinks when he is damaged, and he flies level with it.
	global_position.y = start.y
	animate(delta)


func ignores_player() -> bool:
	return floor_platform in ignored_platforms


func notice() -> void:
	if ignores_player():
		return
	super()
	pick_spot()


func chase(delta: float) -> void:
	if ignores_player():
		state = State.RETURN
		return
	# Hold still to aim. This is the player's best moment to throw.
	walk_toward(global_position if reload_left <= windup_time else spot, chase_speed, delta)
	face(player.global_position - global_position, delta)
	reload(delta)


func fire() -> void:
	super()
	recoil[cannon] = 1.0
	cannon = "Right" if cannon == "Left" else "Left"
	pick_spot()


## Lobs a glob at the floor under the player, who has until it lands to move away.
func launch(from: Vector3) -> void:
	var glob: Glob = projectile.instantiate()
	glob.target = floor_point
	add_sibling(glob)
	glob.launch_from(from)


func find_floor() -> void:
	var from: Vector3 = player.global_position + Vector3.UP * 0.5
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 6.0, 1, [player.get_rid()])
	var floor_hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if floor_hit:
		floor_point = floor_hit.position
		floor_platform = floor_hit.collider


## Chooses where to hover next: to one side of the player, then the other.
func pick_spot() -> void:
	var away: Vector3 = global_position - player.global_position
	away.y = 0.0
	if away.is_zero_approx():
		away = Vector3.BACK
	away = away.normalized().rotated(Vector3.UP, deg_to_rad(swing_angle) * swing_side) * hover_distance
	swing_side = -swing_side
	spot = player.global_position + away
	spot = start + Vector3(spot.x - start.x, 0.0, spot.z - start.z).limit_length(damaged_leash if damaged else leash)


## He flies, so unlike the others he doesn't look for floor. He slows down as he arrives.
func walk_toward(point: Vector3, top_speed: float, delta: float) -> void:
	var to_point: Vector3 = point - global_position
	to_point.y = 0.0
	velocity = velocity.move_toward((to_point * 3.0).limit_length(top_speed), chase_acceleration * delta)
	global_position += velocity * delta
	if not to_point.is_zero_approx():
		face(to_point, delta)


func animate(delta: float) -> void:
	age += delta
	# A damaged propeller keeps losing speed and catching again.
	var spin_rate: float = propeller_speed * (0.55 + 0.35 * sin(age * 9.0) if damaged else 1.0)
	rotor.rotate_y(TAU * spin_rate * delta)
	model.position.y = model_height + bob_height * sin(age * 2.6)
	var drift: Vector3 = visual.global_basis.inverse() * velocity
	var tilt := Vector3(drift.z, 0.0, -drift.x) * deg_to_rad(lean)
	if damaged:
		tilt += Vector3(sin(age * 7.0), 0.0, cos(age * 5.3)) * 0.12
	model.basis = Basis.from_euler(tilt) * Basis(Vector3.UP, PI)

	var aiming: bool = state in [State.ALERT, State.CHASE] and stagger_left <= 0.0
	aim_weight = lerpf(aim_weight, 1.0 if aiming else 0.0, 1.0 - exp(-delta / 0.12))
	for side: String in arms:
		recoil[side] = move_toward(recoil[side], 0.0, delta / 0.25)
		var arm: Node3D = arms[side]
		var rest: Transform3D = arm_rest[side]
		# He raises the barrel to the angle of the lob.
		var target: Vector3 = model.to_local(floor_point + Vector3.UP * 4.5) - rest.origin
		# The barrel points along the arm's +Z.
		var aimed: Quaternion = Basis.looking_at(target, Vector3.UP, true).get_rotation_quaternion()
		arm.quaternion = rest.basis.get_rotation_quaternion().slerp(aimed, aim_weight)
		arm.position = rest.origin - arm.basis.z * recoil[side] * recoil_distance
		muzzles[side].global_position = arm.to_global(Vector3.BACK * barrel_length)


func flinch() -> void:
	if state != State.CHASE:
		pick_spot()
	super()


## He drops with the hit that damages him, and stays low.
func stagger() -> void:
	super()
	pick_spot()
	create_tween().tween_property(self, "start:y", start.y - damaged_sink, 0.45).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
