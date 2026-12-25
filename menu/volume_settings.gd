extends Node
## Applies the saved music and effects volumes when the game starts, and saves them when they change.
## An autoload, so the volumes are already right when the title music starts.

const PATH: String = "user://settings.cfg"
const BUSES: Array[String] = ["Music", "Effects"]


func _ready() -> void:
	var file: ConfigFile = ConfigFile.new()
	# There is no file until a volume changes, and then every volume keeps its default of 1.
	file.load(PATH)
	for bus: String in BUSES:
		AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(bus), file.get_value("volume", bus, 1.0))


## Volume from 0 (silent) to 1 (as mixed).
func get_volume(bus: String) -> float:
	return AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(bus))


func set_volume(volume: float, bus: String) -> void:
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(bus), volume)
	var file: ConfigFile = ConfigFile.new()
	for each: String in BUSES:
		file.set_value("volume", each, get_volume(each))
	file.save(PATH)
