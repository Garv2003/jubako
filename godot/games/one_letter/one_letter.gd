extends Node2D
## One Letter: climb from one word to another by changing a single letter at a
## time, with a real word on every rung. The ladder shows as many free rungs as
## a short climb needs, so its height is the goal for three stars.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Save := preload("res://shared/save.gd")
const Shapes := preload("res://shared/shapes.gd")
const Words := preload("res://shared/dictionary.gd")
const Ladders := preload("res://games/one_letter/ladders.gd")
const Keys := preload("res://shared/letter_keys.gd")
const Stars := preload("res://shared/star_row.gd")

const HINT := "Change one letter to make a new word"
const BAR := 96.0
const KEYS := 312.0
const TILE := 112.0
const HELPED := 5  # levels in which the keys that make a word light up
const MOST := 9  # rungs drawn at once

var level := 1
var goal := ""
var par := 1
var ladder: Array[String] = []  # the words so far, the first one at the foot
var pick := 0  # the letter that will change
var hints := 0
var won := false

var hud := Hud.new()

var _keys := Keys.new()
var _toward := {}  # word -> easy steps to the goal
var _undo := _make_button("Undo", undo)
var _hint := _make_button("Hint", hint)
var _reset := _make_button("Start over", restart)
var _shake := 0.0
var _fresh := 0.0  # the word just made
var _shown := -1  # the letter a hint put in
var _ending := -1.0
var _font: Font

static var _doors := {}
static var _rooms := {}  # the same by number: [doors of each word, words behind each door]
var _changed := true
var _seen := Rect2()


func _ready() -> void:
	Shapes.prepare(self)
	_font = ThemeDB.fallback_font
	add_child(_keys)
	_keys.pressed.connect(type)
	hud.setup(self, "one_letter", "ONE LETTER", HINT)
	hud.next.connect(func() -> void: deal(level + 1))
	deal(Save.best("one_letter") + 1)
	refresh()
	Scenes.set_up(self)


func restart() -> void:
	deal(level)


## [first word, last word, steps]. After the last level the ladders are climbed
## the other way, then the harder ones come round again.
static func plan(number: int) -> Array:
	var count := Ladders.LIST.size()
	var from := number - 1
	if from >= count * 2:
		from = 100 + (from - count * 2) % (count - 100) + ((from - count * 2) / (count - 100) % 2) * count
	var one: Array = Ladders.LIST[from % count]
	return one if from < count else [one[1], one[0], one[2]]


func deal(number: int) -> void:
	level = number
	var made := plan(level)
	goal = made[1]
	par = made[2]
	ladder.assign([made[0]])
	hints = 0
	won = false
	_shown = -1
	_ending = -1.0
	_shake = 0.0
	_fresh = 0.0
	_toward = distances(goal, made[0])
	pick = 0
	while level <= 2 and not range(26).any(func(code: int) -> bool: return _nearer(char(65 + code))):
		pick += 1  # the first levels open on a letter that leads on
	hud.title.text = "LEVEL %d" % level
	hud.show_hint({1: "Tap a letter, then a bright key", 2: "Climb to the word at the top"}.get(level, HINT), 9999.0)
	_update()


## The easy words of one length by door: "C_T" opens to CAT, COT and CUT.
static func doors(length: int) -> Dictionary:
	if not _doors.has(length):
		var found := {}
		var numbers := {}
		var rooms := {}
		for word: String in Words.easy():
			if word.length() == length:
				var mine: Array[int] = []
				for i in length:
					var door := word.left(i) + "_" + word.substr(i + 1)
					found.get_or_add(door, []).append(word)
					mine.append(numbers.get_or_add(door, numbers.size()))
				rooms[word] = mine
		_doors[length] = found
		_rooms[length] = [rooms, found.values()]
	return _doors[length]


## Steps to `end` for every easy word that can reach it, and for `also`, which
## need not be an easy word.
static func distances(end: String, also := "") -> Dictionary:
	var open := doors(end.length())
	var rooms: Dictionary = _rooms[end.length()][0]
	var lists: Array = _rooms[end.length()][1]
	var been := PackedByteArray()
	been.resize(lists.size())
	var found := {end: 0}
	var line: Array[String] = [end]
	if not rooms.has(end):
		for i in end.length():
			for other: String in open.get(end.left(i) + "_" + end.substr(i + 1), []):
				found[other] = 1
				line.append(other)
	var at := 0
	while at < line.size():
		var word := line[at]
		at += 1
		for room: int in rooms.get(word, []):
			if been[room]:
				continue
			been[room] = 1
			var far: int = found[word] + 1
			for other: String in lists[room]:
				if not found.has(other):
					found[other] = far
					line.append(other)
	if also != "" and not found.has(also):
		var best := 9999
		for i in also.length():
			for other: String in open.get(also.left(i) + "_" + also.substr(i + 1), []) + [end]:
				if found.has(other) and other.left(i) + other.substr(i + 1) == also.left(i) + also.substr(i + 1):
					best = mini(best, found[other] + 1)
		if best < 9999:
			found[also] = best
	return found


func word() -> String:
	return ladder[-1]


func steps() -> int:
	return ladder.size() - 1


func stars() -> int:
	return maxi(1, 3 - (0 if steps() <= par else 1 if steps() <= par + 2 else 2) - maxi(0, hints - 1))


func choose(at: int) -> void:
	if won or at < 0 or at >= goal.length():
		return
	pick = at
	hud.play("tick", 1.0 + at * 0.08)
	_update()


func type(letter: String) -> void:
	if won:
		return
	var now := word()
	if now[pick] == letter:
		hud.play("tick", 0.8)
		return
	var next := now.left(pick) + letter + now.substr(pick + 1)
	if ladder.size() > 1 and next == ladder[-2]:
		undo()
		return
	if next != goal and not Words.knows(next):
		# Never a mistake: it may well be a word that is only missing here.
		_shake = 0.3
		hud.play("hit", 1.3)
		hud.buzz()
		hud.show_hint("%s is not in my book. Try another" % next, 5.0)
		return
	_climb(next)


func _climb(next: String) -> void:
	_shown = -1
	ladder.append(next)
	_fresh = 0.25
	hud.play("good", 0.85 + minf(steps(), 12) * 0.06)
	hud.buzz(12)
	if next == goal:
		won = true
		_ending = 0.7
		hud.play("great")
		hud.burst(_tile(goal.length() / 2).get_center(), Ui.ACCENT, 24)
	elif steps() == par and not next == goal:
		hud.show_hint("Any way up is fine. Undo goes back", 5.0)
	elif level > 2:
		hud.show_hint("", 0.0)
	_update()


## Whether this letter, put in the chosen place, leads up a shortest way.
func _nearer(letter: String) -> bool:
	return _toward.get(word().left(pick) + letter + word().substr(pick + 1), 999) < _toward.get(word(), 0)


func undo() -> void:
	if won or ladder.size() < 2:
		return
	ladder.pop_back()
	_shown = -1
	hud.play("tick", 0.8)
	hud.show_hint("", 0.0)
	_update()


## Climbs one rung of a shortest way. From a word off every way it goes back.
func hint() -> void:
	if won:
		return
	hints += 1
	var here := _way(word())
	if here < 0:
		undo()
		hud.show_hint("That was a dead end. One step back", 5.0)
		return
	var best := ""
	for i in goal.length():
		for code in 26:
			var next := word().left(i) + char(65 + code) + word().substr(i + 1)
			if next != word() and _toward.get(next, 9999) < here and (best == "" or _toward[next] < _toward[best]):
				best = next
				pick = i
	var at := pick
	_climb(best)
	_shown = at
	if not won:
		hud.show_hint("The first hint is free" if hints == 1 else "Each more hint costs a star", 4.0)


## Easy steps from a word to the goal, -1 when there is no easy way.
func _way(from: String) -> int:
	if _toward.has(from):
		return _toward[from]
	var best := -1
	for i in goal.length():
		for code in 26:
			var next := from.left(i) + char(65 + code) + from.substr(i + 1)
			if _toward.has(next) and (best < 0 or _toward[next] + 1 < best):
				best = _toward[next] + 1
	return best


func advance(delta: float) -> void:
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta)
		_changed = true
	if _fresh > 0.0:
		_fresh = maxf(0.0, _fresh - delta)
		_changed = true
	if _ending > 0.0:
		_ending -= delta
		if _ending <= 0.0:
			var short := "Shorter than my own way!" if steps() < par else "%d steps, as short as can be" % steps() if steps() == par else "%d steps. It can be done in %d" % [steps(), par]
			hud.cleared(level, "%d star%s" % [stars(), "" if stars() == 1 else "s"], short)


## What the keys and the line on top show.
func _update() -> void:
	hud.message.text = "%d step%s" % [steps(), "" if steps() == 1 else "s"]
	var marks := {}
	if level <= HELPED and not won:
		for code in 26:
			var letter := char(65 + code)
			var next := word().left(pick) + letter + word().substr(pick + 1)
			marks[letter] = Keys.BRIGHT if next != word() and _toward.has(next) and (level > 2 or _nearer(letter)) else Keys.QUIET
	_keys.mark(marks)
	_changed = true


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	var room := hud.area()
	if room != _seen:
		_seen = room
		_changed = true
		var third := (minf(room.size.x, 700.0) - 28.0) / 3.0
		for i in 3:
			var button: Button = [_undo, _hint, _reset][i]
			button.size = Vector2(third, BAR)
			button.position = Vector2(room.get_center().x + (i - 1.5) * (third + 14.0) + 7.0, room.end.y - BAR)
		_keys.place = Rect2(room.position.x, room.end.y - BAR - 18.0 - KEYS, room.size.x, KEYS)
	if _changed:
		_changed = false
		queue_redraw()


func _tile(at: int) -> Rect2:
	var count := goal.length()
	var middle := hud.area().get_center().x
	return Rect2(middle + (at - count / 2.0) * (TILE + 12.0) + 6.0, _keys.place.position.y - TILE - 26.0, TILE, TILE)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		for i in goal.length():
			if _tile(i).grow(6.0).has_point(event.position):
				choose(i)
				return
	if _keys.typed(event):
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_BACKSPACE:
		undo()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SLASH:
		hint()
	elif event.is_action_pressed("ui_left", true):
		choose(posmod(pick - 1, goal.length()))
	elif event.is_action_pressed("ui_right", true) or event.is_action_pressed("ui_accept"):
		choose((pick + 1) % goal.length())


func _draw() -> void:
	Stars.row(self, Stars.corner(self, hud), stars())
	_draw_ladder()
	for i in goal.length():
		var rect := _tile(i)
		if _shake > 0.0 and i == pick:
			rect.position.x += sin(_shake * 60.0) * 7.0
		var chosen := i == pick and not won
		if _fresh > 0.0 and i == pick:
			rect = rect.grow(sin(_fresh / 0.25 * PI) * 7.0)
		if chosen or won:
			Shapes.bar(self, rect.grow(9.0), 24.0, Ui.ACCENT)
			Shapes.bar(self, rect.grow(2.0), 18.0, Color.BLACK)
		Shapes.bar(self, rect, 16.0, Color.WHITE)
		_letters(word()[i], rect, 72, Color.BLACK)
		if chosen:  # a small arrow, so the choice is not told by colour alone
			var foot := Vector2(rect.get_center().x, rect.position.y - 14.0)
			draw_colored_polygon(PackedVector2Array([foot + Vector2(-13, -16), foot + Vector2(13, -16), foot]), Ui.ACCENT)


## The rungs from the first word at the foot to the goal on top.
func _draw_ladder() -> void:
	var room := hud.area()
	var top := room.position.y + 4.0
	var bottom := _tile(0).position.y - 44.0
	var free := maxi(0, par - steps() - 1)
	var shown: Array = ladder.slice(0, -1) if won else ladder.duplicate()
	var cut := maxi(0, shown.size() + free + 1 - MOST)
	shown = shown.slice(cut)
	var rows := shown.size() + free + 1
	var high := minf((bottom - top) / rows, 74.0)
	var wide := 240.0 + goal.length() * 24.0
	var middle := room.get_center().x
	var from := (top + bottom + high * rows) / 2.0
	for side: float in [-1.0, 1.0]:
		draw_line(Vector2(middle + side * wide / 2.0, from - high * rows - 2.0), Vector2(middle + side * wide / 2.0, from + 4.0), Color(0.45, 0.45, 0.45), 10.0)
	var size := int(clampf(high * 0.62, 28.0, 42.0))
	for row in rows:
		var rect := Rect2(middle - wide / 2.0, from - (row + 1) * high, wide, high)
		draw_line(Vector2(rect.position.x, rect.end.y - 3.0), rect.end - Vector2(0, 3), Color(0.45, 0.45, 0.45), 6.0)
		if row == rows - 1:
			Shapes.bar(self, rect.grow_individual(-14, -2, -14, -8), 12.0, Ui.ACCENT)
			_letters(goal, rect.grow_individual(0, 0, 0, -6), size, Color.BLACK)
		elif row < shown.size():
			var last := row == shown.size() - 1 and not won
			var grey := 1.0 if last or won else 0.7
			_letters(shown[row], rect.grow_individual(0, 0, 0, -6), size, Color(grey, grey, grey))
			if row == 0 and cut > 0:
				_letters("+%d" % cut, Rect2(rect.position.x - 90.0, rect.position.y, 80.0, rect.size.y), 28, Color(0.6, 0.6, 0.6))
			if last:
				var at := Vector2(rect.position.x + 26.0, rect.get_center().y - 3.0)
				draw_colored_polygon(PackedVector2Array([at + Vector2(0, -12), at + Vector2(18, 0), at + Vector2(0, 12)]), Color.WHITE)
		else:
			for i in goal.length():
				Shapes.disc(self, Vector2(middle + (i - (goal.length() - 1) / 2.0) * 30.0, rect.get_center().y - 3.0), 4.0, Color(0.45, 0.45, 0.45))


## Letters spread evenly, so that changed ones can be compared rung by rung.
func _letters(text: String, rect: Rect2, size: int, color: Color) -> void:
	var step := size * 0.95
	var y := rect.get_center().y + size * 0.36
	for i in text.length():
		draw_string(_font, Vector2(rect.get_center().x + (i - text.length() / 2.0) * step, y), text[i], HORIZONTAL_ALIGNMENT_CENTER, step, size, color)


func _make_button(text: String, action: Callable) -> Button:
	var node := Ui.button(text, Ui.Kind.OUTLINE)
	node.focus_mode = Control.FOCUS_NONE
	node.custom_minimum_size = Vector2.ZERO
	node.pressed.connect(action)
	add_child(node)
	return node
