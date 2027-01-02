extends Node2D
## Winding Words: draw a line through neighbouring letters to spell a word. The
## letters used vanish and new ones fall in. Burning letters eat their way down
## a row with every word; one left at the bottom ends the run. Short words bring
## more fire, long ones put it out. There is no clock.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Words := preload("res://shared/dictionary.gd")
const Themes := preload("res://games/word_search/themes.gd")

const HINT := "Draw a line through letters to spell"
const SIZE := 6
const NOWHERE := Vector2i(-1, -1)
const BAR := 96.0
const VOWELS := {"E": 12.0, "A": 9.0, "I": 7.5, "O": 8.0, "U": 3.5}
const REST := {"T": 6.0, "N": 5.5, "R": 6.0, "S": 5.0, "L": 5.0, "D": 4.0, "G": 3.0, "P": 3.0, "M": 3.0, "H": 3.0, "B": 2.5,
	"C": 3.0, "F": 2.0, "W": 2.0, "Y": 2.0, "K": 1.8, "V": 1.0, "QU": 0.4, "J": 0.4, "X": 0.4, "Z": 0.4}
const POINTS := [0, 0, 0, 3, 6, 12, 20, 32, 50]
const HEAT := [0, 0, 0, 3, 2, 1, 0, 0, 0]
const FALL := 9.0  # rows a second

var rng := RandomNumberGenerator.new()
var score := 0
var turns := 0
var over := false
var tiles := {}  # cell -> {letter, hot, drop: rows still to fall}
var path: Array[Vector2i] = []
var best_word := ""
var words := {}  # easy words on the board now -> their path
var hinted := ""  # shown by a hint, worth nothing

var hud := Hud.new()

var _heat := 0
var _owed := 0  # burning letters still to fall
var _search := SIZE * SIZE  # the next cell to look for words from
var _typed := ""
var _finger := -1
var _moved := false
var _added := false  # the press put a letter on the line
var _cursor := NOWHERE
var _show: Array[Vector2i] = []  # what a hint points at
var _gone: Array = []  # [cell, seconds left] of letters just used
var _flash := 0.0
var _falling := false
var _changed := true
var _seen := Rect2()
var _board := Rect2()
var _tiles := Node2D.new()
var _hint := _make_button("Hint", hint)
var _send := _make_button("Send", send)
var _font: Font

static var _parts := {}  # every beginning of an easy word


func _ready() -> void:
	Shapes.prepare(self)
	Shapes.prepare(_tiles)
	_font = ThemeDB.fallback_font
	_tiles.show_behind_parent = true
	_tiles.draw.connect(_draw_tiles)
	add_child(_tiles)
	hud.setup(self, "winding_words", "WIND A WORD", HINT)
	restart()
	refresh()
	Scenes.set_up(self)


func restart() -> void:
	score = 0
	turns = 0
	over = false
	best_word = ""
	tiles.clear()
	path.clear()
	_typed = ""
	_heat = -8
	_owed = 0
	_finger = -1
	_cursor = NOWHERE
	_show.clear()
	_gone.clear()
	_fill()
	hud.score(0)
	hud.show_hint(HINT, 9999.0)
	_changed = true


# --- The board ----------------------------------------------------------------

## Lets letters fall into the gaps and drops new ones in on top.
func _fill() -> void:
	for x in SIZE:
		var low := SIZE - 1
		for y in range(SIZE - 1, -1, -1):
			var cell := Vector2i(x, y)
			if tiles.has(cell):
				if y != low:
					var tile: Dictionary = tiles[cell]
					tiles.erase(cell)
					tile.drop += low - y
					tiles[Vector2i(x, low)] = tile
				low -= 1
		for y in range(low, -1, -1):
			var hot := _owed > 0 and y == 0
			if hot:
				_owed -= 1
			tiles[Vector2i(x, y)] = {"letter": _new_letter(Vector2i(x, y)), "hot": hot, "drop": float(low + 1)}
	_falling = true
	hinted = ""
	words = {}
	_search = 0


## Keeps about two vowels in five letters, and never writes a rude line.
func _new_letter(cell: Vector2i) -> String:
	var vowels := 0
	for tile: Dictionary in tiles.values():
		vowels += int(VOWELS.has(tile.letter))
	var share := vowels / maxf(tiles.size(), 1.0) if tiles.size() > 3 else 0.4
	var letter := ""
	for go in 4:
		letter = _draw_from(VOWELS if rng.randf() < clampf(0.4 + (0.4 - share) * 2.0, 0.1, 0.9) else REST)
		if not _rude(cell, letter):
			break
	return letter


func _draw_from(bag: Dictionary) -> String:
	var sum := 0.0
	for weight: float in bag.values():
		sum += weight
	var at := rng.randf() * sum
	for letter: String in bag:
		at -= bag[letter]
		if at <= 0.0:
			return letter
	return "E"


func _rude(cell: Vector2i, letter: String) -> bool:
	var row := ""
	var column := ""
	for i in SIZE:
		row += letter if i == cell.x else tiles.get(Vector2i(i, cell.y), {"letter": "."}).letter
		column += letter if i == cell.y else tiles.get(Vector2i(cell.x, i), {"letter": "."}).letter
	for line: String in [row, column, row.reverse(), column.reverse()]:
		for bad: String in Themes.RUDE:
			if bad in line:
				return true
	return false


static func beside(a: Vector2i, b: Vector2i) -> bool:
	return a != b and absi(a.x - b.x) <= 1 and absi(a.y - b.y) <= 1


func read(cells: Array[Vector2i]) -> String:
	var word := ""
	for cell in cells:
		word += tiles[cell].letter
	return word


## Looks for easy words from one cell. All 36 take about as many frames, so the
## game never stops to think.
func _look(from: Vector2i) -> void:
	if _parts.is_empty():
		for word: String in Words.easy():
			for i in range(1, word.length() + 1):
				_parts[word.left(i)] = true
	var way: Array[Vector2i] = [from]
	_look_on(tiles[from].letter, way)


func _look_on(part: String, way: Array[Vector2i]) -> void:
	if part.length() >= 3 and Words.easy().has(part) and (not words.has(part) or _fire(way) > _fire(words[part])):
		words[part] = way.duplicate()
	var at := way[-1]
	for y in range(maxi(0, at.y - 1), mini(SIZE, at.y + 2)):
		for x in range(maxi(0, at.x - 1), mini(SIZE, at.x + 2)):
			var next := Vector2i(x, y)
			if next in way:
				continue
			var longer: String = part + tiles[next].letter
			if _parts.has(longer):
				way.append(next)
				_look_on(longer, way)
				way.pop_back()


## How urgent the burning letters on a line are.
func _fire(way: Array[Vector2i]) -> int:
	var sum := 0
	for cell in way:
		if tiles[cell].hot:
			sum += 1 << cell.y
	return sum


func finish_search() -> void:
	while _search < SIZE * SIZE:
		_look(Vector2i(_search % SIZE, _search / SIZE))
		_search += 1
		if _search == SIZE * SIZE:
			_searched()


## A letter at the bottom that no easy word can use goes out, which keeps the
## end fair. A board without any easy word is dealt again.
func _searched() -> void:
	if words.is_empty():
		var hot := tiles.values().filter(func(tile: Dictionary) -> bool: return tile.hot).size()
		tiles.clear()
		_owed += hot
		path.clear()
		_fill()
		hud.play("whoosh")
		hud.show_hint("No words were left. Here are new letters", 5.0)
		return
	for x in SIZE:
		var cell := Vector2i(x, SIZE - 1)
		if tiles[cell].hot and not words.values().any(func(way: Array[Vector2i]) -> bool: return cell in way):
			tiles[cell].hot = false
			hud.play("tick", 0.7)
			hud.show_hint("That fire went out by itself", 4.0)
			_redraw_all()


# --- Moves --------------------------------------------------------------------

## A tap or the line reaching a letter.
func add(cell: Vector2i) -> bool:
	if over or not tiles.has(cell):
		return false
	if path.size() >= 2 and cell == path[-2]:
		path.pop_back()
	elif cell in path:
		return false
	elif path.is_empty() or beside(path[-1], cell):
		if read(path).length() + tiles[cell].letter.length() > 8:
			return false
		path.append(cell)
	else:
		return false
	hud.play("tick", 0.9 + path.size() * 0.07)
	_show.clear()
	_changed = true
	return true


func clear_path() -> void:
	path.clear()
	_typed = ""
	_changed = true


## What the line is worth, 0 when it is no word.
func worth(way: Array[Vector2i]) -> int:
	var word := read(way)
	if word.length() < 3 or not Words.knows(word):
		return 0
	if word == hinted:
		return 0
	return POINTS[mini(word.length(), 8)] + way.filter(func(cell: Vector2i) -> bool: return tiles[cell].hot).size() * 5


func send() -> bool:
	if over or path.is_empty():
		return false
	var word := read(path)
	if word.length() < 3 or not Words.knows(word):
		hud.play("hit", 1.3)
		hud.buzz()
		hud.show_hint("Words need three letters or more" if word.length() < 3 else "%s is not in my book. No harm done" % word, 4.0)
		clear_path()
		return false
	var gain := worth(path)
	score += gain
	turns += 1
	if word.length() > best_word.length():
		best_word = word
	for cell in path:
		_gone.append([cell, 0.25])
		if tiles[cell].hot:
			hud.burst(centre(cell), Ui.ACCENT, 10)
		tiles.erase(cell)
	hud.score(score)
	hud.play("great" if word.length() >= 6 else "good", 0.8 + word.length() * 0.08)
	hud.buzz(15)
	_heat += HEAT[mini(word.length(), 8)] + 1 + turns / 12
	var need := maxi(5, 12 - turns / 8)
	if _heat >= need:
		_heat -= need
		_owed += 1
	clear_path()
	_show.clear()
	var note := "%s: %d points" % [word, gain] if gain > 0 else "%s, with a hint" % word
	if not _burn():
		return true
	if word.length() >= 6 and _cool():
		note = "%s put out a fire" % word
	var born := _owed
	_fill()
	if born > _owed and turns < 30:
		note = "Use up the burning letter in time"
	if range(SIZE).any(func(x: int) -> bool: return tiles[Vector2i(x, SIZE - 1)].hot):
		note = "Use the fire at the bottom now!"
		hud.play("bad", 1.3)
	hud.show_hint(note, 9999.0)
	_changed = true
	return true


## Every fire eats the letter below it. False when one was left at the bottom.
func _burn() -> bool:
	for x in SIZE:
		if tiles.has(Vector2i(x, SIZE - 1)) and tiles[Vector2i(x, SIZE - 1)].hot:
			over = true
			_flash = 1.0
			hud.show_hint("Best word: %s" % best_word, 9999.0)
			hud.shake(8.0)
			hud.burst(centre(Vector2i(x, SIZE - 1)), Ui.ACCENT, 30)
			_fill()
			_search = SIZE * SIZE
			hud.finish(score)
			_changed = true
			return false
	for x in SIZE:
		for y in range(SIZE - 2, -1, -1):
			var cell := Vector2i(x, y)
			var low := cell + Vector2i.DOWN
			if tiles.has(cell) and tiles[cell].hot and tiles.has(low) and not tiles[low].hot:
				tiles[low] = tiles[cell]
				tiles[low].drop += 1.0
				tiles.erase(cell)
				_gone.append([low, 0.25])
	return true


## A long word puts out the lowest fire.
func _cool() -> bool:
	for y in range(SIZE - 1, -1, -1):
		for x in SIZE:
			var cell := Vector2i(x, y)
			if tiles.has(cell) and tiles[cell].hot:
				tiles[cell].hot = false
				return true
	return false


## Shows an easy word, through the lowest fire if there is one. It earns nothing.
func hint() -> void:
	if over:
		return
	finish_search()
	finish_search()
	if words.is_empty():
		return
	var best := ""
	var value := -1
	for word: String in words:
		var good := _fire(words[word]) * 10 + (8 - absi(word.length() - 4))
		if good > value:
			value = good
			best = word
	hinted = best
	clear_path()
	_show.assign(words[best])
	hud.play("tap")
	hud.show_hint("Try %s. Hints earn no points" % best, 9999.0)


## Letters from a keyboard: finds a line that spells them, through fire if it can.
func type(letter: String) -> void:
	if over:
		return
	var next := (_typed if _typed != "" else read(path)) + letter
	var found: Array[Vector2i] = _spell(next)
	if found.is_empty() and not next.ends_with("Q"):
		hud.play("hit", 1.3)
		hud.show_hint("No line spells %s" % next, 3.0)
		return
	_typed = next
	path = found if not found.is_empty() else _spell(next.left(-1))
	_show.clear()
	hud.play("tick", 0.9 + path.size() * 0.07)
	_changed = true


func _spell(word: String) -> Array[Vector2i]:
	var best: Array[Vector2i] = []
	for cell: Vector2i in tiles:
		var way: Array[Vector2i] = []
		_spell_on(word, cell, way, best)
	return best


func _spell_on(rest: String, cell: Vector2i, way: Array[Vector2i], best: Array[Vector2i]) -> void:
	var letter: String = tiles[cell].letter
	if not rest.begins_with(letter):
		return
	way.append(cell)
	if rest.length() == letter.length():
		if best.is_empty() or _fire(way) > _fire(best):
			best.assign(way)
	else:
		for y in range(cell.y - 1, cell.y + 2):
			for x in range(cell.x - 1, cell.x + 2):
				var next := Vector2i(x, y)
				if tiles.has(next) and not next in way:
					_spell_on(rest.substr(letter.length()), next, way, best)
	way.pop_back()


# --- Time and place -----------------------------------------------------------

func advance(delta: float) -> void:
	if _falling:
		_falling = false
		for tile: Dictionary in tiles.values():
			if tile.drop > 0.0:
				tile.drop = maxf(0.0, tile.drop - delta * FALL)
				_falling = true
		_redraw_all()
	elif _search < SIZE * SIZE and not over:
		_look(Vector2i(_search % SIZE, _search / SIZE))
		_search += 1
		if _search == SIZE * SIZE:
			_searched()
	for i in range(_gone.size() - 1, -1, -1):
		_gone[i][1] -= delta
		if _gone[i][1] <= 0.0:
			_gone.remove_at(i)
		_changed = true


func _redraw_all() -> void:
	_tiles.queue_redraw()
	_changed = true


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	var room := hud.area()
	if room != _seen:
		_seen = room
		var side := minf(room.size.x, room.size.y - BAR * 2.0 - 40.0)
		_board = Rect2(room.get_center().x - side / 2.0, room.position.y + BAR + 14.0, side, side)
		var half := (minf(side, 700.0) - 14.0) / 2.0
		for i in 2:
			var button: Button = [_hint, _send][i]
			button.size = Vector2(half, BAR)
			button.position = Vector2(room.get_center().x + (i - 1) * (half + 14.0) + 7.0, room.end.y - BAR)
		_redraw_all()
	if _changed:
		_changed = false
		queue_redraw()


func centre(cell: Vector2i) -> Vector2:
	return _board.position + (Vector2(cell) + Vector2(0.5, 0.5)) * _board.size.x / SIZE


## The letter under a finger. Corners between letters count for none, so a
## slanting line does not catch its neighbours.
func cell_at(point: Vector2, near := 0.42) -> Vector2i:
	var at := (point - _board.position) / _board.size.x * SIZE
	var cell := Vector2i(at.floor())
	if not Rect2i(0, 0, SIZE, SIZE).has_point(cell) or (at - Vector2(cell) - Vector2(0.5, 0.5)).length() > near:
		return NOWHERE
	return cell


func _unhandled_input(event: InputEvent) -> void:
	if over:
		return
	if event is InputEventScreenTouch:
		_cursor = NOWHERE
		_changed = true
		if event.pressed and _finger == -1:
			var cell := cell_at(event.position, 0.7)
			if cell == NOWHERE:
				if Rect2(_board.position - Vector2(0, BAR + 14.0), Vector2(_board.size.x, BAR)).has_point(event.position):
					send()
				return
			_finger = event.index
			_moved = false
			_typed = ""
			_added = not (cell in path)
			if _added and not add(cell):
				path.clear()
				add(cell)
		elif not event.pressed and event.index == _finger:
			_finger = -1
			if _moved:
				send()
			elif not _added:
				# Tapping letter by letter: the last one again sends the word.
				if cell_at(event.position, 0.7) == path[-1] and path.size() >= 3:
					send()
				else:
					clear_path()
	elif event is InputEventScreenDrag and event.index == _finger:
		var cell := cell_at(event.position)
		if cell != NOWHERE and not path.is_empty() and cell != path[-1]:
			if not _moved and not _added:
				path.clear()
				add(cell_at(event.position - event.relative, 0.7))
			_moved = add(cell) or _moved
	elif event is InputEventKey and event.pressed and event.keycode >= KEY_A and event.keycode <= KEY_Z:
		if not event.echo and not event.ctrl_pressed:
			type(char(event.keycode))
	elif event is InputEventKey and event.pressed and event.keycode == KEY_BACKSPACE:
		if _typed != "":
			_typed = _typed.left(-1)
			path = _spell(_typed) if _typed != "" else path.slice(0, 0)
		elif not path.is_empty():
			path.pop_back()
		_changed = true
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER] and path.size() > 1:
		send()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SLASH:
		hint()
	elif event.is_action_pressed("ui_accept"):
		if _cursor == NOWHERE:
			_step_cursor(Vector2i.ZERO)
		elif not path.is_empty() and _cursor == path[-1] and path.size() >= 3:
			send()
		elif not add(_cursor):
			path.clear()
			add(_cursor)
		_typed = ""
	else:
		var by := Vector2i(
			int(event.is_action_pressed("ui_right", true)) - int(event.is_action_pressed("ui_left", true)),
			int(event.is_action_pressed("ui_down", true)) - int(event.is_action_pressed("ui_up", true)))
		if by != Vector2i.ZERO:
			_step_cursor(by)


func _step_cursor(by: Vector2i) -> void:
	_cursor = Vector2i(SIZE / 2, SIZE / 2) if _cursor == NOWHERE else (_cursor + by).clampi(0, SIZE - 1)
	_changed = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_finger = -1


# --- Drawing --------------------------------------------------------------------

## Burning letters stand on a flame, so they are known without colour.
func _draw_tiles() -> void:
	var side := _board.size.x / SIZE
	for pass_number in 2:
		for cell: Vector2i in tiles:
			var tile: Dictionary = tiles[cell]
			var at := centre(cell) - Vector2(0, tile.drop * side)
			if at.y < _board.position.y - side * 0.1:
				continue
			if pass_number == 0:
				if tile.hot:
					_flame(_tiles, at, side)
				else:
					Shapes.tile(_tiles, at, side * 0.88, 0.22, Color.WHITE)
			else:
				var letter: String = "Qu" if tile.letter == "QU" else tile.letter
				_tiles.draw_string(_font, at + Vector2(-side / 2.0, side * (0.29 if tile.hot else 0.19)), letter, HORIZONTAL_ALIGNMENT_CENTER, side, int(side * 0.52), Color.BLACK)


func _flame(canvas: CanvasItem, at: Vector2, side: float) -> void:
	var points := PackedVector2Array()
	for point: Vector2 in [Vector2(-0.44, 0.1), Vector2(-0.42, -0.3), Vector2(-0.24, -0.1), Vector2(-0.06, -0.5), Vector2(0.14, -0.14), Vector2(0.3, -0.36), Vector2(0.44, 0.1), Vector2(0.4, 0.34), Vector2(0.2, 0.46), Vector2(-0.2, 0.46), Vector2(-0.4, 0.34)]:
		points.append(at + point * side)
	canvas.draw_colored_polygon(points, Ui.ACCENT)
	points.append(points[0])
	canvas.draw_polyline(points, Ui.ACCENT, 2.0, true)


func _draw() -> void:
	var side := _board.size.x / SIZE
	for one: Array in _gone:
		Shapes.ring(self, centre(one[0]), side * (0.5 - one[1] * 0.6), 0.1, Color(1, 1, 1, one[1] * 4.0))
	# The bottom edge is what fires must not reach.
	draw_rect(Rect2(_board.position.x, _board.end.y + 2.0, _board.size.x, 5.0), Color(0.45, 0.45, 0.45))
	if not _show.is_empty():
		for i in _show.size():
			Shapes.ring(self, centre(_show[i]), side * 0.49, 0.15, Ui.ACCENT if i > 0 else Color.WHITE)
			if i > 0:
				draw_line(centre(_show[i - 1]).move_toward(centre(_show[i]), side * 0.4), centre(_show[i]).move_toward(centre(_show[i - 1]), side * 0.4), Ui.ACCENT, 9.0)
	for i in range(1, path.size()):
		draw_line(centre(path[i - 1]), centre(path[i]), Color.WHITE, side * 0.3)
	for cell in path:
		Shapes.tile(self, centre(cell), side * 0.94, 0.3, Color.WHITE)
	for i in range(1, path.size()):
		draw_line(centre(path[i - 1]), centre(path[i]), Color.BLACK, side * 0.16)
	for cell in path:
		Shapes.tile(self, centre(cell), side * 0.82, 0.26, Color.BLACK)
		var letter: String = "Qu" if tiles[cell].letter == "QU" else tiles[cell].letter
		draw_string(_font, centre(cell) + Vector2(-side / 2.0, side * 0.19), letter, HORIZONTAL_ALIGNMENT_CENTER, side, int(side * 0.52), Ui.ACCENT if tiles[cell].hot else Color.WHITE)
	if _cursor != NOWHERE:
		Shapes.ring(self, centre(_cursor), side * 0.54, 0.1, Ui.ACCENT)
	_draw_word()


## The word so far, with what it is worth once it is one.
func _draw_word() -> void:
	var box := Rect2(_board.position.x, _board.position.y - BAR - 10.0, _board.size.x, BAR - 12.0)
	if path.is_empty():
		if not over:
			draw_string(_font, Vector2(box.position.x, box.get_center().y + 12.0), "Long words put out fires", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 30, Color(0.6, 0.6, 0.6))
		return
	var word := read(path)
	var known := word.length() >= 3 and Words.knows(word)
	var gain := worth(path)
	if known:
		Shapes.bar(self, box, 22.0, Color.WHITE)
	draw_string(_font, Vector2(box.position.x + 24.0, box.get_center().y + 21.0), word, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 160.0, 58, Color.BLACK if known else Color.WHITE)
	if known:
		draw_string(_font, Vector2(box.end.x - 144.0, box.get_center().y + 17.0), "+%d" % gain, HORIZONTAL_ALIGNMENT_RIGHT, 120.0, 46, Color.BLACK)


func _make_button(caption: String, action: Callable) -> Button:
	var node := Ui.button(caption, Ui.Kind.OUTLINE)
	node.focus_mode = Control.FOCUS_NONE
	node.custom_minimum_size = Vector2.ZERO
	node.pressed.connect(func() -> void: action.call())
	add_child(node)
	return node
