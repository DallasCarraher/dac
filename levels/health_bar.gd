extends Control

const LEAF := preload("res://levels/heartleaf.svg")
const FULL := preload("res://levels/petal_full.png")
const EMPTY := preload("res://levels/petal_empty.png")
const PORTRAIT := preload("res://levels/dac_portrait.png")

# Each resting expression has four frames from open to closed.
enum Portrait { WINCE, NORMAL, WORRIED = 5 }
const BLINK_FRAMES := [1, 2, 3, 3, 3, 2, 2, 1, 1]
# The ring around the portrait that shows how much Numa is left.
const RING_RADIUS: float = 55.0
const RING_COLOR: Color = Color(1.0, 0.98, 0.92)
const RING_TRACK: Color = Color(0.03, 0.12, 0.19)

@export var player: Player
@export_range(0.15, 0.8, 0.05) var reaction_time: float = 0.45
@export_range(0.1, 0.3, 0.01) var blink_duration: float = 0.15
@export_range(1.0, 8.0, 0.5) var blink_interval: float = 4.0

var lost_petal: int = -1
var progress: float = 1.0
var blink_frame: int = 0
var blink_timer: float


func _ready() -> void:
	blink_timer = randf_range(1.5, 3.0)
	player.health_changed.connect(_on_health_changed)
	player.surge.ended.connect(queue_redraw)


func _on_health_changed() -> void:
	queue_redraw()
	# A fatal hit refills health immediately. Let its last petal finish falling.
	if player.health == player.max_health:
		return
	lost_petal = player.health
	progress = 0.0
	blink_frame = 0
	blink_timer = blink_interval * randf_range(0.75, 1.25)


func _process(delta: float) -> void:
	if player.surge.active():
		queue_redraw()
	if progress < 1.0:
		progress = minf(progress + delta / reaction_time, 1.0)
		queue_redraw()
		return
	blink_timer -= delta
	if blink_timer > 0.0:
		return
	var step := int(-blink_timer / blink_duration * BLINK_FRAMES.size())
	var frame: int = 0
	if step < BLINK_FRAMES.size():
		frame = BLINK_FRAMES[step]
	else:
		blink_timer = blink_interval * randf_range(0.75, 1.25)
	if frame != blink_frame:
		blink_frame = frame
		queue_redraw()


func _draw() -> void:
	draw_texture_rect(LEAF, Rect2(Vector2.ZERO, size), false)
	var recoil: float = sin(PI * minf(progress * 3.0, 1.0))
	var expression: int = (Portrait.WORRIED if player.health == 1 else Portrait.NORMAL) + blink_frame
	if progress < 0.9:
		expression = Portrait.WINCE
	if player.surge.active():
		draw_surge_ring(Vector2(-35, 42))
	var face := Rect2(192 * expression, 0, 192, 192)
	draw_set_transform(Vector2(-35, 42 + 5 * recoil), -0.16 * recoil)
	draw_texture_rect_region(PORTRAIT, Rect2(-52, -52, 104, 104), face)
	draw_set_transform(Vector2.ZERO)
	var spacing: float = size.x * 0.75 / player.max_health
	var width: float = minf(spacing, 50.0)
	var petal_size := Vector2(width, width * 0.93)
	var remaining: int = lost_petal if progress < 1.0 else player.health
	for i in player.max_health:
		var center := Vector2(size.x * 0.14 + (i + 0.5) * spacing, size.y * 0.5)
		draw_texture_rect(FULL if i < remaining else EMPTY, Rect2(center - petal_size / 2.0, petal_size), false)
		if i == lost_petal and progress < 1.0:
			var drift := Vector2(26 * progress, 160 * progress * progress - 105 * progress)
			draw_set_transform(center + drift, progress * 0.95, Vector2.ONE * (1.0 + 0.24 * recoil - progress * progress))
			draw_texture_rect(FULL, Rect2(-petal_size / 2.0, petal_size), false, Color(1, 1, 1, 1 - progress * progress))
			draw_set_transform(Vector2.ZERO)


## Empties counterclockwise, and pulses when it is about to run out.
func draw_surge_ring(center: Vector2) -> void:
	var surge: NumaSurge = player.surge
	var pulse: float = 0.0
	if surge.time_left < surge.warning_time:
		pulse = 0.5 - 0.5 * cos(surge.time_left * TAU * 1.5)
	draw_circle(center, RING_RADIUS, Color(RING_COLOR, 0.35 + 0.3 * pulse), true, -1.0, true)
	draw_arc(center, RING_RADIUS, 0.0, TAU, 64, RING_TRACK, 12.0, true)
	var share: float = surge.time_left / surge.duration
	draw_arc(center, RING_RADIUS, -TAU / 4.0, -TAU / 4.0 + TAU * share, 64, RING_COLOR, 7.0 + 3.0 * pulse, true)
