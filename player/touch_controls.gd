extends Control
## Each finger keeps its original control until lifted, even when it crosses another button.

@export var stick_radius: float = 104.0
## Degrees of camera rotation per canvas pixel.
@export var swipe_sensitivity: float = 0.16

var fingers: Dictionary[int, StringName] = {}
var stick: Vector2 = Vector2.ZERO
var origin: Vector2
var jump: Vector2
var attack: Vector2
var punch: Vector2
var spin: Vector2
var pause: Vector2

@onready var camera_arm: Node3D = $"../../Player/CameraArm"


func _ready() -> void:
	var touchscreen := DisplayServer.is_touchscreen_available()
	set_process_input(touchscreen)
	if not touchscreen:
		hide()
		return
	resized.connect(layout_controls)
	Input.joy_connection_changed.connect(update_controls.unbind(2))
	update_controls()


func update_controls() -> void:
	visible = not get_tree().paused and Input.get_connected_joypads().is_empty()
	if visible:
		layout_controls()
	else:
		release_all()


func layout_controls() -> void:
	origin = Vector2(205, size.y - 175)
	jump = size - Vector2(156, 144)
	attack = jump - Vector2(0, 166)
	punch = jump - Vector2(166, 0)
	spin = jump - Vector2(166, 166)
	pause = Vector2(size.x - 338, 68)
	queue_redraw()


func _input(event: InputEvent) -> void:
	# Godot also sends the first touch as a mouse click, which would throw a ball.
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		get_viewport().set_input_as_handled()
	elif not visible:
		return
	elif event is InputEventScreenTouch:
		if not event.pressed or event.canceled:
			release(event.index)
			return
		var action: StringName = &"look"
		if event.position.distance_to(pause) < 60:
			$"../../PauseMenu".set_paused(true)
			return
		if event.position.distance_to(jump) < 90:
			action = &"jump"
		elif event.position.distance_to(attack) < 80:
			action = &"attack"
		elif event.position.distance_to(punch) < 80:
			action = &"punch"
		elif event.position.distance_to(spin) < 80:
			action = &"spin"
		elif event.position.x < size.x / 2:
			action = &"move"
		if action in fingers.values():
			return
		if action == &"move":
			origin = event.position
		fingers[event.index] = action
		if action != &"move" and action != &"look":
			send_action(action, true)
		queue_redraw()
	elif event is InputEventScreenDrag:
		match fingers.get(event.index):
			&"move":
				stick = ((event.position - origin) / stick_radius).limit_length()
				Input.action_press("move_right", maxf(stick.x, 0))
				Input.action_press("move_left", maxf(-stick.x, 0))
				Input.action_press("move_back", maxf(stick.y, 0))
				Input.action_press("move_forward", maxf(-stick.y, 0))
				queue_redraw()
			&"look":
				camera_arm.turn(event.relative * swipe_sensitivity)


func send_action(action: StringName, pressed: bool) -> void:
	# Unlike action_press, this also reaches the throw and level-complete event handlers.
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)


func release(index: int) -> void:
	var action: StringName = fingers.get(index, &"")
	fingers.erase(index)
	if action == &"move":
		for direction in [&"move_left", &"move_right", &"move_forward", &"move_back"]:
			Input.action_release(direction)
		stick = Vector2.ZERO
		layout_controls()
	elif action != &"" and action != &"look":
		send_action(action, false)
	queue_redraw()


func release_all() -> void:
	for index: int in fingers.keys():
		release(index)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_EXIT_TREE]:
		release_all()
	elif what in [NOTIFICATION_PAUSED, NOTIFICATION_UNPAUSED] and is_node_ready() and is_processing_input():
		update_controls()


func _draw() -> void:
	draw_pad(origin, stick_radius, "")
	draw_circle(origin + stick * stick_radius, 43, Color.WHITE, true, -1, true)
	draw_pad(jump, 77, "Jump", &"jump" in fingers.values())
	draw_pad(attack, 65, "Throw", &"attack" in fingers.values())
	draw_pad(punch, 65, "Punch", &"punch" in fingers.values())
	draw_pad(spin, 65, "Spin", &"spin" in fingers.values())
	draw_pad(pause, 45, "")
	for x in [-10, 10]:
		draw_line(pause + Vector2(x, -16), pause + Vector2(x, 16), Color.WHITE, 10)


func draw_pad(center: Vector2, radius: float, text: String, held: bool = false) -> void:
	draw_circle(center, radius, Color("087c91") if held else Color("10283eb0"), true, -1, true)
	draw_circle(center, radius, Color.WHITE, false, 4, true)
	if text:
		draw_string(ThemeDB.fallback_font, center + Vector2(-radius, 11), text, HORIZONTAL_ALIGNMENT_CENTER, radius * 2, 32)
