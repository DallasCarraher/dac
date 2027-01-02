extends CanvasLayer
## Freezes the game and shows the stone wheel with Resume, Restart Level, Options and Title Screen. Its process mode is Always, so it keeps working while paused.

## How much quieter the music gets while the menu is open, in decibels. -10 sounds about half as loud.
@export var paused_music_db: float = -10.0
## How long the music takes to get quieter or come back, in seconds.
@export var music_fade_time: float = 0.3
## How long the stones take to assemble, in seconds. The menu already works while they do.
@export var open_time: float = 0.45
## How long the stones take to fly off, in seconds. The game already runs again while they do.
@export var close_time: float = 0.2

var music_tween: Tween
var motion: Tween

@onready var dim: ColorRect = $Dim
@onready var wheel: Node2D = $Wheel
@onready var pages: Control = $Pages
# An effect on the Music bus, separate from the bus volume, so fading never changes the player's setting.
@onready var music_fade: AudioEffectAmplify = AudioServer.get_bus_effect(AudioServer.get_bus_index("Music"), 0)


func _ready() -> void:
	hide()
	dim.modulate.a = 0.0
	pages.moved.connect(_on_moved)
	pages.left.connect(set_paused.bind(false))
	pages.restart_picked.connect(_on_restart_picked)
	pages.title_picked.connect(_on_title_picked)
	get_viewport().size_changed.connect(lay_out)
	lay_out()


func _exit_tree() -> void:
	# Restart and Title Screen remove the menu before the fade ends, but the bus outlives it.
	music_fade.volume_db = 0.0


func _unhandled_input(event: InputEvent) -> void:
	# Escape and the gamepad's back button reach the open page first, which goes back one page or resumes.
	if event.is_action_pressed("pause"):
		set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()


func lay_out() -> void:
	wheel.position = get_viewport().get_visible_rect().size / 2
	pages.position = wheel.position + Vector2(0, 8)


func set_paused(paused: bool) -> void:
	get_tree().paused = paused
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
	if motion:
		motion.kill()
	motion = create_tween()
	motion.tween_property(wheel, "assembled", 1.0 if paused else 0.0, open_time if paused else close_time)
	motion.parallel().tween_property(dim, "modulate:a", 1.0 if paused else 0.0, close_time)
	if paused:
		show()
		pages.open(pages.Page.PAUSE)
	else:
		pages.close()
		motion.tween_callback(hide)
		fade_music(0.0)


func _on_moved(index: int, icon: int) -> void:
	wheel.turn_to(index, icon)
	# Quiet while paused, except on the Music slider, where the player needs to hear the real volume.
	fade_music(0.0 if pages.page == pages.Page.OPTIONS and index == 0 else paused_music_db)


func fade_music(volume_db: float) -> void:
	if music_tween:
		music_tween.kill()
	music_tween = create_tween()
	music_tween.tween_property(music_fade, "volume_db", volume_db, music_fade_time)


func _on_restart_picked() -> void:
	set_paused(false)
	get_tree().reload_current_scene()


func _on_title_picked() -> void:
	set_paused(false)
	get_tree().change_scene_to_file("res://menu/title_screen.tscn")
