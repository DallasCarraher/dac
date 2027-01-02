extends Node3D
## Batch a few bends at a time so distant foliage costs no draw calls.

const GREENS := [Color("087459"), Color("31a54d"), Color("8ac735"), Color("1c9263")]
var rng := RandomNumberGenerator.new()
var surface := SurfaceTool.new()
var paint := ShaderMaterial.new()


func _ready() -> void:
	rng.seed = 816
	paint.shader = preload("res://levels/grove.gdshader")
	paint.set_shader_parameter("canopy", preload("res://levels/canopy.png"))
	paint.set_shader_parameter("stone", preload("res://levels/sandstone.png"))
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)


func reef() -> void:
	# Two arms leave a channel between the moorings and open ocean.
	for j: int in range(-4, 24):
		if j in [8, 9, 10]:
			continue
		var out := Vector3.RIGHT.rotated(Vector3.UP, j*0.033)
		var at := out*(231.0 - 1.7*maxi(0, j-11) + 2.5*sin(j*0.68))
		var crest := at + Vector3.UP*(1.0 + 6.0*pow(cos(j*0.39), 4))
		sea_stack(at, crest, 8.5)
		if j%2 == 0:
			palm(crest, -out, 6.0 + 2.0*cos(j))
		if j%6 == 0:
			finish()
	finish()


func sea_stack(foot: Vector3, top: Vector3, radius: float) -> void:
	# Keep the same ribs up the face, narrowing at the tide line and flaring
	# into broken shelves above it. Don't reseed the rest of the island.
	var state := rng.state
	var previous := PackedVector3Array()
	var seed_angle := foot.z*0.81
	var layers := [Color("443745"), Color("754a41"), Color("af6c50"), Color("835044"), Color("b37e58"), GREENS[1]]
	var widths: Array[float] = [1.12, 0.88, 1.0, 0.84, 0.75, 0.63, 0.56]
	var heights := [-3.0, -0.37, 0.25, top.y*0.39, top.y*0.46, top.y, top.y+0.44]
	for k: int in heights.size():
		var ring := PackedVector3Array()
		for j: int in 16:
			var angle := TAU*j/16
			var out := Vector3.RIGHT.rotated(Vector3.UP, angle)
			var rib := 1.0 + 0.12*sin(angle*3+seed_angle) + 0.08*cos(angle*7-seed_angle)
			var point := foot + out*radius*widths[k]*(rib + 0.06*sin(j+k*1.6))
			point.y = heights[k] + minf(0.64, top.y*0.12)*sin(2*angle+seed_angle+k*0.27)
			ring.append(point)
		if k > 0:
			for j: int in 16:
				var next := (j+1)%16
				var tint: Color = layers[k-1].darkened(0.12 + 0.11*cos(j*2.2+seed_angle))
				triangle(previous[j], ring[j], previous[next], tint)
				triangle(previous[next], ring[j], ring[next], tint.lightened(0.035))
				if k == 6:
					triangle(ring[j], top + Vector3.UP*0.5, ring[next], GREENS[2])
				elif k == 4 and j%3 == 0:
					rosette(ring[j]-Vector3.UP*0.18, 0.7+0.36*cos(j), false)
				elif k == 1 and j%2 == 0:
					rock(ring[j]-Vector3.UP*1.8, ring[j]+Vector3.UP*rng.randf_range(0.25,1.6), Vector3.ONE*radius*0.34, Color("634646"))
		previous = ring
	rng.state = state


func cove(corner: Vector3) -> void:
	# Fold the cliff around the back of spawn, leaving the middle open to the boats.
	for j: int in range(-4, 2):
		var foot := corner + Vector3(2.4*j - 3.3, 0, 2.7 - 0.38*j*j)
		var top := foot + Vector3.UP*(6.4 - j + 1.6*cos(j*2.2))
		sea_stack(foot, top, 3.8)
		var core := CylinderShape3D.new()
		core.radius = 3.8
		core.height = top.y + 3.0
		get_parent().solid(get_parent(), core, foot + Vector3.UP*(core.height/2 - 3.0))
		palm(top, Vector3.RIGHT, 5.0 + cos(j))
		rosette(foot + Vector3.FORWARD*3.6, 1.4, true)
	# Low, broken basalt clusters run out into the surf on either side of the sand.
	for center: Vector3 in [Vector3(181,-0.65,11), Vector3(192,-0.65,11.3), Vector3(193,-0.65,0.8), Vector3(193,-0.65,-10)]:
		var size := 0.55 if center.z < 2 else 1.0
		for j: int in 19:
			var dir := Vector3.RIGHT.rotated(Vector3.UP, j*2.4)
			var base := center + dir*sqrt(j)*rng.randf_range(0.35, 0.84)
			var r := rng.randf_range(0.75, 1.4)*(1.0 - j/20.0)*size
			var crown := base + Vector3.UP*r*rng.randf_range(0.45, 1.3)
			rock(base - Vector3.UP*r, crown, Vector3(1.2, 1, 0.93)*r, Color("554650"))
			rock(crown - Vector3.UP*r*0.23, crown + dir*r*0.14 + Vector3.UP*r*0.27, Vector3.ONE*r*0.8, Color("695655"))
	for j: int in 9:
		rosette(Vector3(190 + sin(j*2.4), -0.28, 6.5 + 0.43*j), 0.65 + 0.3*cos(j), j%3 == 1)
	palm(Vector3(190, -0.38, 8), Vector3.LEFT, 7.2)
	finish()
	# Windward Village's outer bank drops fifty metres into the bay. Keep the
	# terraces below its playable rim, and stagger the shelves across the face.
	for i: int in range(142, 164):
		var rim: Vector3 = get_parent().profile(i)[6]
		var out := rim.slide(Vector3.UP).normalized()
		var base := rim.slide(Vector3.UP) + out*9.0 - Vector3.UP*4
		for tier: int in 3:
			var top := rim - Vector3.UP*(4.5 + (2-tier)*15.0 + 3.2*sin(i*1.4 + tier))
			top += out*(10.0 - tier*4.2 + 2.0*cos(i))
			rock(base, top, Vector3.ONE*9, Color("905e52").darkened(0.12*tier))
			rock(top - Vector3.UP*1.5, top + Vector3.UP, Vector3.ONE*7.2, GREENS[(i+tier)%4])
			if tier < 2 and (i+tier)%2 == 0:
				palm(top + out*3, out, 6.5)
			base = top - Vector3.UP*4
		if i%6 == 1:
			finish(175.0)
	finish(175.0)


func basin(path: PackedVector3Array) -> void:
	# The trail curls around a drowned valley. Build the opposite wall and its canopy.
	for i: int in range(46, 88):
		var out := path[i].slide(Vector3.UP).normalized()
		var spread := 19.0 + 29.0*sin(PI*(i-46)/42.0)
		var foot := path[i].slide(Vector3.UP) + out*spread
		var crown := foot + Vector3.UP*(22.0 + 7.0*sin(i*0.57) + 3.5*cos(i*1.9))
		var shelf := foot.lerp(crown, 0.48) - out*3.5
		rock(foot - Vector3.UP*5, shelf, Vector3.ONE*10, Color("635363"))
		rock(shelf - Vector3.UP*3, crown, Vector3.ONE*8, Color("8a5b49"))
		for at: Vector3 in [shelf, crown]:
			rock(at - Vector3.UP, at + Vector3.UP, Vector3.ONE*6, GREENS[i%4])
			banyan(at, -out, out.cross(Vector3.UP), true)
			palm(at - out*3, -out, 8.5)
		if i in [62, 63, 69]:
			var lip := foot - out*11.0 - Vector3.UP*0.55
			var half := out.cross(Vector3.UP)*3.8
			rock(shelf - Vector3.UP*4, crown - out*7, Vector3.ONE*7, Color("615560"))
			get_parent().waterfall(lip-half, lip+half, -out, crown.y)
		if i%6 == 0:
			finish()
	finish()


func plant(i: int, center: Vector3, edge: PackedVector3Array, previous: PackedVector3Array, low: Vector3, clear: bool) -> void:
	var crest := edge[1]
	var foot := edge[3]
	var rim := edge[6]
	var right := (rim - center).normalized()
	var along := right.cross(Vector3.UP)
	var stone := Color("a87759") if i < 150 else Color("667188")
	var width := center.distance_to(rim)
	var jungle := i/25 in [2, 4, 7, 8, 10] or (i >= 70 and i < 90)
	if jungle or i % 3 == 0:
		banyan(foot + right*0.68, right, along, jungle)
	if jungle and clear and i % 3 == 1 and width > 4.2 and not (i >= 55 and i <= 70):
		banyan(rim - right*0.48, -right, along, true)
	# Offset overlapping rock faces and their grassy caps along the cliff line.
	for j: int in 3:
		var base := foot + along * (j-1) * 2.05 - right * rng.randf_range(0.45, 1.2)
		var height := (crest.y - foot.y) * rng.randf_range(0.28, 1.12)
		var size := Vector3(minf(width-1.8, rng.randf_range(1.5, 2.7)), height, 2.5)
		var top := base + Vector3.UP * height - right * 0.65
		var shelf := base.lerp(top, 0.47) + right*0.4
		rock(base - Vector3.UP * 1.5, shelf, size, stone.darkened(rng.randf_range(0, 0.29)))
		rock(shelf - Vector3.UP*0.64, top, size*0.84, stone.darkened(rng.randf_range(0, 0.23)))
		rosette(shelf+right*size.x*0.52-Vector3.UP*0.21, 0.75, j == 1)
		rock(top - Vector3.UP*0.48, top + Vector3.UP*0.58, size*0.88, GREENS[(i+j)%4])
	if i % 3 != 1:
		palm(crest - right * 0.8 - Vector3.UP, -right, rng.randf_range(4.0, 8.0))
	if clear and width > 4.2 and (i % 4 == 1 or i == 0):
		palm(foot + right * 1.45 - Vector3.UP*0.28, right, rng.randf_range(4.4, 7.0))
	if clear and i > 18 and i % 7 == 0 and not (i >= 55 and i <= 70):
		palm(rim - right * 0.65 - Vector3.UP*0.22, right, rng.randf_range(4.5, 7.6))
	for side: int in [-1, 1]:
		if side > 0 and (not clear or i <= 3):
			continue
		# Scatter on this stretch's slope, below any step at the far end.
		var outer := 3 if side < 0 else 6
		var inner := 4 if side < 0 else 5
		for j: int in (13 if jungle else 8):
			var t := rng.randf_range(0.1, 0.93)
			var border := previous[outer].lerp(edge[outer]+low, t)
			var at := border.lerp(previous[inner].lerp(edge[inner]+low, t), rng.randf_range(0.07,0.62))
			# Leave the walk around each landmark clear of undergrowth.
			if border.distance_to(previous[inner].lerp(edge[inner]+low, t)) > 8.0:
				at = border.lerp(at, 0.12)
			var scale_factor := rng.randf_range(0.52, 1.35) * (1.15 if jungle else 0.9) * (1.0 if side < 0 else 0.7)
			if j == 0:
				rock(at-Vector3.UP*0.56, at+Vector3.UP*scale_factor, Vector3.ONE*scale_factor, stone.darkened(0.26))
			else:
				rosette(at - Vector3.UP*0.13, scale_factor, j % 3 == 2)
		for j: int in 12:
			var t := rng.randf_range(0.05, 0.95)
			var at := previous[outer].lerp(edge[outer]+low,t).lerp(previous[inner].lerp(edge[inner]+low,t), rng.randf_range(0.1, 1.1))
			var r := rng.randf_range(0.05, 0.23)
			rock(at - Vector3.UP*0.2, at + Vector3.UP*r*0.34, Vector3(r, r, r*0.7), stone.lightened(rng.randf_range(0.0, 0.48)), 4)
	if i % 6 == 5 and i < 299:
		finish()


func overgrow(frame: Transform3D, span: float, rise: float, stones: Array) -> void:
	for side: int in [-1, 1]:
		var count: int = stones[0 if side < 0 else 1]
		var foot := frame * Vector3(side*span, 0, 0)
		for j: int in 6:
			var root := foot + frame.basis * Vector3(side*rng.randf_range(0.1, 1.5), 0, rng.randf_range(0.86, 1.65))
			rock(root - Vector3.UP*0.52, root + Vector3.UP*0.23, Vector3.ONE*0.46, GREENS[j%4])
			rosette(root, rng.randf_range(0.35, 0.86), j == 1)
		if not count:
			continue
		# The crowns collect soil. Only drape the outer joints so the trail stays clear.
		for j: int in range(0, count, 2):
			var angle := (j + 0.72)*PI/15
			var joint := frame * Vector3(side*cos(angle)*span*1.14, rise + sin(angle)*span*1.14, 0.65)
			var along := frame.basis.x
			rock(joint - Vector3.UP*0.3, joint + Vector3.UP*0.13, Vector3(0.66, 0.34, 0.53), GREENS[j%3])
			rosette(joint, rng.randf_range(0.32, 0.65), j == 2)
			vines(joint + frame.basis.z*0.37, along, 5, 13)
	finish(105.0)


func vines(anchor: Vector3, along: Vector3, shortest: int, longest: int) -> void:
	for strand: int in 3:
		var p := anchor + along*(strand-1)*0.28
		var links := rng.randi_range(shortest, longest)
		for k: int in links:
			var tip := p - Vector3.UP*0.23 + along*0.08*cos(k*0.91 + strand)
			var sway := Vector3(k,k,k+1)*0.029
			var edge := along * 0.026
			triangle(p-edge, p+edge, tip, Color("395222"), sway)
			var leaf := p + along*(0.29 if k%2 else -0.29) - Vector3.UP*0.32
			triangle(p, leaf, tip, GREENS[(k+strand)%4], sway)
			p = tip


func finish(view_distance: float = 96.0) -> void:
	var batch := MeshInstance3D.new()
	surface.set_material(paint)
	surface.generate_normals()
	batch.mesh = surface.commit()
	batch.visibility_range_end = view_distance
	add_child(batch)
	surface.clear()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)


func triangle(a: Vector3, b: Vector3, c: Vector3, color: Color, wind := Vector3.ZERO) -> void:
	surface.set_color(color)
	surface.set_uv(Vector2(wind.x, 0))
	surface.add_vertex(a)
	surface.set_uv(Vector2(wind.y, 0))
	surface.add_vertex(b)
	surface.set_uv(Vector2(wind.z, 0))
	surface.add_vertex(c)


func rock(low: Vector3, high: Vector3, size: Vector3, color: Color, sides: int = 7) -> void:
	var first := Vector3.RIGHT.rotated(Vector3.UP, rng.randf()*TAU)
	var prev := first * size
	for j: int in range(1, sides+1):
		var next := first * size if j == sides else first.rotated(Vector3.UP, TAU*j/sides) * size * rng.randf_range(0.8, 1.2)
		var a := high + prev*0.68
		var b := high + next*0.68
		var shade := color.darkened(rng.randf_range(0.0, 0.18))
		triangle(low+prev, a, low+next, shade)
		triangle(low+next, a, b, shade.lightened(0.04))
		triangle(a, high, b, color.lightened(0.07))
		prev = next


func banyan(base: Vector3, inward: Vector3, along: Vector3, jungle: bool) -> void:
	var trunk := Color("734433")
	var height := rng.randf_range(6.4, 10.7)
	var elbow := base + Vector3.UP*height*0.56 - inward*0.5
	var crown := base + Vector3.UP*height + inward*(1.8 if jungle else -0.6)
	rock(base - Vector3.UP*0.6, elbow, Vector3.ONE*0.91, trunk)
	rock(elbow - Vector3.UP*0.45, crown, Vector3.ONE*0.66, trunk)
	for j: int in 5:
		var spread := inward.rotated(Vector3.UP, (j-2)*0.72)
		var root := base + spread*1.6 - Vector3.UP*0.75
		rock(root, base+Vector3.UP*rng.randf_range(1.2,2.2), Vector3.ONE*0.41, trunk, 5)
		var tip := crown + spread*rng.randf_range(1.6,3.3) + Vector3.UP*rng.randf_range(-0.6,1.6)
		rock(elbow, tip, Vector3.ONE*0.33, trunk, 5)
		var radius := rng.randf_range(1.9,3.2)
		var shade: Color = GREENS[(j+3)%4]
		rock(tip-Vector3.UP*0.5, tip+Vector3.UP*1.25, Vector3.ONE*radius, shade)
		rock(tip+Vector3.UP, tip+Vector3.UP*2.15, Vector3.ONE*radius*0.74, shade.lightened(0.18))
		if j % 2 == 0:
			continue
		# Drape vines down the sides without hanging in the jump corridor.
		var anchor := tip + along * radius*0.6
		var length := minf(rng.randf_range(1.8,5.5), anchor.y-base.y-3.8)
		for n: int in 10:
			var end := anchor - Vector3.UP*length*0.1 + along*0.065*cos(n*0.55)
			var wing := along*0.045
			triangle(anchor-wing, anchor+wing, end, Color("295228"), Vector3(n,n,n+1)*0.1)
			var leaf := anchor + along*(0.33 if n%2 else -0.33) - Vector3.UP*0.26
			triangle(anchor, leaf, end, GREENS[n%4], Vector3(n,n+1,n+1)*0.1)
			anchor = end


func rosette(base: Vector3, size: float, bloom: bool) -> void:
	for j: int in 9:
		var direction := Vector3.RIGHT.rotated(Vector3.UP, j*2.4 + base.x)
		var tip := base + (direction * (1.1-j*0.1) + Vector3.UP * (0.6+j*0.11))*size
		var mid := base.lerp(tip, 0.57) + Vector3.UP*0.24*size
		var wing := direction.cross(Vector3.UP) * size * 0.23
		var color: Color = GREENS[j%4]
		triangle(base, mid-wing, tip, color, Vector3(0, 0.23, 0.55))
		triangle(base, tip, mid+wing, color.lightened(0.11), Vector3(0, 0.55, 0.23))
	if bloom:
		var bud := base + Vector3.UP*size*1.25
		for j: int in 6:
			var petal := Vector3.RIGHT.rotated(Vector3.UP, TAU*j/6.0)*size
			var side := petal.cross(Vector3.UP)*0.18
			var tip := bud+petal*0.37+Vector3.UP*size*0.18
			triangle(bud, tip-side, tip+side, Color("ff5434"))
		rock(bud, bud+Vector3.UP*0.24*size, Vector3.ONE*size*0.14, Color("ffbf25"), 5)


func palm(base: Vector3, lean: Vector3, height: float) -> void:
	var tip := base
	for j: int in 10:
		var next := tip + (Vector3.UP + lean * (0.38-j*0.064)) * height/10
		rock(tip - Vector3.UP*0.09, next, Vector3.ONE*(0.41-0.022*j), Color("a56439"), 6)
		tip = next
	for j: int in 13:
		var direction := Vector3.RIGHT.rotated(Vector3.UP, j*2.4 + base.x)
		var side := direction.cross(Vector3.UP)
		var length := rng.randf_range(2.5, 4.2)
		var rise := 0.85-0.17*(j%4)
		var last := tip
		for k: int in range(1, 10):
			var t := k/9.0
			var next := tip + (direction*t + Vector3.UP*t*(rise-t*0.91))*length
			var width := sin(PI*(t-0.05))*0.59
			for sign_x: int in [-1, 1]:
				var sweep := (side*sign_x + direction*0.5 - Vector3.UP*0.47)*width
				var leaf: Color = GREENS[j%4].lightened(t*0.15)
				triangle(last, last+sweep, next, leaf, Vector3(k-1,k-1,k)/9.0)
				triangle(next, last+sweep, next+sweep*0.83, leaf, Vector3(k,k-1,k)/9.0)
			last = next
