extends Node2D
## Loose Knots: a net of ropes is in a mess. Drag the knots until no two ropes
## cross. A knot looks worried as long as one of its ropes is caught.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Save := preload("res://shared/save.gd")
const Kit := preload("res://shared/level_kit.gd")
const Net := preload("res://games/loose_knots/net.gd")

const HINT := "Drag the knots until no ropes cross"
const KNOT := 31.0
const REACH := 74.0
const SLIDE := 0.3
const KEYS := 380.0

static var _rope: Texture2D

var level := 1
var par := 1
var flat := PackedVector2Array()  # one way to lie without crossings
var places := PackedVector2Array()
var ropes: Array = []
var caught := PackedByteArray()  # ropes that cross or touch something
var worried := PackedByteArray()  # knots with such a rope
var crossings := 0
var moves := 0
var won := false
var hinted := 0

var hud := Hud.new()

var _trail: Array = []  # [places, moves]
var _held := -1
var _from := Vector2.ZERO
var _grip := Vector2.ZERO  # from the finger to the middle of the knot
var _finger := -1
var _by_key := false
var _cursor := 0
var _show_cursor := false
var _shown := []  # [knot, place] of a hint
var _homing := false
var _slide := []  # [knot, from, to, seconds]
var _party := -1.0
var _field := Rect2()
var _moving := true
var _strings := Node2D.new()
var _kit := Kit.new()


func _ready() -> void:
	Shapes.prepare(self)
	Shapes.prepare(_strings)
	_strings.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_strings.show_behind_parent = true
	_strings.draw.connect(_draw_ropes)
	add_child(_strings)
	hud.setup(self, "loose_knots", "LOOSE KNOTS", HINT)
	hud.next.connect(func() -> void: deal(level + 1))
	_kit.setup(hud, [["Undo", undo, KEY_Z], ["Hint", hint, KEY_H], ["Start over", clear, KEY_R]])
	_kit.finished.connect(_finish)
	add_child(_kit)
	deal(Save.best("loose_knots") + 1)
	refresh()
	Scenes.set_up(self)


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	var made := Net.make(level)
	flat = made.flat
	places = made.places
	ropes = made.ropes
	par = made.par + made.par / 4  # a few to spare in the big ones
	moves = 0
	won = false
	hinted = 0
	_trail.clear()
	_held = -1
	_finger = -1
	_by_key = false
	_cursor = 0
	_shown = []
	_homing = false
	_slide = []
	_party = -1.0
	_kit.reset()
	hud.title.text = "NET %d" % level
	_judge()
	_tell()


## Looks which ropes are caught.
func _judge() -> void:
	caught.resize(ropes.size())
	caught.fill(0)
	worried.resize(places.size())
	worried.fill(0)
	crossings = 0
	for i in ropes.size():
		for j in range(i + 1, ropes.size()):
			if Net.cross(places, ropes[i], ropes[j]):
				crossings += 1
				caught[i] = 1
				caught[j] = 1
		for knot in places.size():
			if not knot in ropes[i] and Net.touches(places[knot], places[ropes[i][0]], places[ropes[i][1]]):
				crossings += 1
				caught[i] = 1
				worried[knot] = 1
	for i in ropes.size():
		if caught[i]:
			worried[ropes[i][0]] = 1
			worried[ropes[i][1]] = 1
	hud.message.text = "%d tangle%s" % [crossings, "" if crossings == 1 else "s"] if crossings else "All loose"
	_moving = true


func _tell() -> void:
	if level <= 2 and moves == 0:
		hud.show_hint(HINT, 9999.0)
	elif moves == 0:
		hud.show_hint("Three stars: %d moves" % par, 9999.0)
	else:
		hud.show_hint("%d move%s. Three stars: %d" % [moves, "" if moves == 1 else "s", par], 9999.0)


func grab(knot: int) -> void:
	if won or knot < 0 or _held >= 0:
		return
	_settle()
	_trail.append([places.duplicate(), moves])
	_shown = []
	_held = knot
	_from = places[knot]
	_cursor = knot
	hud.play("tap", 1.1)
	hud.buzz()
	_moving = true


func pull(to: Vector2) -> void:
	if _held < 0:
		return
	to = to.clamp(Vector2(KNOT, KNOT), Net.FIELD - Vector2(KNOT, KNOT))
	if to == places[_held]:
		return
	var before := crossings
	places[_held] = to
	_judge()
	if crossings < before:
		hud.play("tick", 1.6 - minf(crossings, 14.0) * 0.06)


func drop() -> void:
	if _held < 0:
		return
	var knot := _held
	_held = -1
	_finger = -1
	_by_key = false
	_moving = true
	if places[knot].distance_to(_from) < 14.0:
		places = _trail.pop_back()[0]
		_judge()
		return
	moves += 1
	_after()


func _after() -> void:
	_judge()
	_tell()
	if crossings > 0:
		hud.play("tap", 0.8)
		return
	won = true
	_party = 0.0
	hud.show_hint("", 0.0)
	_kit.celebrate(rating())


func rating() -> int:
	if hinted > 2:
		return 1
	return 3 if moves <= par and hinted == 0 else 2 if moves <= par * 2 else 1


func _finish() -> void:
	var detail := "Loose in %d move%s" % [moves, "" if moves == 1 else "s"]
	if _kit.stars < 3:
		detail += ". Three stars: %d, no hints" % par
	hud.cleared(level, Kit.verdict(_kit.stars), detail)


## Moves a knot at once, with a slide to look at.
func move(knot: int, to: Vector2) -> void:
	if won or _held >= 0:
		return
	_settle()
	_trail.append([places.duplicate(), moves])
	_shown = []
	_slide = [knot, places[knot], to, 0.0]
	places[knot] = to
	moves += 1
	hud.play("whoosh", 1.2)
	_after()


func _settle() -> void:
	_slide = []


func undo() -> void:
	_let_go()
	if won or _held >= 0 or _trail.is_empty():
		return
	_settle()
	var kept: Array = _trail.pop_back()
	places = kept[0]
	moves = kept[1]
	_shown = []
	hud.play("tick", 0.7)
	_judge()
	_tell()


func clear() -> void:
	_let_go()
	if won or _held >= 0 or _trail.is_empty():
		return
	places = _trail[0][0]
	moves = 0
	_trail.clear()
	_settle()
	_shown = []
	hud.play("whoosh", 0.8)
	_judge()
	_tell()


## Buttons put down what the keys hold.
func _let_go() -> void:
	if _by_key:
		drop()


## The first press shows a knot and a better place for it, the second moves it.
func hint() -> void:
	_let_go()
	if won or _held >= 0:
		return
	if not _shown.is_empty():
		move(_shown[0], _shown[1])
		return
	hinted += 1
	_settle()
	_shown = better()
	# Nothing helps at once: from now on straight into the flat layout.
	_homing = _homing or _shown[1] == flat[_shown[0]] and _gain(_shown[0], _shown[1], -999) <= 0
	hud.play("tick", 1.3)
	hud.show_hint("Try this knot over there", 9999.0)
	_moving = true


## [knot, place]: the move into the flat layout that frees most. When none of
## those frees anything, places all over the field are tried for the most
## tangled knots. When that fails too, it is the flat layout knot by knot.
func better() -> Array:
	var best := []
	var most := -999
	for knot in places.size():
		if places[knot].distance_to(flat[knot]) > 3.0:
			var gain := _gain(knot, flat[knot], most)
			if gain > most:
				most = gain
				best = [knot, flat[knot]]
	if most > 0 or _homing or best.is_empty():
		return best
	var bad := []
	for knot in places.size():
		if worried[knot]:
			bad.append([-Net.tangles(places, ropes, knot), knot])
	bad.sort()
	for pair: Array in bad.slice(0, 4):
		for i in 24:
			var to := Vector2((i % 4 + 0.5) / 4.0, (i / 4 + 0.5) / 6.0) * Net.FIELD
			var gain := _gain(pair[1], to, maxi(0, most), -pair[0])
			if gain > maxi(0, most):
				most = gain
				best = [pair[1], to]
	return best


## How many tangles a move takes away. Only right when it is more than `most`:
## a worse place is not looked at any longer. `before` is how many the knot has
## now, when that is known.
func _gain(knot: int, to: Vector2, most: int, before := -1) -> int:
	if before < 0:
		before = Net.tangles(places, ropes, knot)
	var kept := places[knot]
	places[knot] = to
	var after := Net.tangles(places, ropes, knot, before - most)
	places[knot] = kept
	return before - after


func advance(delta: float) -> void:
	if not _slide.is_empty():
		_slide[3] += delta
		_moving = true
		if _slide[3] >= SLIDE:
			_slide = []
	if _party >= 0.0 and _party < 1.6:
		_party += delta
		_moving = true
	_kit.advance(delta)


func _process(delta: float) -> void:
	if _held >= 0 and _by_key:
		var way := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		if way != Vector2.ZERO:
			pull(places[_held] + way * KEYS * minf(delta, 0.033))
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	var space := _kit.place(hud.area())
	var by := minf(space.size.x / Net.FIELD.x, space.size.y / Net.FIELD.y)
	var rect := Rect2(space.get_center() - Net.FIELD * by / 2.0, Net.FIELD * by)
	if rect != _field:
		_field = rect
		_moving = true
	if _moving:
		_moving = false
		queue_redraw()
		_strings.queue_redraw()


func to_field(point: Vector2) -> Vector2:
	return (point - _field.position) * Net.FIELD.x / _field.size.x


func to_screen(at: Vector2) -> Vector2:
	return _field.position + at * _field.size.x / Net.FIELD.x


func knot_at(at: Vector2) -> int:
	var best := -1
	var near := REACH
	for knot in places.size():
		# Of two that lie on each other, not the one that was just put there.
		var off := places[knot].distance_to(at) + (14.0 if knot == _cursor else 0.0)
		if off < near:
			near = off
			best = knot
	return best


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_show_cursor = false
		_moving = true
		if event.pressed and _finger == -1:
			drop()  # one held with the keys
			var at := to_field(event.position)
			grab(knot_at(at))
			if _held >= 0:
				_finger = event.index
				_grip = places[_held] - at
		elif not event.pressed and event.index == _finger:
			drop()
	elif event is InputEventScreenDrag and event.index == _finger:
		pull(to_field(event.position) + _grip)
	elif _kit.key(event):
		pass
	elif event.is_action_pressed("ui_accept") and _finger == -1:
		_show_cursor = true
		_moving = true
		if _held >= 0:
			drop()
		else:
			grab(_cursor)
			_by_key = _held >= 0
	elif _held < 0:
		var way := Kit.way(event)
		if way != Vector2i.ZERO:
			_show_cursor = true
			_moving = true
			_cursor = _beside(_cursor, way)


## The next knot that way: near, and not too far to the side.
func _beside(knot: int, way: Vector2) -> int:
	var best := knot
	var least := INF
	for other in places.size():
		var by := places[other] - places[knot]
		var on := by.dot(way)
		if other != knot and on > 1.0:
			var cost := on + absf(by.dot(way.orthogonal())) * 2.0
			if cost < least:
				least = cost
				best = other
	return best


# --- Drawing ---

func _seen(knot: int) -> Vector2:
	if not _slide.is_empty() and _slide[0] == knot:
		return _slide[1].lerp(_slide[2], smoothstep(0.0, SLIDE, _slide[3]))
	if _party >= 0.0:
		var time := clampf((_party - knot * 0.04) / 0.5, 0.0, 1.0)
		return places[knot] - Vector2(0, sin(time * PI) * 26.0)
	return places[knot]


## Twisted rope, made once: slanting strands, darker at the rims.
static func _rope_picture() -> Texture2D:
	if _rope == null:
		var image := Image.create_empty(32, 16, true, Image.FORMAT_RGBA8)
		for y in 16:
			for x in 32:
				var strand := absf(fposmod((x + y * 1.0) / 16.0, 1.0) - 0.5) * 2.0
				var round := 1.0 - pow(absf(y - 7.5) / 8.0, 3.0) * 0.5
				var tone := (0.45 if strand > 0.8 else 1.0) * round
				image.set_pixel(x, y, Color(tone, tone, tone))
		image.generate_mipmaps()
		_rope = ImageTexture.create_from_image(image)
	return _rope


func _draw_ropes() -> void:
	var by := _field.size.x / Net.FIELD.x
	Shapes.bar(_strings, _field.grow(4.0), 30.0, Color(0.09, 0.09, 0.09))
	var picture := _rope_picture()
	# Loose ropes first, so the caught ones lie on top.
	for turn in 2:
		for i in ropes.size():
			if caught[i] != turn:
				continue
			var a := _seen(ropes[i][0])
			var b := _seen(ropes[i][1])
			var ink := Color.WHITE if turn else Color(0.55, 0.55, 0.55)
			if _party >= 0.0:
				ink = Ui.ACCENT
			var length := a.distance_to(b)
			_strings.draw_set_transform(to_screen(a), (b - a).angle(), Vector2(by, by))
			_strings.draw_rect(Rect2(0, -9.5, length, 19), Color(0.09, 0.09, 0.09))
			_strings.draw_texture_rect(picture, Rect2(0, -6.5, length, 13), true, ink)
	_strings.draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	var by := _field.size.x / Net.FIELD.x
	draw_set_transform(_field.position, 0.0, Vector2(by, by))
	if not _shown.is_empty():
		var from := places[_shown[0]]
		var to: Vector2 = _shown[1]
		var way := (to - from).normalized()
		draw_dashed_line(from + way * KNOT, to - way * KNOT, Color.BLACK, 13.0, 18.0)
		draw_dashed_line(from + way * KNOT, to - way * KNOT, Ui.ACCENT, 7.0, 18.0)
		Shapes.disc(self, to, KNOT + 12.0, Color.BLACK)
		Shapes.ring(self, to, KNOT + 8.0, 0.2, Ui.ACCENT)
		Shapes.ring(self, from, KNOT + 14.0, 0.15, Ui.ACCENT)
	for knot in places.size():
		if knot != _held:
			_draw_knot(knot)
	if _show_cursor and not won:
		Shapes.ring(self, places[_cursor], KNOT + 18.0, 0.15, Ui.ACCENT)
	if _held >= 0:
		_draw_knot(_held)


## A round knot with two loose ends for hair.
func _draw_knot(knot: int) -> void:
	var at := _seen(knot)
	var r := KNOT * (1.25 if knot == _held else 1.0)
	var ink := Ui.ACCENT if knot == _held else Color.WHITE
	var droop := 0.35 if worried[knot] else 0.0
	Shapes.disc(self, at, r + 6.0, Color(0.09, 0.09, 0.09))
	for side: float in [-1.0, 1.0]:
		var tip := at + Vector2(side * (0.5 + droop), -1.42 + droop * 1.3) * r
		draw_line(at + Vector2(side * 0.25, -0.8) * r, tip, ink, r * 0.2)
		Shapes.disc(self, tip, r * 0.17, ink)
	Shapes.disc(self, at, r, ink)
	Kit.face(self, at, r, -1.0 if worried[knot] else 1.0, Color.BLACK)
