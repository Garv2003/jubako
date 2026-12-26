extends "res://shared/board_duel.gd"
## What the old boards share: pieces on points or squares that are picked up and
## put down by tap or drag, marks for where they may go and what they would take,
## a warning sign, pieces that slide along a path, a strip under the board and
## one extra button there when a game wants it.
##
## A move is from * 64 + to. HAND as `from` lays a new piece, TAKE lifts a rival's.
## A game sets `spots` and `field`, then fills in the functions at the end.

const HAND := 63
const TAKE := 62
const POP := 0.16  # how long a captured piece takes to shrink
const GREY := Color(0.68, 0.68, 0.68)

var spots := PackedVector2Array()  # places in steps from the top left corner
var field := Vector2(7, 7)  # size of the board in steps
var man := 0.38  # radius of a piece in steps
var strip_tall := 0.9  # height of the strip under the board in steps
var extra: Button

var _legal := {}  # from -> the places it can go
var _held := -1
var _risk := PackedInt32Array()  # places that carry the warning sign
var _age := -1.0
var _took := 0.0  # how long the slide lasts
var _path := PackedVector2Array()  # what the piece slides along
var _runner := -1  # the place it slides to
var _gone := []  # [place, side, kind] of what was taken
var _landed := true
var _flash := 0.0


## `about` is the help text on the pause panel: the aim, and where the game is from.
func open_old(id: String, title: String, hint: String, about: String) -> void:
	hud.show_hint(about)
	extra = _make_button("", _press_extra)
	open_duel(id, title, hint)


func _press_extra() -> void:
	if _has_extra() and not hud.is_open():
		hud.play("tap")
		pushed()


func proportions() -> Vector2:
	return field + Vector2(0, strip_tall + 0.06)


func unit() -> float:
	return board.size.x / field.x


func place(at: Vector2) -> Vector2:
	return board.position + at * unit()


func middle(spot_number: int) -> Vector2:
	return place(spots[spot_number])


func strip() -> Rect2:
	var tall := strip_tall * unit()
	return Rect2(board.position.x, board.end.y - tall, board.size.x, tall)


func _has_extra() -> bool:
	return offer() != ""


func refresh() -> void:
	super.refresh()
	var text := offer()
	if text != extra.text:
		extra.text = text
		dirty = true
	extra.visible = text != ""
	var row := strip()
	var wide := minf(row.size.x, 330.0)
	extra.size = Vector2(wide, minf(row.size.y - 6.0, 92.0))
	extra.position = Vector2(row.get_center().x - wide / 2.0, row.position.y + 3.0)


func turned() -> void:
	_legal.clear()
	_held = -1
	_risk.clear()
	var side := turn()
	if side < 0:
		return
	if is_human(side):
		for move in rules.moves(pos):
			var from: int = move >> 6
			if not _legal.has(from):
				_legal[from] = PackedInt32Array()
			_legal[from].append(move & 63)
		if _legal.size() == 1:
			_held = _legal.keys()[0]
		_risk = dangers()


func played(before: PackedInt64Array, move: int, side: int) -> void:
	_runner = move & 63
	_gone = taken(before, move, side)
	_landed = false
	_age = 0.0
	_path = route(before, move)
	var long := 0.0
	for i in range(1, _path.size()):
		long += _path[i].distance_to(_path[i - 1])
	_took = clampf(long * 0.085, 0.14, 1.1) if long > 0.0 else 0.1
	if move >> 6 == TAKE:
		_runner = -1
		_took = 0.0
	advise(before, move, side)


func busy() -> bool:
	return _age >= 0.0 or _flash > 0.0


func animate(delta: float) -> void:
	_flash -= delta
	if _age < 0.0:
		return
	_age += delta
	if _age >= _took and not _landed:
		_landed = true
		if _gone.is_empty():
			hud.play("tap", 1.0 if last_side() == 0 else 0.8)
		else:
			hud.play("hit", 1.0 if last_side() == 0 else 0.8)
			for one in _gone:
				hud.burst(middle(one[0]), Ui.ACCENT if one[1] == 0 else Color.WHITE, 10)
		landed()
	if _age >= _took + (POP if not _gone.is_empty() else 0.0):
		_clear()


func last_side() -> int:
	return rules.turn(past[-1][0]) if not past.is_empty() else 0


func settle() -> void:
	_flash = 0.0
	_clear()


func _clear() -> void:
	_age = -1.0
	_runner = -1
	_gone = []
	_landed = true
	dirty = true


func spot_at(at: Vector2) -> int:
	var best := -1
	var gap := 0.62 * unit()
	for i in spots.size():
		var away := middle(i).distance_to(at)
		if away < gap:
			gap = away
			best = i
	return best


func first_spot() -> int:
	for from in _legal:
		return from if from < spots.size() else _legal[from][_legal[from].size() / 2]
	return spots.size() / 2


## The nearest place that way, and past the bottom row the extra button.
func arrow(from: int, way: Vector2i) -> int:
	if from >= spots.size():
		if way != Vector2i.UP:
			return from
		var low := 0
		for i in spots.size():
			if spots[i].y - absf(spots[i].x - field.x / 2.0) * 0.1 > spots[low].y - absf(spots[low].x - field.x / 2.0) * 0.1:
				low = i
		return low
	var best := from
	var least := 99.0
	for i in spots.size():
		var off := spots[i] - spots[from]
		var along := off.dot(Vector2(way))
		var across := absf(off.dot(Vector2(-way.y, way.x)))
		if along > 0.1 and along + across * 2.2 < least and across < along * 3.1:
			least = along + across * 2.2
			best = i
	if best == from and way == Vector2i.DOWN and _has_extra():
		return spots.size()
	return best


## Also the start of a drag: letting go on a target makes the move.
func pressed(at: int) -> void:
	if at < spots.size() and _legal.has(at) and at != _held:
		_held = at
		dirty = true
		hud.play("tick")


func choose(at: int) -> void:
	if at >= spots.size():
		_press_extra()
	elif _held >= 0 and at in _legal[_held]:
		commit(_held * 64 + at)
	elif not _legal.has(at):
		hud.play("tick", 0.6)
		if _held < 0:
			_flash = 0.5
		var why := refusal(at)
		if why != "":
			say(why, 1.8)


# Drawing

func draw_board() -> void:
	draw_ground()
	var side := turn()
	var ink := Ui.ACCENT if side == 0 else Color.WHITE
	var size := man * unit()
	if last >= 0 and _age < 0.0:
		if last >> 6 < spots.size():
			Shapes.ring(self, middle(last >> 6), size * 0.45, 0.25, GREY)
		if last >> 6 != TAKE and (last & 63) < spots.size():
			Shapes.ring(self, middle(last & 63), size * 1.2, 0.1, GREY)
	for one in _gone:
		var left := clampf(1.0 - (_age - _took) / POP, 0.05, 1.0)
		draw_man(one[1], one[2], middle(one[0]), size * left)
	var targets: PackedInt32Array = _legal.get(_held, PackedInt32Array())
	var ready := _age < 0.0 and not targets.is_empty()
	for i in spots.size():
		var owner := owner_at(i)
		if owner < 0 or i == _runner:
			continue
		if _legal.has(i) and _age < 0.0:
			var wide := 0.2 if i == _held or _flash > 0.0 else 0.1
			Shapes.ring(self, middle(i), size * (1.32 if i == _held else 1.24), wide, ink)
		draw_man(owner, kind_at(i), middle(i), size * (1.06 if i == _held else 1.0))
	if ready:
		draw_targets(targets, side, ink, size)
	if _runner >= 0:
		draw_man(owner_at(_runner), kind_at(_runner), place(_along(clampf(_age / _took, 0.0, 1.0))), size * 1.08)
	if _age < 0.0:
		for at in _risk:
			draw_warning(middle(at) + Vector2(1, -1) * size * (0.78 if owner_at(at) >= 0 else 0.0), size * 0.42)
	draw_strip(strip())
	draw_over()
	if keys and spot >= 0 and _bar < 0:
		if spot >= spots.size():
			draw_cursor(Rect2(extra.position, extra.size).grow(9.0))
		else:
			draw_cursor(Rect2(middle(spot) - Vector2.ONE * unit() * 0.48, Vector2.ONE * unit() * 0.96))


func draw_targets(targets: PackedInt32Array, side: int, ink: Color, size: float) -> void:
	var aimed := spot in targets
	for to in targets:
		var at := middle(to)
		var free := owner_at(to) < 0
		if _held == TAKE and to != spot:
			Shapes.ring(self, at, size * 1.3, 0.15, ink)
			continue
		if to == spot and free:
			Shapes.ring(self, at, size, 0.1, ink)
			draw_man(side, held_kind(), at, size * 0.72)
		elif free and _held == HAND and victims(_held * 64 + to).is_empty():
			Shapes.disc(self, at, size * 0.22, ink)
		elif free:
			mark_free(at, size, ink, not victims(_held * 64 + to).is_empty())
		if not aimed or to == spot:
			for victim in victims(_held * 64 + to):
				draw_cross(middle(victim), size, owner_at(victim))


## A place the piece can go: a ring with a dot, or with a cross if it takes something.
func mark_free(at: Vector2, size: float, ink: Color, takes := false) -> void:
	size *= 1.3 if takes else 1.0
	Shapes.disc(self, at, size * 0.62, Color.BLACK)
	Shapes.ring(self, at, size * 0.56, 0.2, ink)
	if not takes:
		Shapes.disc(self, at, size * 0.2, ink)
		return
	for way in [Vector2(1, 1), Vector2(1, -1)]:
		draw_line(at - way * size * 0.22, at + way * size * 0.22, ink, size * 0.13)


## A piece that the move would take is crossed out.
func draw_cross(at: Vector2, size: float, owner: int) -> void:
	var arm := size * 0.95
	for way in [Vector2(1, 1), Vector2(1, -1)]:
		draw_line(at - way * arm, at + way * arm, Color.BLACK, size * 0.42)
	for way in [Vector2(1, 1), Vector2(1, -1)]:
		draw_line(at - way * arm * 0.92, at + way * arm * 0.92, Color.WHITE if owner == 0 else Ui.ACCENT, size * 0.18)


## A triangle with a stroke and a dot: look out.
func draw_warning(at: Vector2, size: float) -> void:
	draw_colored_polygon(_triangle(at, size * 1.45), Color.BLACK)
	draw_colored_polygon(_triangle(at, size), Color.WHITE)
	draw_line(at + Vector2(0, -size * 0.45), at + Vector2(0, size * 0.12), Color.BLACK, size * 0.24)
	draw_rect(Rect2(at + Vector2(-size * 0.12, size * 0.27), Vector2.ONE * size * 0.24), Color.BLACK)


func _triangle(at: Vector2, size: float) -> PackedVector2Array:
	return PackedVector2Array([at + Vector2(0, -size), at + Vector2(size, size * 0.72), at + Vector2(-size, size * 0.72)])


## The place on the path after this share of it.
func _along(part: float) -> Vector2:
	if _path.size() < 2:
		return spots[_runner]
	var long := 0.0
	for i in range(1, _path.size()):
		long += _path[i].distance_to(_path[i - 1])
	var left := long * part
	for i in range(1, _path.size()):
		var step := _path[i].distance_to(_path[i - 1])
		if left <= step and step > 0.0:
			return _path[i - 1].lerp(_path[i], left / step)
		left -= step
	return _path[-1]


## A row of small pieces, faint after the first `count`, starting at `at`.
func draw_row(side: int, kind: int, at: Vector2, count: int, total: int, radius: float, step: float) -> void:
	for i in total:
		var spot_here := at + Vector2(i * step, 0)
		if i < count:
			draw_man(side, kind, spot_here, radius)
		else:
			Shapes.disc(self, spot_here, radius * 0.25, Ui.DIM)


# For the game to fill in

## Whose piece stands on a place, or -1.
func owner_at(_at: int) -> int:
	return -1


## What kind of piece it is, for draw_man().
func kind_at(_at: int) -> int:
	return 0


## The kind of the piece in hand.
func held_kind() -> int:
	return kind_at(_held) if _held < spots.size() else 0


## A ring hides the lines under it.
func draw_piece(side: int, at: Vector2, radius: float) -> void:
	if side == 1:
		Shapes.disc(self, at, radius * 0.9, Color.BLACK)
	super.draw_piece(side, at, radius)


func draw_man(side: int, _kind: int, at: Vector2, radius: float) -> void:
	draw_piece(side, at, radius)


## Places of the pieces a move would take, shown before it is made.
func victims(_move: int) -> PackedInt32Array:
	return PackedInt32Array()


## [place, side, kind] of what a move took.
func taken(_before: PackedInt64Array, _move: int, _side: int) -> Array:
	return []


## What the piece slides along, in steps.
func route(_before: PackedInt64Array, move: int) -> PackedVector2Array:
	if move >> 6 >= spots.size():
		return PackedVector2Array()
	return PackedVector2Array([spots[move >> 6], spots[move & 63]])


## Places to mark with the warning sign for the person to move.
func dangers() -> PackedInt32Array:
	return PackedInt32Array()


func advise(_before: PackedInt64Array, _move: int, _side: int) -> void:
	pass


func landed() -> void:
	pass


## Why a place cannot be chosen, or nothing.
func refusal(_at: int) -> String:
	return ""


func draw_ground() -> void:
	pass


func draw_strip(_rect: Rect2) -> void:
	pass


func draw_over() -> void:
	pass


## What the extra button says, or nothing to hide it.
func offer() -> String:
	return ""


## The extra button was pressed.
func pushed() -> void:
	pass


## For matches where the two sides differ: whoever began now plays the other part.
func swap_sides() -> void:
	starter = 1 - starter
	deal()
