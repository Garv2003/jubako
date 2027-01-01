extends Node3D
## Exactly Zero: darts from 101 down to nothing. Hold and drag to aim a hand
## that sways less the longer you wait, until it tires. Let go to throw. More
## than you have left, and the whole turn is void.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Duel := preload("res://shared/duel.gd")
const Turned := preload("res://shared/turned.gd")
const Board := preload("res://games/exact_zero/board.gd")

enum { AIM, FLY, STUCK, CHANGE, ZERO, OVER }

const START := 101
const EXTRA := 25  # to play on from when both reach zero in the same round
const DARTS := 3
const MOST := 12  # rounds; then the lower one wins
const FLY_TIME := 0.3
const STUCK_TIME := 0.75
const CHANGE_TIME := 0.8
const VOID_TIME := 1.5
const ZERO_TIME := 2.0
const SWAY := 0.27  # at first, in board radii
const CALM := 0.105  # at its best
const STEADY := 1.35  # seconds to get there
const TIRED := 3.2  # and after this it grows again
const SLACK := 0.018  # luck in every throw
const LEAST := 0.22  # a shorter touch is no throw
const KEYS := 0.85
const EDGE := 1.27  # of the board; a dart beyond it drops

var rng := RandomNumberGenerator.new()
var phase := AIM
var turn := 0
var first := 1  # who began
var left: Array[int] = [START, START]
var before := START  # at the start of this turn
var darts := DARTS
var number := 1  # of the round
var clock := 0.0
var held := -1.0  # seconds the hand is up; below 0 it is down
var hand := Vector2.ZERO  # in board radii
var landed := Vector2.ZERO
var void_turn := false

var hud := Hud.new()
var duel := Duel.new()
var minds: Array[Dictionary] = [{}, {}]
var _zero := [false, false]
var _phases := Vector4.ZERO
var _finger := -1
var _keyed := false
var _spots := PackedVector2Array()  # where this turn's darts are
var _words: Array[String] = ["", ""]
var _seen := ""
var _camera := Camera3D.new()
var _board := Board.new()
var _sticks: Array[Node3D] = []
var _tints: Array[StandardMaterial3D] = []
var _rings: Array[MeshInstance3D] = []
var _panel := Node2D.new()


func _ready() -> void:
	hud.setup(self, "exact_zero", "EXACTLY ZERO", "")
	duel.setup(self, hud, 1)
	duel.plain = true
	Ui.light_scene(self)
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_camera.near = 0.5
	_camera.far = 20.0
	add_child(_camera)
	add_child(_board)
	_build()
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	layer.add_child(_panel)
	_panel.draw.connect(_draw_panel)
	get_viewport().size_changed.connect(_panel.queue_redraw, CONNECT_DEFERRED)
	restart()
	Scenes.set_up(self)


func _build() -> void:
	_tints = [Ui.paint(Ui.ACCENT), Ui.paint(Color.WHITE)]
	var black := Ui.paint(Color.BLACK)
	# Black shells, seen only from inside, so that they never hide what they edge.
	black.cull_mode = BaseMaterial3D.CULL_FRONT
	var steel := Ui.paint(Color(0.7, 0.7, 0.7))
	for i in DARTS:
		var dart := Node3D.new()
		var body := Ui.block(Vector3(0.036, 0.036, 0.3), steel)
		body.position.z = 0.15
		dart.add_child(body)
		var rim := Ui.block(Vector3(0.066, 0.066, 0.31), black)
		rim.position.z = 0.15
		dart.add_child(rim)
		for k in 2:
			for edge in 2:
				var size := Vector3(0.17 if edge else 0.135, 0.045 if edge else 0.018, 0.1 if edge else 0.11)
				var wing := Ui.block(size, black if edge else _tints[0])
				wing.position.z = 0.33 + (0.0 if edge else 0.012)
				wing.rotation.z = PI / 4.0 + k * PI / 2.0
				dart.add_child(wing)
		add_child(dart)
		_sticks.append(dart)
	# The aim: a ring below, a square above, both with a black edge.
	for side in 2:
		var node := MeshInstance3D.new()
		var frame := TorusMesh.new()
		frame.inner_radius = 0.05
		frame.outer_radius = 0.075
		frame.rings = 24 if side == 0 else 4
		frame.ring_segments = 6
		node.mesh = frame
		node.material_override = _tints[side]
		node.rotation = Vector3(PI / 2.0, 0, 0)
		var edge := MeshInstance3D.new()
		var wide := TorusMesh.new()
		wide.inner_radius = 0.035
		wide.outer_radius = 0.09
		wide.rings = frame.rings
		wide.ring_segments = 6
		edge.mesh = wide
		edge.material_override = black
		edge.position.y = -0.03
		node.add_child(edge)
		add_child(node)
		_rings.append(node)


func restart() -> void:
	first = 1 - first if duel.two else 0
	left = [START, START]
	number = 1
	clock = 0.0
	_zero = [false, false]
	_words = ["", ""]
	_board.rotation.z = 0.0
	minds[1] = mind(lerpf(0.17, 0.01, duel.skill()), lerpf(0.6, 0.0, duel.skill()))
	duel.begin("HOLD AND DRAG TO AIM, LET GO")
	if duel.two or duel.rival > 1:
		hud.show_hint("Hold and drag to aim, let go to throw", 12.0)
	hud.message.text = "Round 1"
	_take_turn(first)


func _take_turn(side: int) -> void:
	turn = side
	before = left[side]
	darts = DARTS
	void_turn = false
	_spots.clear()
	_words[side] = "Last turn! Reach zero too" if _zero[1 - side] else ""
	for dart in _sticks:
		dart.visible = false
	_next_dart()


func _next_dart() -> void:
	phase = AIM
	clock = 0.0
	held = -1.0
	hand = Vector2(0, 0.0)
	_finger = -1
	_keyed = false
	_phases = Vector4(rng.randf(), rng.randf(), rng.randf(), rng.randf()) * TAU
	if not minds[turn].is_empty():
		minds[turn].goal = Vector2.INF
	_board.mark(left[turn], true)
	_seen = ""
	_panel.queue_redraw()


## Which way right and up are for whoever throws.
func facing() -> float:
	return -1.0 if turn == 1 and duel.two else 1.0


## The hand goes up.
func raise() -> void:
	if phase == AIM and held < 0.0:
		held = 0.0
		if turn == 0 or duel.two:
			hud.play("tick", 0.8)


func steer(by: Vector2) -> void:
	if phase == AIM and held >= 0.0:
		hand = (hand + by).limit_length(1.25)


func sway() -> float:
	var calm := lerpf(SWAY, CALM, ease(clampf(held / STEADY, 0.0, 1.0), 0.6))
	return calm + clampf((held - TIRED) / 3.0, 0.0, 1.0) * 0.17


## Where the dart would go if it were thrown now.
func aim() -> Vector2:
	var time := maxf(held, 0.0)
	var off := Vector2(sin(time * 3.1 + _phases.x) + 0.6 * sin(time * 5.3 + _phases.y), sin(time * 3.7 + _phases.z) + 0.6 * sin(time * 4.7 + _phases.w)) / 1.6
	return hand + off * sway()


func throw() -> bool:
	if phase != AIM or held < LEAST:
		held = -1.0 if phase == AIM else held
		return false
	landed = aim() + Vector2(rng.randfn(), rng.randfn()) * SLACK
	phase = FLY
	clock = 0.0
	darts -= 1
	_spots.append(landed)
	duel.hide_switch()
	hud.play("whoosh", 1.2)
	_board.mark(0, false)
	return true


func advance(delta: float) -> void:
	if phase == OVER:
		return
	clock += delta
	match phase:
		AIM:
			if held >= 0.0:
				held += delta
			if turn == 1 and not duel.two:
				think(1, delta)
		FLY:
			if clock >= FLY_TIME:
				_land()
		STUCK:
			if clock >= (VOID_TIME if void_turn else STUCK_TIME):
				if void_turn or darts == 0:
					_end_turn()
				else:
					_next_dart()
		CHANGE:
			if clock >= CHANGE_TIME:
				_take_turn(1 - turn)
		ZERO:
			if clock >= ZERO_TIME:
				_board.rotation.z = 0.0
				_end_turn()


func _land() -> void:
	var worth := Board.value(landed)
	clock = 0.0
	phase = STUCK
	var mine := turn == 0 or duel.two
	hud.buzz(18)
	if worth[0] > left[turn]:
		void_turn = true
		_words[turn] = "%d is too many! Back to %d" % [worth[0], before]
		left[turn] = before
		hud.play("bad", 0.9)
		hud.shake(7)
	elif worth[0] == left[turn]:
		left[turn] = 0
		_zero[turn] = true
		phase = ZERO
		_words[turn] = "Exactly zero!"
		hud.play("great", 1.3)
		hud.shake(10)
		hud.burst(_camera.unproject_position(Vector3(landed.x, landed.y, 0)), Ui.ACCENT, 34)
	else:
		left[turn] -= worth[0]
		_words[turn] = _name(worth) if worth[0] > 0 else "Missed the board"
		if worth[0] == 0:
			hud.play("tick", 0.5)
		elif worth[1] == 3 or worth[2] == 25:
			hud.play("good" if mine else "hit", 1.2)
			hud.burst(_camera.unproject_position(Vector3(landed.x, landed.y, 0)), Color.WHITE, 12)
		else:
			hud.play("hit", 0.9 + worth[0] * 0.02)
	_panel.queue_redraw()


static func _name(worth: Array[int]) -> String:
	if worth[0] == 0:
		return "Beside the board"
	if worth[1] == 1:
		return str(worth[0])
	return "%s %d = %d" % ["Double" if worth[1] == 2 else "Triple", worth[2], worth[0]]


## Both have equally many turns; so whoever began cannot win by that alone.
func _end_turn() -> void:
	if turn == 1 - first:
		if _zero[0] and _zero[1]:
			# Both in the same round: a short game more, and the other one begins.
			left = [EXTRA, EXTRA]
			_zero = [false, false]
			first = 1 - first
			number += 1
			hud.message.text = "Both! 25 more"
			hud.play("good")
			phase = CHANGE
			clock = 0.0
			turn = 1 - first
			_panel.queue_redraw()
			return
		if _zero[0] or _zero[1] or number >= MOST and left[0] != left[1]:
			_finish()
			return
		number += 1
		hud.message.text = "Round %d" % number
	phase = CHANGE
	clock = 0.0
	_panel.queue_redraw()


func _finish() -> void:
	phase = OVER
	_panel.queue_redraw()
	duel.points = [START - left[0], START - left[1]]
	duel.finish()


# --- The computer -----------------------------------------------------------

## A thrower who is not a person: how far off its hand is, and how badly it
## counts. The tests use it for people too.
static func mind(shake: float, silly: float) -> Dictionary:
	return {"shake": shake, "silly": silly, "goal": Vector2.INF, "off": Vector2.ZERO, "when": 0.0}


## The place that promises most for this many left, for a hand this unsteady.
static func best(many: int, spread: float, rng: RandomNumberGenerator) -> Vector2:
	var found := Vector2.ZERO
	var most := -INF
	var tries := PackedVector2Array()
	for i in 14:
		tries.append(Vector2(rng.randfn(), rng.randfn()) * spread)
	for place in Board.places():
		var sum := 0.0
		for by in tries:
			var points := Board.value(place + by)[0]
			if points == many:
				sum += 45.0
			elif points > many:
				sum -= 14.0
			else:
				sum += points
				# Something one dart can end is a good thing to leave.
				var rest := many - points
				sum += 9.0 if rest <= 12 or rest == 25 else 0.0
		if sum > most:
			most = sum
			found = place
	return found


func think(side: int, delta: float) -> void:
	var me: Dictionary = minds[side]
	if phase != AIM or clock < 0.45:
		return
	if me.goal == Vector2.INF:
		if rng.randf() < me.silly:
			# Just at the middle of the board, somewhere.
			me.goal = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 0.8)
		else:
			me.goal = best(left[side], me.shake + CALM * 0.6 + SLACK, rng)
		me.off = Vector2(rng.randfn(), rng.randfn()) * me.shake
		me.when = rng.randf_range(1.35, 2.1)
		raise()
	steer((me.goal + me.off - hand) * minf(1.0, delta * 5.0))
	if held >= me.when:
		throw()


# --- Input ------------------------------------------------------------------

func _process(delta: float) -> void:
	delta = minf(delta, 0.033)
	if phase == AIM and (turn == 0 or duel.two):
		var way := duel.keys(turn)
		if way != Vector2.ZERO and _finger == -1:
			raise()
			_keyed = true
			steer(Vector2(way.x, -way.y) * facing() * KEYS * delta)
	advance(delta)
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if phase != AIM or turn == 1 and not duel.two:
		return
	if event is InputEventScreenTouch:
		# Whoever's turn it is may touch anywhere; the other hand is not asked.
		if event.pressed and _finger == -1:
			_finger = event.index
			_keyed = false
			raise()
		elif not event.pressed and event.index == _finger:
			_finger = -1
			throw()
	elif event is InputEventScreenDrag and event.index == _finger:
		steer(Vector2(event.relative.x, -event.relative.y) * facing() / _unit())
	elif event.is_action_pressed("ui_accept") and _finger == -1:
		if held < 0.0:
			_keyed = true
			raise()
		elif _keyed:
			throw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_finger = -1
		if phase == AIM:
			held = -1.0


## Pixels for one board radius.
func _unit() -> float:
	return minf(hud.area().size.x / 2.6, (hud.area().size.y - 330.0) / 2.6)


# --- Drawing ----------------------------------------------------------------

func refresh() -> void:
	_look()
	var flat := phase == AIM and held >= 0.0
	for side in 2:
		_rings[side].visible = flat and side == turn
	if flat:
		var at := aim()
		_rings[turn].position = Vector3(at.x, at.y, 0.06)
		var name := _name(Board.value(at))
		if name != _seen:
			_seen = name
			_words[turn] = name
			_panel.queue_redraw()
	var used := DARTS - darts
	for i in DARTS:
		var dart := _sticks[i]
		if i >= used:
			dart.visible = false
			continue
		dart.visible = true
		if dart.get_child(3).material_override != _tints[turn]:
			for k: int in [2, 4]:
				dart.get_child(k).material_override = _tints[turn]
		var end := Vector3(_spots[i].x, _spots[i].y, 0.0)
		if i < used - 1:
			dart.position = end
			dart.rotation.x = 0.0
			dart.visible = phase != ZERO and _spots[i].length() < EDGE
			if void_turn and phase == STUCK:
				var gone := maxf(0.0, clock - 0.4 - i * 0.12)
				dart.position += Vector3(0, -gone * gone * 7.0 * facing(), gone * 0.6)
				dart.rotation.x = gone * 5.0 * facing()
			continue
		match phase:
			FLY:
				var share := clock / FLY_TIME
				var from := Vector3(0, -2.2 * facing(), 3.4)
				dart.position = from.lerp(end, share) + Vector3(0, sin(share * PI) * 0.25 * facing(), 0)
				dart.rotation = Vector3(0.25 * (1.0 - share) * facing(), 0, 0)
			STUCK:
				# It shivers; a dart that is too much or beside the board drops off.
				dart.position = end
				dart.rotation.x = sin(clock * 60.0) * 0.12 * maxf(0.0, 1.0 - clock * 5.0)
				if void_turn or landed.length() > EDGE:
					var gone := maxf(0.0, clock - (0.3 if void_turn else 0.0))
					dart.position += Vector3(0, -gone * gone * 7.0 * facing(), gone * 0.6)
					dart.rotation.x = gone * 5.0 * facing()
			ZERO:
				dart.position = end.rotated(Vector3(0, 0, 1), _board.rotation.z)
	if phase == ZERO:
		# The whole board goes round for joy.
		_board.rotation.z = -ease(clampf(clock / 1.5, 0.0, 1.0), -2.2) * TAU * 2.0


func _look() -> void:
	var view := get_viewport().get_visible_rect().size
	var room := hud.area()
	var far := 6.0
	# So many board radii fit across the screen.
	var wide := view.x / _unit()
	_camera.fov = rad_to_deg(2.0 * atan(wide / 2.0 / far))
	var face := facing()
	var low := (room.get_center().y - view.y / 2.0) / _unit() * face
	_camera.position = Vector3(0, low + 1.5 * face, far)
	_camera.v_offset = 0.0
	_camera.h_offset = 0.0
	_camera.look_at(Vector3(0, low, 0), Vector3(0, face, 0))


func _draw_panel() -> void:
	var room := hud.area()
	for side in 2:
		var turned := side == 1 and duel.two
		var at := Vector2(room.get_center().x, room.end.y - 92.0 if side == 0 else room.position.y + 70.0)
		var on := side == turn and phase != OVER
		var up := -1.0 if turned else 1.0
		var tone := (Ui.ACCENT if side == 0 else Color.WHITE) if on else Color(0.6, 0.6, 0.6)
		var name := "You" if side == 0 else "Rival %d" % duel._facing
		if duel.two:
			name = "Your turn" if on else "Wait"
		Turned.say(_panel, turned, at, str(left[side]), 92, tone, 260.0)
		Turned.say(_panel, turned, at + Vector2(-210, 0) * up, name, 32, tone, 200.0)
		Turned.say(_panel, turned, at + Vector2(0, 62) * up, _words[side], 32, Color.WHITE if on else Color(0.6, 0.6, 0.6), 620.0)
		if on:
			# The darts still in hand.
			for i in darts:
				var spot := at + Vector2(170 + i * 38.0, 0) * up
				_panel.draw_line(spot + Vector2(0, -24) * up, spot + Vector2(0, 18) * up, tone, 5.0)
				_panel.draw_line(spot + Vector2(-10, 26) * up, spot + Vector2(0, 8) * up, tone, 5.0)
				_panel.draw_line(spot + Vector2(10, 26) * up, spot + Vector2(0, 8) * up, tone, 5.0)
