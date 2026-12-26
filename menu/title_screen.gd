extends MenuScene
## The first screen. The player stands in the scene as decoration until a level is chosen.

@onready var new_game_button: Button = $Menu/Buttons/Row/NewGame


func _ready() -> void:
	super()
	for i: int in levels.size():
		var button: Button = get_node("Menu/Buttons/Level%d" % (i + 1))
		button.pressed.connect(get_tree().change_scene_to_file.bind(levels[i]))
	new_game_button.pressed.connect(_on_new_game_pressed)
	new_game_button.focus_exited.connect(new_game_button.set_text.bind("New game"))
	$Menu/Buttons/Row/Quit.pressed.connect(get_tree().quit)
	show_progress()


## Labels each level the player has reached with how much of it is collected.
func show_progress() -> void:
	for i: int in levels.size():
		var button: Button = get_node("Menu/Buttons/Level%d" % (i + 1))
		var level: String = levels[i].get_file().get_basename()
		var reached: bool = Progress.has_reached(level)
		button.visible = reached or i == 0
		if reached:
			button.text = "Level %d    %d / %d" % [i + 1, Progress.get_collected(level).size(), Progress.get_total(level)]
		else:
			button.text = "Play"
	new_game_button.visible = Progress.has_reached(levels[0].get_file().get_basename())
	$Menu/Buttons/Level1.grab_focus()


func _on_new_game_pressed() -> void:
	# Erasing can't be undone, so ask for a second press.
	if new_game_button.text == "New game":
		new_game_button.text = "Erase all?"
	else:
		Progress.erase()
		show_progress()
