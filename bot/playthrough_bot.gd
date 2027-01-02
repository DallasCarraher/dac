extends Node
## Plays a level along its BotRoute by pressing the same input actions a gamepad does, so the real
## player code and physics decide whether each jump makes it. Reports where the run got stuck.

signal finished(passed: bool, report: String)

## How close the feet must come to a route point, sideways and up or down, in meters.
const REACH := Vector2(0.7, 1.0)
const STEP := 1.0 / 60.0
const MOVES := ["move_left", "move_right", "move_forward", "move_back"]

var level: Node3D
var player: Player
var points: Array[RoutePoint] = []
var index: int = 0
var time: float = 0.0
var segment_time: float = 0.0
var done: bool = false
var failure: String = ""
var fell: bool = false
var goal_reached: bool = false
# Per Whorl: its name, where it floats, whether it was collected and the nearest Dac came.
var whorls: Array[Dictionary] = []
var goal_closest: float = INF
var jumps_left: int = 0
# Whether the bot has jumped since heading for the current point.
var jumped: bool = false
var rings_used: Array[SwingRing] = []
# When the current swing began, in segment time, or -1 when not swinging.
var hooked_at: float = -1.0
var last_floor: Vector3
var previous_position: Vector3
var label: Label
# Ticks since the bot last pressed a button.
var pressed_for: int = 0


func _init(level_root: Node3D) -> void:
	level = level_root
	# Steer before the player moves on the same tick, so "just pressed" lands on his tick.
	process_physics_priority = -100


func _ready() -> void:
	player = level.get_node("Player")
	points = (level.get_node("BotRoute") as BotRoute).points()
	# The route proves the layout can be crossed. Fights are a separate question, so enemies go.
	for enemy: Node in get_tree().get_nodes_in_group("enemies"):
		enemy.queue_free()
	for whorl: Collectible in level.get_node("Collectibles").get_children():
		var entry: Dictionary = {name = whorl.name, position = whorl.global_position, collected = false, closest = INF, where = ""}
		whorls.append(entry)
		whorl.collected.connect(func() -> void: entry.collected = true)
	(level.get_node("Goal") as Goal).reached.connect(func() -> void: goal_reached = true)
	player.respawned.connect(_on_respawned)
	last_floor = player.global_position
	previous_position = player.global_position
	start_segment()
	if DisplayServer.get_name() != "headless":
		show_overlay()


func _physics_process(delta: float) -> void:
	if done:
		return
	time += delta
	segment_time += delta
	pressed_for += 1
	track()
	if goal_reached:
		finish()
		return
	if index >= points.size():
		# The last point should be on the goal. Give him a moment to walk into it.
		release_all()
		if segment_time > 2.0:
			fail("Reached the last route point, but not the goal.")
		return
	var point: RoutePoint = points[index]
	var offset: Vector3 = point.target() - player.global_position
	if Vector2(offset.x, offset.z).length() < REACH.x and absf(offset.y) < REACH.y:
		index += 1
		start_segment()
		if index >= points.size():
			return
		point = points[index]
		offset = point.target() - player.global_position
	if segment_time > timeout(point):
		fail("Stuck for %.0f s without reaching %s." % [segment_time, describe(point)])
		return
	if player.energy_ball.state == EnergyBall.State.HOOKED:
		swing(point)
	else:
		hooked_at = -1.0
		run(point, offset)
	previous_position = player.global_position
	if player.is_on_floor():
		last_floor = player.global_position


func start_segment() -> void:
	segment_time = 0.0
	jumped = false
	rings_used.clear()
	jumps_left = points[index].jumps if index < points.size() else 1


func timeout(point: RoutePoint) -> float:
	var from: Vector3 = points[index - 1].target() if index > 0 else player.global_position
	return 5.0 + from.distance_to(point.target()) / 3.0 + (15.0 if point.wait_within > 0.0 else 0.0)


## On foot or in the air: head for the point, or for the next ring on a swing.
func run(point: RoutePoint, offset: Vector3) -> void:
	var on_floor: bool = player.is_on_floor()
	var flat := Vector2(offset.x, offset.z)
	if on_floor and point.wait_within > 0.0 and flat.length() > point.wait_within and not jumped:
		release_all()
		return

	var ring: SwingRing = next_ring(point) if point.move == RoutePoint.Move.SWING else null
	if ring:
		# He hangs below the ring, so aim the feet there.
		offset = ring.global_position + Vector3.DOWN * (player.swing_length + Player.GRIP_HEIGHT) - player.global_position
		flat = Vector2(offset.x, offset.z)
		if player.energy_ball.state == EnergyBall.State.READY and player.energy_ball.find_ring() == ring:
			tap("attack")
			rings_used.append(ring)

	if on_floor:
		steer(flat.normalized())
		if should_jump(point, offset, flat):
			jumped = true
			press("jump")
		elif Input.is_action_pressed("jump") and pressed_for > 2:
			# Landed from a held jump. A new press only counts from the next tick, so keep that one.
			release("jump")
		return

	# Glide only off this segment's own jump, not while still landing from the last one.
	var gliding: bool = point.move == RoutePoint.Move.GLIDE and jumped and player.attack == Player.Attack.NONE
	if gliding and player.velocity.y < 0.0 and not player.gliding:
		# Opening the glide takes a fresh press in the air, which counts from the next tick.
		if not Input.is_action_pressed("jump"):
			press("jump")
		elif pressed_for > 2:
			release("jump")
	elif jumped and jumps_left > 0 and player.velocity.y < 0.0 and not player.gliding:
		# Let go before landing so the next press is a new one that continues the chain.
		release("jump")
	if ring or not on_ground(point):
		# Keep full speed through a ring's hanging point or a point in mid-air.
		steer(flat.normalized())
	else:
		steer(air_velocity(offset, player.gliding or gliding) / player.speed)


## Whether to press jump now, standing on the floor and heading along `flat`.
func should_jump(point: RoutePoint, offset: Vector3, flat: Vector2) -> bool:
	if jumps_left <= 0 or Input.is_action_pressed("jump"):
		return false
	if jumped:
		# Mid-chain, jump again the moment he lands.
		jumps_left -= 1
		return true
	var heights: Array[float] = [player.jump_height, player.second_jump_height, player.third_jump_height]
	var run_distance: float = 0.0
	# The hops before the last jump each carry him this far.
	for hop: int in range(jumps_left - 1):
		run_distance += player.speed * 2.0 * sqrt(2.0 * heights[hop] / player.gravity)
	var rising: float = sqrt(2.0 * player.gravity * heights[jumps_left - 1])
	# Land on a point on the floor. Pass through one in mid-air on the way up, so the rest of the
	# jump still carries him on.
	var grounded: bool = on_ground(point)
	var last: float = airtime(offset.y, rising) if grounded else airtime(maxf(offset.y, 0.3), rising, false, true)
	var go: bool = false
	if jumps_left > 1 or offset.y > 0.35 or not grounded:
		go = last > 0.0 and flat.length() <= run_distance + player.speed * last
	if flat.length() > REACH.x and (edge_ahead(flat) or wall_ahead(flat)):
		go = true
	if go:
		jumps_left -= 1
	return go


## Seconds until the feet come down through `height` above where they are now, or -1 if they never
## get that high. `upward` gives the time they first reach it instead, or the peak if that is lower.
func airtime(height: float, rising: float, glide: bool = false, upward: bool = false) -> float:
	var y: float = 0.0
	var vy: float = rising
	var t: float = 0.0
	while t < 8.0:
		var g: float = player.fall_gravity
		vy -= g * STEP
		if glide and vy < -player.glide_fall_speed:
			vy = move_toward(vy, -player.glide_fall_speed, (g + player.glide_braking) * STEP)
		var next: float = y + vy * STEP
		t += STEP
		if upward and (next >= height or vy <= 0.0):
			return t
		if vy <= 0.0 and y >= height and next <= height:
			return t
		y = next
	return -1.0


## The sideways velocity that brings the feet down on the point.
func air_velocity(offset: Vector3, glide: bool) -> Vector2:
	var flat := Vector2(offset.x, offset.z)
	var t: float = airtime(offset.y, player.velocity.y, glide)
	var wanted: Vector2 = flat.normalized() * player.speed if t <= 0.0 else flat / maxf(t, STEP)
	# Speed left over from a swing is added on top of the input.
	return (wanted - player.carried).limit_length(player.speed)


## Whether the point stands on something, or floats in the air for a jump to pass through.
func on_ground(point: RoutePoint) -> bool:
	# A moving platform may be elsewhere right now, but he will stand on it.
	return point.follow != null or hits(point.target() + Vector3.UP * 0.3, point.target() + Vector3.DOWN * 0.5)


func edge_ahead(flat: Vector2) -> bool:
	var ahead: Vector3 = player.global_position + Vector3(flat.x, 0.0, flat.y).normalized() * 0.3
	return not hits(ahead + Vector3.UP * 0.5, ahead + Vector3.DOWN * 0.6)


func wall_ahead(flat: Vector2) -> bool:
	var from: Vector3 = player.global_position + Vector3.UP * 0.25
	return hits(from, from + Vector3(flat.x, 0.0, flat.y).normalized() * 0.8)


func hits(from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to, player.collision_mask, [player.get_rid()])
	return not player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## The first ring ahead toward the point that this swing hasn't used yet.
func next_ring(point: RoutePoint) -> SwingRing:
	var best: SwingRing = null
	var remaining: float = flat_distance(player.global_position, point.target())
	for ring: SwingRing in get_tree().get_nodes_in_group("rings"):
		if ring in rings_used or ring == player.energy_ball.ring:
			continue
		var ahead: float = flat_distance(ring.global_position, point.target())
		if ahead < remaining and (not best or flat_distance(player.global_position, ring.global_position) < flat_distance(player.global_position, best.global_position)):
			best = ring
	return best


## Hanging from a ring: pump toward what comes next, and let go when the leap will reach it.
func swing(point: RoutePoint) -> void:
	var ring: SwingRing = next_ring(point)
	var aim: Vector3 = point.target()
	if ring:
		aim = ring.global_position + Vector3.DOWN * (player.swing_length + Player.GRIP_HEIGHT)
	var offset: Vector3 = aim - player.global_position
	var flat := Vector2(offset.x, offset.z)
	steer(flat.normalized())
	release("jump")
	if hooked_at < 0.0:
		hooked_at = segment_time
	var moving := Vector2(player.velocity.x, player.velocity.z)
	if player.velocity.y <= 0.0 or moving.dot(flat.normalized()) < 0.8 * moving.length():
		return
	# Where a leap now would come down, level with the aim. Air control adds a little more.
	var t: float = airtime(offset.y, player.velocity.y + player.swing_jump_speed)
	var reach: float = moving.length() * t if t > 0.0 else 0.0
	var enough: float = flat.length() - (player.energy_ball.ring_range * 0.6 if ring else 0.0)
	# A swing that never lines up would hang there until the timeout, so try the leap anyway.
	if reach >= enough or segment_time - hooked_at > 4.0:
		press("jump")
		jumped = false


func steer(direction: Vector2) -> void:
	# move_input() turns the stick by the camera's heading, so turn it back first.
	var stick: Vector2 = direction.rotated(player.camera_arm.rotation.y)
	hold("move_left", maxf(-stick.x, 0.0))
	hold("move_right", maxf(stick.x, 0.0))
	hold("move_forward", maxf(-stick.y, 0.0))
	hold("move_back", maxf(stick.y, 0.0))


func hold(action: String, strength: float) -> void:
	if strength > 0.01:
		Input.action_press(action, minf(strength, 1.0))
	else:
		Input.action_release(action)


func press(action: String) -> void:
	if not Input.is_action_pressed(action):
		pressed_for = 0
	Input.action_press(action)


func release(action: String) -> void:
	Input.action_release(action)


## The throw listens for the button's event, not its state.
func tap(action: String) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)


func release_all() -> void:
	for action: String in MOVES + ["jump", "attack"]:
		Input.action_release(action)


func track() -> void:
	var feet: Vector3 = player.global_position
	for whorl: Dictionary in whorls:
		# The body reaches a Whorl about a meter above the feet.
		var distance: float = (feet + Vector3.UP * 0.9).distance_to(whorl.position)
		if not whorl.collected and distance < whorl.closest:
			whorl.closest = distance
			whorl.where = "from %s, heading to %s" % [vec(feet), describe(points[index]) if index < points.size() else "the goal"]
	goal_closest = minf(goal_closest, feet.distance_to((level.get_node("Goal") as Node3D).global_position))


func _on_respawned() -> void:
	if not done:
		fell = true
		fail("Fell or touched a hazard at %s, last on the floor at %s, heading to %s." % [vec(previous_position), vec(last_floor), describe(points[mini(index, points.size() - 1)])])


func describe(point: RoutePoint) -> String:
	return "route point %d/%d \"%s\" at %s" % [points.find(point) + 1, points.size(), point.name, vec(point.target())]


func vec(v: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [v.x, v.y, v.z]


func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func fail(reason: String) -> void:
	failure = reason
	finish()


func finish() -> void:
	done = true
	release_all()
	var missing: Array[Dictionary] = whorls.filter(func(w: Dictionary) -> bool: return not w.collected)
	var passed: bool = failure.is_empty() and goal_reached and missing.is_empty()
	var lines: PackedStringArray = ["%s: %s after %.1f s of play, %d/%d route points" % [level.scene_file_path.get_file().get_basename(), "PASS" if passed else "FAIL", time, index, points.size()]]
	if not failure.is_empty():
		lines.append("  " + failure)
		if not fell:
			lines.append("  Dac is at %s, %s." % [vec(player.global_position), "on the floor" if player.is_on_floor() else "in the air"])
	lines.append("  Whorls: %d/%d" % [whorls.size() - missing.size(), whorls.size()])
	var unvisited: PackedStringArray = []
	for whorl: Dictionary in missing:
		# After a failure most of the rest were never near, so only name those.
		if failure.is_empty() or whorl.closest < 4.0:
			lines.append("    missing %s at %s: closest %.1f m, %s" % [whorl.name, vec(whorl.position), whorl.closest, whorl.where])
		else:
			unvisited.append(whorl.name)
	if not unvisited.is_empty():
		lines.append("    not reached before the run stopped: " + ", ".join(unvisited))
	lines.append("  Goal: %s" % ("reached" if goal_reached else "not reached, closest %.1f m" % goal_closest))
	finished.emit(passed, "\n".join(lines))


func show_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	label = Label.new()
	label.position = Vector2(24, 120)
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	layer.add_child(label)
	var marker := SphereMesh.new()
	marker.radius = 0.18
	marker.height = 0.36
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.2, 1.0, 0.5)
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.material = glow
	for point: RoutePoint in points:
		var dot := MeshInstance3D.new()
		dot.mesh = marker
		point.add_child(dot)


func _process(_delta: float) -> void:
	if not label:
		return
	var keys: PackedStringArray = []
	for action: String in MOVES + ["jump", "attack"]:
		if Input.is_action_pressed(action):
			keys.append(action.trim_prefix("move_"))
	var heading: String = points[index].name if index < points.size() else "goal"
	label.text = "PLAYTHROUGH BOT\n%s  %d/%d  %s\nheld: %s" % [level.scene_file_path.get_file().get_basename(), mini(index + 1, points.size()), points.size(), heading, " ".join(keys)]
	if done:
		label.text += "\n" + ("PASS" if failure.is_empty() and goal_reached else "FAIL")
