class_name CommanderFace
extends Node
## Moves the commander's face: expressions, blinking, and a mouth that follows the letters of his subtitle. He has no voice yet.
## The model has one blend shape per movement, like a slider from 0 to 1. This only sets those sliders, so any
## expression works on top of any body animation.

signal finished_talking

## How wide the mouth opens on the widest vowel. 1 is the widest the model allows.
@export var mouth_size: float = 0.75
## How many letters he gets through per second. Lower gives the player more time to read.
@export var letters_per_second: float = 15.0
## How quickly the expression changes. Higher is snappier.
@export var expression_speed: float = 9.0
## How quickly the mouth opens for a vowel. Higher is snappier.
@export var mouth_speed: float = 20.0
## How quickly it closes again. Slower than opening, so it doesn't chatter.
@export var mouth_close_speed: float = 11.0
## How quickly the lips purse and relax. Slow, because lips glide from one sound to the next.
@export var lip_speed: float = 8.0
## How much of the expression stays on the mouth while he talks, from 0 to 1. The eyes and brows keep all of it.
@export_range(0.0, 1.0, 0.05) var talking_expression: float = 0.35
## Shortest and longest time between blinks, in seconds.
@export var blink_gap: Vector2 = Vector2(1.8, 4.5)

const BLINK_TIME: float = 0.16
# How far the jaw opens and how round the lips get for each vowel. M, B and P close the lips, and other letters leave a gap.
const VOWELS: Dictionary[String, Vector2] = {
	"a": Vector2(1.0, 0.0), "e": Vector2(0.6, 0.0), "i": Vector2(0.45, 0.0), "o": Vector2(0.75, 0.8), "u": Vector2(0.45, 1.0),
}
const CONSONANT: Vector2 = Vector2(0.22, 0.1)
# The parts of an expression that would fight the mouth while he talks.
const MOUTH_SHAPES: Array[StringName] = [&"SmileL", &"SmileR", &"Frown", &"Snarl"]
const EXPRESSIONS: Dictionary[StringName, Dictionary] = {
	&"Calm": {},
	&"Curious": {&"BrowUpL": 1.0, &"Wide": 0.3, &"SmileL": 0.25},
	&"Smirk": {&"SmileL": 1.0, &"BrowUpL": 0.5, &"Squint": 0.35},
	&"Stern": {&"BrowAngry": 0.6, &"Squint": 0.45, &"Frown": 0.5},
	&"Weary": {&"BrowSad": 1.0, &"Squint": 0.35, &"Frown": 0.35},
	&"Surprised": {&"BrowSad": 0.7, &"BrowUpL": 1.0, &"BrowUpR": 1.0, &"Wide": 1.0, &"JawOpen": 0.2, &"Round": 0.4},
	&"Furious": {&"BrowAngry": 1.0, &"Snarl": 1.0, &"Wide": 0.6, &"JawOpen": 0.3},
	&"Hurt": {&"BrowSad": 0.8, &"Squint": 1.0, &"Snarl": 0.8, &"JawOpen": 0.25},
}

var expression: StringName = &"Calm"
var blink_wait: float = 2.0
var sliders: Dictionary[StringName, float] = {}
var line: String = ""
# How many letters of the line he has said.
var spoken: float = 0.0

@onready var mesh: MeshInstance3D = $"../Model".find_child("Face")


func _ready() -> void:
	for i: int in mesh.get_blend_shape_count():
		sliders[mesh.mesh.get_blend_shape_name(i)] = 0.0


func say(text: String) -> void:
	line = text.to_lower()
	spoken = 0.0


func _process(delta: float) -> void:
	var goal: Dictionary = EXPRESSIONS[expression].duplicate()
	if line:
		var letter: String = line[int(spoken)]
		var mouth: Vector2 = VOWELS.get(letter, CONSONANT)
		if letter in "mbp .,?!'":
			mouth = Vector2.ZERO
		goal[&"JawOpen"] = mouth.x * mouth_size
		goal[&"Round"] = mouth.y
		for shape: StringName in MOUTH_SHAPES:
			goal[shape] = goal.get(shape, 0.0) * talking_expression
		# He pauses at commas and full stops.
		spoken += delta * letters_per_second * (0.25 if letter in ".,?!" else 1.0)
		if spoken >= line.length():
			line = ""
			finished_talking.emit()
	for slider: StringName in sliders:
		if slider == &"BlinkL" or slider == &"BlinkR":
			continue
		var to: float = goal.get(slider, 0.0)
		var speed: float = expression_speed
		if slider == &"JawOpen":
			speed = mouth_speed if to > sliders[slider] else mouth_close_speed
		elif slider == &"Round":
			speed = lip_speed
		sliders[slider] = lerpf(sliders[slider], to, 1.0 - exp(-speed * delta))
	blink(delta)
	for slider: StringName in sliders:
		mesh.set_blend_shape_value(mesh.find_blend_shape_by_name(slider), sliders[slider])


func blink(delta: float) -> void:
	blink_wait -= delta
	if blink_wait < -BLINK_TIME:
		blink_wait = randf_range(blink_gap.x, blink_gap.y)
	var closed: float = sin(PI * clampf(-blink_wait / BLINK_TIME, 0.0, 1.0))
	# A squint already lowers the lids part of the way.
	closed *= 1.0 - 0.3 * sliders[&"Squint"]
	sliders[&"BlinkL"] = closed
	sliders[&"BlinkR"] = closed

