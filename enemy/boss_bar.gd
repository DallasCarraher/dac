class_name BossBar
extends Control
## A boss's name and health along the bottom of the screen. Marks split the bar into the stages of the fight.
## It is violet because red belongs to the machines, and it turns gray while the boss can't be hurt.

## How long the bar takes to fill up when the boss appears, in seconds.
@export var intro_time: float = 1.0
## How long lost health stays visible before it drains away, in seconds.
@export var drain_delay: float = 0.35
## How long it takes to drain, in seconds.
@export var drain_time: float = 0.4
@export var health_color: Color = Color(0.62, 0.22, 1.0)
@export var shield_color: Color = Color(0.5, 0.48, 0.58)
@export var lost_color: Color = Color(1.0, 0.9, 1.0)

const FRAME_COLOR: Color = Color(0.13, 0.11, 0.17)
const EMPTY_COLOR: Color = Color(0.26, 0.22, 0.32)

var max_health: int = 1
var stages: int = 1
# Shares of the whole bar, from 0 to 1.
var fill: float = 0.0
var lost: float = 0.0
# 1 while his shield is up. In between while the color changes.
var gray: float = 0.0
var tween: Tween
var gray_tween: Tween


func _ready() -> void:
	hide()


func open(boss_name: String, health: int, stage_count: int) -> void:
	$Name.text = boss_name
	max_health = health
	stages = stage_count
	lost = 0.0
	show()
	modulate.a = 0.0
	restart_tween().set_parallel()
	tween.tween_property(self, "modulate:a", 1.0, 0.3)
	tween.tween_method(set_fill, 0.0, 1.0, intro_time).set_trans(Tween.TRANS_SINE)


func show_health(health: int) -> void:
	modulate.a = 1.0
	var before: float = maxf(fill, lost)
	set_fill(health / float(max_health))
	restart_tween().tween_method(set_lost, before, fill, drain_time).set_delay(drain_delay)


func show_shield(raised: bool) -> void:
	if gray_tween:
		gray_tween.kill()
	gray_tween = create_tween()
	gray_tween.tween_method(set_gray, gray, 1.0 if raised else 0.0, 0.15)


func close() -> void:
	restart_tween().tween_property(self, "modulate:a", 0.0, 0.5).set_delay(0.8)
	tween.tween_callback(hide)


func restart_tween() -> Tween:
	if tween:
		tween.kill()
	tween = create_tween()
	return tween


func set_fill(value: float) -> void:
	fill = value
	queue_redraw()


func set_lost(value: float) -> void:
	lost = value
	queue_redraw()


func set_gray(value: float) -> void:
	gray = value
	queue_redraw()


func _draw() -> void:
	draw_part(0.0, 1.0, -5.0, FRAME_COLOR, FRAME_COLOR)
	draw_part(0.0, 1.0, 0.0, EMPTY_COLOR, EMPTY_COLOR.darkened(0.3))
	draw_part(0.0, lost, 0.0, lost_color, lost_color)
	var color: Color = health_color.lerp(shield_color, gray)
	draw_part(0.0, fill, 0.0, color.lightened(0.3), color.darkened(0.2))
	for stage: int in range(1, stages):
		var middle: float = float(stage) / stages
		draw_part(middle - 2.5 / size.x, middle + 2.5 / size.x, 0.0, FRAME_COLOR, FRAME_COLOR)


## Draws the bar between two shares of its width, with slanted ends. `inset` below 0 makes it bigger.
func draw_part(from: float, to: float, inset: float, top: Color, bottom: Color) -> void:
	if to <= from:
		return
	var slant: float = size.y * 0.4
	var left: float = from * size.x + inset * 1.5
	var right: float = to * size.x - inset * 1.5
	draw_polygon(
		PackedVector2Array([
			Vector2(left + slant, inset), Vector2(right + slant, inset),
			Vector2(right - slant, size.y - inset), Vector2(left - slant, size.y - inset),
		]),
		PackedColorArray([top, top, bottom, bottom])
	)
