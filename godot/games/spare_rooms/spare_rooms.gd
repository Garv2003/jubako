extends Node2D
## Spare Rooms: all cards lie open. Build down in alternating suits, park single
## cards in four spare rooms and send every suit home from the ace up. A search
## has won every deal before, and every move can be taken back.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Save := preload("res://shared/save.gd")
const Cards := preload("res://shared/cards.gd")
const Shapes := preload("res://shared/shapes.gd")
const Kit := preload("res://shared/level_kit.gd")
const Logic := preload("res://games/spare_rooms/logic.gd")

const HINTS := [
	"Tap a card and it goes where it fits",
	"Build down: outlined on filled, or back",
	"A spare room holds any one card",
	"An empty column takes any card, too",
	"Keep a room empty as long as you can",
]
const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
const NONE := -1
const ROOMS := Logic.FIRST
const HOMES := 30  # places of the four homes
const TAP := 18.0
const AUTO := 0.08
const DONE := 0.9
const MARKED := 4.0
const THINK := 5000  # millionths of a second in a frame
const PATIENCE := 480  # frames before it gives up, 8 seconds

static var _list: PackedStringArray

var level := 1
var state: Array = []
var target := 0
var moves := 0
var over := false
var stuck := false

var hud := Hud.new()

var _cards: Array[int] = []
var _ranks := 13
var _undo: Array = []
var _known := {}  # position -> next move on a way to win
var _shown := Logic.NOTHING
var _marked := 0.0
var _back := false  # the hint is to take a move back
var _search: Logic
var _thought := 0
var _auto := 0.0
var _finish := 0.0
var _seen := {}  # card -> where it is drawn
var _finger := NONE
var _press := Vector2.ZERO
var _grab := Vector2.ZERO
var _hand := Vector2.ZERO
var _from := NONE
var _count := 0
var _dragging := false
var _cursor := Vector2i(NONE, 1)  # place, and cards counted from the end
var _size := Vector2(78, 111)
var _step := 110.0  # from one column to the next
var _area := Rect2()
var _space := Rect2()
var _moving := true
var _kit := Kit.new()


static func list() -> PackedStringArray:
	if _list.is_empty():
		_list = FileAccess.get_file_as_string("res://games/spare_rooms/deals.txt").replace("\r", "").split("\n", false)
	return _list


## Ranks, columns, cards and the way of a deal. After the last one they come
## round again with their suits traded, which is won the same way.
static func info(number: int) -> Array:
	var parts := list()[(number - 1) % list().size()].split(" ")
	var trade := (number - 1) / list().size() % 8
	var cards: Array[int] = []
	for letter in parts[2]:
		var card := LETTERS.find(letter)
		var suit := card / 13
		if trade & (2 if suit % 2 else 1):
			suit = (suit + 2) % 4
		if trade & 4:
			suit = (suit + 1) % 4
		cards.append(suit * 13 + card % 13)
	var way: Array[Vector3i] = []
	for i in range(0, parts[3].length(), 3):
		way.append(read(parts[3].substr(i, 3)))
	return [int(parts[0]), int(parts[1]), cards, way]


static func read(step: String) -> Vector3i:
	var from := ROOMS + "ABCD".find(step[0]) if step[0] in "ABCD" else int(step[0])
	return Vector3i(from, step[1].hex_to_int(), Logic.HOME if step[2] == "H" else Logic.ROOM if step[2] == "R" else int(step[2]))


static func start_of(columns: int, cards: Array) -> Array:
	var all := []
	for i in columns:
		var column := PackedInt32Array()
		for k in range(i, cards.size(), columns):
			column.append(cards[k])
		all.append(column)
	return [all, PackedInt32Array([-1, -1, -1, -1]), PackedInt32Array([0, 0, 0, 0])]


func _ready() -> void:
	Cards.prepare(self)
	hud.setup(self, "spare_rooms", "SPARE ROOMS", HINTS[0])
	hud.next.connect(func() -> void: deal(level + 1))
	_kit.setup(hud, [["Undo", undo, KEY_Z], ["Hint", hint, KEY_H]])
	add_child(_kit)
	deal(Save.best("spare_rooms") + 1)
	refresh()
	Scenes.set_up(self)


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	var what := info(level)
	_ranks = what[0]
	_cards = what[2]
	state = start_of(what[1], _cards)
	target = what[3].size()
	_known.clear()
	_learn(state, what[3])
	moves = 0
	over = false
	_undo.clear()
	_auto = 0.0
	_finish = 0.0
	_search = null
	_cursor = Vector2i(NONE, 1)
	_drop_hand()
	_layout()
	_seen.clear()
	for card in _cards:
		_seen[card] = Vector2(_space.get_center().x - _size.x / 2.0, _space.position.y)
	_kit.reset()
	hud.title.text = "DEAL %d" % level
	hud.show_hint(HINTS[level - 1] if level <= HINTS.size() else "", 9999.0)
	hud.play("whoosh")
	_changed()


## Plays a way in secret, so that hints can follow it from any place on it.
func _learn(from: Array, way: Array) -> void:
	for move: Vector3i in way:
		_known[_key(from)] = move
		from = Logic.play(from, move)


## Unlike the key of the search it tells the columns and rooms apart.
func _key(what: Array) -> String:
	return "%s%s" % [what[0], what[1]]


## The number of cards to lift when the one `count` from the end is touched: a
## card that is held down stands for the whole run on it.
func liftable(from: int, count: int) -> int:
	if from >= ROOMS or from < 0:
		return 1
	return clampi(count, mini(1, state[0][from].size()), Logic.run_of(state[0][from]))


func cards_at(from: int, count: int) -> Array:
	if from < 0 or from >= HOMES:
		return []
	if from >= ROOMS:
		return [state[1][from - ROOMS]] if state[1][from - ROOMS] >= 0 else []
	return Array(state[0][from].slice(state[0][from].size() - count))


func move(from: int, count: int, to: int, free := false) -> bool:
	if over or not Logic.can_move(state, from, count, to):
		return false
	_undo.append([state, moves])
	var card := Logic.top_of(state, from)
	state = Logic.play(state, Vector3i(from, count, to))
	if not free:
		moves += 1
	if to == Logic.HOME:
		var suit := card / 13
		hud.play("good", 0.8 + state[2][suit] * 0.06)
		if state[2][suit] == _ranks:
			hud.play("great")
			hud.burst(_place(HOMES + suit) + _size / 2.0, Ui.ACCENT, 14)
	else:
		hud.play("tap", 1.15 if to >= ROOMS else 0.9)
	hud.buzz(8)
	if level <= HINTS.size() and moves == 6:
		hud.show_hint("", 0.0)
	_changed()
	return true


func undo() -> void:
	if over or _undo.is_empty():
		return
	_drop_hand()
	var old: Array = _undo.pop_back()
	state = old[0]
	moves = old[1]
	hud.play("tick", 0.8)
	_changed()


func won() -> bool:
	return state[2][0] + state[2][1] + state[2][2] + state[2][3] == _cards.size()


func _changed() -> void:
	hud.message.text = "%d / %d" % [moves, target]
	_unmark()
	_search = null
	_moving = true
	if won():
		over = true
		_finish = 0.0
		hud.play("great")
		hud.buzz(30)
		hud.show_hint("", 0.0)
		return
	var none := Logic.options(state).is_empty()
	if none:
		hud.show_hint("No move left. Take some back", 9999.0)
	elif stuck:
		hud.show_hint("", 0.0)
	stuck = none


func _unmark() -> void:
	_shown = Logic.NOTHING
	_back = false
	_marked = 0.0


## The first press shows a move, the second makes it. Off the known way it has
## to look for a new one, a little in every frame.
func hint() -> void:
	if over or _dragging or _search != null or Logic.is_settled(state):
		return
	if _shown != Logic.NOTHING:
		move(_shown.x, _shown.y, _shown.z)
	elif _back:
		undo()
	elif _known.has(_key(state)):
		_show(_known[_key(state)])
	else:
		_search = Logic.new()
		_search.begin(state)
		_thought = 0
		hud.show_hint("Looking for a way", 9999.0)
		hud.play("tick", 1.1)


func _show(what: Vector3i) -> void:
	_shown = what
	_marked = MARKED
	_moving = true
	hud.play("tick", 1.3)
	hud.show_hint("Press Hint again to do it", MARKED)


func _found() -> void:
	var way := _search.way
	_search = null
	if way.is_empty():
		_back = true
		_marked = MARKED
		hud.play("hit", 0.8)
		hud.show_hint("I see no way from here. Take a move back", MARKED)
	else:
		_learn(state, way)
		_show(way[0])


## Sends a card, or the run on it, to its best place: home, a column where it
## fits, a spare room, an empty column.
func send(from: int, count: int) -> bool:
	if from < 0 or from >= HOMES or cards_at(from, 1).is_empty():
		return false
	count = liftable(from, count)
	if count == 1 and move(from, 1, Logic.HOME):
		return true
	# Another part of the same run will do if this one fits nowhere.
	var most := liftable(from, 99)
	var wishes := [count]
	for other in range(1, most + 1):
		if other != count:
			wishes.append(other)
	for many: int in wishes:
		for to in state[0].size():
			if not state[0][to].is_empty() and move(from, many, to):
				return true
	if count == 1 and move(from, 1, Logic.ROOM):
		return true
	if from < ROOMS and count == state[0][from].size():
		return false
	for to in state[0].size():
		if state[0][to].is_empty():
			for many in range(count, 0, -1):
				if move(from, many, to):
					return true
	return false


func advance(delta: float) -> void:
	if _marked > 0.0:
		_marked -= delta
		if _marked <= 0.0:
			_unmark()
			_moving = true
	if _search != null:
		_search.think(THINK)
		_thought += 1
		if _search.over or _thought >= PATIENCE:
			_found()
	_glide_all(1.0 - exp(-delta * 20.0))
	_kit.advance(delta)
	if over:
		if _finish < DONE:
			_finish += delta
			if _finish >= DONE:
				var headline := "PERFECT" if moves <= target else "GREAT" if moves <= target * 1.3 else "SOLVED"
				hud.cleared(level, headline, "%d moves   Target %d" % [moves, target])
	elif _finger == NONE and Logic.is_settled(state):
		_auto += delta
		if _auto >= AUTO:
			_auto = 0.0
			_play_rest()


## These moves are free.
func _play_rest() -> void:
	for from: int in range(state[0].size()) + [ROOMS, ROOMS + 1, ROOMS + 2, ROOMS + 3]:
		if move(from, 1, Logic.HOME, true):
			return


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	if hud.area() != _area:
		_layout()
	if _moving:
		_moving = false
		queue_redraw()


# --- Places ---

func _layout() -> void:
	_area = hud.area()
	_space = _kit.place(_area)
	_step = minf(_area.size.x / 8.0, 116.0)
	var wide := minf(_step - 6.0, 100.0)
	_size = Vector2(wide, wide * Cards.TALL)
	_moving = true


func _left(at: float) -> float:
	return _space.get_center().x + (at - 4.0) * _step + (_step - _size.x) / 2.0


## Rooms on the left, homes on the right.
func _place(place: int) -> Vector2:
	var at := place - ROOMS if place < HOMES else 4 + place - HOMES
	return Vector2(_left(at), _space.position.y + 4.0)


func _top() -> float:
	return _space.position.y + _size.y + 40.0


## Long columns are pressed together to stay clear of the buttons.
func _strip(column: int) -> float:
	var room := _space.end.y - _top() - _size.y
	return minf(_size.x * 0.78, room / maxi(1, state[0][column].size() - 1))


func _slot(column: int, index: int) -> Vector2:
	return Vector2(_left(column + (8 - state[0].size()) / 2.0), _top() + _strip(column) * index)


func _glide_all(part: float) -> void:
	for column in state[0].size():
		var at := _slot(column, 0)
		var strip := _strip(column)
		for card in state[0][column]:
			_glide(card, at, part)
			at.y += strip
	for i in 4:
		if state[1][i] >= 0:
			_glide(state[1][i], _place(ROOMS + i), part)
		for rank in range(maxi(0, state[2][i] - 2), state[2][i]):
			_glide(i * 13 + rank, _place(HOMES + i), part)


func _glide(card: int, to: Vector2, part: float) -> void:
	var at: Vector2 = _seen[card]
	if at != to and not (_dragging and card in _held()):
		_seen[card] = to if at.distance_squared_to(to) < 0.5 else at.lerp(to, part)
		_moving = true


## The place and the number of cards under a point.
func find(point: Vector2) -> Vector2i:
	var gap := (_step - _size.x) / 2.0
	for i in 4:
		for place: int in [ROOMS + i, HOMES + i]:
			if Rect2(_place(place), _size).grow_individual(gap, 14.0, gap, 14.0).has_point(point):
				return Vector2i(place, 1)
	for column in state[0].size():
		var left := _slot(column, 0).x
		if point.x < left - gap or point.x > left + _size.x + gap or point.y < _top() - 16.0:
			continue
		var count: int = state[0][column].size()
		for i in range(count - 1, -1, -1):
			var top := _slot(column, i).y
			if point.y >= top - (16.0 if i == 0 else 0.0) and point.y <= top + _size.y + 30.0:
				return Vector2i(column, count - i)
		return Vector2i(column, 0)
	return Vector2i(NONE, 0)


# --- Input ---

func _unhandled_input(event: InputEvent) -> void:
	if over:
		return
	if event is InputEventScreenTouch:
		if event.pressed and _finger == NONE:
			_touch(event.index, event.position)
		elif not event.pressed and event.index == _finger:
			_let_go(event.position)
	elif event is InputEventScreenDrag and event.index == _finger:
		if not _dragging and event.position.distance_to(_press) > TAP and not cards_at(_from, _count).is_empty():
			_dragging = true
			hud.play("tick")
		_hand = event.position - _grab
		if _dragging:
			_moving = true
	elif _kit.key(event):
		pass
	elif event.is_action_pressed("ui_accept"):
		if _cursor.x == NONE:
			_cursor = Vector2i(0, 1)
		elif not send(_cursor.x, _cursor.y):
			hud.play("tick", 0.6)
		_fix_cursor()
	else:
		var way := Kit.way(event)
		if way != Vector2i.ZERO:
			_arrow(way)


func _touch(finger: int, point: Vector2) -> void:
	_cursor.x = NONE
	_moving = true
	var what := find(point)
	if what.x == NONE:
		return
	_finger = finger
	_press = point
	_from = what.x
	_count = liftable(what.x, what.y)
	if what.x < ROOMS and _count > 0:
		_grab = point - _slot(what.x, state[0][what.x].size() - _count)
		# Grabbed above the run: the finger still holds its first card.
		_grab.y = clampf(_grab.y, 10.0, _size.y)
	else:
		_grab = _size / 2.0
	_hand = point - _grab


func _let_go(point: Vector2) -> void:
	var from := _from
	var count := _count
	var dragged := _dragging
	_drop_hand()
	if not dragged:
		if point.distance_to(_press) <= TAP * 2.0 and not send(from, count):
			hud.play("tick", 0.6)
		return
	# The middle of the first card counts, then the finger.
	for at: Vector2 in [_hand + _size / 2.0, point]:
		if at.y < _top() - 8.0:
			if at.x > _space.get_center().x:
				if move(from, count, Logic.HOME):
					return
			elif from < ROOMS and (move(from, count, find(at).x) or move(from, count, Logic.ROOM)):
				return
			continue
		for to in state[0].size():
			if absf(at.x - _slot(to, 0).x - _size.x / 2.0) <= _step / 2.0 and move(from, count, to):
				return
	hud.play("tick", 0.7)


func _drop_hand() -> void:
	_finger = NONE
	_from = NONE
	_count = 0
	_dragging = false
	_moving = true


func _held() -> Array:
	return cards_at(_from, _count) if _dragging else []


func _arrow(way: Vector2i) -> void:
	var columns: int = state[0].size()
	if _cursor.x == NONE:
		_cursor = Vector2i(0, 1)
	elif _cursor.x >= ROOMS:
		if way.x != 0:
			_cursor.x = ROOMS + posmod(_cursor.x - ROOMS + way.x, 4)
		elif way == Vector2i.DOWN:
			_cursor = Vector2i(mini(_cursor.x - ROOMS, columns - 1), 1)
	elif way.x != 0:
		_cursor = Vector2i(posmod(_cursor.x + way.x, columns), 1)
	elif way == Vector2i.DOWN:
		_cursor.y -= 1
	elif _cursor.y < Logic.run_of(state[0][_cursor.x]):
		_cursor.y += 1
	else:
		_cursor = Vector2i(ROOMS + mini(_cursor.x, 3), 1)
	hud.play("tick", 1.2)
	_fix_cursor()


func _fix_cursor() -> void:
	if _cursor.x >= 0 and _cursor.x < ROOMS:
		_cursor.y = clampi(_cursor.y, 1, maxi(1, Logic.run_of(state[0][_cursor.x])))
	_moving = true


# --- Drawing ---

func _draw() -> void:
	var held := _held()
	var late := []  # cards on their way lie on top
	for i in 4:
		var at := _place(ROOMS + i)
		_draw_room(at)
		var card: int = state[1][i]
		if card >= 0 and card not in held:
			_put(card, at, _size.y, true, late)
		at = _place(HOMES + i)
		Cards.slot(self, Rect2(at, _size), 0.42)
		Cards.pip(self, at + _size / 2.0, _size.x * 0.5, i, Color(0.45, 0.45, 0.45))
		for rank in range(maxi(0, state[2][i] - 2), state[2][i]):
			_put(i * 13 + rank, at, _size.y, true, late)
	for column in state[0].size():
		var cards: PackedInt32Array = state[0][column]
		var at := _slot(column, 0)
		if cards.is_empty():
			Cards.slot(self, Rect2(at, _size), 0.24)
		var strip := _strip(column)
		for i in cards.size():
			if cards[i] not in held:
				_put(cards[i], at, strip, i == cards.size() - 1, late)
			at.y += strip
	for card: int in late:
		_draw_card(_seen[card], card, _size.x * 0.62, true)
	if _shown != Logic.NOTHING:
		_mark(_shown.x, _shown.y)
		var to := _shown.z
		if to == Logic.HOME:
			to = HOMES + Logic.top_of(state, _shown.x) / 13
		elif to == Logic.ROOM:
			to = ROOMS + state[1].find(-1)
		_mark(to, 1)
	if _cursor.x != NONE:
		_mark(_cursor.x, _cursor.y)
	if not held.is_empty():
		var strip := _size.x * 0.62
		Cards.frame(self, Rect2(_hand, _size + Vector2(0, strip * (held.size() - 1))), Ui.ACCENT)
		for i in held.size():
			_seen[held[i]] = _hand + Vector2(0, strip * i)
			_draw_card(_seen[held[i]], held[i], strip, i == held.size() - 1)


func _put(card: int, to: Vector2, strip: float, open: bool, late: Array) -> void:
	if _seen[card].distance_squared_to(to) > 4.0:
		late.append(card)
	else:
		_draw_card(_seen[card], card, strip, open)


## Rank and suit fill the strip that shows, however narrow it gets.
func _draw_card(at: Vector2, card: int, strip: float, open: bool) -> void:
	var wide := _size.x
	draw_texture_rect(Cards._blank, Rect2(at, _size), false)
	var tall := minf(strip, wide * 0.62)
	var text: String = Cards.RANKS[card % 13]
	var middle := 2.0 + tall / 2.0
	var long := text.length() > 1
	Cards.text_at(self, at + Vector2(wide * (0.32 if long else 0.29), middle), text, int(minf(wide * 0.54, tall * 1.08)), Color.BLACK, 0.84 if long else 1.0)
	Cards.pip(self, at + Vector2(wide * 0.76, middle), minf(wide * 0.38, tall * 0.84), card / 13, Color.BLACK)
	if open:
		Cards.pip(self, at + Vector2(wide * 0.5, _size.y - wide * 0.4), wide * 0.58, card / 13, Color.BLACK)


## A spare room: a place with a roof.
func _draw_room(at: Vector2) -> void:
	Cards.slot(self, Rect2(at, _size), 0.42)
	var ink := Color(0.42, 0.42, 0.42)
	draw_line(at + Vector2(-1, -4), at + Vector2(_size.x / 2.0, -20), ink, 5.0, true)
	draw_line(at + Vector2(_size.x + 1, -4), at + Vector2(_size.x / 2.0, -20), ink, 5.0, true)


func _mark(place: int, count: int) -> void:
	var rect := Rect2(_place(place), _size) if place >= ROOMS else Rect2(_slot(place, 0), _size)
	if place < ROOMS and not state[0][place].is_empty():
		var size: int = state[0][place].size()
		rect.position = _slot(place, size - count)
		rect.size.y += _strip(place) * (count - 1)
	Cards.outline(self, rect, Ui.ACCENT)
