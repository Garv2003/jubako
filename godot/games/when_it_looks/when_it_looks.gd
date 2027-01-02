extends Node3D
## When It Looks: an owl sleeps on a lamp, and four mice creep up to it from
## four sides. Hold to creep, faster the longer you hold. Before the owl looks
## it stirs, and sometimes it only stirs. Whoever still moves when its eyes are
## open goes back to the start. The first to touch the lamp has it: two lamps win.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Seats := preload("res://shared/seats.gd")
const Shapes := preload("res://shared/shapes.gd")
const Thumb := preload("res://shared/thumb.gd")
const Table := preload("res://shared/round_table.gd")

enum { LOBBY, READY, CREEP, WON }
enum { SLEEP, STIR, LOOK }

const GOAL := 2
const ROUNDS := 5
const DAWN := 45.0  # seconds, then the nearest has the lamp
const READY_TIME := 1.4
const REST := 2.4
const SLOW := 0.055  # of the way in a second, at first
const FAST := 0.135
const WARM := 2.2  # seconds of holding until it is fast
const BLINK := 0.2  # the eyes are only opening, nobody is seen yet
const STUN := 0.8  # tumbling home
const STONE := 0.1  # a tenth of the way: one stone
const START := 5.0
const TOUCH := 1.45
const YARD := Vector2(8.9, 9.5)
const TILT := 62.0
const HALF := 4.4  # metres from the middle to the edge of the field

var rng := RandomNumberGenerator.new()
var phase := LOBBY
var round_number := 0
var clock := 0.0  # in this phase
var owl := SLEEP
var owl_clock := 0.0
var lasts := 3.0  # how long the owl stays as it is
var looks := 0  # in this round
var way := PackedFloat32Array([0, 0, 0, 0])  # 0 at the start stone, 1 at the lamp
var from := PackedFloat32Array([0, 0, 0, 0])  # where each starts
var held_for := PackedFloat32Array([0, 0, 0, 0])
var stun := PackedFloat32Array([0, 0, 0, 0])
var winners: Array[int] = []
var facts := {"caught": 0, "rounds": 0, "dawn": 0}

var hud := Hud.new()
var seats := Seats.new()
var thumbs: Array = [Thumb.new(), Thumb.new(), Thumb.new(), Thumb.new()]
var ahead := Table.new()

var _spent: Array[bool] = [false, false, false, false]  # caught, and has not let go since
var _real := false  # it will look after this stir
var _stirred := 0.0  # how long the last stir was
var _fell := PackedFloat32Array([0, 0, 0, 0])  # where a tumble began
var _brave := PackedFloat32Array([0, 0, 0, 0])  # a computer keeps going this long into a stir
var _again := PackedFloat32Array([0, 0, 0, 0])  # and waits this long after it
var _time := 0.0

var _camera := Camera3D.new()
var _view := Rect2()
var _mice: Array[Node3D] = []
var _head := Node3D.new()
var _eyes: Array[Node3D] = []
var _pool: MeshInstance3D
var _rim := Node3D.new()
var _over := Control.new()


func _ready() -> void:
	hud.setup(self, "when_it_looks", "WHEN IT LOOKS", "")
	seats.setup(hud)
	seats.started.connect(_begin)
	_build()
	Shapes.prepare(_over)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_over)
	hud.add_child(_over)
	hud.move_child(_over, 0)
	restart()
	Scenes.set_up(self)


func restart() -> void:
	phase = LOBBY
	owl = SLEEP
	owl_clock = 0.0
	for seat in Seats.COUNT:
		way[seat] = 0.0
		stun[seat] = 0.0
		held_for[seat] = 0.0
	seats.lobby()
	refresh()


## Everybody comes from their own corner, and all ways are equally long.
static func side(seat: int) -> Vector3:
	return Vector3(-1 if seat < 2 else 1, 0, -1 if seat in [1, 2] else 1).normalized()


func _begin() -> void:
	round_number = 0
	facts = {"caught": 0, "rounds": 0, "dawn": 0}
	ahead.begin(seats)
	for seat in Seats.COUNT:
		thumbs[seat].computer(seats.skill())
	_ready_round()


func _ready_round() -> void:
	round_number += 1
	facts.rounds += 1
	phase = READY
	clock = 0.0
	looks = 0
	winners.clear()
	for seat in Seats.COUNT:
		# A lamp costs its owner one stone, so the others catch up.
		from[seat] = STONE * (ahead.steps[seat] - seats.points[seat])
		way[seat] = from[seat]
		stun[seat] = 0.0
		_spent[seat] = false
		held_for[seat] = 0.0
		seats.light(seat, false)
	hud.score("Round %d" % round_number)
	if round_number == 1:
		hud.show_hint("Hold to creep. Let go when the owl wakes", 14.0)
	elif round_number == 2:
		hud.show_hint("A lamp costs you one stone", 6.0)
	_sleep(2.8 if round_number == 1 else rng.randf_range(1.8, 3.2))


func _sleep(seconds: float) -> void:
	owl = SLEEP
	owl_clock = 0.0
	lasts = seconds
	for seat in Seats.COUNT:
		_again[seat] = thumbs[seat].late * rng.randf_range(1.0, 2.6) + 0.1


## The same signs whether it is going to look or not.
func _stir() -> void:
	owl = STIR
	owl_clock = 0.0
	var new := round_number == 1 and looks < 2
	# Never two false ones in a row, or a finger that stays down could get through.
	_real = new or not _real or rng.randf() < 0.6
	lasts = 1.35 if new else rng.randf_range(0.45, 1.15)
	hud.play("tick", 0.6)
	for seat in Seats.COUNT:
		var thumb: Thumb = thumbs[seat]
		_brave[seat] = 0.12 + thumb.late * rng.randf_range(1.0, 2.0) + maxf(0.0, rng.randfn() * 0.25) + (0.45 if thumb.slips(rng) else 0.0)


func _look() -> void:
	owl = LOOK
	owl_clock = 0.0
	_stirred = lasts
	looks += 1
	lasts = rng.randf_range(1.0, 1.9)
	hud.play("open", 0.6)


func advance(delta: float) -> void:
	_time += delta
	if phase == LOBBY:
		return
	clock += delta
	for seat in Seats.COUNT:
		if not seats.human[seat]:
			seats.act(seat, wish(seat, delta))
	match phase:
		READY:
			if clock >= READY_TIME:
				phase = CREEP
				clock = 0.0
				hud.play("tap", 1.2)
		CREEP:
			_watch(delta)
			_creep(delta)
		WON:
			if clock >= REST:
				if seats.points.max() >= GOAL or round_number >= ROUNDS:
					phase = LOBBY
					ahead.after(seats)
					seats.finish()
				else:
					_ready_round()


func _watch(delta: float) -> void:
	owl_clock += delta
	if owl_clock < lasts:
		return
	match owl:
		SLEEP:
			_stir()
		STIR:
			if _real:
				_look()
			else:
				_sleep(rng.randf_range(0.9, 2.6))
		LOOK:
			_sleep(rng.randf_range(1.5, 4.2))


func _creep(delta: float) -> void:
	var sees := owl == LOOK and owl_clock >= BLINK
	var beat := false
	for seat in Seats.COUNT:
		if stun[seat] > 0.0:
			stun[seat] = maxf(0.0, stun[seat] - delta)
			way[seat] = lerpf(from[seat], _fell[seat], stun[seat] / STUN)
			held_for[seat] = 0.0
			_spent[seat] = _spent[seat] and seats.held[seat]
			continue
		if not seats.held[seat]:
			held_for[seat] = 0.0
			_spent[seat] = false
			continue
		if _spent[seat]:
			continue
		if sees:
			_catch(seat)
			continue
		held_for[seat] += delta
		var before := way[seat]
		way[seat] += lerpf(SLOW, FAST, minf(1.0, held_for[seat] / WARM)) * delta
		beat = beat or seats.human[seat] and floori(before / STONE) != floori(way[seat] / STONE)
	if beat:
		hud.play("tick", 1.4)
	for seat in Seats.COUNT:
		if way[seat] >= 1.0:
			winners.append(seat)
	if winners.is_empty() and clock >= DAWN:
		facts.dawn += 1
		var top := 0.05
		for seat in Seats.COUNT:
			top = maxf(top, way[seat])
		for seat in Seats.COUNT:
			if way[seat] >= top - 0.0001:
				winners.append(seat)
		_end()
	elif not winners.is_empty():
		_end()


func _catch(seat: int) -> void:
	facts.caught += 1
	stun[seat] = STUN
	_spent[seat] = true
	_fell[seat] = way[seat]
	hud.play("hit", 1.1)
	hud.shake(6)
	if seats.human[seat]:
		hud.buzz(40)


func _end() -> void:
	phase = WON
	clock = 0.0
	for seat in winners:
		seats.score(seat, 1)
		seats.light(seat)
	var who := " and ".join(winners.map(func(seat: int) -> String: return Seats.NAMES[seat]))
	if winners.is_empty():
		hud.show_hint("Morning! Nobody has it", REST)
		hud.play("bad")
		return
	hud.show_hint("%s %s the lamp" % [who, "touches" if winners.size() == 1 else "touch"], REST)
	hud.play("great", 1.0 + 0.15 * seats.points.max())
	hud.burst(_flat(Vector3(0, 0.7, 0)), Ui.ACCENT, 30)


# --- The computer -----------------------------------------------------------

## Goes while the owl sleeps, stops some time after it stirs, and needs a moment
## to trust it again. It cannot know which stir is a real one.
func wish(seat: int, _delta: float) -> bool:
	if phase != CREEP or stun[seat] > 0.0:
		return false
	match owl:
		SLEEP:
			return owl_clock >= _again[seat]
		STIR:
			return seats.held[seat] and owl_clock < _brave[seat]
	# The eyes are open: those who had not stopped yet let go a little later.
	return seats.held[seat] and owl_clock + _stirred < _brave[seat]


# --- The scene ---------------------------------------------------------------

func _build() -> void:
	Ui.light_scene(self)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_camera.rotation_degrees.x = -TILT
	add_child(_camera)
	var yard := Ui.block(Vector3(YARD.x, 0.1, YARD.y), Ui.paint(Color(0.1, 0.1, 0.1)))
	yard.position.y = -0.3
	add_child(yard)
	# What the owl sees when it looks, with a white edge.
	for side_ in 4:
		var long := side_ % 2 == 0
		var bar := Ui.block(Vector3(YARD.x if long else 0.1, 0.04, 0.1 if long else YARD.y), Ui.paint(Color.WHITE))
		bar.position = [Vector3(0, 0, -YARD.y / 2), Vector3(YARD.x / 2, 0, 0), Vector3(0, 0, YARD.y / 2), Vector3(-YARD.x / 2, 0, 0)][side_]
		_rim.add_child(bar)
	_rim.position.y = -0.2
	add_child(_rim)
	var beam := Ui.paint(Color(1, 1, 1, 0.16))
	beam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pool = Ui.block(Vector3(YARD.x, 0.04, YARD.y), beam)
	_pool.position.y = -0.22
	add_child(_pool)
	# Ten stones on every way.
	var stones := MultiMesh.new()
	stones.transform_format = MultiMesh.TRANSFORM_3D
	var stone := _round(0.13, 0.13, 0.06, null, 16)
	stones.mesh = stone.mesh
	stone.free()
	stones.instance_count = 48
	for seat in Seats.COUNT:
		for i in 12:
			var size := 1.0 if i != 2 else 2.2
			stones.set_instance_transform(seat * 12 + i, Transform3D(Basis.from_scale(Vector3(size, 1, size)), spot(seat, (i - 2) * STONE) + Vector3(0, -0.06, 0)))
	var laid := MultiMeshInstance3D.new()
	laid.multimesh = stones
	laid.material_override = Ui.lit(Color(0.62, 0.62, 0.62))
	add_child(laid)
	_build_lamp()
	_build_owl()
	for seat in Seats.COUNT:
		_mice.append(_make_mouse(seat))


static func spot(seat: int, part: float) -> Vector3:
	return side(seat) * lerpf(START, TOUCH, part)


func _build_lamp() -> void:
	var iron := Ui.lit(Color(0.75, 0.75, 0.75))
	var foot := _round(0.8, 0.95, 0.2, iron, 24)
	foot.position.y = 0.0
	add_child(foot)
	var glass := _round(0.72, 0.72, 0.95, Ui.paint(Ui.ACCENT), 24)
	glass.position.y = 0.55
	add_child(glass)
	for i in 6:
		var bar := Ui.block(Vector3(0.09, 0.95, 0.09), iron)
		bar.position = Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 6.0 + 0.26) * 0.74 + Vector3(0, 0.55, 0)
		add_child(bar)
	var roof := _round(0.5, 0.92, 0.22, iron, 24)
	roof.position.y = 1.1
	add_child(roof)


## Its face is turned up, so it looks the same from every side of the table.
func _build_owl() -> void:
	var body := _sculpted("body", 0.10)
	body.scale = Vector3.ONE * 2.7
	body.position.y = 1.75
	add_child(body)
	_head.position.y = 2.35
	_head.rotation_degrees.x = 90.0 - TILT
	add_child(_head)
	var skull := _sculpted("owl", 0.16)
	skull.basis = Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, PI / 2.0) * Basis.from_scale(Vector3.ONE * 2.75)
	_head.add_child(skull)
	var white := Ui.lit(Color(0.96, 0.96, 0.96))
	var black := Ui.lit(Color(0.02, 0.02, 0.02))
	for x: float in [-1.0, 1.0]:
		var eye := Node3D.new()
		eye.position = Vector3(x * 0.37, 0.70, -0.08)
		var ball := Ui.ball(0.28, white)
		ball.scale = Vector3(1, 0.5, 1)
		eye.add_child(ball)
		var pupil := Ui.ball(0.155, black)
		pupil.scale = Vector3(1, 0.4, 1)
		pupil.position.y = 0.115
		eye.add_child(pupil)
		var spark := Ui.ball(0.045, Ui.paint(Color.WHITE))
		spark.position = Vector3(-0.06, 0.175, -0.06)
		eye.add_child(spark)
		_head.add_child(eye)
		_eyes.append(eye)


## A mesh from tools/yard.gd.
func _sculpted(what: String, edge: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = load("res://games/when_it_looks/%s.res" % what)
	var look := ShaderMaterial.new()
	look.shader = preload("res://shared/people/person.gdshader")
	look.set_shader_parameter("edge", edge)
	node.material_override = look
	return node


## The animal of the seat, on all fours.
func _make_mouse(seat: int) -> Node3D:
	var mouse := Node3D.new()
	var body := _sculpted("creeper%d" % seat, 0.22)
	body.position = Vector3(0, 0.52, -0.30)
	body.scale = Vector3.ONE * 1.5
	mouse.add_child(body)
	mouse.position = spot(seat, 0.0)
	mouse.rotation.y = atan2(side(seat).x, side(seat).z)
	add_child(mouse)
	return mouse


static func _round(top: float, bottom: float, high: float, material: Material, sides: int) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = high
	mesh.radial_segments = sides
	mesh.rings = 1
	node.mesh = mesh
	node.material_override = material
	return node


func _unhandled_input(event: InputEvent) -> void:
	Table.heal(seats, event)


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	_frame()
	for seat in Seats.COUNT:
		var place := spot(seat, way[seat])
		var moving := phase == CREEP and held_for[seat] > 0.0
		if moving:
			place.y = absf(sin(_time * 13.0)) * 0.1
		elif stun[seat] > 0.0:
			place.y = sin(stun[seat] / STUN * PI) * 0.9
		elif phase == WON and seat in winners:
			place.y = absf(sin(clock * 8.0)) * 0.5
		var mouse := _mice[seat]
		if mouse.position != place:
			mouse.position = place
		var turned := atan2(side(seat).x, side(seat).z) + (stun[seat] / STUN * TAU if stun[seat] > 0.0 else 0.0)
		if mouse.rotation.y != turned:
			mouse.rotation.y = turned
	_move_owl()
	_over.queue_redraw()


func _move_owl() -> void:
	var left := 0.1
	var right := 0.1
	var roll := sin(_time * 1.3) * 0.05
	var wide := 0.0
	if owl == STIR and phase == CREEP:
		left = 0.45
		roll = sin(owl_clock * 24.0) * 0.16
	elif owl == LOOK or phase == WON:
		var open := clampf((owl_clock if owl == LOOK and phase == CREEP else clock) / BLINK, 0.0, 1.0)
		left = lerpf(0.45, 1.0, open)
		right = lerpf(0.1, 1.0, open)
		roll = sin(owl_clock * 2.4) * 0.5
		wide = open if phase == CREEP else 0.0
	_eyes[0].scale = Vector3(1, 1, left)
	_eyes[1].scale = Vector3(1, 1, right)
	_head.rotation.y = roll
	_pool.visible = wide > 0.0
	_rim.visible = wide > 0.0
	if wide > 0.0:
		_pool.scale = Vector3(wide, 1, wide)
		_rim.scale = Vector3(wide, 1, wide)


## The yard fills the space between the corners on every screen.
func _frame() -> void:
	var field := seats.field()
	if field == _view:
		return
	_view = field
	var screen := get_viewport().get_visible_rect().size
	var unit := _unit()
	_camera.size = screen.x / unit
	var up := (field.get_center().y - screen.y / 2.0) / unit
	_camera.position = _camera.basis * Vector3(0, up, 25)


func _unit() -> float:
	return minf(_view.size.x, _view.size.y) / 2.0 / HALF


## Where a point of the yard is on the screen.
func _flat(point: Vector3) -> Vector2:
	var tilt := deg_to_rad(TILT)
	return seats.field().get_center() + Vector2(point.x, point.z * sin(tilt) - point.y * cos(tilt)) * _unit()


func _draw_over() -> void:
	if phase == LOBBY:
		return
	for seat in Seats.COUNT:
		# The sign of the seat rides behind it.
		var here := _flat(_mice[seat].position + Vector3(0, 0.3, 0) + side(seat) * 1.45)
		Shapes.disc(_over, here, 17.0, Color.BLACK)
		Seats.symbol(_over, seat, here, 10.0, Color.WHITE)
	if phase == READY:
		var twice := Table.both(seats)
		Table.say(_over, twice, seats.field().get_center(), Vector2(0, 236), "Round %d" % round_number, 52, Color.WHITE)
