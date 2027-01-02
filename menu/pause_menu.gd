extends CanvasLayer
## Freezes the game and shows Resume, Restart, Title screen and the settings sliders. Its process mode is Always, so it keeps working while paused.

## How much quieter the music gets while the menu is open, in decibels. -10 sounds about half as loud.
@export var paused_music_db: float = -10.0
## How long the music takes to get quieter or come back, in seconds.
@export var music_fade_time: float = 0.3

var music_tween: Tween

@onready var resume_button: Button = $Buttons/Resume
@onready var music_slider: HSlider = $Buttons/SettingsSliders/Music/Row/Slider
# An effect on the Music bus, separate from the bus volume, so fading never changes the player's setting.
@onready var music_fade: AudioEffectAmplify = AudioServer.get_bus_effect(AudioServer.get_bus_index("Music"), 0)


func _ready() -> void:
	hide()
	resume_button.pressed.connect(set_paused.bind(false))
	$Buttons/Restart.pressed.connect(_on_restart_pressed)
	$Buttons/TitleScreen.pressed.connect(_on_title_screen_pressed)
	music_slider.focus_entered.connect(_fade_music)
	music_slider.focus_exited.connect(_fade_music)


func _exit_tree() -> void:
	# Restart and Title screen remove the menu before the fade ends, but the bus outlives it.
	music_fade.volume_db = 0.0


func _unhandled_input(event: InputEvent) -> void:
	# ui_cancel adds the gamepad's back button, which should close the menu but never open it.
	if event.is_action_pressed("pause") or (visible and event.is_action_pressed("ui_cancel")):
		set_paused(not visible)
		get_viewport().set_input_as_handled()


func set_paused(paused: bool) -> void:
	get_tree().paused = paused
	visible = paused
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
	if paused:
		# Without a focused button, the keyboard and gamepad would have nothing to move from.
		resume_button.grab_focus()
	_fade_music()


## Lowers the music while the menu is open, except on the Music slider, where the player needs to hear the real volume.
func _fade_music() -> void:
	if not is_inside_tree():
		return
	if music_tween:
		music_tween.kill()
	var volume_db: float = paused_music_db if visible and not music_slider.has_focus() else 0.0
	music_tween = create_tween()
	music_tween.tween_property(music_fade, "volume_db", volume_db, music_fade_time)


func _on_restart_pressed() -> void:
	set_paused(false)
	get_tree().reload_current_scene()


func _on_title_screen_pressed() -> void:
	set_paused(false)
	get_tree().change_scene_to_file("res://menu/title_screen.tscn")
