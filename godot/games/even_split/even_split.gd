extends Node2D
## Even Split: cut an odd shape into equal parts with one swipe. First halves,
## then thirds, then halves that must also share out the berries. Ten shapes,
## and the score is how close you came.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Stars := preload("res://shared/star_row.gd")
const Odd := preload("res://games/even_split/shapes.gd")

enum { HALVES, THIRDS, BERRIES }

const ROUNDS := 10
const PLAN := [HALVES, HALVES, HALVES, THIRDS, HALVES, THIRDS, BERRIES, THIRDS, BERRIES, BERRIES]
const ROOM := Vector2(660, 900)
const MIDDLE := Vector2(330, 420)
const PULL := 60.0  # shortest swipe that cuts
const LEAST := 0.03  # a smaller part is no part
const SHOW := 2.6  # seconds the result stays
const QUICK := 5.0  # seconds for the quick star, and more for thirds
const STAR := 10
const LOST := 10.0  # points for every hundredth of the shape in the wrong part
const BERRY := 20  # points lost for every berry on the wrong side

var rng := RandomNumberGenerator.new()
var score := 0
var round_number := 0  # shapes begun
var kind := HALVES
var shape := PackedVector2Array()
var berries := PackedVector2Array()
var parts: Array = []  # {lines, share, berries, way}
var cuts: Array = []  # lines made: [a, b]
var ideal: Array = []  # what would have been exact, shown afterwards
var got: Array[int] = []  # points of each shape so far
var quick := false  # this shape earned its star
var time := 0.0  # looking at this shape
var showing := 0.0
var over := false

var hud := Hud.new()

var _cut: Array = []
var _finger := -1
var _keyed := false
var _angle := PI / 2.0
var _off := 0.0
var _seen := Rect2()
var _changed := true


func _ready() -> void:
	Shapes.prepare(self)
	hud.setup(self, "even_split", "EVEN SPLIT", "Swipe across: two equal halves")
	restart()
	Scenes.set_up(self)


func restart() -> void:
	score = 0
	round_number = 0
	got.clear()
	over = false
	_next()


func _next() -> void:
	round_number += 1
	kind = PLAN[round_number - 1]
	make()
	parts = [{"lines": [shape], "share": 1.0, "berries": berries.size(), "way": Vector2.ZERO}]
	cuts.clear()
	ideal.clear()
	_cut = []
	_finger = -1
	_keyed = false
	_angle = PI / 2.0
	_off = 0.0
	time = 0.0
	showing = 0.0
	quick = false
	hud.title.text = "Shape %d of %d" % [round_number, ROUNDS]
	hud.message.text = str(score)
	hud.show_hint(["Swipe across: two equal halves", "Two swipes: three equal parts", "Equal halves, and as many berries in each"][kind], 99.0)
	_changed = true


func make() -> void:
	var hard := round_number / float(ROUNDS)
	if round_number == 1:
		shape = Odd.lump(rng, 0.35)
	elif round_number % 2 == 0:
		shape = Odd.cornered(rng, rng.randi_range(0, Odd.CORNERS.size() - 1))
	else:
		shape = Odd.lump(rng, 0.6 + hard * 0.6)
	shape = Odd.settle(shape)
	berries.clear()
	if kind == BERRIES:
		_strew()


## Berries lie so that at least one straight cut is right by both rules: they
## are strewn on both sides of a line that halves the shape.
func _strew() -> void:
	var line := Odd.exact(shape, Vector2.from_angle(rng.randf() * PI), 0.5)
	var each := 2 if round_number < 8 else 3
	var across: Vector2 = (line[1] - line[0]).normalized().orthogonal()
	var have := [0, 0]
	for near: float in [46.0, 38.0, 30.0]:
		for tries in 300:
			var at := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * Odd.SIZE * 1.2
			var off := across.dot(at - line[0])
			var which := int(off > 0.0)
			if have[which] >= each or absf(off) < 26.0 or not Odd.inside(at, shape, 24.0):
				continue
			var free := true
			for other in berries:
				free = free and other.distance_to(at) > near
			if free:
				berries.append(at)
				have[which] += 1
				if have[0] == each and have[1] == each:
					return
	# Too narrow for so many: only the halves count then.
	berries.clear()
	kind = HALVES


## One swipe. False when it does not make a sensible cut.
func slice(a: Vector2, b: Vector2) -> bool:
	if over or showing > 0.0 or a.distance_to(b) < 1.0:
		return false
	var found := []
	for part: Dictionary in parts:
		for which: float in [1.0, -1.0]:
			var lines := Odd.side(part.lines, a, b, which)
			var share := Odd.sum(lines) / Odd.area(shape)
			if share > LEAST:
				found.append({"lines": lines, "share": share, "berries": 0, "way": Vector2.ZERO})
	if found.size() == parts.size():
		hud.play("tick", 0.6)
		hud.show_hint("Swipe right across the shape", 99.0)
		return false
	if found.size() > parts.size() + 1:
		hud.play("tick", 0.6)
		hud.show_hint("The two cuts must not cross", 99.0)
		return false
	parts = found
	cuts.append([a, b])
	for part in parts:
		for berry in berries:
			for line: PackedVector2Array in part.lines:
				part.berries += int(Geometry2D.is_point_in_polygon(berry, line))
		var sum := Vector2.ZERO
		for line: PackedVector2Array in part.lines:
			sum += Odd.middle(line) * Odd.area(line)
		part.way = (sum / Odd.sum(part.lines)).normalized()
	hud.play("whoosh", 1.2)
	hud.buzz(20)
	_cut = []
	if parts.size() < (3 if kind == THIRDS else 2):
		hud.show_hint("One more: halve the larger part", 99.0)
	else:
		_judge()
	_changed = true
	return true


## 100 for an exact cut, less for every hundredth that is in the wrong part.
func points() -> int:
	var wrong := 0.0
	for part in parts:
		wrong += absf(part.share - 1.0 / parts.size()) / 2.0 * 100.0
	var worth := 100.0 - maxf(0.0, wrong - 0.4) * LOST
	if kind == BERRIES:
		worth -= absi(parts[0].berries - parts[1].berries) / 2.0 * BERRY
	return clampi(roundi(worth), 0, 100)


func limit() -> float:
	return QUICK + (3.0 if kind == THIRDS else 2.0 if kind == BERRIES else 0.0)


func _judge() -> void:
	var worth := points()
	quick = time <= limit() and worth >= 50
	got.append(worth)
	score += worth + (STAR if quick else 0)
	hud.score(score)
	showing = SHOW
	if kind != THIRDS:
		var line := Odd.exact(shape, cuts[0][1] - cuts[0][0], 0.5)
		ideal = [line]
	var word := "Exact!" if worth == 100 else "Very close" if worth >= 85 else "Close" if worth >= 60 else "Not quite even"
	hud.show_hint("%s +%d%s" % [word, worth, ", quick +%d" % STAR if quick else ""], 99.0)
	hud.play("great" if worth >= 90 else "good" if worth >= 60 else "tap", 0.8 + worth / 200.0)
	if worth >= 90:
		hud.burst(to_screen(MIDDLE), Ui.ACCENT, 20)


func advance(delta: float) -> void:
	if over:
		return
	if showing > 0.0:
		showing -= delta
		if SHOW - showing < 0.5:
			_changed = true
		if showing <= 0.0:
			if round_number >= ROUNDS:
				over = true
				hud.finish(score)
			else:
				_next()
		return
	if time < limit():
		_changed = true  # the quick star runs out
	time += delta


# --- Input ----------------------------------------------------------------------

func _process(delta: float) -> void:
	delta = minf(delta, 0.033)
	_keys(delta)
	advance(delta)
	refresh()


## Left and right turn the cut, up and down shift it, Space makes it.
func _keys(delta: float) -> void:
	var now := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if now == Vector2.ZERO or showing > 0.0 or over:
		return
	_keyed = true
	var slow := 0.3 if Input.is_key_pressed(KEY_SHIFT) else 1.0
	_angle += now.x * 1.1 * delta * slow
	_off = clampf(_off + now.y * 130.0 * delta * slow, -300.0, 300.0)
	_aim()


func _aim() -> void:
	var way := Vector2.from_angle(_angle)
	var at := Vector2(0, _off) if absf(way.x) > 0.7 else Vector2(_off, 0)
	_cut = [at - way * 300.0, at + way * 300.0]
	_changed = true


func _unhandled_input(event: InputEvent) -> void:
	if showing > 0.0 and showing < SHOW - 0.6 and Ui.is_tap(event):
		showing = 0.001  # on to the next one
		return
	if showing > 0.0 or over:
		return
	if event is InputEventScreenTouch:
		if event.pressed and _finger == -1:
			_finger = event.index
			_keyed = false
			var at := _on_shape(event.position)
			_cut = [at, at]
		elif not event.pressed and event.index == _finger:
			_finger = -1
			if _cut.size() == 2 and _cut[0].distance_to(_cut[1]) > PULL:
				slice(_cut[0], _cut[1])
			_cut = []
		_changed = true
	elif event is InputEventScreenDrag and event.index == _finger and _cut.size() == 2:
		_cut[1] = _on_shape(event.position)
		_changed = true
	elif event.is_action_pressed("ui_accept"):
		if _keyed and _cut.size() == 2:
			slice(_cut[0], _cut[1])
		else:
			_keyed = true
			_aim()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_finger = -1
		_cut = []


func _on_shape(at: Vector2) -> Vector2:
	var field := hud.fit(ROOM)
	return (at - field.position) / field.size.x * ROOM.x - MIDDLE


func to_screen(at: Vector2) -> Vector2:
	var field := hud.fit(ROOM)
	return field.position + at * field.size.x / ROOM.x


# --- Drawing --------------------------------------------------------------------

func refresh() -> void:
	var room := hud.area()
	if room != _seen:
		_seen = room
		_changed = true
	if _changed:
		_changed = false
		queue_redraw()


func _draw() -> void:
	var field := hud.fit(ROOM)
	var by := field.size.x / ROOM.x
	draw_set_transform(field.position + MIDDLE * by, 0.0, Vector2(by, by))
	var apart := 0.0
	if showing > 0.0:
		apart = 20.0 * minf(1.0, (SHOW - showing) / 0.3)
	elif parts.size() > 1:
		apart = 5.0
	for part in parts:
		var off: Vector2 = part.way * apart
		for line: PackedVector2Array in part.lines:
			var moved := line * Transform2D(0.0, -off)
			draw_colored_polygon(moved, Color.WHITE)
			if parts.size() > 1:
				moved.append(moved[0])
				draw_polyline(moved, Color.BLACK, 4.0)
			for berry in berries:
				if Geometry2D.is_point_in_polygon(berry, line):
					Shapes.disc(self, berry + off, 19.0, Color.BLACK)
					Shapes.disc(self, berry + off, 13.0, Ui.ACCENT)
					Shapes.disc(self, berry + off + Vector2(4, -4), 4.0, Color.BLACK)
	if showing > 0.0:
		_draw_result(apart)
	elif _cut.size() == 2 and _cut[0].distance_to(_cut[1]) > 4.0:
		var way: Vector2 = (_cut[1] - _cut[0]).normalized()
		var ready: bool = _cut[0].distance_to(_cut[1]) > PULL
		var mid: Vector2 = _cut[0] + way * way.dot(-_cut[0])
		draw_line(mid - way * 340.0, mid + way * 340.0, Color.BLACK, 14.0)
		draw_dashed_line(mid - way * 340.0, mid + way * 340.0, Ui.ACCENT if ready else Ui.DIM, 6.0, 18.0)
	draw_set_transform(field.position, 0.0, Vector2(by, by))
	_draw_foot()


## What each part got, and dashed the cut that would have been exact.
func _draw_result(apart: float) -> void:
	for line: Array in ideal:
		var way: Vector2 = (line[1] - line[0]).normalized()
		draw_dashed_line(line[0] + way * way.dot(-line[0]) - way * 330.0, line[0] + way * way.dot(-line[0]) + way * 330.0, Color(0.5, 0.5, 0.5), 4.0, 12.0)
	for part in parts:
		var largest: PackedVector2Array = part.lines[0]
		for line: PackedVector2Array in part.lines:
			if Odd.area(line) > Odd.area(largest):
				largest = line
		var at: Vector2 = Odd.middle(largest) + part.way * apart
		if not Geometry2D.is_point_in_polygon(at - part.way * apart, largest):
			at += part.way * 30.0
		var text := "%.1f%%" % (part.share * 100.0)
		Shapes.bar(self, Rect2(at - Vector2(68, 27), Vector2(136, 54)), 20.0, Color.BLACK)
		draw_string(ThemeDB.fallback_font, at + Vector2(-68, 13), text, HORIZONTAL_ALIGNMENT_CENTER, 136, 36, Color.WHITE)
		if kind == BERRIES:
			Shapes.bar(self, Rect2(at + Vector2(-40, 31), Vector2(80, 44)), 18.0, Color.BLACK)
			Shapes.disc(self, at + Vector2(-17, 53), 9.0, Ui.ACCENT)
			draw_string(ThemeDB.fallback_font, at + Vector2(-4, 64), str(part.berries), HORIZONTAL_ALIGNMENT_CENTER, 40, 32, Color.WHITE)


## The quick star with the time it has left, and a bar for each shape done.
func _draw_foot() -> void:
	var left := clampf(1.0 - time / limit(), 0.0, 1.0)
	var at := Vector2(330, 786)
	var alive := left > 0.0 if showing <= 0.0 else quick
	Stars.row(self, at, int(alive), 1, 26.0, Ui.ACCENT if quick else Color.WHITE)
	if showing <= 0.0 and left > 0.0:
		draw_arc(at, 42.0, -PI / 2.0, -PI / 2.0 + TAU * left, 40, Color.WHITE, 6.0)
	for i in ROUNDS:
		var box := Rect2(330.0 + (i - ROUNDS / 2.0) * 58.0 + 5.0, 846.0, 48.0, 44.0)
		Shapes.bar(self, box, 10.0, Color(0.3, 0.3, 0.3) if i != round_number - 1 else Color.WHITE)
		if i < got.size():
			draw_string(ThemeDB.fallback_font, box.position + Vector2(0, 32), str(got[i]), HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 26, Color.WHITE if i != round_number - 1 else Color.BLACK)
