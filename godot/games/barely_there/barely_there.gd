extends Node2D
## Barely There: two people in a dark room, and neither can be seen. You show for
## a moment when you throw, bump into something, sneeze or stand in the light.
## Count your steps, or you will not know where you are yourself.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Duel := preload("res://shared/duel.gd")
const Shapes := preload("res://shared/shapes.gd")
const Turned := preload("res://shared/turned.gd")
const Room := preload("res://games/barely_there/room.gd")
const Guess := preload("res://games/barely_there/guess.gd")

const FIRST_TO := 4
const STEP := 0.27
const READY := 1.7  # both are seen this long at first
const SHOW := 0.85
const GLIMPSE := 0.4  # for a near miss
const COOL := 1.3  # between two throws
const FAST := 12.0  # tiles a second for a ball
const PRINT_EVERY := 3
const PRINT_TIME := 1.9
const SNEEZE := 4.5  # seconds of standing still
const LIGHT_TIME := 7.0  # from wall to wall
const LIGHT_WIDE := 0.9
const LIGHTS_ON := 45.0  # then nobody is hidden any more
const REST := 2.6
const TAP_TIME := 0.3
const AGAIN := 0.42  # held this long, a swipe goes on walking
const PUSH := 36.0  # finger travel for the first step

var rng := RandomNumberGenerator.new()
var over := false
var room := Room.new()
var at: Array[Vector2i] = [Vector2i.ZERO, Vector2i.ZERO]
var from: Array[Vector2i] = [Vector2i.ZERO, Vector2i.ZERO]
var face: Array[Vector2i] = [Vector2i(0, -1), Vector2i(0, 1)]
var moved: Array[float] = [9.0, 9.0]  # since the last step began
var shown: Array[float] = [0.0, 0.0]  # seconds still to be seen
var cool: Array[float] = [0.0, 0.0]
var balls: Array[Dictionary] = []  # {at, way, from, gone}
var prints: Array[Dictionary] = []  # {at, way, side, age}
var clock := 0.0
var rest := 0.0
var hit := -1  # who was hit last
var rounds := 0

var hud := Hud.new()
var duel := Duel.new()
var minds: Array[Guess] = [Guess.new(), Guess.new()]
var _still: Array[float] = [0.0, 0.0]
var _steps: Array[int] = [0, 0]
var _want: Array[Vector2i] = [Vector2i.ZERO, Vector2i.ZERO]  # one step asked for
var _bump: Array[float] = [9.0, 9.0]
var _paths: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array()]
var _say: Array[String] = ["", ""]
var _said: Array[float] = [9.0, 9.0]
var _tick := 0.0
var _fingers := {}
var _way: Array[Vector2i] = [Vector2i.ZERO, Vector2i.ZERO]  # held now
var _holding: Array[float] = [0.0, 0.0]
var _splats: Array[Dictionary] = []


func _ready() -> void:
	hud.setup(self, "barely_there", "BARELY THERE", "")
	duel.setup(self, hud, FIRST_TO)
	Shapes.prepare(self)
	restart()
	Scenes.set_up(self)


func restart() -> void:
	over = false
	rounds = 0
	_fingers.clear()
	tune(minds[1], lerpf(0.75, 0.1, duel.skill()), lerpf(0.34, 0.24, duel.skill()), lerpf(0.09, 0.005, duel.skill()), lerpf(0.7, 0.04, duel.skill()))
	duel.begin("SWIPE TO WALK, TAP TO THROW")
	if duel.two:
		hud.show_hint("Swipe to walk, tap to throw", 14.0)
	_round()


static func tune(mind: Guess, ponder: float, sure: float, muddle: float, blur: float) -> void:
	mind.ponder = ponder
	mind.sure = sure
	mind.muddle = muddle
	mind.blur = blur


func _round() -> void:
	room.build(rng)
	var x := rng.randi_range(1, Room.WIDE - 2)
	at = [Vector2i(x, Room.TALL - 1), Vector2i(Room.WIDE - 1 - x, 0)]
	from = at.duplicate()
	face = [Vector2i(0, -1), Vector2i(0, 1)]
	moved = [9.0, 9.0]
	shown = [READY, READY]
	cool = [READY, READY]
	_still = [0.0, 0.0]
	_steps = [0, 0]
	_want = [Vector2i.ZERO, Vector2i.ZERO]
	_said = [9.0, 9.0]
	balls.clear()
	prints.clear()
	_splats.clear()
	for side in 2:
		_paths[side] = PackedVector2Array([Vector2(at[side])])
		minds[side].begin(at[side], at[1 - side])
	clock = 0.0
	rest = 0.0
	hit = -1
	rounds += 1
	if rounds == 2:
		hud.show_hint("Stay out of the light", 5.0)


## The column of light, in tiles, or -9 while there is none.
func light() -> float:
	if rounds < 2 or clock < READY:
		return -9.0
	var way := 1.0 if rounds % 2 == 0 else -1.0
	var share := pingpong((clock - READY) / LIGHT_TIME + 0.5, 1.0)
	return (Room.WIDE - 1) * (share if way > 0.0 else 1.0 - share)


func lit(side: int) -> bool:
	return absf(at[side].x - light()) < 0.5 + LIGHT_WIDE / 2.0 - 0.12


func visible_now(side: int) -> bool:
	return shown[side] > 0.0 or clock >= LIGHTS_ON or lit(side) or rest > 0.0


## The tile a ball has to meet.
func body(side: int) -> Vector2i:
	return from[side] if moved[side] < STEP * 0.4 else at[side]


## One step. Into something hard it is a bump, and everybody sees it.
func walk(side: int, way: Vector2i) -> bool:
	if over or rest > 0.0 or moved[side] < STEP or way == Vector2i.ZERO:
		return false
	face[side] = way
	_still[side] = 0.0
	moved[side] = 0.0
	from[side] = at[side]
	var to := at[side] + way
	if to == at[1 - side]:
		_reveal(1 - side, SHOW)
		_cry(1 - side, "Oof!")
	if to == at[1 - side] or not room.is_free(to):
		_reveal(side, SHOW)
		_cry(side, "Bonk!")
		_bump[side] = 0.0
		hud.play("hit", 1.2 if side == 0 else 0.9)
		hud.buzz(25)
		return false
	at[side] = to
	_paths[side].append(Vector2(to))
	_steps[side] += 1
	hud.play("tick", 0.9 if side == 0 else 0.6)
	if _steps[side] % PRINT_EVERY == 0:
		prints.append({"at": to, "way": way, "side": side, "age": 0.0})
		minds[1 - side].saw(to)
	return true


## Throws straight ahead, the way of the last step.
func throw(side: int) -> bool:
	if over or rest > 0.0 or cool[side] > 0.0 or clock < 0.3:
		return false
	cool[side] = COOL
	_still[side] = 0.0
	_reveal(side, SHOW)
	balls.append({"at": Vector2(body(side)), "way": face[side], "from": side, "gone": 0.0, "near": false})
	hud.play("whoosh", 1.2 if side == 0 else 0.9)
	return true


func _reveal(side: int, seconds: float) -> void:
	shown[side] = maxf(shown[side], seconds)
	minds[1 - side].saw(at[side])
	minds[side].me = at[side]


func _cry(side: int, text: String) -> void:
	_say[side] = text
	_said[side] = 0.0


func advance(delta: float) -> void:
	if over:
		return
	for side in 2:
		_said[side] += delta
		_bump[side] += delta
	for splat in _splats:
		splat.age += delta
	if rest > 0.0:
		rest -= delta
		if rest <= 0.0:
			if duel.done():
				over = true
				duel.finish()
			else:
				_round()
		return
	clock += delta
	if clock >= LIGHTS_ON and clock - delta < LIGHTS_ON:
		hud.show_hint("Lights on", 3.0)
		hud.play("good")
	for step in prints:
		step.age += delta
	if not prints.is_empty() and prints[0].age > PRINT_TIME:
		prints.pop_front()
	_tick += delta
	var beat := _tick >= STEP
	if beat:
		_tick -= STEP
	for side in 2:
		moved[side] += delta
		cool[side] -= delta
		shown[side] -= delta
		if beat:
			minds[1 - side].spread(room)
		if visible_now(side):
			minds[1 - side].saw(at[side])
			minds[side].me = at[side]
		elif beat and light() >= 0.0:
			minds[1 - side].not_in(roundi(light()))
		_still[side] += delta
		if _still[side] > SNEEZE:
			_still[side] = 0.0
			_reveal(side, SHOW)
			_cry(side, "Achoo!")
			hud.play("bad", 1.6)
		if _want[side] != Vector2i.ZERO and moved[side] >= STEP:
			walk(side, _want[side])
			_want[side] = Vector2i.ZERO
	if not duel.two:
		think(1, delta)
	_fly(delta)


func _fly(delta: float) -> void:
	for ball: Dictionary in balls.duplicate():
		var left := FAST * delta
		while left > 0.0:
			var by := minf(left, 0.25)
			left -= by
			ball.at += Vector2(ball.way) * by
			ball.gone += by
			var tile := Vector2i(Vector2(ball.at).round())
			var other: int = 1 - ball.from
			if not room.is_free(tile):
				balls.erase(ball)
				_splats.append({"at": ball.at - Vector2(ball.way) * 0.3, "age": 0.0})
				hud.play("tap", 0.6)
				break
			if tile == body(other) or tile == at[other] and moved[other] > STEP * 0.2:
				balls.erase(ball)
				_hit(other)
				return
			# A ball that passes the next tile makes anybody jump.
			var off := body(other) - tile
			if not ball.near and absi(off.x) + absi(off.y) == 1 and off.x * ball.way.x + off.y * ball.way.y == 0:
				ball.near = true
				_reveal(other, GLIMPSE)
				_cry(other, "Eek!")
				hud.play("tick", 2.0)


func _hit(side: int) -> void:
	hit = side
	rest = REST
	_said = [9.0, 9.0]
	duel.point(1 - side)
	hud.play("bad" if side == 0 and not duel.two else "great")
	hud.shake(9)
	hud.buzz(50)
	hud.burst(_on_screen(Vector2(at[side])), Color.WHITE, 30)


# --- The computer -----------------------------------------------------------

func think(side: int, delta: float) -> void:
	var mind := minds[side]
	mind.wait -= delta
	if rest > 0.0 or clock < 0.6 or moved[side] < STEP or mind.wait > 0.0:
		return
	if cool[side] <= 0.0 and mind.chance(room, mind.me, face[side]) > mind.sure:
		throw(side)
		mind.steps = 0
		mind.wait = mind.ponder * 0.5
		return
	if mind.steps <= 0:
		mind.way = mind.choose(room, rng, shown[side] > -0.8)
		mind.steps = rng.randi_range(1, 2)
		mind.wait = mind.ponder * rng.randf_range(0.5, 1.5)
		if mind.wait > 0.05:
			return
	mind.steps -= 1
	if mind.way == Vector2i.ZERO:
		return
	if walk(side, mind.way):
		if rng.randf() >= mind.muddle:
			mind.me += mind.way
	else:
		mind.steps = 0


# --- Input ------------------------------------------------------------------

func _process(delta: float) -> void:
	for side in 2 if duel.two else 1:
		_hold(side, delta)
	for finger in _fingers.values():
		finger.age += delta
	advance(minf(delta, 0.033))
	refresh()


## One swipe or key press is one step. Held down, it goes on after a moment.
func _hold(side: int, delta: float) -> void:
	var way := _straight(duel.keys(side), 0.5)
	for finger in _fingers.values():
		if finger.side == side and finger.used:
			way = finger.way
	if way != _way[side]:
		_way[side] = way
		_holding[side] = 0.0
		if way != Vector2i.ZERO:
			_want[side] = way
	elif way != Vector2i.ZERO:
		_holding[side] += delta
		if _holding[side] > AGAIN and moved[side] >= STEP:
			_want[side] = way


static func _straight(by: Vector2, least: float) -> Vector2i:
	if by.length() < least:
		return Vector2i.ZERO
	return Vector2i(int(signf(by.x)), 0) if absf(by.x) > absf(by.y) else Vector2i(0, int(signf(by.y)))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_fingers[event.index] = {"side": duel.side_at(event.position), "from": event.position, "at": event.position, "age": 0.0, "used": false, "way": Vector2i.ZERO}
		elif _fingers.has(event.index):
			var finger: Dictionary = _fingers[event.index]
			_fingers.erase(event.index)
			if not finger.used and finger.age < TAP_TIME:
				throw(finger.side)
	elif event is InputEventScreenDrag and _fingers.has(event.index):
		var finger: Dictionary = _fingers[event.index]
		finger.at = event.position
		var way := _straight(finger.at - finger.from, PUSH)
		if way != Vector2i.ZERO:
			if way != finger.way:
				# A new way counts at once, even while the finger stays down.
				finger.way = way
				finger.used = true
				_want[finger.side] = way
			finger.from = finger.at - Vector2(way) * PUSH
	elif event is InputEventKey and duel.two:
		if event.pressed and not event.echo:
			if event.physical_keycode in [KEY_Q, KEY_E, KEY_SPACE]:
				throw(1)
			elif event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SHIFT]:
				throw(0)
	elif event.is_action_pressed("ui_accept"):
		throw(0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_fingers.clear()


# --- Drawing ----------------------------------------------------------------

func refresh() -> void:
	queue_redraw()


func _floor() -> Rect2:
	var all := hud.area()
	var cell := minf(all.size.x / Room.WIDE, (all.size.y - 150.0) / Room.TALL)
	var size := Vector2(Room.WIDE, Room.TALL) * cell
	return Rect2(all.get_center() - size / 2.0, size)


func _on_screen(tile: Vector2) -> Vector2:
	var floor := _floor()
	return floor.position + (tile + Vector2(0.5, 0.5)) * floor.size.x / Room.WIDE


func _draw() -> void:
	var floor := _floor()
	var cell := floor.size.x / Room.WIDE
	var bright := clock >= LIGHTS_ON or rest > 0.0
	var beam := light()
	if beam >= -1.0 and not bright:
		var x := _on_screen(Vector2(beam, 0)).x
		var wide := cell * LIGHT_WIDE
		var left := maxf(x - wide / 2.0, floor.position.x)
		draw_rect(Rect2(left, floor.position.y, minf(x + wide / 2.0, floor.end.x) - left, floor.size.y), Color(0.3, 0.3, 0.3))
	for x in Room.WIDE:
		for y in Room.TALL:
			draw_rect(Rect2(_on_screen(Vector2(x, y)) - Vector2(4, 4), Vector2(8, 8)), Color(0.5, 0.5, 0.5) if bright else Color(0.36, 0.36, 0.36))
	draw_rect(floor.grow(6.0), Color.WHITE, false, 6.0)
	for pillar in room.pillars:
		var spot := _on_screen(Vector2(pillar))
		Shapes.tile(self, spot, cell * 0.9, 0.2, Color.WHITE)
		Shapes.tile(self, spot, cell * 0.66, 0.2, Color.BLACK)
	for step in prints:
		_draw_print(step, cell)
	if rest > 0.0:
		_draw_paths()
	for side in 2:
		_draw_one(side, cell)
	for ball in balls:
		var spot := _on_screen(ball.at)
		Shapes.disc(self, spot, 21.0, Color.BLACK)
		Shapes.disc(self, spot, 16.0, Color.WHITE)
	for splat in _splats:
		if splat.age < 0.45:
			for i in 7:
				Shapes.disc(self, _on_screen(splat.at) + Vector2.from_angle(i * TAU / 7.0) * (8.0 + splat.age * 90.0), 7.0 * (1.0 - splat.age / 0.45), Color.WHITE)
	for side in 2:
		if _said[side] < 0.9 and rest <= 0.0:
			var spot := _on_screen(Vector2(at[side]))
			var turned := side == 1 and duel.two
			var by := Vector2(0, cell * 0.78 * (1.0 if turned else -1.0))
			spot += by
			if spot.y < floor.position.y:
				spot -= by * 2.0
			elif spot.y > floor.end.y:
				spot -= by * 2.0
			spot.x = clampf(spot.x, floor.position.x + 70.0, floor.end.x - 70.0)
			draw_rect(Rect2(spot - Vector2(66, 24), Vector2(132, 48)), Color.BLACK)
			Turned.say(self, turned, spot, _say[side], 34, Color.WHITE, 200.0)
	_draw_words(floor)


func _draw_words(floor: Rect2) -> void:
	for side in 2:
		var turned := side == 1
		if turned and not duel.two:
			break
		var y := floor.end.y + 42.0 if side == 0 else floor.position.y - 42.0
		var text := ""
		if rest > 0.0:
			text = "Snowman!" if hit == side else "Splat! Got you"
		elif clock < READY and rounds == 1:
			text = "Remember where you are" if side == 0 else "Swipe to walk, tap to throw"
		Turned.say(self, turned, Vector2(floor.get_center().x, y), text, 34, Ui.ACCENT if side == 0 else Color.WHITE)


## Small feet: round ones below, square ones above.
func _draw_print(step: Dictionary, cell: float) -> void:
	var tone := Color.WHITE * (1.0 - pow(step.age / PRINT_TIME, 2.0))
	tone.a = 1.0
	var way := Vector2(step.way)
	var across := way.orthogonal()
	for i in 2:
		var spot: Vector2 = _on_screen(Vector2(step.at)) + across * (i * 2 - 1) * cell * 0.13 + way * (i * 2 - 1) * cell * 0.12
		if step.side == 0:
			Shapes.disc(self, spot, cell * 0.09, Color(Ui.ACCENT * tone, 1.0))
		else:
			draw_rect(Rect2(spot - Vector2.ONE * cell * 0.08, Vector2.ONE * cell * 0.16), tone)


## After a hit everybody sees how both walked.
func _draw_paths() -> void:
	for side in 2:
		var path := _paths[side]
		var tone := Ui.ACCENT if side == 0 else Color(0.75, 0.75, 0.75)
		var off := Vector2(5, 5) * (side * 2 - 1)
		for i in range(maxi(1, path.size() - 16), path.size()):
			draw_line(_on_screen(path[i - 1]) + off, _on_screen(path[i]) + off, tone, 5.0)


func _draw_one(side: int, cell: float) -> void:
	if not visible_now(side):
		return
	var share := 1.0
	if rest <= 0.0 and clock < LIGHTS_ON and not lit(side):
		share = clampf(shown[side] / 0.3, 0.0, 1.0)
	var spot := _on_screen(Vector2(from[side]).lerp(Vector2(at[side]), clampf(moved[side] / STEP, 0.0, 1.0)))
	var way := Vector2(face[side])
	if _bump[side] < 0.2:
		spot += way * cell * 0.25 * sin(_bump[side] / 0.2 * PI)
	if rest > 0.0 and hit == side:
		_draw_snowman(spot, cell, side)
		return
	var tone := Color((Ui.ACCENT if side == 0 else Color.WHITE) * share, 1.0)
	if side == 0:
		Shapes.disc(self, spot, cell * 0.42, Color.BLACK)
		Shapes.disc(self, spot, cell * 0.36, tone)
	else:
		Shapes.tile(self, spot, cell * 0.8, 0.2, Color.BLACK)
		Shapes.tile(self, spot, cell * 0.68, 0.2, tone)
	# Eyes, and a nose that points where a ball would go.
	for i in 2:
		Shapes.disc(self, spot + way * cell * 0.1 + way.orthogonal() * (i * 2 - 1) * cell * 0.14, cell * 0.065, Color.BLACK)
	draw_line(spot + way * cell * 0.4, spot + way * cell * 0.58, tone, 8.0)


## Three balls of snow, a hat and a silly face.
func _draw_snowman(spot: Vector2, cell: float, side: int) -> void:
	var grow := minf(1.0, (REST - rest) * 4.0)
	draw_set_transform(spot, (PI if side == 1 and duel.two else 0.0) + sin((REST - rest) * 9.0) * 0.12, Vector2.ONE * cell / 90.0 * (0.6 + grow * 0.75))
	Shapes.disc(self, Vector2(0, 22), 44.0, Color.BLACK)
	Shapes.disc(self, Vector2(0, 22), 38.0, Color.WHITE)
	Shapes.disc(self, Vector2(0, -26), 32.0, Color.BLACK)
	Shapes.disc(self, Vector2(0, -26), 27.0, Color.WHITE)
	for x: float in [-10.0, 10.0]:
		Shapes.disc(self, Vector2(x, -30), 4.0, Color.BLACK)
	draw_line(Vector2(0, -22), Vector2(20, -18), Color.BLACK, 6.0)
	for y: float in [10.0, 26.0]:
		Shapes.disc(self, Vector2(0, y), 4.0, Color.BLACK)
	draw_rect(Rect2(-29, -54, 58, 8), Color.BLACK)
	draw_rect(Rect2(-24, -52, 48, 7), Ui.ACCENT if side == 0 else Color.WHITE)
	draw_rect(Rect2(-17, -76, 34, 26), Ui.ACCENT if side == 0 else Color.WHITE)
	draw_set_transform(Vector2.ZERO)
