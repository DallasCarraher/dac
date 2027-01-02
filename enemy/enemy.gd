class_name Enemy
extends AttackTarget
## Patrols from side to side. Touching it costs one health segment.

@export_range(1, 40) var health: int = 1

## How far it walks to each side of where it is placed, in meters.
@export var patrol_distance: float = 2.5
## Walking speed in meters per second.
@export var patrol_speed: float = 2.0
## How far a hit throws it back, in meters.
@export var knockback_distance: float = 2.5
## How high a hit throws it, in meters.
@export var knockback_height: float = 1.5
## How long it tumbles before it bursts, in seconds.
@export var tumble_time: float = 0.4
## After a sphere hurts it, more spheres glance off for this long, in seconds. Punches, kicks and charged spheres always
## count. 0 turns it off.
@export var sphere_guard: float = 0.8

var patrolled: float = 0.0
var heading: float = 1.0
# The physics tick from which a sphere can hurt it again.
var guarded_until: int = 0
# True while it dodges. Punches miss it, and spheres lose track of it and fly past.
var evading: bool = false

@onready var start: Vector3 = global_position
@onready var visual: Node3D = $Visual
@onready var body: MeshInstance3D = visual.find_child("Body")
@onready var burst: CPUParticles3D = $Visual/Burst
# A boss has none, because his health is shown on the screen instead.
@onready var health_bar: HealthBar = get_node_or_null("HealthBar")
@onready var hit_pitch: float = $HitSound.pitch_scale


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	health_bar.setup(health)


func _physics_process(delta: float) -> void:
	patrolled += heading * walk_speed() * delta
	if absf(patrolled) >= patrol_distance:
		patrolled = clampf(patrolled, -patrol_distance, patrol_distance)
		heading = -heading
	global_position = start + global_basis.x * patrolled
	face(global_basis.x * heading, delta)


func walk_speed() -> float:
	return patrol_speed


# Turns the model smoothly toward a direction in the level. The model's front is -Z.
func face(direction: Vector3, delta: float) -> void:
	var angle: float = atan2(-direction.x, -direction.z) - global_rotation.y
	visual.rotation.y = lerp_angle(visual.rotation.y, angle, 1.0 - exp(-delta * 10.0))


func can_be_hit() -> bool:
	return is_in_group("enemies") and not evading


func center() -> Vector3:
	return visual.global_position


## Where punches and kicks land. They only reach things near the player's own height.
func melee_point() -> Vector3:
	return center()


## Where the player's target marker floats: just above the health bar.
func marker_point() -> Vector3:
	return health_bar.global_position + Vector3.UP * 0.65


func hit(direction: Vector3, damage: int = 1) -> void:
	if not is_in_group("enemies"):
		return
	health -= damage
	health_bar.show_health(health)
	$HitSound.pitch_scale = hit_pitch
	$HitSound.play()
	if health > 0:
		return
	# Stop being an enemy at once, so it can't be hit twice or hurt the player while it tumbles.
	remove_from_group("enemies")
	set_physics_process(false)
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)

	var flash: StandardMaterial3D = StandardMaterial3D.new()
	flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	body.material_override = flash
	var away: Vector3 = Vector3(direction.x, 0.0, direction.z).normalized()
	if away.is_zero_approx():
		away = Vector3.FORWARD
	var spin_axis: Vector3 = Vector3.UP.cross(away).normalized()
	var landing: Vector3 = visual.global_position + away * knockback_distance + Vector3.UP * knockback_height

	var tween: Tween = create_tween()
	tween.tween_property(visual, "global_position", landing, tumble_time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_method(spin.bind(visual.global_basis, spin_axis), 0.0, TAU * 1.5, tumble_time)
	tween.parallel().tween_callback(body.set.bind("material_override", null)).set_delay(0.1)
	tween.tween_property(visual, "scale", Vector3.ONE * 1.4, 0.08)
	tween.tween_callback(explode)
	for part: Node3D in visual.find_children("*", "MeshInstance3D"):
		tween.parallel().tween_property(part, "scale", Vector3.ONE * 0.01, 0.1)
	tween.tween_callback(body.hide)
	await burst.finished
	queue_free()


## A thrown sphere arrives. Returns false if it glanced off.
func hit_by_sphere(direction: Vector3, damage: int) -> bool:
	if damage == 1 and Engine.get_physics_frames() < guarded_until:
		glance()
		return false
	var before: int = health
	sphere_hit(direction, damage)
	if health < before:
		guarded_until = Engine.get_physics_frames() + int(sphere_guard * Engine.physics_ticks_per_second)
	return true


func sphere_hit(direction: Vector3, damage: int) -> void:
	hit(direction, damage)


## A violet flicker and a high clink show that the sphere did nothing.
func glance() -> void:
	$HitSound.pitch_scale = hit_pitch * 1.9
	$HitSound.play()
	var flash := StandardMaterial3D.new()
	flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash.albedo_color = Color(0.6, 0.3, 1.0, 0.55)
	body.material_overlay = flash
	create_tween().tween_property(flash, "albedo_color:a", 0.0, 0.2)


func explode() -> void:
	burst.restart()
	$BurstSound.play()


func spin(angle: float, from: Basis, axis: Vector3) -> void:
	visual.global_basis = Basis(axis, angle) * from


func _on_body_entered(other: Node3D) -> void:
	if other is Player and is_in_group("enemies"):
		other.take_hit()
