extends Node3D
## Small articulated figures. The porch or pier is the local coordinate frame.
enum Job { FISH, DELIVER, MEND, WATCH }

var job: Job
var body := Node3D.new()
var eyes: MeshInstance3D
var arms: Array[Node3D] = []
var feet: Array[Node3D] = []
var basket: Node3D
var clock: float
var greeting := 0.0
var player: Node3D


func _process(delta: float) -> void:
	clock += delta
	var distance := player.global_position.distance_squared_to(global_position)
	visible = distance < 65.0*65.0
	if basket:
		basket.get_parent().visible = visible
	if not visible:
		return
	eyes.scale.y = lerpf(0.14, 1.0, smoothstep(0.045, 0.11, absf(fmod(clock, 3.8) - 1.9)))
	var beat := sin(clock*2.4)
	body.position.y = 0.68 + beat*0.024
	match job:
		Job.FISH:
			# A little tug on the line, then settle the float back into the water.
			var tug := pow(maxf(0, sin(clock*1.25)), 8)
			body.rotation.x = -0.06*tug
			for arm: Node3D in arms:
				arm.rotation.x = -0.13*tug + beat*0.017
		Job.DELIVER:
			var phase := clock*0.86
			var pace := cos(phase)
			position.x = clampf(2.05*sin(phase), -1.65, 1.65)
			rotation.y = 1.54*clampf(pace*5, -1, 1)
			# Load at the right end of the walk. The Current lifts the basket
			# while the courier is away, then lowers it for the return trip.
			var carried := body.position + basis.z*0.54 + Vector3.DOWN*0.07
			var cycle := -sin((phase-PI/2)*0.5)
			var docked := smoothstep(-0.32, -0.12, cycle)
			var height := 0.72 + 1.22*smoothstep(0.0, 0.84, cycle)
			basket.position = (position + carried - basket.get_parent().position).lerp(Vector3.UP*height, docked)
			var stride := sin(clock*9.0)*absf(pace)
			body.position.y += absf(stride)*0.08
			for j: int in 2:
				var step := stride if j else -stride
				feet[j].position.z = step*0.24
				feet[j].position.y = maxf(0, step)*0.13
		Job.MEND:
			var lift := maxf(0, sin(clock*4.3))*smoothstep(-0.85, 0.0, sin(clock*1.2))
			arms[1].rotation.x = -0.52 - lift*0.96
			arms[0].rotation.x = -0.5
			body.rotation.x = 0.21 - lift*0.18
		Job.WATCH:
			# Lower the spyglass and wave when Dac comes up the path.
			greeting = move_toward(greeting, 1.0 if distance < 12.0*12.0 else 0.0, delta*3.0)
			body.rotation.y = sin(clock*0.75)*0.56*(1.0-greeting)
			arms[0].rotation.x = greeting*1.25
			arms[1].rotation.z = greeting*(2.48 + sin(clock*8.0)*0.45)
