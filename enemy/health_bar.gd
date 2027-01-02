class_name HealthBar
extends MeshInstance3D
## A small red bar above an enemy, with a notch for each hit he can take. It stays hidden until the first hit.

## How long lost health stays visible before it drains away, in seconds.
@export var drain_delay: float = 0.15
## How long it takes to drain, in seconds.
@export var drain_time: float = 0.25

var max_health: int
var lost: float = 1.0
var drain: Tween


func setup(health: int) -> void:
	max_health = health
	set_instance_shader_parameter("hits", float(health))
	hide()


func show_health(health: int) -> void:
	show()
	var fill: float = maxf(health, 0) / float(max_health)
	set_instance_shader_parameter("fill", fill)
	if drain:
		drain.kill()
	drain = create_tween()
	drain.tween_method(show_lost, lost, fill, drain_time).set_delay(drain_delay)
	if health <= 0:
		drain.tween_callback(hide)


func show_lost(value: float) -> void:
	lost = value
	set_instance_shader_parameter("lost", value)
