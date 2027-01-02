extends Node2D
## Bend the Light: tap the mirrors to turn them until the beam of the torch
## lights every lamp. Light goes on through a lamp, so one beam can light many.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Save := preload("res://shared/save.gd")
const GridInput := preload("res://shared/grid_input.gd")
const Kit := preload("res://shared/level_kit.gd")
const Logic := preload("res://games/bend_the_light/logic.gd")

const HINT := "TAP A MIRROR TO TURN IT"
const TURN := 0.12  # seconds a mirror takes to come round
const FLASH := 0.3

static var _strip: Texture2D  # light across a beam, and the same lying down
static var _strip_flat: Texture2D
static var _halo: Texture2D

var level := 1
var size := Vector2i(4, 5)
var kind := PackedByteArray()
var turns := PackedByteArray()
var answer := PackedByteArray()
var torch := 0
var way := 0
var lamps: Array = []
var goal := 0
var taps := 0
var hinted := 0
var won := false
var light := {}  # see Logic.trace

var hud := Hud.new()

var _trail: Array = []  # [square, turn before, taps before]
var _shown := -1  # the piece a hint points at
var _spin := {}  # square -> quarter turns still to draw
var _pop := {}  # lamp -> seconds since it came on
var _flash := 0.0
var _moving := true
var _seen := []
var _floor := Node2D.new()
var _grid := GridInput.new()
var _kit := Kit.new()


func _ready() -> void:
	Shapes.prepare(self)
	Shapes.prepare(_floor)
	_paint_light()
	_floor.show_behind_parent = true
	_floor.draw.connect(_draw_floor)
	add_child(_floor)
	hud.setup(self, "bend_the_light", "BEND THE LIGHT", HINT)
	hud.next.connect(func() -> void: deal(level + 1))
	_grid.tapped.connect(func(at: Vector2i) -> void: tap(at.y * size.x + at.x))
	_grid.held.connect(func(at: Vector2i) -> void: tap(at.y * size.x + at.x))
	add_child(_grid)
	_kit.setup(hud, [["Undo", undo, KEY_Z], ["Hint", hint, KEY_H], ["Start over", clear, KEY_R]])
	_kit.finished.connect(_finish)
	add_child(_kit)
	deal(Save.best("bend_the_light") + 1)
	refresh()
	Scenes.set_up(self)


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	var made := Logic.make(level)
	size = made.size
	kind = made.kind
	turns = made.turns
	answer = made.answer
	torch = made.torch
	way = made.way
	lamps = made.lamps
	goal = made.goal
	taps = 0
	hinted = 0
	won = false
	_trail.clear()
	_spin.clear()
	_pop.clear()
	_shown = -1
	_flash = 0.0
	_grid.cells = size
	_grid.cursor = Vector2i(torch % size.x, torch / size.x)
	_kit.reset()
	light = Logic.trace(size, kind, turns, torch, way)
	for lamp: int in light.lit:
		_pop[lamp] = 1.0
	hud.title.text = "ROOM %d     GOAL: %d TAP%s" % [level, goal, "" if goal == 1 else "S"]
	hud.show_hint(_lesson(), 9999.0)
	_count()
	_floor.queue_redraw()


func _lesson() -> String:
	match level:
		1, 2:
			return HINT
		3, 4:
			return "LIGHT EVERY LAMP. LIGHT GOES THROUGH THEM"
		6:
			return "STONES STOP THE LIGHT"
		9:
			return "THIN MIRRORS WORK ON BOTH SIDES"
		12:
			return "GLASS SPLITS THE LIGHT IN TWO"
	return ""


func _count() -> void:
	hud.message.text = "%d of %d lit" % [light.lit.size(), lamps.size()]
	_moving = true


func tap(at: int) -> void:
	if won or not Logic.turnable(kind[at]):
		return
	_trail.append([at, turns[at], taps])
	taps += 1
	_shown = -1
	_turn(at, 1)


func _turn(at: int, by: int) -> void:
	var before: int = light.lit.size()
	var was_met: int = light.met.size()
	turns[at] = posmod(turns[at] + by, Logic.faces(kind[at]))
	_spin[at] = -float(by)
	light = Logic.trace(size, kind, turns, torch, way)
	for lamp: int in _pop.keys():
		if not light.lit.has(lamp):
			_pop.erase(lamp)
	for lamp: int in light.lit:
		if not _pop.has(lamp):
			_pop[lamp] = -0.03 * light.lit[lamp]
	var now: int = light.lit.size()
	if at in light.met:
		_flash = FLASH
	if now == lamps.size():
		_win()
	elif now > before:
		hud.play("good", 0.8 + 0.5 * now / lamps.size())
		hud.buzz(20)
	elif now < before:
		hud.play("tick", 0.7)
		hud.buzz()
	else:
		hud.play("tap", 1.15 if light.met.size() > was_met else 0.9)
		hud.buzz()
	_count()


func _win() -> void:
	won = true
	_shown = -1
	hud.show_hint("", 0.0)
	_kit.celebrate(rating())
	for lamp: int in lamps:
		hud.burst(_centre(lamp), Ui.ACCENT, 8)


func rating() -> int:
	return 3 if hinted == 0 and taps <= goal else 2 if hinted <= 1 and taps <= goal * 2 + 2 else 1


func _finish() -> void:
	hud.cleared(level, Kit.verdict(_kit.stars), "%d tap%s, the goal was %d%s" % [taps, "" if taps == 1 else "s", goal, "" if hinted == 0 else ". %d hint%s" % [hinted, "" if hinted == 1 else "s"]])


func undo() -> void:
	if won or _trail.is_empty():
		return
	var last: Array = _trail.pop_back()
	_shown = -1
	_turn(last[0], last[1] - turns[last[0]])
	taps = last[2]


func clear() -> void:
	if won or _trail.is_empty():
		return
	while not _trail.is_empty():
		var last: Array = _trail.pop_back()
		turns[last[0]] = last[1]
	taps = 0
	_shown = -1
	_spin.clear()
	light = Logic.trace(size, kind, turns, torch, way)
	_pop.clear()
	for lamp: int in light.lit:
		_pop[lamp] = 1.0
	_flash = FLASH
	hud.play("whoosh", 0.8)
	_count()


## The first piece on the way of the light that stands wrong, or -1.
func wrong_one() -> int:
	for at: int in light.met:
		if turns[at] != answer[at]:
			return at
	return -1


## The first press shows a mirror and how it should stand, the second turns it.
func hint() -> void:
	if won:
		return
	if _shown < 0:
		_shown = wrong_one()
		hinted += 1
		hud.play("tick", 1.3)
		hud.show_hint("Turn this one. Hint again to do it", 9999.0)
		_moving = true
		return
	var at := _shown
	_shown = -1
	_trail.append([at, turns[at], taps])
	var by := posmod(answer[at] - turns[at], Logic.faces(kind[at]))
	taps += by
	hud.show_hint("", 0.0)
	_turn(at, by)


func show_how() -> Array:
	var at := wrong_one()
	if at < 0:
		return []
	var list := []
	for i in posmod(answer[at] - turns[at], Logic.faces(kind[at])):
		list.append(_centre(at))
	return list


func advance(delta: float) -> void:
	for at: int in _spin.keys():
		_spin[at] = move_toward(_spin[at], 0.0, delta / TURN * maxf(1.0, absf(_spin[at])))
		if _spin[at] == 0.0:
			_spin.erase(at)
		_moving = true
	for lamp: int in _pop:
		if _pop[lamp] < 0.4:
			_pop[lamp] += delta
			_moving = true
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
		_moving = true
	_kit.advance(delta)


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	var space := _kit.place(hud.area()).grow(-8.0)
	var cell := minf(minf(space.size.x / size.x, space.size.y / size.y), 138.0)
	var board := Rect2(space.get_center() - Vector2(size) * cell / 2.0, Vector2(size) * cell)
	var now := [board, _grid.cursor, _grid.show_cursor]
	if board != _grid.rect:
		_grid.rect = board
		_floor.queue_redraw()
	if now != _seen or _moving:
		_seen = now
		_moving = false
		queue_redraw()


func _centre(at: int) -> Vector2:
	return _grid.rect.position + (Vector2(at % size.x, at / size.x) + Vector2(0.5, 0.5)) * _grid.rect.size.x / size.x


func _unhandled_input(event: InputEvent) -> void:
	_kit.key(event)


# --- Drawing ---

## Soft light fades out from the middle of these small pictures.
static func _paint_light() -> void:
	if _strip != null:
		return
	var across := Image.create_empty(64, 4, false, Image.FORMAT_RGBA8)
	var along := Image.create_empty(4, 64, false, Image.FORMAT_RGBA8)
	for i in 64:
		var off := absf(i - 31.5) / 31.5
		var ink := Color(1, 1, 1, pow(1.0 - off, 2.2))
		for j in 4:
			across.set_pixel(i, j, ink)
			along.set_pixel(j, i, ink)
	var round := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var off := minf(1.0, Vector2(x - 31.5, y - 31.5).length() / 31.5)
			round.set_pixel(x, y, Color(1, 1, 1, pow(1.0 - off, 1.8)))
	_strip = ImageTexture.create_from_image(across)
	_strip_flat = ImageTexture.create_from_image(along)
	_halo = ImageTexture.create_from_image(round)


func _draw_floor() -> void:
	var board := _grid.rect
	var cell := board.size.x / size.x
	Shapes.bar(_floor, board.grow(9.0), 24.0, Color(0.45, 0.45, 0.45))
	Shapes.bar(_floor, board.grow(4.0), 20.0, Color.BLACK)
	for at in kind.size():
		var middle := _centre(at)
		Shapes.tile(_floor, middle, cell - 4.0, 0.14, Color(0.1, 0.1, 0.1) if (at % size.x + at / size.x) % 2 else Color(0.125, 0.125, 0.125))
		if kind[at] == Logic.WALL:
			_draw_stone(middle, cell)
		elif Logic.turnable(kind[at]):
			# The round plate says: this can be turned.
			Shapes.disc(_floor, middle, cell * 0.46, Color(0.34, 0.34, 0.34))
			Shapes.disc(_floor, middle, cell * 0.43, Color(0.19, 0.19, 0.19))


## A block of bricks.
func _draw_stone(at: Vector2, cell: float) -> void:
	var half := cell * 0.43
	var tall := half * 2.0 / 3.0
	for row in 3:
		var top := at.y - half + row * tall
		var cuts := [-half, 0.0, half] if row % 2 == 0 else [-half, -half * 0.5, half * 0.5, half]
		for i in cuts.size() - 1:
			var brick := Rect2(at.x + cuts[i] + 1.5, top + 1.5, cuts[i + 1] - cuts[i] - 3.0, tall - 3.0)
			_floor.draw_rect(brick, Color(0.5, 0.5, 0.5))
			_floor.draw_rect(Rect2(brick.position, Vector2(brick.size.x, 3.0)), Color(0.66, 0.66, 0.66))


func _draw() -> void:
	var cell := _grid.rect.size.x / size.x
	for at in kind.size():
		if Logic.turnable(kind[at]):
			_draw_piece(at, turns[at] + _spin.get(at, 0.0), cell)
	if _shown >= 0:
		var pulse := _centre(_shown)
		Shapes.ring(self, pulse, cell * 0.5, 0.1, Ui.ACCENT)
		_draw_ghost(_shown, cell)
	_draw_light(cell)
	for lamp: int in lamps:
		_draw_lamp(lamp, cell)
	_draw_torch(cell)
	if _grid.show_cursor and not won:
		var frame := _grid.cell_rect(_grid.cursor).grow(-3.0)
		draw_rect(frame, Color.BLACK, false, 12.0)
		draw_rect(frame, Ui.ACCENT, false, 6.0)


## `turn` counts quarter turns from a mirror that looks up and right.
func _draw_piece(at: int, turn: float, cell: float) -> void:
	var middle := _centre(at)
	var along := Vector2.from_angle(PI / 4.0 + turn * PI / 2.0) * cell * 0.38
	var out := along.orthogonal() / along.length()  # the way a mirror looks
	match kind[at]:
		Logic.MIRROR:
			# A solid back, so nobody expects light to bend there.
			var back := -out * cell * 0.3
			Kit.four(self, middle - along, middle + along, middle + along * 0.45 + back, middle - along * 0.45 + back, Color(0.6, 0.6, 0.6))
			Kit.four(self, middle - along * 0.72 - out * cell * 0.1, middle + along * 0.72 - out * cell * 0.1, middle + along * 0.36 + back * 0.78, middle - along * 0.36 + back * 0.78, Color(0.4, 0.4, 0.4))
			draw_line(middle - along - out * cell * 0.045, middle + along - out * cell * 0.045, Color.WHITE, cell * 0.09)
		Logic.DOUBLE:
			draw_line(middle - along * 1.06, middle + along * 1.06, Color.BLACK, cell * 0.25)
			draw_line(middle - along, middle + along, Color.WHITE, cell * 0.19)
			draw_line(middle - along, middle + along, Color(0.3, 0.3, 0.3), cell * 0.06)
		Logic.GLASS:
			var side := out * along.length()
			Kit.four(self, middle - along, middle - side, middle + along, middle + side, Color(0.33, 0.33, 0.33))
			draw_polyline(PackedVector2Array([middle - along, middle - side, middle + along, middle + side, middle - along, middle - side]), Color(0.8, 0.8, 0.8), 4.0)
			for i in 4:
				draw_line(middle + along * (-0.9 + i * 0.5), middle + along * (-0.6 + i * 0.5), Color.WHITE, cell * 0.06)


## How a piece should stand, dotted over it.
func _draw_ghost(at: int, cell: float) -> void:
	var along := Vector2.from_angle(PI / 4.0 + answer[at] * PI / 2.0) * cell * 0.38
	var out := along.orthogonal() / along.length()
	for i in 5:
		var dot := _centre(at) + along * (i / 2.0 - 1.0)
		Shapes.disc(self, dot, cell * 0.07, Color.BLACK)
		Shapes.disc(self, dot, cell * 0.045, Ui.ACCENT)
	if kind[at] == Logic.MIRROR:
		var tip := _centre(at) + out * cell * 0.3
		var wing := along.normalized() * cell * 0.1
		Kit.three(self, tip + out * cell * 0.1, tip - wing, tip + wing, Ui.ACCENT)


func _draw_light(cell: float) -> void:
	var bright := _flash / FLASH
	var glow := Color(Ui.ACCENT, 0.5 + 0.3 * bright)
	var wide := cell * (0.3 + 0.1 * bright)
	var thick := cell * 0.05
	var lines := []
	for ray: Array in light.rays:
		var step := Vector2(Logic.WAYS[ray[1]])
		var from := _centre(ray[0])
		var far: float = ray[2]
		match ray[3]:
			Logic.EMPTY:
				far += 0.48
			Logic.WALL:
				far -= 0.43 if kind[ray[0] + int(step.x + step.y * size.x) * ray[2]] == Logic.WALL else 0.24
			Logic.TORCH:
				far -= 0.35
		lines.append([from, from + step * cell * far, step.x != 0.0])
	for line: Array in lines:
		var rect := Rect2(line[0], Vector2.ZERO).expand(line[1])
		if line[2]:
			draw_texture_rect(_strip_flat, rect.grow_individual(0, wide, 0, wide), false, glow)
		else:
			draw_texture_rect(_strip, rect.grow_individual(wide, 0, wide, 0), false, glow)
	for pair: Array in [[thick, Ui.ACCENT], [thick * 0.4, Ui.ACCENT.lerp(Color.WHITE, 0.7)]]:
		for line: Array in lines:
			draw_rect(Rect2(line[0], Vector2.ZERO).expand(line[1]).grow(pair[0]), pair[1])
	# Where light is stopped it makes a spot.
	for i in lines.size():
		if light.rays[i][3] in [Logic.WALL, Logic.TORCH]:
			_shine(lines[i][1], cell * 0.24, 0.9)


func _shine(at: Vector2, r: float, strong: float) -> void:
	draw_texture_rect(_halo, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(Ui.ACCENT, strong))


func _draw_lamp(at: int, cell: float) -> void:
	var middle := _centre(at)
	var age: float = clampf(_pop.get(at, -1.0) / 0.4, 0.0, 1.0)
	var on: bool = _pop.get(at, -1.0) >= 0.0
	var r := cell * 0.25 * (1.0 + 0.3 * sin(age * PI))
	if on:
		_shine(middle, cell * (0.5 + 0.35 * age), 0.75)
		for i in 8:
			var ray := Vector2.from_angle(PI / 8.0 + i * PI / 4.0)
			draw_line(middle + ray * r * 1.3, middle + ray * r * (1.3 + 0.42 * age), Ui.ACCENT, cell * 0.05)
	# A bulb: glass ball, neck and two rings of its screw.
	var foot := middle + Vector2(0, r * 0.95)
	draw_rect(Rect2(foot + Vector2(-r * 0.62, -r * 0.2), Vector2(r * 1.24, r * 0.82)), Color.BLACK)
	Shapes.disc(self, middle - Vector2(0, r * 0.1), r * 1.16, Color.BLACK)
	draw_rect(Rect2(foot + Vector2(-r * 0.45, -r * 0.1), Vector2(r * 0.9, r * 0.24)), Color.WHITE)
	draw_rect(Rect2(foot + Vector2(-r * 0.34, r * 0.24), Vector2(r * 0.68, r * 0.22)), Color(0.7, 0.7, 0.7))
	var ball := middle - Vector2(0, r * 0.1)
	if on:
		Shapes.disc(self, ball, r, Ui.ACCENT)
		Shapes.disc(self, ball, r * 0.55, Ui.ACCENT.lerp(Color.WHITE, 0.75))
	else:
		Shapes.disc(self, ball, r, Color.WHITE)
		Shapes.disc(self, ball, r * 0.82, Color(0.08, 0.08, 0.08))
		# The cold wire.
		draw_polyline(PackedVector2Array([ball + Vector2(-0.32, 0.7) * r, ball + Vector2(-0.36, -0.1) * r, ball + Vector2(-0.12, 0.2) * r, ball + Vector2(0.12, -0.1) * r, ball + Vector2(0.36, 0.2) * r, ball + Vector2(0.32, 0.7) * r]), Color(0.75, 0.75, 0.75), maxf(3.0, r * 0.12))


func _draw_torch(cell: float) -> void:
	var middle := _centre(torch)
	var on := Vector2(Logic.WAYS[way])
	var side := on.orthogonal()
	var tail := middle - on * cell * 0.42
	var neck := middle + on * cell * 0.04
	var mouth := middle + on * cell * 0.33
	Kit.four(self, tail - side * cell * 0.19, tail + side * cell * 0.19, neck + side * cell * 0.19, neck - side * cell * 0.19, Color.BLACK)
	Kit.four(self, tail + on * 4.0 - side * cell * 0.14, tail + on * 4.0 + side * cell * 0.14, neck + side * cell * 0.14, neck - side * cell * 0.14, Color(0.72, 0.72, 0.72))
	Kit.four(self, neck - side * cell * 0.15, neck + side * cell * 0.15, mouth + side * cell * 0.3, mouth - side * cell * 0.3, Color.WHITE)
	draw_line(mouth - side * cell * 0.33, mouth + side * cell * 0.33, Ui.ACCENT, cell * 0.1)
	# A switch and grooves for the hand.
	Shapes.disc(self, middle - on * cell * 0.06, cell * 0.055, Color.BLACK)
	for i in 3:
		var groove := middle - on * cell * (0.19 + i * 0.07)
		draw_line(groove - side * cell * 0.13, groove + side * cell * 0.13, Color(0.3, 0.3, 0.3), 3.0)
