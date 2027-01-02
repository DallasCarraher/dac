extends VBoxContainer
## Music, Effects and Camera sliders, shared by the pause menu and the title screen.

const ROWS: Array[String] = ["Music", "Effects", "Camera"]


func _ready() -> void:
	for bus: String in Settings.BUSES:
		var volume: HSlider = get_slider(bus)
		volume.value = Settings.get_volume(bus)
		volume.value_changed.connect(Settings.set_volume.bind(bus))
	get_slider("Camera").value = Settings.camera_speed
	get_slider("Camera").value_changed.connect(Settings.set_camera_speed)
	for row: String in ROWS:
		var panel: MarginContainer = get_node(row)
		var slider: HSlider = get_slider(row)
		panel.draw.connect(_draw_panel.bind(panel, slider))
		slider.focus_entered.connect(panel.queue_redraw)
		slider.focus_exited.connect(panel.queue_redraw)
	# Give immediate feedback even when the scene is quiet.
	get_slider("Effects").value_changed.connect(func(_volume: float) -> void: $EffectsSample.play())


func get_slider(row: String) -> HSlider:
	return get_node(row + "/Row/Slider")


## Draws a slider's background and focus outline like a button's, so it stands out over any scene and shows when it is selected.
func _draw_panel(panel: MarginContainer, slider: HSlider) -> void:
	var rect: Rect2 = Rect2(Vector2.ZERO, panel.size)
	panel.draw_style_box(panel.get_theme_stylebox("normal", "Button"), rect)
	if slider.has_focus():
		panel.draw_style_box(panel.get_theme_stylebox("focus", "Button"), rect)
