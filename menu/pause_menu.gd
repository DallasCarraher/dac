extends CanvasLayer
## Freezes the game and shows Resume, Restart and Title screen. Its process mode is Always, so it keeps working while paused.

@onready var resume_button: Button = $Buttons/Resume


func _ready() -> void:
	hide()
	resume_button.pressed.connect(set_paused.bind(false))
	$Buttons/Restart.pressed.connect(_on_restart_pressed)
	$Buttons/TitleScreen.pressed.connect(_on_title_screen_pressed)


func _unhandled_input(event: InputEvent) -> void:
	# ui_cancel adds the gamepad's back button, which should close the menu but never open it.
	if event.is_action_pressed("pause") or (visible and event.is_action_pressed("ui_cancel")):
		set_paused(not visible)
		get_viewport().set_input_as_handled()


func set_paused(paused: bool) -> void:
	get_tree().paused = paused
	visible = paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
	if paused:
		# Without a focused button, the keyboard and gamepad would have nothing to move from.
		resume_button.grab_focus()


func _on_restart_pressed() -> void:
	set_paused(false)
	get_tree().reload_current_scene()


func _on_title_screen_pressed() -> void:
	set_paused(false)
	get_tree().change_scene_to_file("res://menu/title_screen.tscn")
