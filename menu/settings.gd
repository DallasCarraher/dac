extends Node
## Applies the saved volumes, camera speed and fullscreen choice when the game starts, and saves them when they change.
## An autoload, so the volumes are already right when the title music starts.

const PATH: String = "user://settings.cfg"
const BUSES: Array[String] = ["Music", "Effects"]

## Multiplies how fast the mouse, the right stick and a swipe turn the camera.
var camera_speed: float = 1.0


func _ready() -> void:
	var file: ConfigFile = ConfigFile.new()
	# There is no file until a setting changes, and then every setting keeps its default.
	file.load(PATH)
	for bus: String in BUSES:
		AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(bus), file.get_value("volume", bus, 1.0))
	camera_speed = file.get_value("camera", "speed", 1.0)
	if can_change_window() and file.get_value("window", "fullscreen", false):
		get_window().mode = Window.MODE_FULLSCREEN


## Volume from 0 (silent) to 1 (as mixed).
func get_volume(bus: String) -> float:
	return AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(bus))


func set_volume(volume: float, bus: String) -> void:
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(bus), volume)
	save()


func set_camera_speed(speed: float) -> void:
	camera_speed = speed
	save()


## Browsers and phones decide the window's size themselves.
func can_change_window() -> bool:
	return not (OS.has_feature("web") or OS.has_feature("mobile"))


func is_fullscreen() -> bool:
	return get_window().mode == Window.MODE_FULLSCREEN


func set_fullscreen(on: bool) -> void:
	get_window().mode = Window.MODE_FULLSCREEN if on else Window.MODE_WINDOWED
	save()


func save() -> void:
	var file: ConfigFile = ConfigFile.new()
	for bus: String in BUSES:
		file.set_value("volume", bus, get_volume(bus))
	file.set_value("camera", "speed", camera_speed)
	file.set_value("window", "fullscreen", is_fullscreen())
	file.save(PATH)
