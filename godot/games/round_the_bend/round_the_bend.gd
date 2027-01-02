extends "res://shared/old_board.gd"
## Round the Bend: step one point, or race along a line and round a corner loop
## to take a piece. The way of every capture is drawn before and after it.

const Scenes := preload("res://shared/stage/scenes.gd")
const Rules := preload("res://games/round_the_bend/rules.gd")
const OUT := [0.0, 0.72, 1.35]  # how far the loops of line 1 and 2 stick out
const BEND := [0.0, 0.55, 1.0]  # and how round they are
const EDGE := Vector2(1.45, 1.45)  # from the corner of the field to the first point

var _tracks := []  # the two tracks -> 24 pieces of line, from each point to the next
var _loops := []  # every loop as one line
var _sheet := Node2D.new()  # the empty board, drawn once and kept
var _sheet_at := Rect2()


func _init() -> void:
	rules = Rules.new()
	field = Vector2(7.9, 7.9)
	man = 0.35
	for i in 36:
		spots.append(EDGE + Vector2(i % 6, i / 6))
	for line in [1, 2]:
		var points := Rules.circuit(line)
		var parts := []
		for i in 24:
			if i % 6 < 5:
				parts.append(PackedVector2Array([spots[points[i]], spots[points[i + 1]]]))
				continue
			var loop := _loop(line, (i / 6 + 1) % 4)
			parts.append(loop)
			_loops.append(loop)
		_tracks.append(parts)


## The loop of a line at the top left corner, turned to one of the four corners.
func _loop(line: int, corner: int) -> PackedVector2Array:
	var e: float = OUT[line]
	var q: float = BEND[line]
	var points := PackedVector2Array([Vector2(line, 0)])
	for bend in [[Vector2(line - q, q - e), 0.0], [Vector2(q - e, q - e), -PI / 2.0], [Vector2(q - e, line - q), -PI]]:
		for i in 9:
			points.append(bend[0] + Vector2.from_angle(bend[1] - PI / 2.0 * i / 8.0) * q)
	points.append(Vector2(0, line))
	for i in points.size():
		for j in corner:
			points[i] = Vector2(5.0 - points[i].y, points[i].x)
		points[i] += EDGE
	return points


func _ready() -> void:
	_sheet.show_behind_parent = true
	_sheet.draw.connect(_draw_sheet)
	add_child(_sheet)
	open_old("round_the_bend", "Round the Bend", "Step one point. Take round a loop",
		"Step to any free point beside you. Take a piece by racing along a line and round a corner loop. "
		+ "Take them all, or have more left at the end.\n"
		+ "Known as Surakarta, after the city in Indonesia.")
	Scenes.set_up(self)


func refresh() -> void:
	super.refresh()
	if _sheet_at != board:
		_sheet_at = board
		_sheet.queue_redraw()


func advise(before: PackedInt64Array, _move: int, side: int) -> void:
	var left: int = Rules.LIMIT - pos[4]
	var took: bool = before[3 - side] != pos[3 - side]
	if over:
		hud.show_hint("", 0.1)
	elif left <= 12:
		hud.show_hint("Counting up in %d moves unless one is taken" % left, 9999.0)
	elif past.size() < 3:
		hud.show_hint("Tap a piece to see where it can go", 9999.0)
	elif _can_take():
		hud.show_hint("Pieces with a thick ring can take one", 9999.0)
	elif not _risk.is_empty():
		hud.show_hint("The sign marks a piece in danger", 9999.0)
	elif past.size() < 16:
		hud.show_hint("Clear a line to a loop to attack", 9999.0)
	else:
		hud.show_hint("", 0.1)
	if took and not over:
		say("%s took one" % side_name(side))


func _can_take() -> bool:
	for from in _legal:
		for to in _legal[from]:
			if owner_at(to) >= 0:
				return true
	return false


func dangers() -> PackedInt32Array:
	var found := PackedInt32Array()
	if not duo and strength == TOP:
		return found
	var side := turn()
	var got := 0
	for from in 36:
		if (pos[3 - side] >> from) & 1:
			got |= Rules.reach(from, pos[3 - side], pos[2 + side])
	for at in 36:
		if (got >> at) & 1:
			found.append(at)
	return found


func victims(move: int) -> PackedInt32Array:
	return PackedInt32Array([move & 63]) if owner_at(move & 63) >= 0 else PackedInt32Array()


func taken(before: PackedInt64Array, move: int, side: int) -> Array:
	return [[move & 63, 1 - side, 0]] if (before[3 - side] >> (move & 63)) & 1 else []


## The shortest way round for a capture, or straight across for a step.
func route(before: PackedInt64Array, move: int) -> PackedVector2Array:
	var from := move >> 6
	var to := move & 63
	var full: int = (before[2] | before[3]) & ~(1 << from)
	if not (full >> to) & 1:
		return super.route(before, move)
	var best := PackedVector2Array()
	var least := 99
	for track in 2:
		var points := Rules.circuit(track + 1)
		for i in 24:
			if points[i] != from:
				continue
			for way in [1, -1]:
				var line := PackedVector2Array([spots[from]])
				var bent := false
				for j in range(1, 25):
					var here := posmod(i + way * j, 24)
					var part: PackedVector2Array = _tracks[track][here - 1 if way == 1 else here]
					bent = bent or part.size() > 2
					if way == 1:
						line.append_array(part.slice(1))
					else:
						var back := part.duplicate()
						back.reverse()
						line.append_array(back.slice(1))
					if (full >> points[here]) & 1:
						if points[here] == to and bent and j < least:
							least = j
							best = line
						break
	return best


func refusal(at: int) -> String:
	if owner_at(at) == turn():
		return "That one is stuck"
	if owner_at(at) >= 0:
		return "Not yours" if _held < 0 else "No clear loop to it"
	return "One step at a time" if _held >= 0 else ""


func score_line() -> String:
	var counts := "%d pieces to %d" % [maxi(plate_score(0), plate_score(1)), mini(plate_score(0), plate_score(1))]
	match rules.why(pos):
		Rules.GONE:
			return "Every piece taken"
		Rules.AGAIN:
			return "The same position came up three times. " + counts
		Rules.QUIET:
			return "Nothing taken for %d moves. " % Rules.LIMIT + counts
	return "No move left. " + counts


func plate_score(side: int) -> int:
	return Rules.count(pos[2 + side])


func plate_unit() -> String:
	return "pieces"


func owner_at(at: int) -> int:
	return 0 if (pos[2] >> at) & 1 else 1 if (pos[3] >> at) & 1 else -1


func _trace(line: PackedVector2Array, ink: Color, wide: float, sheet: CanvasItem = self) -> void:
	var points := PackedVector2Array()
	for at in line:
		points.append(place(at))
	sheet.draw_polyline(points, ink, wide, true)


func _draw_sheet() -> void:
	for i in 6:
		var ink := Ui.DIM if i in [0, 5] else Color(0.5, 0.5, 0.5) if i in [1, 4] else GREY
		var wide := 3.0 if i in [0, 5] else 5.0
		_sheet.draw_line(middle(i), middle(30 + i), ink, wide, true)
		_sheet.draw_line(middle(i * 6), middle(i * 6 + 5), ink, wide, true)
	for i in 8:
		_trace(_loops[i], Color(0.5, 0.5, 0.5) if i < 4 else GREY, 5.0, _sheet)


func draw_ground() -> void:
	# The way of the last capture, then those that can be made now.
	if last >= 0 and _path.size() > 2:
		_trace(_path, Ui.ACCENT if last_side() == 0 else Color.WHITE, 12.0 if _age >= 0.0 else 7.0)
	_draw_ready()
	if _age >= 0.0 or _held < 0:
		return
	var ink := Ui.ACCENT if turn() == 0 else Color.WHITE
	var takes := []
	for to in _legal.get(_held, PackedInt32Array()):
		if owner_at(to) >= 0:
			takes.append(to)
	for to in takes:
		if to == spot or not spot in takes:
			var line := route(pos, _held * 64 + to)
			_trace(line, Color.BLACK, 22.0)
			_trace(line, ink, 13.0 if to == spot or takes.size() == 1 else 8.0)


func draw_targets(targets: PackedInt32Array, side: int, ink: Color, size: float) -> void:
	super.draw_targets(targets, side, ink, size)
	for to in targets:
		if owner_at(to) >= 0:
			Shapes.ring(self, middle(to), size * 1.34, 0.12, ink)


## Pieces that can take something carry a thick ring.
func _draw_ready() -> void:
	if _age >= 0.0 or not can_act():
		return
	for from in _legal:
		if from != _held:
			for to in _legal[from]:
				if owner_at(to) >= 0:
					Shapes.ring(self, middle(from), man * unit() * 1.38, 0.2, Ui.ACCENT if turn() == 0 else Color.WHITE)
					break


## What each side has taken.
func draw_strip(rect: Rect2) -> void:
	var size := rect.size.y * 0.16
	for side in 2:
		for i in 12 - plate_score(1 - side):
			var x := size * (1.4 + (i % 6) * 2.4)
			var at := Vector2(rect.position.x + x if side == 0 else rect.end.x - x, rect.position.y + rect.size.y * (0.3 + 0.42 * (i / 6)))
			draw_man(1 - side, 0, at, size)
