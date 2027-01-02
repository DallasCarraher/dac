class_name CommanderFight
extends Enemy
## The boss fight: the part of the commander that Dac can lock on to and hit, and the order of his attacks.
## Nothing hurts him until Dac takes raw Numa from a spring, which wears his shield thin for as long as it lasts. Even then he
## dodges what he sees coming, and the shield holds until he catches his breath after one of his own attacks. That is the
## moment to hit him, and the violet glow around him goes out to show it.

signal beaten

## Shown above his health bar.
@export var boss_name: String = "The Commander"
## Seconds he runs around the player between two attacks, for each stage of the fight.
@export var run_times: Array[float] = [1.1, 0.8, 0.55]
## Seconds he catches his breath after an attack, for each stage. This is when he can be hit.
@export var recover_times: Array[float] = [1.35, 1.2, 1.1]
## How much faster than recorded his attacks play, for each stage.
@export var attack_speeds: Array[float] = [1.45, 1.65, 1.85]
## How far from the player he likes to stay, in meters.
@export var fight_distance: float = 5.5
## When the player is closer than this, in meters, he slams the floor instead of throwing discs.
@export var slam_distance: float = 4.0
## Discs per blast and globs per bombardment in the last stage.
@export var last_blast_discs: int = 5
@export var last_globs: int = 9

## How strongly the shield glows while Dac is powered and he is not open, from 0 to 1. At 1 it looks the same as unbroken.
@export_range(0.0, 1.0, 0.05) var thin_shield: float = 0.45

@export_group("Dodging")
## Seconds before he can dodge again, for each stage.
@export var dodge_rests: Array[float] = [1.3, 1.0, 0.7]
## He dodges a punch or spin that starts closer than this, in meters.
@export var dodge_melee: float = 4.0
## He dodges a sphere once it is this close, in meters.
@export var dodge_sphere: float = 5.5

@export_group("Springs")
## Seconds before a spring of raw Numa opens, at the start of a stage and whenever Dac's power has run out.
@export var spring_delay: float = 7.0
## Springs closer to Dac than this stay shut, in meters, so he has to cross the arena.
@export var spring_distance: float = 7.0

var bar: BossBar
var stage: int = 0
var shielded: bool = true
# Counts up whenever the fight is interrupted, so an older round of attacks knows that it has to stop.
var current_round: int = 0
var attacks_done: int = 0
var dodge_wait: float = 0.0
var spring_wait: float = 0.0
# False while he reels between two stages.
var fighting: bool = false
var skin: ShaderMaterial = ShaderMaterial.new()
var flash_tween: Tween
# How strongly the shield glows right now. Above 1 is a flash.
var shield_glow: float = 0.0
# Where the fight began. He goes back there when the player dies.
var home: Transform3D

@onready var commander: Commander = get_parent()
@onready var max_health: int = health


func _ready() -> void:
	set_physics_process(false)
	skin.shader = preload("res://sorcerer/numa_shield.gdshader")
	for part: MeshInstance3D in commander.get_node("Model").find_children("*", "MeshInstance3D"):
		part.material_overlay = skin


func begin(boss_bar: BossBar) -> void:
	bar = boss_bar
	home = commander.global_transform
	commander.middle = home.origin
	add_to_group("enemies")
	commander.player.respawned.connect(_on_player_respawned)
	commander.player.surge.started.connect(set_shield.bind(false))
	commander.player.surge.ended.connect(_on_surge_ended)
	bar.open(boss_name, max_health, run_times.size())
	set_shield(true)
	set_physics_process(true)
	start_stage()


func start_stage() -> void:
	commander.attack_speed = attack_speeds[stage]
	commander.recover_time = recover_times[stage]
	if stage == run_times.size() - 1:
		commander.blast_discs = last_blast_discs
		commander.globs = last_globs
	spring_wait = spring_delay
	fighting = true
	fight()


## Takes turns running and attacking. `counter` skips the first run, to strike back right away.
func fight(counter: bool = false) -> void:
	current_round += 1
	var this_round: int = current_round
	commander.face.expression = &"Stern"
	while true:
		if not counter:
			await commander.circle(fight_distance, run_times[stage] * randf_range(0.7, 1.3))
			if this_round != current_round:
				return
		counter = false
		var choices: Array[Callable] = attacks()
		var attack: Callable = choices[attacks_done % choices.size()]
		attacks_done += 1
		if attack == commander.blast and distance_to_player() < slam_distance:
			attack = commander.slam
		await attack.call()
		if this_round != current_round:
			return


func attacks() -> Array[Callable]:
	match stage:
		0:
			return [commander.blast, commander.rush, commander.slash, commander.slam]
		1:
			return [commander.rush, commander.bombard, commander.blast, commander.rush, commander.slash, commander.slam]
	return [commander.rush, commander.rush, commander.blast, commander.bombard, commander.slash, commander.rush, commander.slam]


## Whether a hit counts right now.
func is_open() -> bool:
	return not shielded and commander.recovering


func shield_level() -> float:
	if shielded:
		return 1.0
	return 0.0 if is_open() or not fighting else thin_shield


func distance_to_player() -> float:
	return (commander.player.global_position - global_position).slide(Vector3.UP).length()


# He doesn't patrol like other enemies.
func _physics_process(delta: float) -> void:
	evading = commander.dashing or not fighting
	shield_glow = move_toward(shield_glow, shield_level(), delta * 10.0)
	skin.set_shader_parameter(&"shield", shield_glow)
	if not fighting:
		return
	dodge_wait -= delta
	if dodge_wait <= 0.0 and not commander.attacking and not commander.dashing and sees_attack():
		sidestep(true)
	if spring_wait > 0.0:
		spring_wait -= delta
		if spring_wait <= 0.0:
			open_spring()


## Whether one of Dac's punches, spins or spheres is about to reach him.
func sees_attack() -> bool:
	var player: Player = commander.player
	if player.attack in Player.MELEE and player.phase < 0.5 and distance_to_player() < dodge_melee:
		return true
	for shot: Node in player.get_children():
		if shot is EnergyBall and shot.state == EnergyBall.State.FLYING and shot.target == self:
			if shot.global_position.distance_to(center()) < dodge_sphere:
				return true
	return false


## Leaps out of the way, toward the side with more room. `counter` makes him come right back with his next attack.
func sidestep(counter: bool = false) -> void:
	current_round += 1
	var this_round: int = current_round
	dodge_wait = dodge_rests[stage] + commander.dodge_time
	var away: Vector3 = (global_position - commander.player.global_position).slide(Vector3.UP).normalized()
	var way: Vector3 = away.cross(Vector3.UP)
	if way.dot(commander.middle - global_position) < 0.0:
		way = -way
	await commander.dodge((way + away * 0.25).normalized())
	if this_round == current_round:
		fight(counter)


## Lets raw Numa break out of the ground, somewhere Dac has to run to.
func open_spring() -> void:
	var choices: Array[Node] = []
	for spring: Node3D in get_tree().get_nodes_in_group("numa_springs"):
		if spring.flowing:
			return
		if spring.global_position.distance_to(commander.player.global_position) > spring_distance:
			choices.append(spring)
	if choices:
		choices.pick_random().erupt()


func close_springs() -> void:
	spring_wait = 0.0
	for spring: NumaSpring in get_tree().get_nodes_in_group("numa_springs"):
		if spring.flowing:
			spring.dry_up()


func _on_surge_ended() -> void:
	set_shield(true)
	if fighting:
		spring_wait = spring_delay


## His health at the end of this stage.
func stage_end() -> int:
	return max_health * (run_times.size() - 1 - stage) / run_times.size()


func hit(_direction: Vector3, damage: int = 1) -> void:
	if not fighting:
		return
	if not is_open():
		glance()
		return
	# One hit never reaches into the next stage.
	health = maxi(health - damage, stage_end())
	bar.show_health(health)
	$HitSound.pitch_scale = hit_pitch
	$HitSound.play()
	burst.restart()
	flash_white()
	if health == stage_end():
		end_stage()
	else:
		flinch()


func hit_by_sphere(direction: Vector3, damage: int) -> bool:
	if not is_open():
		glance()
		return false
	return super(direction, damage)


## Every hit throws him off for a moment, then he leaps clear, so each one has to be earned.
func flinch() -> void:
	current_round += 1
	var this_round: int = current_round
	commander.break_off()
	commander.set_dashing(true)
	commander.face.expression = &"Hurt"
	commander.animations.play(&"Hit", 0.05, 1.8)
	await commander.wait(0.35)
	if this_round == current_round:
		sidestep()


func glance() -> void:
	$HitSound.pitch_scale = hit_pitch * 1.9
	$HitSound.play()
	shield_glow = 4.0


func set_shield(raised: bool) -> void:
	shielded = raised
	shield_glow = 4.0
	bar.show_shield(raised)


func flash_white() -> void:
	if flash_tween:
		flash_tween.kill()
	flash_tween = create_tween()
	flash_tween.tween_method(func(value: float) -> void: skin.set_shader_parameter(&"flash", value), 0.8, 0.0, 0.3)


## He reels, tears the Numa out of Dac and comes back angrier. Or he is beaten.
func end_stage() -> void:
	current_round += 1
	var this_round: int = current_round
	fighting = false
	commander.break_off()
	commander.face.expression = &"Hurt"
	if stage == run_times.size() - 1:
		remove_from_group("enemies")
		set_physics_process(false)
		commander.player.surge.stop()
		skin.set_shader_parameter(&"shield", 0.0)
		bar.close()
		beaten.emit()
		return
	stage += 1
	attacks_done = 0
	commander.animations.play(&"Hit", 0.05)
	await commander.wait(1.1)
	if this_round != current_round:
		return
	commander.turn_to(commander.player.global_position)
	commander.face.expression = &"Furious"
	commander.animations.play(&"Rage", 0.2, 1.4)
	commander.player.surge.stop()
	commander.player.camera_arm.shake()
	await commander.wait(1.6)
	if this_round != current_round:
		return
	start_stage()


## Losing all hearts restarts only the current stage.
func _on_player_respawned() -> void:
	if not is_in_group("enemies"):
		return
	health = max_health * (run_times.size() - stage) / run_times.size()
	bar.show_health(health)
	commander.break_off()
	commander.global_transform = home
	attacks_done = 0
	close_springs()
	set_shield(true)
	start_stage()


## He is too wide for Dac to reach his middle, so hits land on the front of his coat.
func melee_point() -> Vector3:
	var toward: Vector3 = (commander.player.global_position - global_position).slide(Vector3.UP)
	return global_position + toward.limit_length(0.9) + Vector3.UP * 1.3


func marker_point() -> Vector3:
	return global_position + Vector3.UP * 5.1
