class_name Automaton
extends Chaser
## What all of the sorcerer's machines share: they fire Numa from their cannon arms, shrug off most hits,
## and are damaged for good once their health runs low.

## He is damaged once his health is down to this.
@export var damaged_health: int = 2

@export_group("Shooting")
## Seconds between shots.
@export var fire_interval: float = 1.8
## How long his muzzle glows before each shot, in seconds. This is the player's warning.
@export var windup_time: float = 0.6
@export var projectile: PackedScene

@export_group("")
## How long touching him is safe after a hit, in seconds, so a punch doesn't hurt the player.
@export var contact_grace: float = 0.6

var damaged: bool = false
var reload_left: float = 0.0
var grace_left: float = 0.0
# His cannons, by side: "Left" or "Right". The next shot comes from `cannon`.
var muzzles: Dictionary[String, Node3D] = {}
var cannon: String = "Left"


func _physics_process(delta: float) -> void:
	if grace_left > 0.0:
		grace_left -= delta
		if grace_left <= 0.0 and stagger_left <= 0.0:
			monitoring = true
	super(delta)
	# The end of a stagger turns contact back on, but not right after a hit.
	if grace_left > 0.0:
		monitoring = false
	if state != State.CHASE:
		reload_left = fire_interval
	for side: String in muzzles:
		muzzles[side].scale = Vector3.ONE * (clampf(1.0 - reload_left / windup_time, 0.01, 1.0) if side == cannon else 0.01)


## Counts down to the next shot and fires it. Holds the shot behind cover, but keeps it ready.
func reload(delta: float) -> void:
	if reload_left > windup_time or can_see_player():
		reload_left -= delta
	else:
		reload_left = windup_time
	if reload_left <= 0.0:
		fire()


func fire() -> void:
	reload_left = fire_interval
	launch(muzzles[cannon].global_position)


## A disc that flies straight at the player.
func launch(from: Vector3) -> void:
	var shot: EnergyDisc = projectile.instantiate()
	shot.direction = from.direction_to(player.global_position + Vector3.UP * 0.9)
	add_sibling(shot)
	shot.global_position = from


func can_see_player() -> bool:
	var query := PhysicsRayQueryParameters3D.create(center(), player.global_position + Vector3.UP * 0.9)
	query.exclude = [player.get_rid()]
	query.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func hit(direction: Vector3, damage: int = 1) -> void:
	super(direction, damage)
	if health <= 0:
		for side: String in muzzles:
			muzzles[side].hide()
		$Visual/Leak.emitting = false
		$Visual/Eyes.hide()


## Unlike the chaser he shrugs off most hits. Only the one that damages him interrupts his shot.
func flinch() -> void:
	if state != State.CHASE:
		state = State.CHASE
		reload_left = windup_time
	monitoring = false
	grace_left = contact_grace
	var flash := StandardMaterial3D.new()
	flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash.albedo_color = Color(1.0, 1.0, 1.0, 0.8)
	body.material_overlay = flash
	var tween: Tween = create_tween()
	tween.tween_property(flash, "albedo_color:a", 0.0, 0.18)
	visual.rotation.x = 0.22
	tween.parallel().tween_property(visual, "rotation:x", 0.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if not damaged and health <= damaged_health:
		damaged = true
		reload_left = fire_interval
		$Visual/Leak.emitting = true
		stagger()


func explode() -> void:
	super()
	$Visual/Scrap.restart()
	var light: OmniLight3D = $Visual/BlastLight
	light.light_energy = 6.0
	create_tween().tween_property(light, "light_energy", 0.0, 0.35)
