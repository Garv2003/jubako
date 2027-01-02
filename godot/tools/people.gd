extends SceneTree
## Sculpts the people in shared/people/. Each stands with the feet on y = 0, looks
## along -z and holds the arms a little out. Run it again after a change:
##   godot --headless --path godot -s tools/people.gd [-- footballer]

const Sculpt := preload("res://tools/sculpt.gd")
const Clay := preload("res://shared/stage/clay.gd")

const CLOTH := 1.0
const PLAIN := 0.9
const SKIN := Color(0.86, 0.86, 0.86, 0.8)
const HAIR := 0.7
const SHINY := 0.6
const SHINE := 0.5


func _initialize() -> void:
	var wanted := OS.get_cmdline_user_args()
	for who: String in ["footballer", "keeper", "worker", "skier", "rider0", "rider1", "rider2", "rider3", "rider4", "rider5", "cat", "guard", "guard_asleep", "seated"]:
		if wanted.is_empty() or who in wanted:
			var began := Time.get_ticks_msec()
			var it: Sculpt = _rider(int(who.right(1))) if who.begins_with("rider") else call(who)
			var mesh := it.make()
			mesh.set_meta("bones", it.bones)
			ResourceSaver.save(mesh, "res://shared/people/%s.res" % who, ResourceSaver.FLAG_COMPRESS)
			print("%s: %d corners, %d triangles, %.1f s" % [who, it.points.size(), it.order.size() / 3, (Time.get_ticks_msec() - began) / 1000.0])
	quit()


static func grey(tone: float, kind: float) -> Color:
	return Color(tone, tone, tone, kind)


## Joints of a grown person. `bones` are sorted from the middle outwards.
func _bones(it: Sculpt) -> void:
	it.bones = {
		"hips": [Vector3(0, 0.93, 0), Vector3(0, 1.00, 0), 0.14],
		"chest": [Vector3(0, 1.08, 0), Vector3(0, 1.40, 0), 0.15],
		"head": [Vector3(0, 1.49, 0.01), Vector3(0, 1.80, 0), 0.10],
	}
	for side: float in [-1.0, 1.0]:
		var end := "L" if side < 0 else "R"
		it.bones["arm" + end] = [Vector3(side * 0.215, 1.375, 0), Vector3(side * 0.335, 1.135, 0), 0.05]
		it.bones["fore" + end] = [Vector3(side * 0.335, 1.135, 0), Vector3(side * 0.445, 0.84, -0.03), 0.04]
		it.bones["leg" + end] = [Vector3(side * 0.10, 0.90, 0), Vector3(side * 0.112, 0.52, 0), 0.08]
		it.bones["shin" + end] = [Vector3(side * 0.112, 0.52, 0), Vector3(side * 0.115, 0.13, 0.015), 0.05]
		it.bones["foot" + end] = [Vector3(side * 0.115, 0.10, 0.015), Vector3(side * 0.12, 0.05, -0.15), 0.05]


func _head(it: Sculpt, neck_too := true) -> Sculpt.Layer:
	var face := it.layer(SKIN, 0.0125, ["head"])
	face.egg(Vector3(0, 1.725, 0.015), Vector3(0.150, 0.160, 0.160))
	face.egg(Vector3(0, 1.640, -0.030), Vector3(0.118, 0.110, 0.122), 0.03)
	face.limb(Vector3(0.030, 1.560, -0.088), Vector3(-0.030, 1.560, -0.088), 0.034, 0.034, 0.022)  # chin
	face.egg(Vector3(0.066, 1.632, -0.092), Vector3(0.046, 0.040, 0.042), 0.018).both()  # cheeks
	face.egg(Vector3(0.060, 1.690, -0.178), Vector3(0.040, 0.030, 0.030), 0.012).cut()
	face.egg(Vector3(-0.060, 1.690, -0.178), Vector3(0.040, 0.030, 0.030), 0.012).cut()
	face.limb(Vector3(0, 1.690, -0.148), Vector3(0, 1.650, -0.172), 0.014, 0.021, 0.008)
	face.egg(Vector3(0.016, 1.646, -0.160), Vector3(0.014, 0.011, 0.014), 0.005).both()
	face.egg(Vector3(0.152, 1.668, 0.012), Vector3(0.018, 0.042, 0.030), 0.005).both()
	face.egg(Vector3(0.170, 1.670, 0.000), Vector3(0.010, 0.022, 0.014), 0.004).cut()
	face.egg(Vector3(-0.170, 1.670, 0.000), Vector3(0.010, 0.022, 0.014), 0.004).cut()
	if not neck_too:
		return face
	var neck := it.layer(SKIN, 0.016, ["head", "chest"])
	neck.limb(Vector3(0, 1.36, 0.015), Vector3(0, 1.58, 0.0), 0.074, 0.062)
	neck.limb(Vector3(-0.09, 1.395, 0.01), Vector3(0.09, 1.395, 0.01), 0.040, 0.040, 0.03)
	return face


## Eyes, brows and mouth, laid on the finished face.
func _features(it: Sculpt, face: Sculpt.Layer, brows := true, mood := "smile") -> void:
	var fine := Clay.new()
	for side: float in [-1.0, 1.0]:
		var at := it.touch(Vector3(side * 0.058, 1.686, -0.30), Vector3.BACK, [face])
		if mood == "asleep":
			for i in 6:
				var from := it.touch(at + Vector3(-0.032 + i * 0.0107, -0.012 + pow(-0.032 + i * 0.0107, 2.0) * 12.0, -0.08), Vector3.BACK, [face])
				var to := it.touch(at + Vector3(-0.032 + (i + 1) * 0.0107, -0.012 + pow(-0.032 + (i + 1) * 0.0107, 2.0) * 12.0, -0.08), Vector3.BACK, [face])
				fine.pill(from, to, 0.0085, grey(0.10, HAIR))
			continue
		fine.ball(at + Vector3(0, 0, 0.014), Vector3(0.031, 0.033, 0.026), grey(0.97, SHINY))
		fine.ball(at + Vector3(-side * 0.003, 0, -0.0055), Vector3(0.0175, 0.0205, 0.0085), grey(0.05, SHINY))
		fine.ball(at + Vector3(-0.007, 0.009, -0.0135), Vector3(0.0055, 0.0055, 0.003), Color(1, 1, 1, SHINY))
		# An upper lid with lashes, and a brow with a little lift on one side.
		for i in 6:
			var a := -0.032 + i * 0.0107
			var b := a + 0.0107
			var lid := func(x: float) -> Vector3: return at + Vector3(side * x, 0.030 - x * x * 14.0, -0.006 + absf(x) * 0.25)
			fine.pill(lid.call(a), lid.call(b), 0.0062, grey(0.10, HAIR))
			if not brows:
				continue
			var brow := func(x: float) -> Vector3:
				var p := it.touch(at + Vector3(side * x * 1.25, 0.062 - x * x * 9.0 + (0.006 if side > 0 else 0.0), -0.08), Vector3.BACK, [face])
				return p + Vector3(0, 0, -0.002)
			fine.pill(brow.call(a), brow.call(b), 0.0072 - absf(i - 2.0) * 0.0010, grey(0.24, HAIR))
	if mood == "open":
		var mouth := it.touch(Vector3(0, 1.600, -0.30), Vector3.BACK, [face])
		fine.ball(mouth, Vector3(0.040, 0.034, 0.010), grey(0.05, PLAIN))
		fine.ball(mouth + Vector3(0, 0.020, -0.004), Vector3(0.028, 0.009, 0.009), grey(0.97, SHINY))
		it.stick(fine, ["head"])
		return
	var bend := 11.0 if mood == "smile" else -3.0
	# A smile that goes up more on one side.
	var last := Vector3.ZERO
	for i in 9:
		var x := -0.036 + i * 0.0095
		var p := it.touch(Vector3(x, 1.592 + x * x * bend + x * 0.06, -0.30), Vector3.BACK, [face]) + Vector3(0, 0, 0.001)
		if i > 0:
			fine.pill(last, p, 0.0052, grey(0.13, PLAIN))
		last = p
	it.stick(fine, ["head"])


func _hair(it: Sculpt, hat := false) -> void:
	var strands := func(p: Vector3) -> float:
		return 0.0035 * sin(atan2(p.x + 0.03, p.z - 0.02) * 26.0 + p.y * 14.0) * smoothstep(1.60, 1.72, p.y) * smoothstep(-0.10, 0.02, p.z)
	var hair := it.layer(grey(0.42, HAIR), 0.0125, ["head"], strands)
	hair.egg(Vector3(0, 1.752, 0.026), Vector3(0.163, 0.155, 0.166))
	hair.egg(Vector3(0, 1.66, 0.085), Vector3(0.140, 0.125, 0.100), 0.02)
	hair.egg(Vector3(0, 1.625, -0.130), Vector3(0.142, 0.150, 0.150), 0.014).cut()
	hair.egg(Vector3(0.175, 1.655, 0.0), Vector3(0.050, 0.055, 0.042), 0.010).cut()
	hair.egg(Vector3(-0.175, 1.655, 0.0), Vector3(0.050, 0.055, 0.042), 0.010).cut()
	if hat:
		hair.block(Vector3(0, 1.95, 0), Vector3(0.4, 0.15, 0.4), 0.0, 0.01).cut()
		return
	# Locks swept to one side, each its own length.
	for lock: Array in [[-0.10, 0.02, 0.040, 0.02], [-0.05, 0.05, 0.046, 0.0], [0.01, 0.07, 0.046, 0.012], [0.07, 0.07, 0.040, -0.006], [0.115, 0.045, 0.032, -0.02]]:
		hair.limb(Vector3(lock[0], 1.865, -0.03), Vector3(lock[0] + lock[1], 1.838 + lock[3], -0.145), lock[2], 0.012, 0.008)
	for tuft: Array in [[-0.03, 0.07, 1.93], [0.03, 0.10, 1.945], [0.06, 0.04, 1.93]]:
		hair.limb(Vector3(tuft[0], 1.86, tuft[1]), Vector3(tuft[0] + 0.05, tuft[2], tuft[1] + 0.03), 0.045, 0.010, 0.010)


func _hand(skin: Sculpt.Layer, side: float, big := 1.15) -> void:
	# It hangs with the thumb in front and the fingers a little bent.
	var wrist := Vector3(side * 0.430, 0.885, -0.022)
	var out := Vector3(side * 0.30, -0.93, -0.12).normalized()
	var front := Vector3(0, -0.12, -1).normalized()
	var palm := wrist + out * 0.055 * big
	skin.egg(palm, Vector3(0.026, 0.052, 0.042) * big, 0.012)
	for i in 4:
		var spread := (i - 1.5) * 0.0195 * big
		var from := palm + out * 0.036 * big - front * spread
		var mid := from + (out + Vector3(-side * 0.18, 0, 0)).normalized() * (0.036 - absf(i - 1.3) * 0.004) * big
		skin.limb(from, mid, 0.0125 * big, 0.0115 * big, 0.003)
		skin.limb(mid, mid + (out + Vector3(-side * 0.75, 0, 0)).normalized() * 0.030 * big, 0.0115 * big, 0.0095 * big, 0.002)
	skin.limb(palm + front * 0.030 * big - out * 0.02, palm + front * 0.058 * big + out * 0.022 * big, 0.0150 * big, 0.0115 * big, 0.006)


func footballer() -> Sculpt:
	return _player(false)


func keeper() -> Sculpt:
	return _player(true)


func _player(gloves: bool) -> Sculpt:
	var it := Sculpt.new()
	it.want = 8000 if gloves else 10000
	_bones(it)
	var face := _head(it)
	_hair(it)
	for side: float in [-1.0, 1.0]:
		var end := "L" if side < 0 else "R"
		var arm := it.layer(SKIN, 0.0125, ["arm" + end, "fore" + end])
		arm.limb(Vector3(side * 0.305, 1.195, 0), Vector3(side * 0.337, 1.130, 0.002), 0.046, 0.043)
		arm.limb(Vector3(side * 0.337, 1.130, 0.002), Vector3(side * 0.368, 1.045, -0.008), 0.043, 0.046, 0.01)
		arm.limb(Vector3(side * 0.368, 1.045, -0.008), Vector3(side * 0.430, 0.885, -0.022), 0.046, 0.030, 0.01)
		if gloves:
			var glove := it.layer(grey(0.97, PLAIN), 0.0135, ["fore" + end])
			glove.limb(Vector3(side * 0.412, 0.930, -0.018), Vector3(side * 0.430, 0.885, -0.022), 0.044, 0.040)
			_hand(glove, side, 1.75)
			var strap := it.layer(grey(0.15, PLAIN), 0.0135, ["fore" + end])
			strap.limb(Vector3(side * 0.412, 0.930, -0.018), Vector3(side * 0.422, 0.905, -0.020), 0.054, 0.053)
		else:
			_hand(arm, side)
		var knee := it.layer(SKIN, 0.016, ["leg" + end, "shin" + end])
		knee.limb(Vector3(side * 0.108, 0.72, 0), Vector3(side * 0.112, 0.53, -0.004), 0.084, 0.060)
		knee.egg(Vector3(side * 0.112, 0.520, -0.030), Vector3(0.042, 0.048, 0.038), 0.014)
		knee.limb(Vector3(side * 0.112, 0.53, 0), Vector3(side * 0.114, 0.36, 0.012), 0.057, 0.058, 0.01)
		var creases := func(p: Vector3) -> float:
			return 0.0035 * sin(p.y * 120.0 + p.x * 18.0) * smoothstep(0.24, 0.13, p.y)
		var sock := it.layer(grey(0.95, CLOTH), 0.016, ["shin" + end, "foot" + end], creases)
		sock.limb(Vector3(side * 0.114, 0.425, 0.010), Vector3(side * 0.116, 0.10, 0.018), 0.064, 0.047)
		sock.egg(Vector3(side * 0.116, 0.335, 0.034), Vector3(0.056, 0.100, 0.052), 0.02)
		sock.limb(Vector3(side * 0.114, 0.432, 0.010), Vector3(side * 0.114, 0.412, 0.010), 0.067, 0.067, 0.003)
		sock.egg(Vector3(side * 0.114, 0.505, 0.005), Vector3(0.10, 0.055, 0.10), 0.006).cut()
		var boot := it.layer(grey(0.16, SHINY), 0.0145, ["foot" + end])
		boot.egg(Vector3(side * 0.116, 0.070, 0.045), Vector3(0.052, 0.062, 0.060))
		boot.limb(Vector3(side * 0.116, 0.078, 0.010), Vector3(side * 0.120, 0.048, -0.150), 0.053, 0.044, 0.02)
		boot.egg(Vector3(side * 0.124, 0.044, -0.145), Vector3(0.056, 0.042, 0.072), 0.02)
		boot.block(Vector3(side * 0.12, -0.05, -0.05), Vector3(0.2, 0.062, 0.3), 0.0, 0.003).cut()
		var sole := it.layer(grey(0.85, PLAIN), 0.0145, ["foot" + end])
		sole.limb(Vector3(side * 0.116, 0.014, 0.045), Vector3(side * 0.122, 0.014, -0.148), 0.052, 0.056)
		sole.block(Vector3(side * 0.12, -0.10, -0.05), Vector3(0.2, 0.10, 0.3), 0.0, 0.002).cut()
		sole.block(Vector3(side * 0.12, 0.126, -0.05), Vector3(0.2, 0.10, 0.3), 0.0, 0.002).cut()
	# Shorts that are wider than the legs.
	var hang := func(p: Vector3) -> float:
		return 0.0055 * sin(atan2(p.z, absf(p.x) - 0.11) * 5.0 + p.y * 9.0) * smoothstep(0.86, 0.66, p.y)
	var shorts := it.layer(grey(0.20, PLAIN), 0.0175, ["hips", "legL", "legR"], hang)
	shorts.egg(Vector3(0, 0.905, 0.004), Vector3(0.178, 0.105, 0.130))
	shorts.limb(Vector3(0.098, 0.86, 0.002), Vector3(0.122, 0.675, 0.0), 0.102, 0.108, 0.02).both()
	shorts.egg(Vector3(0.124, 0.555, 0.0), Vector3(0.125, 0.100, 0.125), 0.007).cut()
	shorts.egg(Vector3(-0.124, 0.555, 0.0), Vector3(0.125, 0.100, 0.125), 0.007).cut()
	# A loose shirt: folds run from the shoulders to the waist and gather there.
	var folds := func(p: Vector3) -> float:
		var low := smoothstep(1.22, 0.96, p.y)
		var way := sin(p.y * 46.0 + 3.0 * sin(p.x * 13.0 + p.z * 9.0) + 1.3) * low * 0.0050
		var pull := sin((p.x * 0.9 + p.y) * 42.0 + p.z * 16.0) * 0.0030 * smoothstep(0.08, 0.20, absf(p.x)) * smoothstep(0.95, 1.15, p.y)
		return way + pull
	var shirt := it.layer(grey(0.98, CLOTH), 0.0165, ["hips", "chest", "armL", "armR"], folds)
	shirt.egg(Vector3(0, 1.265, 0.004), Vector3(0.200, 0.175, 0.128))
	shirt.egg(Vector3(0, 1.060, 0.004), Vector3(0.172, 0.190, 0.122), 0.04)
	shirt.egg(Vector3(0, 0.925, 0.004), Vector3(0.196, 0.110, 0.146), 0.03)
	shirt.egg(Vector3(0.085, 1.285, -0.060), Vector3(0.095, 0.075, 0.070), 0.03).both()
	shirt.limb(Vector3(0.06, 1.400, 0.008), Vector3(0.200, 1.372, 0.004), 0.058, 0.070, 0.03).both()
	shirt.limb(Vector3(0.205, 1.370, 0.002), Vector3(0.318, 1.165, 0.0), 0.070, 0.074, 0.02).both()
	shirt.egg(Vector3(0.345, 1.110, 0), Vector3(0.082, 0.070, 0.082), 0.007).cut()
	shirt.egg(Vector3(-0.345, 1.110, 0), Vector3(0.082, 0.070, 0.082), 0.007).cut()
	shirt.block(Vector3(0, 0.76, 0), Vector3(0.4, 0.10, 0.4), 0.0, 0.007).cut()
	shirt.egg(Vector3(0, 1.505, -0.020), Vector3(0.088, 0.085, 0.085), 0.004).cut()
	_features(it, face)
	var trim := Clay.new()
	# The collar lies on the edge of the neck.
	var before := Vector3.ZERO
	for i in 21:
		var way := TAU * i / 20.0
		var p := it.touch(Vector3(sin(way) * 0.098, 1.56, -0.014 - cos(way) * 0.092), Vector3.DOWN, [shirt])
		if i > 0:
			trim.pill(before, p, 0.010, grey(0.55, CLOTH))
		before = p
	it.stick(trim, ["chest", "armL", "armR"])
	# Ten on the back, drawn with a brush along the cloth.
	var ten := Clay.new()
	var strokes := [[Vector2(-0.083, 1.30), Vector2(-0.056, 1.335), Vector2(-0.056, 1.15)]]
	var nought := []
	for i in 17:
		nought.append(Vector2(0.045 + sin(TAU * i / 16.0) * 0.046, 1.2425 + cos(TAU * i / 16.0) * 0.088))
	strokes.append(nought)
	for stroke: Array in strokes:
		for i in stroke.size() - 1:
			for part in 4:
				var a := (stroke[i] as Vector2).lerp(stroke[i + 1], part / 4.0)
				var b := (stroke[i] as Vector2).lerp(stroke[i + 1], (part + 1) / 4.0)
				var pa := it.touch(Vector3(a.x, a.y, 0.35), Vector3.FORWARD, [shirt])
				var pb := it.touch(Vector3(b.x, b.y, 0.35), Vector3.FORWARD, [shirt])
				ten.pill(pa + Vector3(0, 0, -0.006), pb + Vector3(0, 0, -0.006), 0.0135, grey(0.08, PLAIN))
	it.stick(ten, ["hips", "chest"])
	return it


## A builder with a big head, as seen from above in Shove and Feel Your Way.
func worker() -> Sculpt:
	var it := Sculpt.new()
	it.want = 8000
	it.bones = {
		"hips": [Vector3(0, 0.26, 0), Vector3(0, 0.34, 0), 0.16],
		"chest": [Vector3(0, 0.38, 0), Vector3(0, 0.54, 0), 0.15],
		"head": [Vector3(0, 0.60, 0), Vector3(0, 0.95, 0), 0.20],
	}
	for side: float in [-1.0, 1.0]:
		var end := "L" if side < 0 else "R"
		it.bones["arm" + end] = [Vector3(side * 0.185, 0.545, 0), Vector3(side * 0.265, 0.42, 0), 0.05]
		it.bones["fore" + end] = [Vector3(side * 0.265, 0.42, 0), Vector3(side * 0.305, 0.27, -0.03), 0.05]
		it.bones["leg" + end] = [Vector3(side * 0.095, 0.27, 0), Vector3(side * 0.10, 0.17, 0), 0.07]
		it.bones["shin" + end] = [Vector3(side * 0.10, 0.17, 0), Vector3(side * 0.105, 0.05, -0.02), 0.06]
	# The head is the one of a grown person, much larger.
	it.zoom = 1.50
	it.move = Vector3(0, -1.735, 0)
	var face := _head(it, false)
	_hair(it, true)
	var hat := it.layer(grey(0.98, SHINE), 0.0125, ["head"])
	hat.egg(Vector3(0, 1.775, 0.022), Vector3(0.186, 0.172, 0.196))
	hat.block(Vector3(0, 1.60, 0), Vector3(0.4, 0.195, 0.4), 0.0, 0.006).cut()
	hat.egg(Vector3(0, 1.802, -0.045), Vector3(0.168, 0.013, 0.178), 0.008)
	hat.egg(Vector3(0, 1.800, 0.020), Vector3(0.194, 0.013, 0.203), 0.006)
	for side: float in [-1.0, 0.0, 1.0]:
		hat.limb(Vector3(side * 0.066, 1.930 - absf(side) * 0.012, -0.085), Vector3(side * 0.066, 1.940 - absf(side) * 0.012, 0.125), 0.021, 0.021, 0.004)
	var lamp := it.layer(grey(0.9, SHINY), 0.012, ["head"])
	lamp.limb(Vector3(0, 1.868, -0.130), Vector3(0, 1.864, -0.170), 0.036, 0.036)
	_features(it, face)
	it.zoom = 1.0
	it.move = Vector3.ZERO
	var folds := func(p: Vector3) -> float:
		return 0.0045 * sin(p.y * 62.0 + 3.0 * sin(p.x * 14.0 + p.z * 11.0)) * smoothstep(0.52, 0.30, p.y)
	var shirt := it.layer(grey(0.52, PLAIN), 0.014, ["chest", "armL", "armR", "foreL", "foreR"], folds)
	shirt.egg(Vector3(0, 0.490, 0), Vector3(0.184, 0.130, 0.144))
	shirt.limb(Vector3(0.13, 0.545, 0), Vector3(0.265, 0.42, 0), 0.070, 0.066, 0.03).both()
	shirt.limb(Vector3(0.265, 0.42, 0), Vector3(0.292, 0.325, -0.018), 0.066, 0.064, 0.015).both()
	for side: float in [-1.0, 1.0]:
		var end := "L" if side < 0 else "R"
		var cuff := it.layer(grey(0.97, CLOTH), 0.013, ["fore" + end])
		cuff.limb(Vector3(side * 0.291, 0.330, -0.017), Vector3(side * 0.296, 0.305, -0.021), 0.069, 0.069)
		var glove := it.layer(grey(0.95, PLAIN), 0.0125, ["fore" + end])
		glove.egg(Vector3(side * 0.305, 0.245, -0.030), Vector3(0.050, 0.068, 0.062))
		glove.limb(Vector3(side * 0.290, 0.262, -0.075), Vector3(side * 0.282, 0.215, -0.108), 0.028, 0.024, 0.010)
		for i in 3:
			glove.limb(Vector3(side * 0.305, 0.215, -0.068 + i * 0.038), Vector3(side * 0.288, 0.172, -0.066 + i * 0.036), 0.025, 0.020, 0.004)
		var boot := it.layer(grey(0.24, SHINY), 0.014, ["shin" + end])
		boot.limb(Vector3(side * 0.105, 0.115, 0.012), Vector3(side * 0.107, 0.065, 0.012), 0.070, 0.070)
		boot.egg(Vector3(side * 0.112, 0.062, -0.060), Vector3(0.080, 0.064, 0.118), 0.025)
		boot.block(Vector3(side * 0.11, -0.08, 0), Vector3(0.3, 0.095, 0.4), 0.0, 0.003).cut()
		var sole := it.layer(grey(0.75, PLAIN), 0.014, ["shin" + end])
		sole.egg(Vector3(side * 0.111, 0.014, -0.040), Vector3(0.084, 0.020, 0.145))
	# Dungarees: wide legs turned up at the end, a bib, straps and a pocket.
	var suit := it.layer(grey(0.98, CLOTH), 0.0145, ["hips", "chest", "legL", "legR", "shinL", "shinR"], folds)
	suit.egg(Vector3(0, 0.340, 0), Vector3(0.200, 0.140, 0.166))
	suit.limb(Vector3(0.095, 0.27, 0), Vector3(0.105, 0.135, 0.004), 0.098, 0.092, 0.02).both()
	suit.limb(Vector3(0.105, 0.150, 0.004), Vector3(0.105, 0.130, 0.004), 0.101, 0.101, 0.004).both()
	suit.egg(Vector3(0.108, 0.030, 0), Vector3(0.14, 0.055, 0.14), 0.006).cut()
	suit.egg(Vector3(-0.108, 0.030, 0), Vector3(0.14, 0.055, 0.14), 0.006).cut()
	suit.block(Vector3(0, 0.455, -0.085), Vector3(0.105, 0.085, 0.080), 0.03, 0.015)
	var extra := Clay.new()
	for side: float in [-1.0, 1.0]:
		var last := Vector3.ZERO
		for i in 15:
			var way := PI * (0.06 + 0.88 * i / 14.0)
			var p := it.touch(Vector3(side * (0.090 - 0.02 * i / 14.0), 0.44 + sin(way) * 0.30, -cos(way) * 0.30), Vector3(0, -sin(way), cos(way)).normalized(), [shirt, suit])
			if i > 0:
				extra.pill(last, p, 0.017, grey(0.80, CLOTH))
			last = p
		extra.ball(it.touch(Vector3(side * 0.082, 0.512, -0.4), Vector3.BACK, [suit, shirt]), Vector3(0.020, 0.020, 0.012), grey(0.97, SHINY))
	it.stick(extra, ["chest"])
	var pocket := it.layer(grey(0.78, CLOTH), 0.0125, ["chest"])
	pocket.block(Vector3(0, 0.440, -0.158), Vector3(0.056, 0.042, 0.020), 0.014)
	pocket.limb(Vector3(-0.054, 0.480, -0.166), Vector3(0.054, 0.480, -0.166), 0.011, 0.011, 0.004)
	return it


## On skis, in the crouch of somebody going fast. No bones: the whole figure turns.
func skier() -> Sculpt:
	var it := Sculpt.new()
	it.want = 8000
	# Down in rolls, as in a warm jacket.
	var rolls := func(p: Vector3) -> float:
		return 0.014 * absf(sin((p.y + p.z * 0.25) * 25.0)) + 0.003 * sin(p.x * 40.0 + p.y * 22.0)
	var tucks := func(p: Vector3) -> float:
		return 0.006 * sin(p.y * 44.0 + 2.0 * sin(p.x * 15.0 + p.z * 9.0))
	var trousers := it.layer(grey(0.24, PLAIN), 0.018, [], tucks)
	trousers.egg(Vector3(0, 0.80, 0.17), Vector3(0.215, 0.165, 0.190))
	trousers.limb(Vector3(0.115, 0.78, 0.13), Vector3(0.215, 0.56, -0.13), 0.140, 0.105, 0.03).both()
	trousers.limb(Vector3(0.215, 0.56, -0.13), Vector3(0.205, 0.30, 0.04), 0.105, 0.112, 0.03).both()
	var jacket := it.layer(grey(0.97, CLOTH), 0.018, [], rolls)
	jacket.egg(Vector3(0, 1.20, -0.02), Vector3(0.255, 0.205, 0.190))
	jacket.egg(Vector3(0, 0.99, 0.08), Vector3(0.230, 0.190, 0.190), 0.04)
	jacket.limb(Vector3(0.17, 1.29, -0.03), Vector3(0.455, 1.02, 0.07), 0.105, 0.088, 0.03).both()
	jacket.limb(Vector3(0.455, 1.02, 0.07), Vector3(0.515, 0.97, -0.20), 0.088, 0.072, 0.02).both()
	var gloves := it.layer(grey(0.20, PLAIN), 0.014)
	gloves.limb(Vector3(0.515, 0.97, -0.215), Vector3(0.522, 0.965, -0.255), 0.070, 0.062).both()
	gloves.egg(Vector3(0.530, 0.955, -0.315), Vector3(0.062, 0.078, 0.070), 0.02).both()
	gloves.limb(Vector3(0.500, 0.985, -0.30), Vector3(0.505, 1.000, -0.355), 0.026, 0.024, 0.01).both()
	var boots := it.layer(grey(0.24, SHINY), 0.016)
	boots.limb(Vector3(0.205, 0.29, 0.050), Vector3(0.205, 0.16, 0.085), 0.090, 0.085).both()
	boots.limb(Vector3(0.205, 0.145, 0.085), Vector3(0.205, 0.130, -0.135), 0.072, 0.062, 0.02).both()
	it.zoom = 1.18
	it.move = Vector3(0, -0.335, -0.075)
	var face := _head(it)
	_features(it, face, false)
	_hair(it, true)
	var wool := func(p: Vector3) -> float:
		return 0.0045 * absf(sin(atan2(p.x, p.z) * 15.0))
	var hat := it.layer(grey(0.97, CLOTH), 0.013, [], wool)
	hat.egg(Vector3(0, 1.775, 0.018), Vector3(0.166, 0.165, 0.176))
	hat.block(Vector3(0, 1.56, 0), Vector3(0.4, 0.17, 0.4), 0.0, 0.01).cut()
	var turned := it.layer(grey(0.93, PLAIN), 0.013, [], wool)
	turned.egg(Vector3(0, 1.760, 0.018), Vector3(0.177, 0.060, 0.187))
	turned.block(Vector3(0, 1.84, 0), Vector3(0.4, 0.045, 0.4), 0.0, 0.01).cut()
	var tufts := func(p: Vector3) -> float:
		return 0.008 * sin(p.x * 90.0) * sin(p.y * 90.0) * sin(p.z * 90.0 + 1.0)
	it.layer(grey(0.95, PLAIN), 0.012, [], tufts).egg(Vector3(0, 1.965, 0.02), Vector3.ONE * 0.062)
	it.zoom = 1.0
	it.move = Vector3.ZERO
	var knit := func(p: Vector3) -> float:
		return 0.005 * sin(p.x * 60.0 + p.z * 60.0)
	var scarf := it.layer(grey(0.94, PLAIN), 0.0145, [], knit)
	for i in 12:
		var a := TAU * i / 12.0
		var b := TAU * (i + 1) / 12.0
		scarf.limb(Vector3(sin(a) * 0.115, 1.405 + cos(a) * 0.02, -0.055 + cos(a) * 0.105), Vector3(sin(b) * 0.115, 1.405 + cos(b) * 0.02, -0.055 + cos(b) * 0.105), 0.060, 0.060, 0.01)
	# Its ends fly behind.
	var tail := [Vector3(0.06, 1.42, 0.06), Vector3(0.13, 1.46, 0.20), Vector3(0.19, 1.43, 0.34), Vector3(0.27, 1.47, 0.48), Vector3(0.33, 1.45, 0.60)]
	for i in 4:
		for up: float in [-0.035, 0.0, 0.035]:
			scarf.limb(tail[i] + Vector3(0, up, 0), tail[i + 1] + Vector3(0, up * 1.3, 0), 0.026, 0.026, 0.008)
	var pack := it.layer(grey(0.62, PLAIN), 0.016, [], tucks)
	pack.block(Vector3(0, 1.13, 0.255), Vector3(0.165, 0.205, 0.095), 0.06)
	pack.block(Vector3(0, 1.055, 0.355), Vector3(0.115, 0.085, 0.045), 0.03, 0.012)
	pack.limb(Vector3(-0.13, 1.335, 0.25), Vector3(0.13, 1.335, 0.25), 0.050, 0.050, 0.012)
	var hard := Clay.new()
	for side: float in [-1.0, 1.0]:
		hard.box(Vector3(side * 0.205, 0.045, -0.05), Vector3(0.145, 0.035, 1.8), 0.0, grey(0.95, SHINY))
		hard.box(Vector3(side * 0.205, 0.066, -0.05), Vector3(0.05, 0.012, 1.7), 0.0, grey(0.97, SHINE))
		for i in 5:
			var a := Vector3(side * 0.205, 0.045 + i * i * 0.010, -0.94 - i * 0.055)
			var b := Vector3(side * 0.205, 0.045 + (i + 1) * (i + 1) * 0.010, -0.94 - (i + 1) * 0.055)
			for x: float in [-0.045, 0.0, 0.045]:
				hard.pill(a + Vector3(x, 0, 0), b + Vector3(x * 0.75, 0, 0), 0.026, grey(0.95, SHINY))
		hard.box(Vector3(side * 0.205, 0.080, -0.02), Vector3(0.11, 0.03, 0.36), 0.0, grey(0.30, SHINY))
		hard.pill(Vector3(side * 0.53, 1.03, -0.33), Vector3(side * 0.66, 0.34, 0.75), 0.014, grey(0.80, SHINY))
		hard.disc(Vector3(side * 0.652, 0.385, 0.68), 0.075, 0.014, grey(0.25, PLAIN))
	it.stick(hard, [])
	return it


## Six people who wait for a bus, each with a plate in front for the sign. Many
## are seen at once and small, so they have few triangles and no bones.
func _rider(kind: int, fan := false) -> Sculpt:
	var it := Sculpt.new()
	it.want = 2400
	it.zoom = 1.34
	it.move = Vector3(0, -1.455, 0)
	var face := _head(it, false)
	_features(it, face, kind != 3)
	var wool := func(p: Vector3) -> float:
		return 0.005 * absf(sin(atan2(p.x, p.z) * 12.0))
	match kind:
		0:  # a woolly hat
			_hair(it, true)
			var hat := it.layer(grey(0.42, PLAIN), 0.014, [], wool)
			hat.egg(Vector3(0, 1.785, 0.018), Vector3(0.168, 0.165, 0.178))
			hat.block(Vector3(0, 1.57, 0), Vector3(0.4, 0.18, 0.4), 0.0, 0.01).cut()
			var turned := it.layer(grey(0.90, PLAIN), 0.014, [], wool)
			turned.egg(Vector3(0, 1.782, 0.018), Vector3(0.180, 0.050, 0.190))
			it.layer(grey(0.97, PLAIN), 0.014).egg(Vector3(0, 1.970, 0.02), Vector3.ONE * 0.055)
		1:  # long hair with a slide in it
			var hair := it.layer(grey(0.30, HAIR), 0.014)
			hair.egg(Vector3(0, 1.755, 0.026), Vector3(0.170, 0.158, 0.172))
			hair.limb(Vector3(0.135, 1.74, 0.03), Vector3(0.165, 1.50, 0.02), 0.060, 0.050, 0.03).both()
			hair.limb(Vector3(0, 1.72, 0.10), Vector3(0, 1.50, 0.10), 0.120, 0.100, 0.03)
			hair.egg(Vector3(0.012, 1.615, -0.140), Vector3(0.122, 0.165, 0.150), 0.010).cut()
			hair.limb(Vector3(0.07, 1.88, -0.06), Vector3(-0.11, 1.80, -0.125), 0.045, 0.022, 0.012)
			it.layer(grey(0.97, SHINY), 0.012).egg(Vector3(0.130, 1.840, -0.090), Vector3(0.036, 0.022, 0.030))
		2:  # a cap
			_hair(it, true)
			var cap := it.layer(grey(0.26, PLAIN), 0.014)
			cap.egg(Vector3(0, 1.780, 0.020), Vector3(0.170, 0.145, 0.180))
			cap.block(Vector3(0, 1.58, 0), Vector3(0.4, 0.19, 0.4), 0.0, 0.01).cut()
			cap.egg(Vector3(0, 1.790, -0.170), Vector3(0.120, 0.014, 0.100), 0.010)
			cap.egg(Vector3(0, 1.925, 0.02), Vector3.ONE * 0.018, 0.005)
		3:  # old, with glasses and a moustache
			var tufts := it.layer(grey(0.72, HAIR), 0.014)
			tufts.egg(Vector3(0.140, 1.715, 0.060), Vector3(0.045, 0.070, 0.085)).both()
			tufts.egg(Vector3(0, 1.690, 0.140), Vector3(0.125, 0.075, 0.050), 0.02)
			tufts.limb(Vector3(0.010, 1.628, -0.172), Vector3(0.062, 1.612, -0.140), 0.020, 0.010, 0.004).both()
			tufts.limb(Vector3(0.035, 1.752, -0.150), Vector3(0.088, 1.745, -0.128), 0.014, 0.010, 0.004).both()
			var glasses := Clay.new()
			for side: float in [-1.0, 1.0]:
				for i in 12:
					var a := Vector3(side * 0.062 + sin(TAU * i / 12.0) * 0.046, 1.688 + cos(TAU * i / 12.0) * 0.044, -0.182)
					var b := Vector3(side * 0.062 + sin(TAU * (i + 1) / 12.0) * 0.046, 1.688 + cos(TAU * (i + 1) / 12.0) * 0.044, -0.182)
					glasses.pill(a, b, 0.008, grey(0.12, SHINY))
			it.stick(glasses, [])
		4:  # a bun
			var bun := it.layer(grey(0.74, HAIR), 0.014)
			bun.egg(Vector3(0, 1.755, 0.026), Vector3(0.166, 0.157, 0.170))
			bun.egg(Vector3(0, 1.66, 0.085), Vector3(0.140, 0.115, 0.100), 0.02)
			bun.egg(Vector3(0, 1.625, -0.135), Vector3(0.130, 0.160, 0.150), 0.012).cut()
			bun.egg(Vector3(0, 1.935, 0.03), Vector3(0.075, 0.062, 0.075), 0.008)
		5:  # a round hat with a band
			_hair(it, true)
			var felt := it.layer(grey(0.36, PLAIN), 0.014)
			felt.egg(Vector3(0, 1.835, 0.015), Vector3(0.150, 0.120, 0.160))
			felt.egg(Vector3(0, 1.805, 0.010), Vector3(0.228, 0.016, 0.235), 0.010)
			felt.egg(Vector3(0, 1.965, 0.015), Vector3(0.05, 0.025, 0.10), 0.015).cut()
			var ribbon := it.layer(grey(0.90, PLAIN), 0.014)
			ribbon.egg(Vector3(0, 1.845, 0.015), Vector3(0.157, 0.100, 0.167))
			ribbon.block(Vector3(0, 2.05, 0), Vector3(0.4, 0.195, 0.4), 0.0, 0.003).cut()
			ribbon.block(Vector3(0, 1.62, 0), Vector3(0.4, 0.195, 0.4), 0.0, 0.003).cut()
	it.zoom = 1.0
	it.move = Vector3.ZERO
	var tone: float = [0.62, 0.50, 0.74, 0.56, 0.46, 0.68][kind]
	var coat := it.layer(grey(tone, PLAIN), 0.018)
	coat.egg(Vector3(0, 0.43, 0), Vector3(0.205, 0.190, 0.155))
	coat.egg(Vector3(0, 0.26, 0), Vector3(0.225, 0.140, 0.175), 0.04)
	if fan:
		# In the stands: every other one has both arms up, all wear a scarf.
		var up := kind % 2 == 0
		var elbow := Vector3(0.31, 0.60, -0.03) if up else Vector3(0.275, 0.390, -0.03)
		var wrist := Vector3(0.33, 0.83, -0.05) if up else Vector3(0.10, 0.40, -0.21)
		coat.limb(Vector3(0.155, 0.525, 0), elbow, 0.072, 0.066, 0.03).both()
		coat.limb(elbow, wrist, 0.066, 0.056, 0.02).both()
		it.layer(SKIN, 0.016).egg(wrist + (Vector3(0, 0.07, 0) if up else Vector3(-0.04, 0.02, -0.03)), Vector3(0.050, 0.058, 0.050)).both()
		var scarf := it.layer(Color.WHITE, 0.016)
		scarf.egg(Vector3(0, 0.585, -0.01), Vector3(0.155, 0.060, 0.145))
		scarf.limb(Vector3(0.07, 0.56, -0.14), Vector3(0.085, 0.27, -0.175), 0.050, 0.055)
	else:
		coat.limb(Vector3(0.155, 0.525, 0), Vector3(0.275, 0.390, -0.03), 0.072, 0.066, 0.03).both()
		coat.limb(Vector3(0.275, 0.390, -0.03), Vector3(0.265, 0.315, -0.150), 0.066, 0.058, 0.02).both()
		it.layer(SKIN, 0.016).egg(Vector3(0.262, 0.300, -0.215), Vector3(0.050, 0.058, 0.055)).both()
	it.layer(grey(0.28, PLAIN), 0.018).limb(Vector3(0.095, 0.20, 0), Vector3(0.100, 0.07, 0), 0.080, 0.070).both()
	var shoes := it.layer(grey(0.20, SHINY), 0.016)
	shoes.egg(Vector3(0.105, 0.045, -0.050), Vector3(0.076, 0.050, 0.115)).both()
	if fan:
		return it
	var plate := Clay.new()
	plate.box(Vector3(0, 0.34, -0.20), Vector3(0.50, 0.44, 0.04), 0.0, grey(0.50, PLAIN))
	plate.box(Vector3(0, 0.34, -0.215), Vector3(0.46, 0.40, 0.04), 0.0, Color(1, 1, 1, PLAIN))
	it.stick(plate, [])
	return it


## The burglar of Soft Shoes: a cat with the mask of a thief.
func cat() -> Sculpt:
	var it := Sculpt.new()
	it.want = 6000
	it.bones = {
		"hips": [Vector3(0, 0.26, 0), Vector3(0, 0.45, 0), 0.15],
		"head": [Vector3(0, 0.58, 0), Vector3(0, 0.90, 0), 0.20],
		"tail": [Vector3(0, 0.27, 0.15), Vector3(0.05, 0.50, 0.50), 0.05],
		"legL": [Vector3(-0.10, 0.22, 0), Vector3(-0.11, 0.05, -0.03), 0.07],
		"legR": [Vector3(0.10, 0.22, 0), Vector3(0.11, 0.05, -0.03), 0.07],
	}
	var fur := func(p: Vector3) -> float:
		return 0.003 * sin(p.y * 70.0 + 3.0 * sin(p.x * 30.0)) * sin(p.x * 50.0 + p.z * 40.0)
	var coat := it.layer(grey(0.96, CLOTH), 0.016, ["hips", "head"], fur)
	coat.egg(Vector3(0, 0.36, 0), Vector3(0.185, 0.205, 0.160))
	coat.egg(Vector3(0, 0.50, 0), Vector3(0.140, 0.130, 0.125), 0.03)
	coat.egg(Vector3(0, 0.765, 0), Vector3(0.265, 0.205, 0.215), 0.02)
	coat.egg(Vector3(0.13, 0.70, -0.07), Vector3(0.110, 0.095, 0.110), 0.03).both()
	coat.limb(Vector3(0.150, 0.880, 0.01), Vector3(0.215, 1.060, 0.01), 0.088, 0.018, 0.02).both()
	coat.egg(Vector3(0.185, 0.965, -0.065), Vector3(0.036, 0.062, 0.030), 0.008).cut()
	coat.egg(Vector3(-0.185, 0.965, -0.065), Vector3(0.036, 0.062, 0.030), 0.008).cut()
	coat.limb(Vector3(0.145, 0.535, -0.01), Vector3(0.205, 0.415, -0.09), 0.056, 0.048, 0.02).both()
	var pale := it.layer(grey(0.95, PLAIN), 0.014, ["hips", "head"])
	pale.egg(Vector3(0, 0.37, -0.072), Vector3(0.118, 0.160, 0.100))
	pale.egg(Vector3(0.046, 0.685, -0.190), Vector3(0.062, 0.046, 0.050), 0.01).both()
	pale.egg(Vector3(0, 0.645, -0.165), Vector3(0.050, 0.035, 0.050), 0.012)
	pale.egg(Vector3(0.212, 0.390, -0.115), Vector3(0.055, 0.050, 0.055), 0.004).both()
	var mask := it.layer(grey(0.16, PLAIN), 0.014, ["head"])
	mask.egg(Vector3(0, 0.795, 0), Vector3(0.272, 0.190, 0.224))
	mask.block(Vector3(0, 1.00, 0), Vector3(0.5, 0.130, 0.5), 0.0, 0.006).cut()
	mask.block(Vector3(0, 0.600, 0), Vector3(0.5, 0.130, 0.5), 0.0, 0.006).cut()
	mask.limb(Vector3(0, 0.80, 0.22), Vector3(0.10, 0.70, 0.33), 0.030, 0.024, 0.01).both()
	var fine := Clay.new()
	for side: float in [-1.0, 1.0]:
		var at := it.touch(Vector3(side * 0.100, 0.795, -0.5), Vector3.BACK, [mask, coat])
		fine.ball(at + Vector3(0, 0, 0.012), Vector3(0.060, 0.056, 0.030), grey(0.98, SHINY))
		fine.ball(at + Vector3(-side * 0.008, 0, -0.012), Vector3(0.020, 0.044, 0.012), grey(0.04, SHINY))
		fine.ball(at + Vector3(-0.012, 0.018, -0.022), Vector3(0.010, 0.010, 0.005), Color(1, 1, 1, SHINY))
		for lift: float in [-0.022, 0.022]:
			fine.pill(Vector3(side * 0.09, 0.685, -0.215), Vector3(side * 0.28, 0.685 + lift, -0.20), 0.0055, grey(0.9, PLAIN))
	fine.ball(Vector3(0, 0.712, -0.238), Vector3(0.026, 0.018, 0.016), grey(0.06, SHINY))
	it.stick(fine, ["head"])
	for side: float in [-1.0, 1.0]:
		var end := "L" if side < 0 else "R"
		it.layer(grey(0.96, CLOTH), 0.016, ["hips", "leg" + end], fur).limb(Vector3(side * 0.100, 0.24, 0), Vector3(side * 0.108, 0.09, 0), 0.085, 0.064)
		it.layer(grey(0.95, PLAIN), 0.015, ["leg" + end]).egg(Vector3(side * 0.112, 0.048, -0.045), Vector3(0.076, 0.050, 0.108))
	var long := it.layer(grey(0.96, CLOTH), 0.016, ["tail"], fur)
	var tip := it.layer(grey(0.95, PLAIN), 0.016, ["tail"])
	var from := Vector3(0, 0.27, 0.12)
	for i in 7:
		var to := Vector3(sin(i * 0.55) * 0.10, 0.29 + 0.05 * i + 0.006 * i * i, 0.12 + 0.075 * (i + 1) - 0.006 * i * i)
		(tip if i == 6 else long).limb(from, to, 0.050 + 0.002 * i, 0.052 + 0.002 * i, 0.01)
		from = to
	return it


func guard() -> Sculpt:
	return _watchman(false)


func guard_asleep() -> Sculpt:
	return _watchman(true)


## A stout man with a moustache, a tie, a badge and a peaked cap.
func _watchman(asleep: bool) -> Sculpt:
	var it := Sculpt.new()
	it.want = 4500
	it.bones = {
		"hips": [Vector3(0, 0.26, 0), Vector3(0, 0.34, 0), 0.17],
		"chest": [Vector3(0, 0.38, 0), Vector3(0, 0.55, 0), 0.17],
		"head": [Vector3(0, 0.62, 0), Vector3(0, 0.95, 0), 0.20],
		"legL": [Vector3(-0.10, 0.24, 0), Vector3(-0.11, 0.05, 0), 0.07],
		"legR": [Vector3(0.10, 0.24, 0), Vector3(0.11, 0.05, 0), 0.07],
	}
	it.zoom = 1.36
	it.move = Vector3(0, -1.475, 0)
	var face := _head(it, false)
	_hair(it, true)
	_features(it, face, true, "asleep" if asleep else "flat")
	var lip := it.layer(grey(0.20, HAIR), 0.012, ["head"])
	lip.limb(Vector3(0.008, 1.632, -0.176), Vector3(0.060, 1.618, -0.146), 0.021, 0.014, 0.004).both()
	lip.limb(Vector3(0.060, 1.618, -0.146), Vector3(0.088, 1.636, -0.120), 0.014, 0.006, 0.004).both()
	var cap := it.layer(grey(0.80, PLAIN), 0.014, ["head"])
	cap.egg(Vector3(0, 1.895, 0.020), Vector3(0.222, 0.062, 0.222))
	cap.limb(Vector3(0, 1.82, 0.015), Vector3(0, 1.845, 0.015), 0.145, 0.135, 0.02)
	cap.block(Vector3(0, 1.62, 0), Vector3(0.4, 0.20, 0.4), 0.0, 0.006).cut()
	var band := it.layer(grey(0.16, SHINY), 0.014, ["head"])
	band.egg(Vector3(0, 1.815, 0.015), Vector3(0.170, 0.026, 0.178))
	band.egg(Vector3(0, 1.800, -0.150), Vector3(0.118, 0.013, 0.092), 0.008)
	it.layer(grey(0.97, SHINY), 0.011, ["head"]).egg(Vector3(0, 1.868, -0.196), Vector3(0.028, 0.032, 0.016))
	it.zoom = 1.0
	it.move = Vector3.ZERO
	var folds := func(p: Vector3) -> float:
		return 0.004 * sin(p.y * 60.0 + 3.0 * sin(p.x * 13.0))
	var coat := it.layer(grey(0.84, PLAIN), 0.016, ["hips", "chest"], folds)
	coat.egg(Vector3(0, 0.44, 0), Vector3(0.225, 0.190, 0.175))
	coat.egg(Vector3(0, 0.33, -0.02), Vector3(0.235, 0.140, 0.190), 0.04)
	coat.limb(Vector3(-0.185, 0.545, 0), Vector3(-0.275, 0.370, -0.03), 0.072, 0.064, 0.02)
	coat.limb(Vector3(0.185, 0.545, 0), Vector3(0.235, 0.450, -0.15), 0.072, 0.064, 0.02)
	coat.limb(Vector3(0.235, 0.450, -0.15), Vector3(0.225, 0.440, -0.20), 0.064, 0.062, 0.01)
	var hands := it.layer(SKIN, 0.014, ["chest"])
	hands.egg(Vector3(-0.285, 0.300, -0.045), Vector3(0.052, 0.065, 0.058))
	hands.egg(Vector3(0.222, 0.438, -0.265), Vector3(0.058, 0.060, 0.056))
	it.layer(grey(0.95, PLAIN), 0.014, ["chest"]).egg(Vector3(0, 0.560, -0.085), Vector3(0.085, 0.070, 0.085))
	var belt := it.layer(grey(0.14, SHINY), 0.014, ["hips"])
	belt.egg(Vector3(0, 0.30, -0.018), Vector3(0.243, 0.150, 0.198))
	belt.block(Vector3(0, 0.52, 0), Vector3(0.5, 0.20, 0.5), 0.0, 0.003).cut()
	belt.block(Vector3(0, 0.07, 0), Vector3(0.5, 0.20, 0.5), 0.0, 0.003).cut()
	var fine := Clay.new()
	fine.ball(Vector3(0, 0.295, -0.215), Vector3(0.036, 0.026, 0.012), grey(0.95, SHINY))
	var tie := it.touch(Vector3(0, 0.56, -0.6), Vector3.BACK, [coat, it.layers[-3]])
	fine.pill(tie, it.touch(Vector3(0, 0.38, -0.6), Vector3.BACK, [coat]), 0.024, grey(0.10, PLAIN))
	fine.ball(it.touch(Vector3(-0.105, 0.505, -0.6), Vector3.BACK, [coat]), Vector3(0.036, 0.042, 0.014), grey(0.98, SHINY))
	it.stick(fine, ["chest"])
	for side: float in [-1.0, 1.0]:
		var end := "L" if side < 0 else "R"
		it.layer(grey(0.66, PLAIN), 0.016, ["hips", "leg" + end], folds).limb(Vector3(side * 0.100, 0.24, 0), Vector3(side * 0.108, 0.09, 0), 0.096, 0.080)
		it.layer(grey(0.18, SHINY), 0.015, ["leg" + end]).egg(Vector3(side * 0.112, 0.050, -0.045), Vector3(0.078, 0.052, 0.118))
	return it


## Somebody seen in the window of a bus, from the chest up; the chin is at 0.
func seated() -> Sculpt:
	var it := Sculpt.new()
	it.want = 1800
	it.move = Vector3(0, -1.60, 0)
	var face := _head(it)
	_hair(it)
	_features(it, face)
	it.move = Vector3.ZERO
	var coat := it.layer(grey(0.62, PLAIN), 0.018)
	coat.egg(Vector3(0, -0.30, 0), Vector3(0.225, 0.155, 0.130))
	return it


## The child of From Here without a head: with the arms up, or a hand at the chin.
func child(glad: bool) -> Sculpt:
	var it := Sculpt.new()
	it.want = 999999
	var folds := func(p: Vector3) -> float:
		return 0.0045 * sin(p.y * 58.0 + 3.0 * sin(p.x * 13.0))
	for side: float in [-1.0, 1.0]:
		it.layer(SKIN, 0.012).limb(Vector3(side * 0.085, 0.24, 0), Vector3(side * 0.092, 0.10, 0), 0.050, 0.044)
		it.layer(grey(0.95, PLAIN), 0.012).limb(Vector3(side * 0.091, 0.125, 0), Vector3(side * 0.092, 0.07, 0), 0.055, 0.054)
		var shoe := it.layer(grey(0.66, SHINY), 0.012)
		shoe.egg(Vector3(side * 0.105, 0.045, -0.05), Vector3(0.072, 0.050, 0.110))
	var shorts := it.layer(grey(0.62, PLAIN), 0.012, [], folds)
	shorts.egg(Vector3(0, 0.300, 0), Vector3(0.175, 0.095, 0.145))
	shorts.limb(Vector3(0.082, 0.27, 0), Vector3(0.092, 0.185, 0), 0.088, 0.090, 0.01).both()
	shorts.block(Vector3(0, 0.07, 0), Vector3(0.4, 0.10, 0.4), 0.0, 0.006).cut()
	var wool := it.layer(grey(0.90, PLAIN), 0.012, [], folds)
	wool.egg(Vector3(0, 0.455, 0), Vector3(0.180, 0.155, 0.145))
	wool.egg(Vector3(0, 0.370, 0), Vector3(0.190, 0.085, 0.155), 0.03)
	var skin := it.layer(SKIN, 0.010)
	skin.limb(Vector3(0, 0.50, 0), Vector3(0, 0.68, 0), 0.065, 0.060)
	# [shoulder, elbow, wrist, which way the fingers point], the right one of the picture first.
	var arms := [[Vector3(-0.150, 0.530, 0), Vector3(-0.285, 0.600, -0.03), Vector3(-0.365, 0.735, -0.05), Vector3(-0.25, 0.97, 0)],
			[Vector3(0.150, 0.530, 0), Vector3(0.285, 0.600, -0.03), Vector3(0.365, 0.735, -0.05), Vector3(0.25, 0.97, 0)]]
	if not glad:
		arms = [[Vector3(-0.150, 0.530, 0), Vector3(-0.250, 0.395, -0.06), Vector3(-0.120, 0.530, -0.215), Vector3(0.35, 0.94, 0)],
				[Vector3(0.150, 0.530, 0), Vector3(0.235, 0.400, -0.06), Vector3(0.020, 0.365, -0.200), Vector3(-1, 0.05, 0)]]
	for arm: Array in arms:
		wool.limb(arm[0], arm[1], 0.066, 0.060, 0.02)
		wool.limb(arm[1], arm[2], 0.060, 0.054, 0.012)
		var way: Vector3 = (arm[3] as Vector3).normalized()
		var palm: Vector3 = arm[2] + way * 0.055
		skin.egg(palm, Vector3(0.046, 0.046, 0.030), 0.01)
		var side := Vector3(way.y, -way.x, 0)
		for i in 4:
			var out := (way + side * (i - 1.5) * (0.28 if glad else 0.08)).normalized()
			skin.limb(palm + side * (i - 1.5) * 0.021, palm + side * (i - 1.5) * 0.021 + out * (0.085 if glad else 0.065), 0.0145, 0.0125, 0.004)
		var inward := 1.0 if palm.x < 0 else -1.0
		skin.limb(palm, palm + (way * 0.5 + side * inward).normalized() * 0.072, 0.017, 0.013, 0.006)
	return it


## Its head, with the middle at 0.
func child_head(glad: bool) -> Sculpt:
	var it := Sculpt.new()
	it.want = 999999
	it.zoom = 1.72
	it.move = Vector3(0, -1.70 * 1.72, 0)
	var face := _head(it, false)
	_hair(it)
	it.layers[-1].ink = grey(0.66, HAIR)  # the room is black
	_features(it, face, true, "open" if glad else "flat")
	return it
