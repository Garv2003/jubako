extends Node2D
## Four Groups: sixteen words on luggage tags belong to four things. Pick four
## that go together and send them off. Finding the trickiest group early earns a
## bonus star. Four that would fit, but are needed elsewhere, are no mistake.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Save := preload("res://shared/save.gd")
const Shapes := preload("res://shared/shapes.gd")
const Signs := preload("res://shared/signs.gd")
const Stars := preload("res://shared/star_row.gd")
const Boards := preload("res://games/four_groups/boards.gd")

const HINT := "Pick four words that belong together"
const BAR := 96.0
const TRIES := 4
const STRIP := 132.0  # a group that was found
const ROW := 106.0

var rng := RandomNumberGenerator.new()
var level := 1
var titles: Array[String] = []
var home := {}  # word -> its group
var also := {}  # word -> other groups it would fit
var words: Array[String] = []  # still on the table, in order
var picked: Array[String] = []
var found: Array[int] = []  # groups in the order they were found
var mistakes := 0
var hints := 0
var bonus := false
var won := false
var lost := false

var hud := Hud.new()

var _sent := {}  # sets already tried
var _helped := -1  # the group hints talk about
var _help := 0  # how far
var _marked: Array[String] = []  # words a hint points at
var _shake := 0.0
var _slide := {}  # word -> how far out of place, 1 to 0
var _next := -1.0  # until the next group is laid open, or the panel
var _cursor := 0
var _show_cursor := false
var _changed := true
var _seen := Rect2()
var _mix := _make_button("Mix", mix, Ui.Kind.OUTLINE)
var _hint := _make_button("Hint", hint, Ui.Kind.OUTLINE)
var _send := _make_button("Send off", send, Ui.Kind.ACCENT)
var _font: Font


func _ready() -> void:
	Shapes.prepare(self)
	_font = ThemeDB.fallback_font
	Ui.style(_send, Ui.Kind.ACCENT)
	hud.setup(self, "four_groups", "FOUR GROUPS", HINT)
	hud.next.connect(func() -> void: deal(level + 1))
	deal(Save.best("four_groups") + 1)
	refresh()
	Scenes.set_up(self)


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	rng.seed = 7000 + number
	var count := Boards.LIST.size()
	# Later laps leave out the plain boards and come in another order.
	var at := number - 1 if number <= count else 25 + ((number - 1 - count) * 29 + 11) % (count - 25)
	var board: Array = Boards.LIST[at]
	titles.clear()
	home.clear()
	also.clear()
	words.clear()
	for i in 4:
		titles.append(board[0][i][0])
		for word: String in board[0][i][1].split(" "):
			home[word] = i
			words.append(word)
	for word: String in board[1]:
		also[word] = board[1][word]
	_shuffle()
	picked.clear()
	found.clear()
	_sent.clear()
	_marked.clear()
	_slide.clear()
	mistakes = 0
	hints = 0
	bonus = false
	won = false
	lost = false
	_helped = -1
	_help = 0
	_shake = 0.0
	_next = -1.0
	_cursor = 0
	hud.title.text = "TABLE %d" % level
	hud.show_hint(HINT if level <= 3 else "Some words seem to fit twice" if level <= 9 else "The tricky group early: a bonus star" if level <= 12 else "", 9999.0)
	_update()


func _shuffle() -> void:
	for i in range(words.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var kept := words[i]
		words[i] = words[j]
		words[j] = kept


func stars() -> int:
	return 0 if lost else maxi(1, 3 - mistakes - hints)


func fits(word: String, group: int) -> bool:
	return home[word] == group or group in also.get(word, [])


func toggle(word: String) -> void:
	if won or lost or not word in words:
		return
	if word in picked:
		picked.erase(word)
		hud.play("tick", 0.8)
	elif picked.size() == 4:
		hud.play("hit", 1.4)
		hud.show_hint("Four at a time. Put one back first", 3.0)
		return
	else:
		picked.append(word)
		hud.play("tick", 0.95 + picked.size() * 0.1)
	hud.buzz()
	_update()


func mix() -> void:
	if won or lost:
		return
	_shuffle()
	for word in words:
		_slide[word] = 1.0
	hud.play("whoosh")
	_update()


func send() -> void:
	if won or lost:
		return
	if picked.size() < 4:
		hud.play("tick", 0.8)
		hud.show_hint("Pick %d more" % (4 - picked.size()), 3.0)
		return
	var most := 0
	var could := -1  # a group all four would fit
	for group in 4:
		var here := picked.filter(func(word: String) -> bool: return home[word] == group).size()
		most = maxi(most, here)
		if here == 4:
			_find(group)
			return
		if not group in found and picked.all(func(word: String) -> bool: return fits(word, group)):
			could = group
	var key := picked.duplicate()
	key.sort()
	if _sent.has(key):
		hud.play("tick", 0.8)
		hud.show_hint("You tried these four before", 3.0)
		return
	_sent[key] = true
	_shake = 0.35
	hud.buzz(25)
	if could >= 0:
		hud.play("good", 0.8)
		hud.show_hint("They do fit! But one is needed elsewhere", 6.0)
		_update()
		return
	mistakes += 1
	hud.play("hit", 0.9)
	if mistakes >= TRIES:
		lost = true
		picked.clear()
		_next = 1.0
		hud.play("bad")
		hud.show_hint("Here is how they went together", 9999.0)
	else:
		hud.show_hint("So close: three of them do" if most == 3 else "Not these four", 5.0)
	_update()


func _find(group: int) -> void:
	if group == 3 and found.size() < 2 and hints == 0:
		bonus = true
	found.append(group)
	words = words.filter(func(word: String) -> bool: return home[word] != group)
	picked.clear()
	_marked.clear()
	if _helped == group:
		_helped = -1
		_help = 0
	_cursor = mini(_cursor, maxi(0, words.size() - 1))
	hud.play("great" if found.size() == 4 else "good", 0.85 + found.size() * 0.1)
	hud.buzz(20)
	hud.burst(_strip(found.size() - 1).get_center(), Ui.ACCENT, 16)
	if not lost:
		hud.show_hint("The tricky one, and early: a bonus star!" if bonus and group == 3 else "", 5.0)
	if found.size() == 4:
		won = not lost
		_next = 1.0
	_update()


## The first press names a group, the second shows two of its words, the third
## all four.
func hint() -> void:
	if won or lost:
		return
	hints += 1
	if _helped < 0:
		_helped = range(4).filter(func(group: int) -> bool: return not group in found)[0]
		_help = 0
	_help = mini(_help + 1, 3)
	var its := words.filter(func(word: String) -> bool: return home[word] == _helped)
	its.sort()
	_marked.assign(its.slice(0, [0, 0, 2, 4][_help]))
	hud.play("tap")
	hud.show_hint("Look for: %s" % titles[_helped].replace("___", "..."), 9999.0)
	_update()


func advance(delta: float) -> void:
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta)
		_changed = true
	for word: String in _slide.keys():
		_slide[word] -= delta * 5.0
		if _slide[word] <= 0.0:
			_slide.erase(word)
		_changed = true
	if _next > 0.0:
		_next -= delta
		if _next <= 0.0:
			if found.size() < 4:
				for group in 4:
					if not group in found:
						_find(group)
						_next = 1.0 if found.size() < 4 else 2.2
						break
			elif lost:
				hud.cleared(level, "All laid open", "No stars this time. The next table waits")
			else:
				hud.cleared(level, "%d star%s%s" % [stars(), "" if stars() == 1 else "s", " and a bonus star" if bonus else ""], "The tricky group came early" if bonus else "All four groups found")


func _update() -> void:
	var left := TRIES - mistakes
	hud.message.text = "%d of 4 found" % found.size() if won or lost or left == TRIES else "%d %s left" % [left, "try" if left == 1 else "tries"]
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
			var button: Button = [_mix, _hint, _send][i]
			button.size = Vector2(third, BAR)
			button.position = Vector2(room.get_center().x + (i - 1.5) * (third + 14.0) + 7.0, room.end.y - BAR)
	if _changed:
		_changed = false
		queue_redraw()


# --- Where things are ---------------------------------------------------------

func _wide() -> float:
	return minf(hud.area().size.x, 760.0)


func _strip(at: int) -> Rect2:
	var room := hud.area()
	return Rect2(room.get_center().x - _wide() / 2.0, room.position.y + at * (STRIP + 8.0), _wide(), STRIP)


func _tag(at: int) -> Rect2:
	var room := hud.area()
	var top := room.position.y + found.size() * (STRIP + 8.0)
	var rows := ceili(words.size() / 2.0)
	var high := minf((room.end.y - BAR - 14.0 - top) / rows, ROW)
	var half := _wide() / 2.0
	return Rect2(room.get_center().x + (at % 2 - 1) * half + 5.0, top + at / 2 * high + 5.0, half - 10.0, high - 10.0)


func _unhandled_input(event: InputEvent) -> void:
	if won or lost:
		return
	if event is InputEventScreenTouch and event.pressed:
		_show_cursor = false
		_changed = true
		for i in words.size():
			if _tag(i).grow(5.0).has_point(event.position):
				_cursor = i
				toggle(words[i])
				return
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		if picked.size() == 4:
			send()
		else:
			_show_cursor = true
			toggle(words[_cursor])
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_H:
		hint()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		mix()
	elif event.is_action_pressed("ui_accept"):
		_show_cursor = true
		toggle(words[_cursor])
	else:
		for way in [["ui_left", -1], ["ui_right", 1], ["ui_up", -2], ["ui_down", 2]]:
			if event.is_action_pressed(way[0], true):
				_cursor = posmod(_cursor + way[1], words.size())
				_show_cursor = true
				_changed = true


# --- Drawing --------------------------------------------------------------------

func _draw() -> void:
	Stars.row(self, Stars.corner(self, hud), stars(), 3)
	if bonus:
		Stars.row(self, Stars.corner(self, hud) + Vector2(0, 46), 1, 1, 20.0, Ui.ACCENT)
	for i in found.size():
		_draw_strip(_strip(i), found[i])
	for i in words.size():
		_draw_tag(i)


## A luggage tag: cut corners and a hole on the left. A picked one is black.
func _draw_tag(at: int) -> void:
	var word := words[at]
	var rect := _tag(at)
	var chosen := word in picked
	if _slide.has(word):
		rect.position.y += sin(_slide[word] * PI) * 16.0 * (1.0 if at % 2 == 0 else -1.0)
	if chosen and _shake > 0.0:
		rect.position.x += sin(_shake * 55.0) * 8.0
	var cut := minf(30.0, rect.size.y * 0.36)
	var shape := PackedVector2Array([
		rect.position + Vector2(cut, 0), Vector2(rect.end.x, rect.position.y), rect.end,
		Vector2(rect.position.x + cut, rect.end.y), Vector2(rect.position.x, rect.end.y - cut), rect.position + Vector2(0, cut)])
	if not chosen:
		draw_colored_polygon(shape, Color.WHITE)
	shape.append(shape[0])
	if chosen:
		draw_polyline(shape, Ui.ACCENT, 7.0, true)
	var hole := Vector2(rect.position.x + 25.0, rect.get_center().y)
	Shapes.disc(self, hole, 9.0, Ui.ACCENT if chosen else Color.BLACK)
	if word in _marked:
		draw_rect(Rect2(rect.position.x + 44.0, rect.end.y - 15.0, rect.size.x - 60.0, 6.0), Color.WHITE if chosen else Color.BLACK)
	var size := _fit(word, 42, rect.size.x - 54.0)
	draw_string(_font, Vector2(rect.position.x + 40.0, rect.get_center().y + size * 0.36), word, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 48.0, size, Color.WHITE if chosen else Color.BLACK)
	if _show_cursor and at == _cursor:
		draw_rect(rect.grow(3.0), Ui.ACCENT if not chosen else Color.WHITE, false, 5.0)


func _draw_strip(rect: Rect2, group: int) -> void:
	Shapes.bar(self, rect, 22.0, Color(0.17, 0.17, 0.17))
	Signs.draw(self, group, Vector2(rect.position.x + 56.0, rect.get_center().y), 32.0, Color.WHITE)
	var its := home.keys().filter(func(word: String) -> bool: return home[word] == group)
	var line := ", ".join(its.map(func(word: String) -> String: return word.to_lower()))
	var space := rect.size.x - 124.0
	var title := titles[group].replace("___", "...")
	draw_string(_font, Vector2(rect.position.x + 108.0, rect.position.y + 54.0), title, HORIZONTAL_ALIGNMENT_LEFT, space, _fit(title, 36, space), Color.WHITE)
	draw_string(_font, Vector2(rect.position.x + 108.0, rect.position.y + 100.0), line, HORIZONTAL_ALIGNMENT_LEFT, space, _fit(line, 32, space), Color(0.8, 0.8, 0.8))


func _fit(text: String, size: int, space: float) -> int:
	var long := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	return size if long <= space else int(size * space / long)


func _make_button(caption: String, action: Callable, kind: Ui.Kind) -> Button:
	var node := Ui.button(caption, kind)
	node.focus_mode = Control.FOCUS_NONE
	node.custom_minimum_size = Vector2.ZERO
	node.pressed.connect(action)
	add_child(node)
	return node
