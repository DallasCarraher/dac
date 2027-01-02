extends Node
## Remembers unlocked abilities and collected items between sessions, in one of four save files. An autoload, so every level shares it.

const SLOTS: int = 4

var file: ConfigFile = ConfigFile.new()
# The save file in use. A level run on its own from the editor uses the first.
var slot: int = 1
# The level played last, for the results screen. Not saved.
var current_level: String = ""


func _ready() -> void:
	select(slot)


func path(which: int) -> String:
	# The first file keeps the name it had when it was the only one, so older saves still load.
	return "user://progress.cfg" if which == 1 else "user://progress_%d.cfg" % which


## Continues the game in a save file.
func select(which: int) -> void:
	slot = which
	file = read(slot)


## Replaces a save file with a new game.
func start_new(which: int) -> void:
	slot = which
	erase()


func read(which: int) -> ConfigFile:
	var saved: ConfigFile = ConfigFile.new()
	# There is no file until the player first enters a level, and then everything starts out empty.
	saved.load(path(which))
	return saved


## What the menu shows for a save file: the level played last, and the collectibles found and placed in every level reached.
## Empty when the file holds no game.
func summarize(which: int) -> Dictionary:
	var saved: ConfigFile = read(which)
	var found: int = 0
	var total: int = 0
	var reached: PackedStringArray = []
	for section: String in saved.get_sections():
		if saved.has_section_key(section, "total"):
			reached.append(section)
			found += saved.get_value(section, "collected", PackedStringArray()).size()
			total += saved.get_value(section, "total")
	if reached.is_empty():
		return {}
	# Saves from before there were four files don't say which level was last.
	var level: String = saved.get_value("game", "level", reached[0])
	return {"level": level, "found": found, "total": total}


func has_ability(ability: String) -> bool:
	return file.get_value("abilities", ability, false)


func unlock_ability(ability: String) -> void:
	file.set_value("abilities", ability, true)
	file.save(path(slot))


## Records that the player has reached a level, and how many collectibles it holds.
func enter_level(level: String, total: int) -> void:
	current_level = level
	file.set_value("game", "level", level)
	file.set_value(level, "total", total)
	file.save(path(slot))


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
	file.save(path(slot))


func erase() -> void:
	file.clear()
	file.save(path(slot))
