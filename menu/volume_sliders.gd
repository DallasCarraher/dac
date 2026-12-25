extends VBoxContainer
## Music and Effects sliders, shared by the pause menu and the title screen.


func _ready() -> void:
	for bus: String in VolumeSettings.BUSES:
		var panel: MarginContainer = get_node(bus)
		var slider: HSlider = panel.get_node("Row/Slider")
		slider.value = VolumeSettings.get_volume(bus)
		slider.value_changed.connect(VolumeSettings.set_volume.bind(bus))
		panel.draw.connect(_draw_panel.bind(panel, slider))
		slider.focus_entered.connect(panel.queue_redraw)
		slider.focus_exited.connect(panel.queue_redraw)
	# No effects play while a menu is open, so play one to hear the new volume.
	$Effects/Row/Slider.value_changed.connect(func(_volume: float) -> void: $EffectsSample.play())


## Draws a slider's background and focus outline like a button's, so it stands out over any scene and shows when it is selected.
func _draw_panel(panel: MarginContainer, slider: HSlider) -> void:
	var rect: Rect2 = Rect2(Vector2.ZERO, panel.size)
	panel.draw_style_box(panel.get_theme_stylebox("normal", "Button"), rect)
	if slider.has_focus():
		panel.draw_style_box(panel.get_theme_stylebox("focus", "Button"), rect)
