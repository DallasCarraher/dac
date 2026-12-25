extends CanvasLayer
## Freezes the game and shows Resume, Restart, Title screen and the volume sliders. Its process mode is Always, so it keeps working while paused.

@onready var resume_button: Button = $Buttons/Resume


func _ready() -> void:
	hide()
	resume_button.pressed.connect(set_paused.bind(false))
	$Buttons/Restart.pressed.connect(_on_restart_pressed)
	$Buttons/TitleScreen.pressed.connect(_on_title_screen_pressed)
	for bus: String in VolumeSettings.BUSES:
		var row: HBoxContainer = get_node("Buttons/" + bus)
		var slider: HSlider = row.get_node("Slider")
		slider.value = VolumeSettings.get_volume(bus)
		slider.value_changed.connect(VolumeSettings.set_volume.bind(bus))
		# A focused slider only turns slightly brighter, so outline its row the way buttons are outlined.
		row.draw.connect(_draw_focus.bind(row, slider))
		slider.focus_entered.connect(row.queue_redraw)
		slider.focus_exited.connect(row.queue_redraw)
	# The game's own effects are paused with it, so play one from the menu to hear the new volume.
	$Buttons/Effects/Slider.value_changed.connect(func(_volume: float) -> void: $EffectsSample.play())


func _draw_focus(row: HBoxContainer, slider: HSlider) -> void:
	if slider.has_focus():
		var outline: Rect2 = Rect2(Vector2.ZERO, row.size).grow_individual(8.0, 0.0, 8.0, 0.0)
		row.draw_style_box(row.get_theme_stylebox("focus", "Button"), outline)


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
