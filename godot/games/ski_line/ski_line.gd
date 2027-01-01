extends Node3D
## Ski Line: downhill through the gates. Turning hard costs speed. Passing under
## the flag, right beside a pole, gives speed, and a gate is worth your speed.
## Three fast lanes in a row forgive the next miss.
##
## x is across the slope, `at` is how far down the slope the skier is.

signal exit_requested

const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Tilt := preload("res://shared/tilt.gd")
const Stage := preload("res://shared/stage/lamp_stage.gd")
const Place := preload("res://shared/stage/place.gd")
const Slope := preload("res://games/ski_line/slope.gd")

const GATES := 5
const TREES := 72
const TREES_PER_GATE := 14
const MARKS := 40
const SIGHT := 85.0
const EDGE := 11.0  # gates stay this close to the middle
const MOST_TURN := 0.85  # radians from straight down
const FLAG := 1.0  # width of the fast lane beside each pole
const TRUNK := 0.5
const MISSES := 3
const STREAK := 3  # fast lanes in a row for a free miss
const RUN := 8  # gates of one kind in a row
const MARK := 10  # gates between two bonuses

var rng := RandomNumberGenerator.new()
var x := 0.0
var at := 0.0
var turn := 0.0
var speed := 0.0
var passed := 0
var score := 0
var missed := 0
var chain := 0
var over := false
var saved := false  # the next miss is free
## Nearest first: {x, at, half, left, right, line, paint}
var gates: Array[Dictionary] = []
var trees: Array[Vector2] = []  # x and at
var hud := Hud.new()

var _from := Vector2.ZERO  # the gate behind the skier
var _made := 0
var _next_tree := 0
var _next_mark := 0
var _marked := 0.0
var _tilt := Tilt.new()
var _smooth := 0.0
var _lost := Ui.label("", 28)
var _camera := Camera3D.new()
var _slope := Node3D.new()
var _far := Node3D.new()  # sky and mountains
var _far_flakes := Node3D.new()
var _powder := Place.spray(90, 0.22, Color(1, 1, 1, 0.7))
var _snow := MeshInstance3D.new()
var _lamp := SpotLight3D.new()
var _moon := DirectionalLight3D.new()
var _skier := MeshInstance3D.new()
var _tree_mesh := MultiMesh.new()
var _mark_mesh := MultiMesh.new()
var _shown_speed := -1
var _kind := 0  # of the gates being set now
var _halo := MeshInstance3D.new()


func _ready() -> void:
	add_child(_tilt)
	hud.setup(self, "ski_line", "SKI LINE", "SKI THROUGH THE GATES")
	_lost.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_lost.offset_top = 152
	_lost.offset_bottom = 188
	hud.message.get_parent().add_child(_lost)
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_camera.fov = 56.0
	_camera.rotation_degrees.x = -23.5
	add_child(_camera)
	add_child(_slope)
	_night()
	_many(_mark_mesh, _flat_mesh(0.12, 1.0, 0.2), MARKS, Ui.paint(Color(0.20, 0.20, 0.20)))
	_many(_tree_mesh, Slope.fir(), TREES, Stage.paint(Color.WHITE, 0.3, 0.8, true))
	trees.resize(TREES)
	for i in GATES:
		var paint := Stage.paint(Color.WHITE, 0.0, 0.5, true)
		paint.set_shader_parameter("spots", 0.0)
		var gate := {"paint": paint}
		for side in ["left", "right"]:
			var node := MeshInstance3D.new()
			node.mesh = Slope.gate(1.0 if side == "left" else -1.0, FLAG, Ui.ACCENT)
			node.material_override = paint
			_slope.add_child(node)
			gate[side] = node
		gates.append(gate)
	_skier.mesh = preload("res://shared/people/skier.res")
	var suit := ShaderMaterial.new()
	suit.shader = preload("res://shared/people/person.gdshader")
	suit.set_shader_parameter("tint", Ui.ACCENT)
	_skier.material_override = suit
	add_child(_skier)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.95
	ring.outer_radius = 1.12
	ring.rings = 24
	ring.ring_segments = 4
	_halo.mesh = ring
	_halo.material_override = Ui.paint(Ui.ACCENT)
	_halo.position.y = 0.1
	_halo.hide()
	_skier.add_child(_halo)
	restart()


func restart() -> void:
	x = 0.0
	at = 0.0
	turn = 0.0
	speed = 13.0
	passed = 0
	score = 0
	missed = 0
	chain = 0
	over = false
	saved = false
	_kind = 0
	_made = 0
	_from = Vector2.ZERO
	_smooth = 0.0
	_marked = 0.0
	_shown_speed = -1
	_tilt.calibrate()
	trees.fill(Vector2(0, -1000))
	for i in TREES:
		_tree_mesh.set_instance_transform(i, Transform3D(Basis(), Vector3(0, 0, 1000)))
	for i in MARKS:
		_mark_mesh.set_instance_transform(i, Transform3D(Basis(), Vector3(0, 0, 1000)))
	var before := Vector2.ZERO
	for gate in gates:
		_place(gate, before)
		before = Vector2(gate.x, gate.at)
	_lost.text = ""
	hud.score(0)
	refresh()


static func top_at(number: int) -> float:
	return 38.0 - 23.0 * exp(-number / 45.0)


static func half_at(number: int) -> float:
	return 1.4 + 1.3 * exp(-number / 25.0)


## Sideways distance between gates, as a share of the distance down the slope.
static func swing_at(number: int) -> float:
	return minf(0.12 + number * 0.011, 0.46)


## The clear line through the gates: smooth, straight down at every gate.
static func line_between(a: Vector2, b: Vector2, down: float) -> float:
	return lerpf(a.x, b.x, smoothstep(a.y, b.y, down))


func _place(gate: Dictionary, before: Vector2) -> void:
	var drop := minf(25.0 + _made * 0.18, 38.0)
	var most := drop * swing_at(_made)
	var by := rng.randf_range(0.45, 1.0) * most * (1.0 if _made % 2 == 0 else -1.0)
	if rng.randf() < 0.25:
		by = -by
	# After the first gates the course comes in stretches, so runs differ.
	if _made >= RUN and _made % RUN == 0:
		_kind = (_kind + rng.randi_range(1, 3)) % 4
	match _kind:
		1:  # quick left and right
			by = rng.randf_range(0.8, 1.0) * most * (1.0 if _made % 2 == 0 else -1.0)
		2:  # one long bend
			by = absf(by) * (1.0 if _made / 4 % 2 == 0 else -1.0)
		3:  # nearly straight: time to gain speed
			by *= 0.35
	if absf(before.x + by) > EDGE:
		by = -by
	gate.x = before.x + by
	gate.at = before.y + drop
	gate.half = half_at(_made)
	gate.left.position = Vector3(gate.x - gate.half, 0, -gate.at)
	gate.right.position = Vector3(gate.x + gate.half, 0, -gate.at)
	# Trees never stand on the line between two gates or in the fast lanes.
	var clear: float = gate.half + maxf(2.4 - _made * 0.02, 1.4)
	var here := Vector2(gate.x, gate.at)
	for i in TREES_PER_GATE:
		var spot := Vector2(0, before.y + (i + rng.randf_range(0.1, 0.9)) * drop / TREES_PER_GATE)
		var middle := line_between(before, here, spot.y)
		var side := 1.0 if i % 2 == 0 else -1.0
		spot.x = middle + side * (clear + rng.randf() * rng.randf() * 13.0)
		trees[_next_tree] = spot
		var size := rng.randf_range(0.85, 1.35)
		_tree_mesh.set_instance_transform(_next_tree, Transform3D(
			Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.0, size, 1.0)), Vector3(spot.x, 0, -spot.y)))
		_next_tree = (_next_tree + 1) % TREES
	_made += 1


func advance(delta: float, steer: float) -> void:
	if over:
		return
	turn += (clampf(steer, -1, 1) * MOST_TURN - turn) * minf(1.0, delta * 8.0)
	var top := top_at(passed)
	speed += (top - speed) * delta * (0.7 if speed < top else 0.3)
	speed = maxf(speed - speed * turn * turn * 0.55 * delta, 9.0)
	x += sin(turn) * speed * delta
	at += cos(turn) * speed * delta
	for tree in trees:
		if absf(tree.y - at) < TRUNK and Vector2(x, at).distance_squared_to(tree) < TRUNK * TRUNK:
			_end("TREE")
			return
	if at >= gates[0].at:
		_pass(gates[0])
		if over:
			return
		var gate: Dictionary = gates.pop_front()
		_from = Vector2(gate.x, gate.at)
		_place(gate, Vector2(gates[-1].x, gates[-1].at))
		gates.append(gate)


func _pass(gate: Dictionary) -> void:
	var room: float = gate.half - absf(x - gate.x)
	if room < -0.35:  # brushing a pole still counts
		chain = 0
		if saved:
			saved = false
			hud.play("whoosh", 0.8)
			hud.shake(5)
			hud.show_hint("Missed, but that one was free", 2.0)
			return
		missed += 1
		speed *= 0.8
		_lost.text = "Missed %d of %d" % [missed, MISSES]
		hud.play("bad")
		hud.shake(8)
		if missed >= MISSES:
			_end("3 GATES MISSED")
		return
	passed += 1
	var point := _camera.unproject_position(Vector3(x, 1.0, 0.0))
	if room < FLAG:
		chain += 1
		speed = minf(speed + 3.5, top_at(passed) * 1.45)
		hud.play("good", 1.0 + minf(chain * 0.08, 0.8))
		hud.burst(point)
		hud.buzz()
	else:
		chain = 0
		hud.play("tick", 1.0)
		hud.burst(point, Color.WHITE, 4)
	if chain == STREAK and not saved:
		saved = true
		hud.play("great", 1.1)
	# Worth a tenth of the speed shown, twice that in the fast lane.
	var worth := roundi(kmh() / 10.0) * (2 if chain > 0 else 1)
	score += worth
	hud.score(score)
	if passed % MARK == 0:
		score += MARK
		hud.score(score)
		hud.play("great", 1.0 + minf(passed * 0.005, 0.4))
		hud.burst(point, Ui.ACCENT, 22)
		hud.show_hint("%d gates: +%d" % [passed, MARK], 1.6)
	elif chain == STREAK:
		hud.show_hint("Three fast lanes: the next miss is free", 2.4)
	else:
		hud.show_hint(("FAST LANE  +%d" if chain > 0 else "+%d") % worth, 1.2)


func kmh() -> int:
	return roundi(speed * 3.6)


func _end(why: String) -> void:
	over = true
	hud.shake(16)
	hud.play("hit")
	hud.burst(_camera.unproject_position(Vector3(x, 1.0, 0.0)), Color.WHITE, 24)
	hud.finish(score, why)


## For the hand in shared/ghost.gd.
func show_how() -> Array:
	if _tilt.has_sensor():
		return ["tilt"]
	var at := hud.area().get_center() + Vector2(0, hud.area().size.y * 0.25)
	return [PackedVector2Array([at, at + Vector2(140, 0), at + Vector2(-140, 0)])]


func _process(delta: float) -> void:
	var dt := minf(delta, 0.033)
	_smooth += (_tilt.value.x - _smooth) * minf(1.0, dt * 14.0)
	advance(dt, _smooth)
	refresh()


func refresh() -> void:
	_slope.position.z = at
	_snow.position = Vector3(x, 0, -34.0)
	_snow.material_override.set_shader_parameter("moved", Vector2(0, -at))
	_far_flakes.position.x = x
	# Edges that bite throw snow outwards.
	_powder.emitting = not over and (absf(turn) > 0.18 or speed > 24.0)
	_powder.position = Vector3(x, 0.1, 0.5)
	_powder.direction = Vector3(-signf(turn) * minf(1.0, absf(turn) * 2.5), 0.6, 1.0)
	_powder.initial_velocity_max = 2.0 + speed * 0.14 + absf(turn) * 6.0
	# So far away that they only seem to drift.
	_far.position = Vector3(x * 0.9, -4.0, 0)
	_far.rotation.y = x * 0.002
	_lamp.position = Vector3(x, 11.0, 9.0)
	_moon.shadow_enabled = get_tree().root.scaling_3d_scale > 0.9
	_skier.position.x = x
	_skier.rotation = Vector3(0, -turn, -turn * 0.55)
	_halo.visible = saved
	# A wider view at speed makes it feel fast.
	# In a wide window the height counts, or the score would stand on the snow.
	var view := get_viewport().get_visible_rect().size
	var wide := view.x > view.y * 0.8
	if wide != (_camera.keep_aspect == Camera3D.KEEP_HEIGHT):
		_camera.keep_aspect = Camera3D.KEEP_HEIGHT if wide else Camera3D.KEEP_WIDTH
		_camera.fov = 78.0 if wide else 56.0
	_camera.fov = lerpf(_camera.fov, (76.0 if wide else 54.0) + 9.0 * clampf((speed - 13.0) / 34.0, 0.0, 1.0), 0.05)
	_camera.position = Vector3(x * 0.88 + gates[0].x * 0.12, 7.6, 9.6)
	if kmh() != _shown_speed:
		_shown_speed = kmh()
		hud.title.text = "%d km/h" % _shown_speed
	for i in gates.size():
		# The next gate shines most, so the way is plain.
		gates[i].paint.set_shader_parameter("shine", 0.65 if i == 0 else 0.4 if i == 1 else 0.2)
	for i in TREES:
		# A tree that has been passed would only hide the skier.
		var light := clampf(1.0 + (trees[i].y - at - 1.0) / 5.0, 0.5, 1.0)
		_tree_mesh.set_instance_color(i, Color(light, light, light))
	if at - _marked > 0.8:
		_marked = at
		_mark_mesh.set_instance_transform(_next_mark, Transform3D(Basis(Vector3.UP, -turn), Vector3(x, 0.01, -at)))
		_next_mark = (_next_mark + 1) % MARKS


## Snow under the moon, a lamp that goes with the skier, and dark further down.
func _night() -> void:
	var world := WorldEnvironment.new()
	var look := Environment.new()
	look.background_mode = Environment.BG_COLOR
	look.background_color = Color.BLACK
	look.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	look.ambient_light_color = Color.WHITE
	look.ambient_light_energy = 0.12
	look.fog_enabled = true
	look.fog_mode = Environment.FOG_MODE_DEPTH
	look.fog_light_color = Color(0.16, 0.16, 0.16)
	look.fog_depth_begin = 24.0
	look.fog_depth_end = SIGHT + 6.0
	look.fog_depth_curve = 1.3
	world.environment = look
	add_child(world)
	_moon.rotation_degrees = Vector3(-38, -48, 0)
	_moon.light_energy = 0.42
	_moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_moon.directional_shadow_max_distance = 48.0
	add_child(_moon)
	_lamp.rotation_degrees.x = -33.0
	_lamp.spot_range = 70.0
	_lamp.spot_angle = 30.0
	_lamp.spot_attenuation = 0.3
	_lamp.light_energy = 0.9
	add_child(_lamp)
	_far.add_child(Place.sky(Vector3(0.27, 0.16, -1.0)))
	_far.add_child(Place.mountains(95.0, 230.0, 68.0))
	add_child(_far)
	var plane := PlaneMesh.new()
	plane.size = Vector2(130, 100)
	_snow.mesh = plane
	_snow.material_override = Place.snow(Color(0.50, 0.50, 0.50))
	var flakes := Place.drift(Vector3(26, 14, 34), 130, Vector3(0.8, -1.8, 5.0), 0.07)
	flakes.position = Vector3(0, 5, -8)
	_far_flakes.add_child(flakes)
	add_child(_far_flakes)
	_powder.position = Vector3(0, 0.1, 0.5)
	_powder.emitting = false
	add_child(_powder)
	_snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_snow)


func _many(many: MultiMesh, mesh: Mesh, count: int, paint: Material) -> void:
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = mesh
	many.instance_count = count
	for i in count:
		many.set_instance_color(i, Color.WHITE)
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = paint
	# Its own bounds are only worked out now and then, and these always show.
	node.custom_aabb = AABB(Vector3(-1e6, -10, -1e6), Vector3(2e6, 20, 2e6))
	_slope.add_child(node)


## Two flat strips on the snow, `apart` from the middle; one if that is 0.
static func _flat_mesh(wide: float, long: float, apart: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in ([-apart, apart] if apart > 0.0 else [0.0]):
		var a := Vector3(side - wide / 2, 0, -long / 2)
		var b := Vector3(side + wide / 2, 0, -long / 2)
		for point in [a, b, b + Vector3.BACK * long, a, b + Vector3.BACK * long, a + Vector3.BACK * long]:
			tool.set_color(Color.WHITE)
			tool.add_vertex(point)
	return tool.commit()
