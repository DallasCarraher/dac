class_name ReefFish
extends Node3D
## Jumping and diving change the target's height but never restart the warning.

@export var safe_radius: float = 42.0
@export_range(0.5, 5.0) var warning_seconds: float = 2.1
@export_range(0.3, 1.5) var lunge_seconds: float = 0.75
@export_range(0.3, 1.5) var dive_seconds: float = 0.85
var elapsed := 0.0
var dive := 0.0
var retreat_height := 0.0
var beat := 0.0


func follow(player: Player, delta: float) -> void:
	var outward := Vector2(player.position.x - 191, player.position.z + 3)
	var returning := outward.dot(Vector2(player.velocity.x, player.velocity.z)) < 0.0
	var safe := outward.length() <= safe_radius or returning or player.is_on_floor()
	if safe and not visible:
		return
	beat += delta * (13.0 if elapsed > warning_seconds else 7.0)
	$Model/Tail.rotation.y = 0.49 * sin(beat)
	$Model.rotation.y = 0.09 * sin(beat - 1.4)
	if elapsed < warning_seconds and safe:
		# Stop tracking immediately. Bank away and tip the tail up before sinking.
		if elapsed > 0.0:
			$Growl.stop()
			elapsed = 0.0
			retreat_height = position.y
		dive = minf(1.0, dive + delta / dive_seconds)
		rotation.y += 2.7 * delta / dive_seconds
		rotation.x = smoothstep(0.0, 0.75, dive)
		position += basis.z * 3.8 * delta / dive_seconds
		position.y = retreat_height + 0.65 * sin(PI * dive) - 3.4 * dive * dive
		if dive >= 1.0:
			hide()
		return
	if elapsed == 0.0:
		dive = 0.0
		rotation.x = 0.0
		show()
		$Growl.play()
	elapsed += delta
	var charge := clampf((elapsed - warning_seconds)/lunge_seconds, 0, 1)
	var bite := elapsed - warning_seconds - lunge_seconds
	var breach := smoothstep(0, 0.65, charge) - smoothstep(0.72, 1.0, charge)
	var depth := lerpf(-1.35, 0.1, charge) + 1.25*breach - 3.0*smoothstep(0.1, 0.56, bite)
	rotation.y = player.camera_arm.rotation.y
	position = player.position + basis * Vector3(2.3*sin(elapsed*2)*(1-charge), 0, -1.0 - 10*(1-charge))
	var submerged := smoothstep(0.0, 1.5, player.submerged)
	position.y = player.water_level - player.submerged + lerpf(depth, 0.5 - charge, submerged)
	$Model/Jaw.rotation.x = 0.62*breach - 0.22*smoothstep(-0.08, 0.07, bite)
	if bite >= 0 and player.visible:
		player.hide()
		player.set_physics_process(false)
		player.camera_arm.shake()
	if bite >= 0.56:
		player.respawn()


func retreat(player: Player) -> void:
	hide()
	$Growl.stop()
	elapsed = 0.0
	player.show()
	player.set_physics_process(true)
