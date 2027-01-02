class_name Chaser
extends Enemy
## Patrols until the player comes close, hops in surprise, then chases them.
## It never leaves its platform, and walks back to its patrol when the player gets away.

enum State { PATROL, ALERT, CHASE, RETURN }

## How close the player must come to be noticed, in meters.
@export var sight_range: float = 7.0
## How far away the player must get before it gives up, in meters.
@export var give_up_range: float = 10.0
## How long it hops in surprise before it starts to chase, in seconds. This is the player's warning.
@export var alert_time: float = 0.45
## How high the surprised hop is, in meters.
@export var alert_hop_height: float = 0.6
## Chasing speed in meters per second. The player runs at 6.
@export var chase_speed: float = 4.5
## How fast it changes direction, in meters per second squared. Lower makes it overshoot more.
@export var chase_acceleration: float = 15.0
## How far from a platform's edge it stops, in meters.
@export var edge_margin: float = 0.4
## Time to land a follow-up hit before the chaser can move or hurt Dac again.
@export_range(0.1, 1.5, 0.05) var stagger_time: float = 0.6

var state: State = State.PATROL
var stagger_left: float = 0.0
# True while a thrown sphere is what hits it.
var stung: bool = false
var alert_left: float = 0.0
var velocity: Vector3 = Vector3.ZERO

@onready var player: Player = get_tree().get_first_node_in_group("player")
@onready var visual_height: float = visual.position.y


func _ready() -> void:
	super()
	player.respawned.connect(_on_player_respawned)


func _physics_process(delta: float) -> void:
	if stagger_left > 0.0:
		stagger_left -= delta
		if stagger_left <= 0.0:
			monitoring = true
		return
	var distance: float = global_position.distance_to(player.global_position)
	match state:
		State.PATROL:
			super(delta)
			if distance < sight_range:
				notice()
		State.ALERT:
			face(player.global_position - global_position, delta)
			alert_left -= delta
			if alert_left > 0.0:
				visual.position.y = visual_height + alert_hop_height * sin(PI * alert_left / alert_time)
			else:
				visual.position.y = visual_height
				state = State.CHASE
		State.CHASE:
			chase(delta)
			if distance > give_up_range:
				state = State.RETURN
		State.RETURN:
			walk_toward(start, walk_speed(), delta)
			if distance < sight_range:
				notice()
			elif global_position.distance_to(start) < 0.1:
				patrolled = 0.0
				state = State.PATROL


func hit(direction: Vector3, damage: int = 1) -> void:
	super(direction, damage)
	if health > 0:
		if stung:
			sting()
		else:
			flinch()


func sphere_hit(direction: Vector3, damage: int) -> void:
	stung = true
	super(direction, damage)
	stung = false


## Reacts to a sphere that didn't finish it.
func sting() -> void:
	flinch()


## Reacts to a hit that didn't finish it.
func flinch() -> void:
	# Lose the horns on the first hit. Keep the hurtbox available to the next sphere.
	$Visual/LeftHorn.hide()
	$Visual/RightHorn.hide()
	stagger()
	body.scale = Vector3(1.3, 0.55, 1.3)
	create_tween().tween_property(body, "scale", Vector3.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func stagger() -> void:
	monitoring = false
	stagger_left = stagger_time
	velocity = Vector3.ZERO
	visual.position.y = visual_height
	state = State.CHASE


func chase(delta: float) -> void:
	walk_toward(player.global_position, chase_speed, delta)


func notice() -> void:
	state = State.ALERT
	alert_left = alert_time
	velocity = Vector3.ZERO


func walk_toward(point: Vector3, walk_speed: float, delta: float) -> void:
	var to_point: Vector3 = point - global_position
	to_point.y = 0.0
	velocity = velocity.move_toward(to_point.normalized() * walk_speed, chase_acceleration * delta)
	# Check each axis alone, so at an edge it slides along instead of stopping dead.
	if not has_floor_toward(Vector3(velocity.x, 0.0, 0.0)):
		velocity.x = 0.0
	if not has_floor_toward(Vector3(0.0, 0.0, velocity.z)):
		velocity.z = 0.0
	global_position += velocity * delta
	face(to_point, delta)


# Looks straight down, a little ahead, for floor at about the same height.
func has_floor_toward(direction: Vector3) -> bool:
	var from: Vector3 = global_position + direction.normalized() * edge_margin + Vector3.UP * 0.5
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN)
	query.exclude = [player.get_rid()]
	# Only the level counts as floor, not solid enemies on layer 2.
	query.collision_mask = 1
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


# Start over too, so it can't wait at the respawn point or stay stuck inside the player.
func _on_player_respawned() -> void:
	# A defeated chaser is still tumbling, so leave it alone.
	if not is_in_group("enemies"):
		return
	global_position = start
	patrolled = 0.0
	visual.position.y = visual_height
	state = State.PATROL
