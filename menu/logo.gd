extends Node2D
## "Dac" and its subtitle. Every letter has its own pivot at its center, so each can arrive separately.

const FONT := preload("res://menu/kavoon.ttf")
const INK := Color(0.07, 0.17, 0.27)
const SIZE: int = 250
const TILTS: Array[float] = [-0.05, 0.03, -0.03]

var letters: Array[Node2D] = []
## Where each letter rests.
var homes: Array[Vector2] = []
var subtitle := Node2D.new()


func _ready() -> void:
	var widths: Array[float] = []
	var total: float = 0.0
	for letter: String in ["D", "a", "c"]:
		widths.append(FONT.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x + 14.0)
		total += widths.back()
	var x: float = -total / 2
	for i: int in 3:
		var label: Label = write(["D", "a", "c"][i], SIZE, 34, 15)
		label.add_theme_color_override("font_color", Color.WHITE)
		var pivot := Node2D.new()
		pivot.position = Vector2(x + widths[i] / 2, [0.0, 6.0, -2.0][i])
		add_child(pivot)
		pivot.add_child(label)
		# Sizes are only right once the label is in the tree.
		label.position = -label.get_minimum_size() / 2
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://menu/logo.gdshader")
		paint.set_shader_parameter("height", label.get_minimum_size().y)
		paint.set_shader_parameter("half_width", total / 2)
		paint.set_shader_parameter("offset_x", pivot.position.x + label.position.x)
		label.material = paint
		letters.append(pivot)
		homes.append(pivot.position)
		x += widths[i]
	var line: Label = write("The Secrets of Numa", 46, 16, 5)
	line.add_theme_color_override("font_color", Color(1, 0.97, 0.84))
	subtitle.position = Vector2(0, 148)
	add_child(subtitle)
	subtitle.add_child(line)
	line.position = -line.get_minimum_size() / 2
	reset()


func write(text: String, size: int, outline: int, drop: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_constant_override("outline_size", outline)
	label.add_theme_color_override("font_outline_color", INK)
	label.add_theme_color_override("font_shadow_color", INK.darkened(0.35))
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", drop)
	label.add_theme_constant_override("shadow_outline_size", outline)
	return label


## Puts every letter in its final place.
func reset() -> void:
	subtitle.scale = Vector2.ONE
	for i: int in 3:
		letters[i].position = homes[i]
		letters[i].rotation = TILTS[i]
