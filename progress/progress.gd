extends Node
## Remembers unlocked abilities and collected items between sessions. An autoload, so every level shares it.

## The playthrough bot points this at its own file, so it never writes the player's save.
var path: String = "user://progress.cfg"

var file: ConfigFile = ConfigFile.new()
# The level played last, for the results screen. Not saved.
var current_level: String = ""


func _ready() -> void:
	# There is no file until the player first enters a level, and then everything starts out empty.
	file.load(path)


func has_ability(ability: String) -> bool:
	return file.get_value("abilities", ability, false)


func unlock_ability(ability: String) -> void:
	file.set_value("abilities", ability, true)
	file.save(path)


## Records that the player has reached a level, and how many collectibles it holds.
func enter_level(level: String, total: int) -> void:
	current_level = level
	file.set_value(level, "total", total)
	file.save(path)


func has_reached(level: String) -> bool:
	return file.has_section(level)


func get_total(level: String) -> int:
	return file.get_value(level, "total", 0)


## Names of the collectibles already found in a level. Renaming one in the editor makes it count as new.
func get_collected(level: String) -> PackedStringArray:
	return file.get_value(level, "collected", PackedStringArray())


func add_collected(level: String, collectible: String) -> void:
	var names: PackedStringArray = get_collected(level)
	names.append(collectible)
	file.set_value(level, "collected", names)
	file.save(path)


func erase() -> void:
	file.clear()
	file.save(path)
