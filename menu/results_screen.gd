extends MenuScene
## Shown after every level: adds up what the player collected there, then what is left, and leads to the next level or back for the rest.

## Levels in order, for the heading and the button to the next one.
@export_file("*.tscn") var levels: Array[String] = ["res://levels/level_1.tscn", "res://levels/level_2.tscn"]
## Seconds before the count starts, so the player has time to look at it.
@export var count_delay: float = 0.6
## Seconds between collectibles while the count adds up.
@export var count_step: float = 0.07
## How much higher the last tick of a full count sounds than the first. 0 makes them all sound the same.
@export var count_pitch: float = 0.6
## Seconds between the lines that appear after the count, and before the buttons.
@export var line_delay: float = 0.4

@onready var count_label: Label = $Menu/Count
@onready var remaining_label: Label = $Menu/Remaining
@onready var game_label: Label = $Menu/WholeGame
@onready var buttons: Control = $Menu/Buttons
@onready var next_button: Button = $Menu/Buttons/NextLevel
@onready var again_button: Button = $Menu/Buttons/PlayAgain
@onready var title_button: Button = $Menu/Buttons/TitleScreen


func _ready() -> void:
	super()
	var names: Array[String] = []
	for path: String in levels:
		names.append(path.get_file().get_basename())
	# Not found when this scene is run on its own from the editor, so show the first level then.
	var index: int = maxi(names.find(Progress.current_level), 0)
	var is_last: bool = index == levels.size() - 1
	var collected: int = Progress.get_collected(names[index]).size()
	var total: int = Progress.get_total(names[index])

	$Menu/Title.text = "The end" if is_last else "Level %d complete" % (index + 1)
	if is_last:
		next_button.hide()
	else:
		next_button.pressed.connect(get_tree().change_scene_to_file.bind(levels[index + 1]))
	again_button.visible = collected < total
	again_button.pressed.connect(get_tree().change_scene_to_file.bind(levels[index]))
	title_button.pressed.connect(get_tree().change_scene_to_file.bind("res://menu/title_screen.tscn"))
	remaining_label.hide()
	game_label.hide()
	# Hidden until the end, so pressing jump twice at the goal doesn't skip this screen.
	buttons.hide()

	show_count(0, total)
	await wait(count_delay)
	for i: int in collected:
		show_count(i + 1, total)
		$CountSound.pitch_scale = 1.0 + count_pitch * i / total
		$CountSound.play()
		await wait(count_step)
	await wait(line_delay)
	if collected < total:
		remaining_label.text = "%d left to find in level %d" % [total - collected, index + 1]
	else:
		remaining_label.text = "You found everything in level %d!" % (index + 1)
	remaining_label.show()
	character.celebrating = collected == total
	await wait(line_delay)
	# A level's total is only known once the player has been there.
	if names.all(Progress.has_reached):
		var game_collected: int = 0
		var game_total: int = 0
		for level: String in names:
			game_collected += Progress.get_collected(level).size()
			game_total += Progress.get_total(level)
		game_label.text = "Whole game    %d / %d" % [game_collected, game_total]
		game_label.show()
		await wait(line_delay)
	buttons.show()
	(title_button if is_last else next_button).grab_focus()


func show_count(collected: int, total: int) -> void:
	count_label.text = "%d / %d collected" % [collected, total]


func wait(seconds: float) -> Signal:
	return get_tree().create_timer(seconds).timeout
