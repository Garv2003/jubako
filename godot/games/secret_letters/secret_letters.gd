extends Node2D
## Secret Letters: an old saying in which every letter is a shape. Choose a
## shape, press the letter it stands for, and it fills in everywhere. The
## meaning in plain words is a free clue; a second slip and every hint cost a star.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Save := preload("res://shared/save.gd")
const Shapes := preload("res://shared/shapes.gd")
const Keys := preload("res://shared/letter_keys.gd")
const Stars := preload("res://shared/star_row.gd")
const Glyphs := preload("res://games/secret_letters/glyphs.gd")
const Proverbs := preload("res://games/secret_letters/proverbs.gd")

const HINT := "Which letter is this shape?"
const BAR := 96.0
const KEYS := 312.0
const TALL := 1.85  # height of a line for each unit of a cell's width

var rng := RandomNumberGenerator.new()
var level := 1
var text := ""
var meaning := ""
var shapes := {}  # letter -> shape
var known := {}  # letters read so far
var tried := {}  # letter of the saying -> wrong letters pressed for it
var pick := ""  # the letter whose shape is chosen
var wrong := 0
var hints := 0
var clue := false
var won := false

var hud := Hud.new()

var _order: Array[String] = []  # letters as they come in the saying
var _cells: Array = []  # [index in the text, column, line]
var _side := 50.0
var _corner := Vector2.ZERO
var _keys := Keys.new()
var _clue := _make_button("Meaning", show_clue)
var _hint := _make_button("Hint", hint)
var _shake := 0.0
var _pop := 0.0
var _new := ""  # the letter just read
var _ending := -1.0
var _changed := true
var _seen := Rect2()
var _font: Font


func _ready() -> void:
	Shapes.prepare(self)
	_font = ThemeDB.fallback_font
	add_child(_keys)
	_keys.pressed.connect(guess)
	hud.setup(self, "secret_letters", "SECRET SIGNS", HINT)
	hud.next.connect(func() -> void: deal(level + 1))
	deal(Save.best("secret_letters") + 1)
	refresh()
	Scenes.set_up(self)


func restart() -> void:
	deal(level)


## How many letters are left to find out of `count`.
static func missing(number: int, count: int) -> int:
	if number <= 5:
		return mini(number + 1, count)
	return clampi(6 + (number - 6) / 6, 6, count - 1 if number <= 200 else count)


func deal(number: int) -> void:
	level = number
	rng.seed = 900 + number
	var count := Proverbs.LIST.size()
	# The second time round the first ones, soon known by heart, are left out.
	var at := number - 1 if number <= count else 40 + (number - 1 - count) * 7 % (count - 40)
	text = Proverbs.LIST[at][0].to_upper()
	meaning = Proverbs.LIST[at][1]
	_order.clear()
	for letter in text:
		if letter >= "A" and letter <= "Z" and not letter in _order:
			_order.append(letter)
	var signs := range(Glyphs.COUNT)
	_mix(signs)
	shapes.clear()
	for i in _order.size():
		shapes[_order[i]] = signs[i]
	# Common letters are given first in the early levels, any later on.
	var give := _order.duplicate()
	_mix(give)
	if number <= 40:
		give.sort_custom(func(a: String, b: String) -> bool: return text.count(a) > text.count(b))
	known.clear()
	for letter: String in give.slice(0, give.size() - missing(number, give.size())):
		known[letter] = true
	tried.clear()
	wrong = 0
	hints = 0
	clue = false
	won = false
	_shake = 0.0
	_pop = 0.0
	_new = ""
	_ending = -1.0
	_seen = Rect2()
	hud.title.text = "SAYING %d" % level
	hud.show_hint("Which letter is this shape?" if level <= 3 else "The meaning is a free clue" if level <= 6 else "", 9999.0)
	pick = ""
	_go_on()
	_update()
	refresh()


func _mix(list: Array) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var kept: Variant = list[i]
		list[i] = list[j]
		list[j] = kept


func stars() -> int:
	return maxi(1, 3 - maxi(0, wrong - 1) - hints)


## Chooses the next shape without a letter.
func _go_on() -> void:
	var from := maxi(0, _order.find(pick))
	for i in _order.size():
		var letter := _order[(from + i) % _order.size()]
		if not known.has(letter):
			pick = letter
			return


func choose(letter: String) -> void:
	if won or known.has(letter):
		return
	pick = letter
	hud.play("tick", 1.1)
	_update()


## Chooses the shape before or after this one.
func move(by: int) -> void:
	var at := _order.find(pick)
	for i in _order.size():
		at = posmod(at + by, _order.size())
		if not known.has(_order[at]):
			choose(_order[at])
			return


func guess(letter: String) -> void:
	if won:
		return
	if letter == pick:
		_read(letter)
		return
	if known.has(letter):
		hud.play("tick", 0.8)
		hud.show_hint("%s has its shape already" % letter, 3.0)
		return
	var before: Dictionary = tried.get_or_add(pick, {})
	if before.has(letter):
		hud.play("tick", 0.8)
		hud.show_hint("You tried %s here before" % letter, 3.0)
		return
	before[letter] = true
	wrong += 1
	_shake = 0.3
	hud.play("hit", 1.1)
	hud.buzz(20)
	hud.show_hint("Not %s. The first slip is free" % letter if wrong == 1 else "Not %s. The meaning can help" % letter if not clue else "Not %s" % letter, 4.0)
	_update()


func _read(letter: String) -> void:
	known[letter] = true
	_new = letter
	_pop = 0.3
	hud.play("good", 0.85 + known.size() * 0.05)
	hud.buzz(12)
	for cell: Array in _cells:
		if text[cell[0]] == letter:
			hud.burst(_middle(cell), Ui.ACCENT, 5)
	if clue:
		hud.show_hint(meaning, 9999.0)
	elif level > 3:
		hud.show_hint("", 0.0)
	if known.size() == _order.size():
		won = true
		_ending = 1.1
		hud.play("great")
	else:
		_go_on()
	_update()


func show_clue() -> void:
	if won:
		return
	clue = true
	hud.play("tap")
	hud.show_hint(meaning, 9999.0)


## Reads the chosen shape.
func hint() -> void:
	if won:
		return
	hints += 1
	_read(pick)


func advance(delta: float) -> void:
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta)
		_changed = true
	if _pop > 0.0:
		_pop = maxf(0.0, _pop - delta)
		_changed = true
	if _ending > 0.0:
		_ending -= delta
		if _ending <= 0.0:
			hud.cleared(level, "%d star%s" % [stars(), "" if stars() == 1 else "s"], meaning)


func _update() -> void:
	var left := _order.size() - known.size()
	hud.message.text = "%d shape%s left" % [left, "" if left == 1 else "s"]
	var marks := {}
	for letter: String in known.keys() + tried.get(pick, {}).keys():
		marks[letter] = Keys.QUIET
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
		var half := (minf(room.size.x, 700.0) - 14.0) / 2.0
		for i in 2:
			var button: Button = [_clue, _hint][i]
			button.size = Vector2(half, BAR)
			button.position = Vector2(room.get_center().x + (i - 1) * (half + 14.0) + 7.0, room.end.y - BAR)
		_keys.place = Rect2(room.position.x, room.end.y - BAR - 18.0 - KEYS, room.size.x, KEYS)
		_lay_out(Rect2(room.position, Vector2(room.size.x, room.size.y - BAR - KEYS - 40.0)))
	if _changed:
		_changed = false
		queue_redraw()


## Breaks the saying into lines, with cells as large as the space allows.
func _lay_out(space: Rect2) -> void:
	var words := text.split(" ")
	_side = 68.0
	while true:
		var across := int(space.size.x / _side)
		var lines: Array = [""]
		var fits := true
		for word in words:
			fits = fits and word.length() <= across
			if lines[-1] == "":
				lines[-1] = word
			elif lines[-1].length() + 1 + word.length() <= across:
				lines[-1] += " " + word
			else:
				lines.append(word)
		if fits and lines.size() * _side * TALL <= space.size.y or _side < 30.0:
			_cells.clear()
			var at := 0
			for y in lines.size():
				for x: int in lines[y].length():
					if lines[y][x] != " ":
						_cells.append([at, x - lines[y].length() / 2.0 + 0.5, y])
					at += 1
				at += 1
			_corner = Vector2(space.get_center().x, space.get_center().y - lines.size() * _side * TALL / 2.0)
			return
		_side -= 1.0


## The middle of a cell's shape.
func _middle(cell: Array) -> Vector2:
	return _corner + Vector2(cell[1] * _side, cell[2] * _side * TALL + _side * 0.55)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		for cell: Array in _cells:
			var letter := text[cell[0]]
			var spot := Rect2(_middle(cell) - Vector2(_side / 2.0, _side * 0.6), Vector2(_side, _side * TALL))
			if spot.has_point(event.position) and shapes.has(letter):
				choose(letter)
				return
	if _keys.typed(event):
		return
	if event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_up", true):
		move(-1)
	elif event.is_action_pressed("ui_right", true) or event.is_action_pressed("ui_down", true):
		move(1)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_SLASH:
			hint()
		elif event.physical_keycode == KEY_PERIOD:
			show_clue()


func _draw() -> void:
	Stars.row(self, Stars.corner(self, hud), stars())
	var size := int(_side * 0.74)
	var quiet := Color(0.42, 0.42, 0.42)
	for cell: Array in _cells:
		var letter := text[cell[0]]
		var at := _middle(cell)
		var foot := at + Vector2(0, _side * 0.86)
		if not shapes.has(letter):
			draw_string(_font, foot + Vector2(-_side / 2.0, size * 0.36), letter, HORIZONTAL_ALIGNMENT_CENTER, _side, size, Color.WHITE)
			continue
		var chosen := letter == pick and not won
		if chosen:
			if _shake > 0.0:
				at.x += sin(_shake * 60.0) * 6.0
			var box := Rect2(at - Vector2(_side * 0.47, _side * 0.5), Vector2(_side * 0.94, _side * 1.7))
			Shapes.bar(self, box, 12.0, Ui.ACCENT)
			Shapes.bar(self, box.grow(-5.0), 8.0, Color.BLACK)
		if known.has(letter):
			Glyphs.draw(self, shapes[letter], at, _side * 0.22, quiet)
			var big := size
			if letter == _new and _pop > 0.0:
				big = int(size * (1.0 + 0.4 * sin(_pop / 0.3 * PI)))
			draw_string(_font, foot + Vector2(-_side, big * 0.36), letter, HORIZONTAL_ALIGNMENT_CENTER, _side * 2.0, big, Color.WHITE)
		else:
			Glyphs.draw(self, shapes[letter], at, _side * 0.34, Color.WHITE)
			draw_line(foot + Vector2(-_side * 0.28, _side * 0.22), foot + Vector2(_side * 0.28, _side * 0.22), Ui.ACCENT if chosen else quiet, 4.0)


func _make_button(caption: String, action: Callable) -> Button:
	var node := Ui.button(caption, Ui.Kind.OUTLINE)
	node.focus_mode = Control.FOCUS_NONE
	node.custom_minimum_size = Vector2.ZERO
	node.pressed.connect(action)
	add_child(node)
	return node
