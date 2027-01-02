extends Node2D
## Six carved stones around the menu. They assemble, then turn one notch per menu choice.

const SLAB := preload("res://menu/slab.webp")
const BADGES := preload("res://menu/badges.webp")
const RADIUS: float = 346.0

## 0 is scattered off screen, 1 is assembled.
var assembled: float = 0.0
var notch: float = 0.0
var badge: int = 0
var badge_scale: float = 1.0
var turning: Tween


func _process(_delta: float) -> void:
	visible = assembled > 0.0
	queue_redraw()


func turn_to(index: int, icon: int) -> void:
	if turning:
		turning.kill()
	badge = icon
	badge_scale = 0.6
	turning = create_tween().set_parallel()
	turning.tween_property(self, "notch", float(index), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	turning.tween_property(self, "badge_scale", 1.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	draw_circle(Vector2.ZERO, RADIUS * 0.72, Color(0.035, 0.09, 0.16, 0.84 * smoothstep(0.6, 1.0, assembled)), true, -1, true)
	for k: int in 6:
		# The stones arrive one after another.
		var t: float = clampf(assembled * 2.0 - k * 0.2, 0.0, 1.0)
		var away: float = pow(1.0 - t, 3.0)
		var angle: float = (k + notch) * TAU / 6
		var middle := Vector2.from_angle(angle + TAU / 12)
		draw_set_transform(middle * away * 1100.0, notch * TAU / 6 + away * 2.5)
		var points := PackedVector2Array()
		var uvs := PackedVector2Array()
		for j: int in 13:
			points.append(Vector2.from_angle((k + j / 12.0) * TAU / 6) * RADIUS * 1.02)
		for j: int in range(12, -1, -1):
			points.append(Vector2.from_angle((k + j / 12.0) * TAU / 6) * RADIUS * 0.58)
		for point: Vector2 in points:
			uvs.append(point / RADIUS * 0.5 + Vector2(0.5, 0.5))
		draw_colored_polygon(points, Color.WHITE, uvs, SLAB)
	var size: Vector2 = Vector2.ONE * 138.0 * badge_scale * smoothstep(0.85, 1.0, assembled)
	draw_set_transform(Vector2(0, -RADIUS * 0.80))
	draw_circle(Vector2.ZERO, size.x * 0.5, Color(0.035, 0.09, 0.16, 0.9), true, -1, true)
	draw_texture_rect_region(BADGES, Rect2(-size / 2, size), Rect2(badge % 3 * 256, badge / 3 * 256, 256, 256))
