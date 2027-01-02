extends Control
## The words inside the wheel, for the title screen and the pause menu. Positioned by its center.

## The highlight moved, so the wheel can turn to match.
signal moved(index: int, icon: int)
## The player backed out of the first page.
signal left
signal restart_picked
signal title_picked
## A save file was picked. An empty level means a new game.
signal chosen(slot: int, level: String)

enum Page { NONE, MAIN, PAUSE, NEW, LOAD, CONFIRM, OPTIONS }
# Places in badges.webp.
enum Icon { GEM, FLAG, SHELL, BOOK, GEAR, PLAY }

const FONT := preload("res://menu/kavoon.ttf")
const INK := Color(0.07, 0.17, 0.27)
const CREAM := Color(1, 0.97, 0.84)
const GOLD := Color(1, 0.83, 0.29)
const WIDTH: float = 330.0

var page: Page = Page.NONE
# The page Options goes back to.
var first: Page = Page.MAIN
# The save file the overwrite question is about.
var asked: int = 0
var items: Array[Control] = []
var column := VBoxContainer.new()
var sound := AudioStreamPlayer.new()


func _ready() -> void:
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	sound.stream = preload("res://collectible/collect.ogg")
	sound.bus = &"Effects"
	sound.volume_db = -16.0
	add_child(sound)


func _unhandled_input(event: InputEvent) -> void:
	if page != Page.NONE and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		go_back()


func go_back() -> void:
	match page:
		Page.MAIN, Page.PAUSE:
			left.emit()
		Page.CONFIRM:
			open(Page.NEW, asked - 1)
		Page.NEW:
			open(Page.MAIN, 0)
		Page.LOAD:
			open(Page.MAIN, 1)
		Page.OPTIONS:
			open(first, 2)


func close() -> void:
	page = Page.NONE
	items.clear()
	for child: Node in column.get_children():
		column.remove_child(child)
		child.queue_free()


## Shows a page with one of its items highlighted. Left out, that is the item the player most likely wants.
func open(next: Page, highlight: int = -1) -> void:
	close()
	page = next
	if page in [Page.MAIN, Page.PAUSE]:
		first = page
	match page:
		Page.MAIN:
			var saved: bool = range(1, Progress.SLOTS + 1).any(func(slot: int) -> bool: return not Progress.summarize(slot).is_empty())
			add_button("New Game", Icon.PLAY, open.bind(Page.NEW))
			disable(add_button("Load Game", Icon.BOOK, open.bind(Page.LOAD)), not saved)
			add_button("Options", Icon.GEAR, open.bind(Page.OPTIONS))
			if Settings.can_change_window():
				add_button("Quit", Icon.FLAG, get_tree().quit)
			if highlight < 0:
				highlight = 1 if saved else 0
		Page.PAUSE:
			add_heading("Paused")
			add_button("Resume", Icon.PLAY, go_back)
			add_button("Restart Level", Icon.SHELL, restart_picked.emit)
			add_button("Options", Icon.GEAR, open.bind(Page.OPTIONS))
			add_button("Title Screen", Icon.FLAG, title_picked.emit)
		Page.NEW, Page.LOAD:
			add_heading("Choose a save file" if page == Page.NEW else "Load a save file")
			var newest: int = -1
			for slot: int in range(1, Progress.SLOTS + 1):
				var summary: Dictionary = Progress.summarize(slot)
				add_slot(slot, summary)
				var played: int = FileAccess.get_modified_time(Progress.path(slot))
				if highlight < 0 and summary.is_empty() == (page == Page.NEW):
					# Start a new game in the first empty file, or load the one played last.
					if newest < 0 or (page == Page.LOAD and played > FileAccess.get_modified_time(Progress.path(newest))):
						newest = slot
			if highlight < 0:
				highlight = maxi(newest - 1, 0)
			add_button("Back", Icon.SHELL, go_back, 30)
		Page.CONFIRM:
			add_heading("File %d already has a game.\nReplace it?" % asked)
			add_button("Keep it", Icon.SHELL, go_back)
			add_button("Replace", Icon.PLAY, choose.bind(asked, ""))
		Page.OPTIONS:
			add_heading("Options")
			add_sliders()
			if Settings.can_change_window():
				var button: Button = add_button(screen_text(), Icon.GEAR, Callable(), 30)
				button.pressed.connect(toggle_fullscreen.bind(button))
			add_button("Back", Icon.SHELL, go_back, 30)
	column.custom_minimum_size.x = WIDTH
	column.reset_size()
	column.position = -column.get_combined_minimum_size() / 2
	# The words come in one after another.
	for i: int in column.get_child_count():
		var child: Control = column.get_child(i)
		child.modulate.a = 0.0
		create_tween().tween_property(child, "modulate:a", 1.0, 0.18).set_delay(0.05 * i)
	items[maxi(highlight, 0)].grab_focus()


func choose(slot: int, level: String) -> void:
	close()
	chosen.emit(slot, level)


func ask(slot: int) -> void:
	asked = slot
	open(Page.CONFIRM)


func style(control: Control, size: int) -> void:
	control.add_theme_font_override("font", FONT)
	control.add_theme_font_size_override("font_size", size)
	control.add_theme_constant_override("outline_size", 12)
	control.add_theme_color_override("font_outline_color", INK)
	control.add_theme_color_override("font_color", CREAM)


func add_heading(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	style(label, 28)
	column.add_child(label)


func add_button(text: String, icon: Icon, action: Callable, size: int = 42) -> Button:
	var button := Button.new()
	button.text = text
	style(button, size)
	for state: String in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, GOLD)
	button.add_theme_color_override("font_disabled_color", Color(CREAM, 0.4))
	for state: String in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.focus_entered.connect(on_focus.bind(button, items.size(), icon))
	button.focus_exited.connect(scale_to.bind(button, 1.0))
	button.mouse_entered.connect(button.grab_focus)
	button.resized.connect(func() -> void: button.pivot_offset = button.size / 2)
	if action.is_valid():
		button.pressed.connect(action)
	column.add_child(button)
	items.append(button)
	return button


## A disabled button can't be highlighted either, so the arrow keys and the stick skip it.
func disable(button: Button, disabled: bool) -> void:
	if disabled:
		button.disabled = true
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_entered.disconnect(button.grab_focus)


func add_slot(slot: int, summary: Dictionary) -> void:
	var text: String = "%d. Empty" % slot
	var action: Callable = choose.bind(slot, "")
	if not summary.is_empty():
		# Rounded down, so 100% always means everything.
		var percent: int = floori(100.0 * summary.found / maxi(summary.total, 1))
		text = "%d. %s\n%d / %d Whorls    %d%%" % [slot, summary.level.capitalize(), summary.found, summary.total, percent]
		action = ask.bind(slot) if page == Page.NEW else choose.bind(slot, summary.level)
	var button: Button = add_button(text, Icon.SHELL, action, 20)
	button.custom_minimum_size.y = 62
	button.add_theme_constant_override("line_spacing", -4)
	disable(button, page == Page.LOAD and summary.is_empty())
	for state: String in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
		button.add_theme_stylebox_override(state, plate(state))


## The teal background of save files and sliders, or the gold outline that goes over it when highlighted.
func plate(state: String) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.1, 0.36, 0.46, 0.3 if state == "disabled" else 0.72)
	box.set_corner_radius_all(14)
	if state == "focus":
		box.draw_center = false
		box.border_color = GOLD
		box.set_border_width_all(4)
	return box


func add_sliders() -> void:
	var sliders: Control = preload("res://menu/settings_sliders.tscn").instantiate()
	sliders.add_theme_constant_override("separation", 6)
	# The sliders draw their rows like buttons.
	sliders.theme = Theme.new()
	for state: String in ["normal", "focus"]:
		sliders.theme.set_stylebox(state, "Button", plate(state))
	column.add_child(sliders)
	for row: String in sliders.ROWS:
		style(sliders.get_node(row + "/Row/Label"), 26)
		var slider: HSlider = sliders.get_slider(row)
		slider.focus_entered.connect(func() -> void: moved.emit(items.find(slider), Icon.GEAR))
		items.append(slider)


func on_focus(button: Button, index: int, icon: Icon) -> void:
	scale_to(button, 1.1 if button.get_theme_stylebox("normal") is StyleBoxEmpty else 1.03)
	sound.pitch_scale = 0.8 + 0.06 * index
	sound.play()
	moved.emit(index, icon)


func scale_to(button: Button, size: float) -> void:
	create_tween().tween_property(button, "scale", Vector2.ONE * size, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func screen_text() -> String:
	return "Fullscreen: on" if Settings.is_fullscreen() else "Fullscreen: off"


func toggle_fullscreen(button: Button) -> void:
	Settings.set_fullscreen(not Settings.is_fullscreen())
	button.text = screen_text()
