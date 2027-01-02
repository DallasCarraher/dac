extends Node3D
## The commander's first scene, followed by the fight against him. Open commander_demo.tscn and press F6.
## Jump skips the scene, and Restart in the pause menu goes straight to the fight.

## Plays the scene before the fight.
@export var with_story: bool = true

# Once the scene has been seen or skipped, a restart leaves it out. Static, so it survives reloading.
static var skipped: bool = false

var camera_move: Tween
# True while jump skips the scene or starts the fight again.
var can_skip: bool = true

@onready var commander: Commander = $Commander
@onready var face: CommanderFace = $Commander/Face
@onready var player: Player = $Player
@onready var camera: Camera3D = $Camera
@onready var caption: Label = $Cinema/Caption
@onready var well: MeshInstance3D = $Well


func _ready() -> void:
	for trooper: Node in [$TrooperLeft, $TrooperRight]:
		var clips: AnimationPlayer = trooper.find_child("AnimationPlayer")
		clips.get_animation(&"Stand").loop_mode = Animation.LOOP_LINEAR
		clips.play(&"Stand")
	if with_story and not skipped:
		await tell_story()
	else:
		commander.rotation.y = PI
		drain_well(0.0)
	start_fight()


func _unhandled_input(event: InputEvent) -> void:
	if $Cinema.visible and can_skip and event.is_action_pressed("jump"):
		skipped = true
		get_tree().reload_current_scene()


func tell_story() -> void:
	$HUD.hide()
	$Cinema.show()
	camera.make_current()
	# He is on one knee with his back to us, drinking the light out of the ground.
	commander.animations.play(&"Rise", 0.0)
	commander.animations.advance(0.0)
	commander.animations.pause()
	commander.look_weight = 0.0
	# Dac stands still and ignores the controls, but his animations keep playing. Let him touch the floor first.
	player.set_process_unhandled_input(false)
	while not player.is_on_floor():
		await get_tree().physics_frame
	player.set_physics_process(false)

	shot(Vector3(3.2, 1.2, 13.5), Vector3(0.0, 1.9, 0.0), 42.0, 2.6)
	await wait(1.4)
	drain_well(2.6)
	await wait(1.2)
	shot(Vector3(-3.4, 1.4, -5.5), Vector3(0.0, 2.0, 0.0), 42.0, 0.8)
	await wait(1.4)
	commander.animations.play()
	commander.animations.queue(&"Idle")
	await wait(1.0)
	shot(Vector3(-2.1, 3.1, -7.0), Vector3(0.0, 3.2, 0.0), 40.0, 0.7)
	face.expression = &"Stern"
	await say("Hm. I don't remember asking for visitors.")

	# He turns round, and has to look down.
	shot(Vector3(1.6, 0.55, 12.0), Vector3(0.0, 2.7, 0.0), 40.0, 0.6)
	commander.look_weight = 1.0
	await commander.turn_to(player.global_position, 1.1)
	await wait(0.5)
	close_up()
	face.expression = &"Surprised"
	await wait(0.9)
	shot(Vector3(1.0, 2.1, 6.5), Vector3(0.0, 1.25, 9.0), 36.0, 0.3)
	await wait(1.3)
	shot(Vector3(2.7, 2.6, 7.0), Vector3(-0.1, 2.9, 0.0), 40.0, 0.7)
	face.expression = &"Curious"
	commander.gesture(&"Address")
	await say("Over the reef. Past all my machines. And you're... small.")

	# The stone arm, and what it is for.
	shot(Vector3(-2.1, 2.9, 6.6), Vector3(0.1, 3.1, 0.0), 40.0, 0.9)
	face.expression = &"Calm"
	commander.gesture(&"Lecture")
	await say("Do you know what this is? One spark of it lights a whole street, all winter.")
	shot(Vector3(2.3, 2.7, 7.2), Vector3(0.0, 3.0, 0.0), 40.0, 0.6)
	face.expression = &"Smirk"
	commander.gesture(&"Shrug")
	await say("And you spend it on... crabs.")

	# The only moment he is honest.
	close_up()
	face.expression = &"Weary"
	await say("Where I come from, the lamps are going out. One by one.")
	await wait(0.5)
	face.expression = &"Stern"
	await say("Go home, little one. I won't ask twice.")

	# Dac never speaks. He answers by walking toward him.
	shot(Vector3(1.7, 1.0, 4.2), Vector3(0.0, 1.1, 8.0), 36.0, 0.2)
	await wait(0.7)
	player.velocity = Vector3.FORWARD * 1.6
	var step: Tween = create_tween()
	step.tween_property(player, "position:z", player.position.z - 1.6, 1.0)
	await step.finished
	player.velocity = Vector3.ZERO
	await wait(0.5)
	close_up()
	face.expression = &"Surprised"
	await wait(1.0)
	shot(Vector3(-2.6, 0.5, 7.4), Vector3(0.0, 3.0, 0.0), 46.0, 1.0)
	face.expression = &"Furious"
	commander.gesture(&"Rage")
	await wait(0.6)
	await say("Then stand in the dark with everyone else!")
	await wait(0.8)

	$Cinema.hide()
	$HUD.show()
	player.set_physics_process(true)
	player.set_process_unhandled_input(true)
	player.camera_arm.snap_to_player()
	player.camera_arm.camera.make_current()


func start_fight() -> void:
	skipped = true
	player.respawn_position = player.global_position
	$Commander/Fight.beaten.connect(tell_ending, CONNECT_ONE_SHOT)
	$Commander/Fight.begin($HUD/BossBar)


## He isn't killed. He kneels, has to admit something, and is gone.
func tell_ending() -> void:
	can_skip = false
	# The last hit could land in mid-air, so let Dac come down first.
	player.set_process_unhandled_input(false)
	commander.animations.play_backwards(&"Rise", commander.blend_time)
	await wait(0.6)
	while not player.is_on_floor():
		await get_tree().physics_frame
	player.cancel_attacks()
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	await wait(1.0)
	$HUD.hide()
	$Cinema.show()
	camera.make_current()
	# The cut hides that both take their places, wherever the fight ended.
	commander.global_transform = $Commander/Fight.home
	var front: Vector3 = -commander.global_basis.z
	var side: Vector3 = front.cross(Vector3.UP)
	var feet: Vector3 = commander.global_position
	player.global_position = feet + front * 4.0 - side * 1.0
	player.facing = -front
	shot(feet + front * 7.0 + side * 5.2 + Vector3.UP * 1.9, feet + front * 1.6 + Vector3.UP * 1.9, 42.0, 0.7)
	face.expression = &"Weary"
	await wait(1.2)
	await say("Not so small... after all.")
	face.expression = &"Smirk"
	await wait(0.9)
	commander.arm.strands *= 8
	commander.arm.spread *= 2.5
	await wait(0.5)
	$Commander/Fight.burst.amount = 120
	$Commander/Fight.burst.restart()
	$Commander/Model.hide()
	commander.arm.hide()
	$Commander/Solid/Collision.disabled = true
	await wait(1.1)
	shot(player.global_position - front * 2.6 + side * 0.8 + Vector3.UP * 1.3, player.global_position + Vector3.UP * 1.25, 40.0, 0.3)
	await wait(0.6)
	caption.text = "He got away. Press jump to fight again."
	can_skip = true


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


## Mouths one line while its subtitle shows, and waits until he is done.
func say(text: String) -> void:
	caption.text = text
	face.say(text)
	await face.finished_talking
	await wait(0.7)
	caption.text = ""


## Cuts to a new camera position and then creeps closer by `push` meters.
func shot(from: Vector3, look: Vector3, fov: float, push: float) -> void:
	if camera_move:
		camera_move.kill()
	camera.fov = fov
	camera.look_at_from_position(from, look)
	camera_move = create_tween()
	camera_move.tween_property(camera, "position", from.move_toward(look, push), 5.0)


## His face, from Dac's side.
func close_up() -> void:
	shot(Vector3(0.75, 3.55, 4.5), Vector3(0.0, 3.9, 0.0), 30.0, 0.35)


func drain_well(seconds: float) -> void:
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property(well.material_override, "emission_energy_multiplier", 0.0, seconds)
	tween.tween_property(well.get_node("Light"), "light_energy", 0.0, seconds)
