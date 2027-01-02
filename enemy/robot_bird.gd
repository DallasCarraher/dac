class_name RobotBird
extends RobotAnimal
## A local bird in an iron shell. Circles Dac out of punching range, rears up with a flash of its eyes, then swoops
## down through where he stood and up again. It is worn out for a moment afterwards and sinks within reach.
## Only the swoop hurts, so Dac can jump at it safely the rest of the time.

@export_group("Flying")
## How high it flies above the floor the player last stood on, in meters.
@export var fly_height: float = 3.3
## The distance it circles at, in meters across the floor.
@export var circle_distance: float = 5.0
## How far it strays from where it is placed while it circles, in meters. Leave this much room without walls.
@export var leash: float = 4.5

@export_group("Swoop")
## It only swoops at a player between these distances, in meters across the floor.
@export var swoop_nearest: float = 2.5
@export var swoop_farthest: float = 8.0
## How long it rears up first, in seconds. This is the player's warning.
@export var swoop_windup: float = 0.9
## How long before the swoop it picks the spot it will fly through, in seconds. This is what makes a sidestep work.
@export var swoop_commit: float = 0.2
## Swooping speed in meters per second. The player runs at 6.
@export var swoop_speed: float = 10.0
## How high it passes over the floor at the lowest point, in meters.
@export var swoop_height: float = 0.9
## How long it is worn out after a swoop, in seconds.
@export var swoop_recovery: float = 1.8
## How high it flies while it is worn out, in meters. Low enough for a jump and a hit, or an uppercut.
@export var tired_height: float = 2.0
## How much floor there must be around the spot where it rests, in meters, so the player can hit it without falling.
@export var rest_margin: float = 1.5
## Shortest time from one swoop to the next, in seconds.
@export var swoop_cooldown: float = 1.3

enum Swoop { CIRCLING, REARING, DIVING, TIRED }

var swoop: Swoop = Swoop.CIRCLING
# Seconds left of circling, rearing up or being worn out.
var swoop_left: float = 0.0
# The lowest point of the swoop, and the flat direction it passes through it.
var low_point: Vector3
var dive_direction: Vector3 = Vector3.FORWARD
# Meters across the floor before the low point (negative) or after it.
var along: float = 0.0
var dive_in: float = 1.0
var dive_out: float = 1.0
var climb_from: float = 0.0
var climb_to: float = 0.0
# Where it hovers while it is worn out.
var rest_spot: Vector3
# The floor the player last stood on, in the level's height.
var floor_height: float
var wingbeat: float = 0.0
var pitch: float = 0.0

@onready var model: BirdModel = $Visual/Model


func _ready() -> void:
	super()
	floor_height = player.global_position.y
	swoop_left = swoop_cooldown


func _physics_process(delta: float) -> void:
	if player.is_on_floor():
		floor_height = player.global_position.y
	super(delta)
	if state != State.CHASE:
		swoop = Swoop.CIRCLING
		swoop_left = swoop_cooldown / 2.0
	monitoring = swoop == Swoop.DIVING and stagger_left <= 0.0
	pose(delta)


func chase(delta: float) -> void:
	swoop_left -= delta
	var gap: Vector3 = player.global_position - global_position
	gap.y = 0.0
	match swoop:
		Swoop.CIRCLING:
			walk_toward(circle_spot(), chase_speed, delta)
			face(gap, delta)
			if swoop_left <= 0.0 and can_swoop(gap.length()):
				swoop = Swoop.REARING
				swoop_left = swoop_windup
				$ScreechSound.play()
		Swoop.REARING:
			# Hang in the air and rise a little.
			walk_toward(global_position + Vector3.UP * 0.25, chase_speed, delta)
			if swoop_left > swoop_commit:
				face(gap, delta)
				low_point = Vector3(player.global_position.x, floor_height + swoop_height, player.global_position.z)
			elif swoop_left <= 0.0:
				start_dive()
		Swoop.DIVING:
			dive(delta)
		Swoop.TIRED:
			walk_toward(rest_spot, chase_speed, delta)
			face(gap, delta)
			if swoop_left <= 0.0:
				swoop = Swoop.CIRCLING
				swoop_left = swoop_cooldown


## A spot a little further around the player, kept near where the bird was placed.
func circle_spot() -> Vector3:
	var away: Vector3 = global_position - player.global_position
	away.y = 0.0
	if away.is_zero_approx():
		away = Vector3.BACK
	var spot: Vector3 = player.global_position + away.normalized().rotated(Vector3.UP, 0.5) * circle_distance
	spot = start + Vector3(spot.x - start.x, 0.0, spot.z - start.z).limit_length(leash)
	spot.y = floor_height + fly_height
	return spot


func can_swoop(distance: float) -> bool:
	return distance > swoop_nearest and distance < swoop_farthest and free_distance(global_position, player.global_position + Vector3.UP * 0.9) == INF


## How far it can fly from one point toward another before it meets a wall, in meters. INF if nothing is in the way.
func free_distance(from: Vector3, to: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1, [player.get_rid()])
	var wall: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return from.distance_to(wall.position) if wall else INF


func start_dive() -> void:
	swoop = Swoop.DIVING
	var path: Vector3 = low_point - global_position
	path.y = 0.0
	dive_direction = path.normalized()
	dive_in = path.length()
	# Climb as far again on the other side, but pull up before a wall. With the player's back to one, pull up just before him.
	var room: float = free_distance(low_point, low_point + dive_direction * (dive_in + 1.0)) - 1.0
	var short: float = clampf(0.5 - room, 0.0, dive_in - 0.5)
	low_point -= dive_direction * short
	dive_in -= short
	dive_out = clampf(room + short, 0.5, dive_in)
	# Climb over the floor if there is enough of it, instead of out over the edge.
	while dive_out > 0.5 and not has_floor_around(low_point + dive_direction * dive_out):
		dive_out = maxf(dive_out - 0.25, 0.5)
	climb_from = global_position.y - low_point.y
	climb_to = fly_height - swoop_height
	along = -dive_in
	velocity = Vector3.ZERO


## Follows a curve: half a parabola down to the low point, and another half up from it.
func dive(delta: float) -> void:
	var slope: float = dive_slope()
	along += swoop_speed * delta / sqrt(1.0 + slope * slope)
	if along >= dive_out:
		along = dive_out
		swoop = Swoop.TIRED
		swoop_left = swoop_recovery
		rest_spot = find_rest_spot()
	var part: float = along / (dive_in if along < 0.0 else dive_out)
	global_position = low_point + dive_direction * along + Vector3.UP * (climb_from if along < 0.0 else climb_to) * part * part
	face(dive_direction, delta)


## The nearest spot toward where it was placed with floor all around.
func find_rest_spot() -> Vector3:
	var spot: Vector3 = low_point + dive_direction * dive_out
	var home: Vector3 = Vector3(start.x, spot.y, start.z)
	while not has_floor_around(spot) and not spot.is_equal_approx(home):
		spot = spot.move_toward(home, 0.25)
	spot.y = floor_height + tired_height
	return spot


func has_floor_around(point: Vector3) -> bool:
	for side: Vector3 in [Vector3.ZERO, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var from: Vector3 = Vector3(point.x, floor_height + 0.5, point.z) + side * rest_margin
		var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN, 1, [player.get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			return false
	return true


## How steep the curve is here: negative on the way down, positive on the way up.
func dive_slope() -> float:
	if along < 0.0:
		return 2.0 * climb_from * along / (dive_in * dive_in)
	return 2.0 * climb_to * along / (dive_out * dive_out)


## It flies, so it doesn't look for floor. It slows down as it arrives.
func walk_toward(point: Vector3, top_speed: float, delta: float) -> void:
	var to_point: Vector3 = point - global_position
	velocity = velocity.move_toward((to_point * 3.0).limit_length(top_speed), chase_acceleration * delta)
	global_position += velocity * delta
	to_point.y = 0.0
	if to_point.length() > 0.1:
		face(to_point, delta)


func pose(delta: float) -> void:
	var beat: float = 2.2
	var lean: float = 0.75
	var head: float = -0.6
	var lift: float = 0.75
	var sweep: float = 0.0
	var flap: float = 0.65
	var legs: float = 0.3
	var shins: float = 0.4
	if stagger_left > 0.0:
		beat = 6.0
		lean = -0.5
		head = 0.4
	else:
		match swoop:
			Swoop.REARING:
				# Wings high, chest out and claws forward. It trembles just before it drops.
				lean = -0.35
				head = 0.25
				lift = 1.45
				flap = 0.12
				beat = 7.0
				legs = -0.9
				shins = 0.3
			Swoop.DIVING:
				lean = 1.25 - atan(dive_slope())
				head = -0.7
				lift = 0.6
				sweep = 0.75 if along < 0.0 else 0.2
				flap = 0.05
				legs = 0.2
				shins = 0.2
			Swoop.TIRED:
				# Flaps hard to stay up, with its head and legs dangling.
				beat = 4.5
				lean = 0.15
				head = 0.5 + 0.12 * sin(wingbeat * 0.5)
				legs = 0.15 * sin(wingbeat * 0.5)
				shins = 0.1
	wingbeat += delta * TAU * beat
	pitch = lerpf(pitch, lean, 1.0 - exp(-delta * 14.0))
	model.rotation.x = pitch
	# It bobs against its wingbeat, except in a swoop.
	model.position.y = -0.06 * sin(wingbeat) if flap > 0.3 else 0.0
	model.pose_wings(lift + flap * sin(wingbeat), sweep)
	model.turn("Head", Vector3(head, 0.0, 0.0))
	model.turn("Crest", Vector3(-0.35 if swoop == Swoop.REARING else 0.1 * sin(wingbeat), 0.0, 0.0))
	# The eyes flare up with the warning.
	var flare: float = 1.0 + 2.2 * smoothstep(0.0, 0.5, swoop_windup - swoop_left) if swoop == Swoop.REARING else 1.0
	for eye: Node3D in $Visual/Eyes.get_children():
		eye.scale = Vector3.ONE * flare
	model.pose_legs(legs)
	model.pose_shins(shins)


func hit(direction: Vector3, damage: int = 1) -> void:
	super(direction, damage)
	if health <= 0:
		$Visual/Eyes.hide()


func flinch() -> void:
	swoop = Swoop.CIRCLING
	swoop_left = swoop_cooldown
	super()


## The floor under it, or under where it was placed if it is beaten over a gap.
func landing_point() -> Vector3:
	for from: Vector3 in [super(), start]:
		var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 8.0, 1, [player.get_rid()])
		var floor_hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
		if floor_hit:
			return floor_hit.position
	return start
