extends Node2D
## All Four: join four numbers with plus, minus, times and divide until one is
## left, and it must be the target. Ten deals. Every deal can be swapped for a
## harder one that is worth three times as much.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Kit := preload("res://shared/level_kit.gd")
const Logic := preload("res://games/all_four/logic.gd")

const DEALS := 10
## For each deal: the kind it is, and the kind it can be swapped for.
const PLAN := ["ab", "ab", "ac", "bc", "bd", "cd", "cd", "ce", "de", "de"]
const EASY := 10
const TRIPLE := 30
const CLOCK := 60.0  # seconds, for those who switch it on
const REST := 1.5
const CARD := Vector2(236, 210)
const GAP := 26.0
const SIGN := 124.0  # a sign button
const ROOM := Vector2(660, 790)

static var _list := {}

var rng := RandomNumberGenerator.new()
var score := 0
var round_number := 0
var target := 10
var signs := 2  # how many kinds of sums are allowed
var triple := false
var hints := 0
var cards: Array = []  # {value, spot, text}, at most four
var first := -1  # chosen card
var sign := -1  # chosen sum
var timed := false  # the player wants a clock
var left := CLOCK
var rest := 0.0
var over := false

var hud := Hud.new()

var _past: Array = []
var _shown: Array = []  # what a hint shows: [card, card, sign]
var _kit := Kit.new()
var _cursor := 0  # 0 to 3 the cards, 4 to 7 the signs
var _show_cursor := false
var _changed := true
var _seen := Rect2()
var _pop := 1.0
var _shake := 0.0
var _last := -1  # the spot of the card made last
var _used := {}


static func deals(kind: String) -> Array:
	if _list.is_empty():
		for line in FileAccess.get_file_as_string("res://games/all_four/deals.txt").replace("\r", "").split("\n", false):
			var part := line.split(" ")
			if not _list.has(part[0]):
				_list[part[0]] = []
			_list[part[0]].append([int(part[1]), int(part[2]), int(part[3]), int(part[4])])
	return _list[kind]


func _ready() -> void:
	Shapes.prepare(self)
	hud.setup(self, "all_four", "ALL FOUR", "Tap a number, a sign, another number")
	_kit.setup(hud, [["Undo", undo, KEY_Z], ["Hint", hint, KEY_H], ["Swap", swap, KEY_X], ["Clock", clock, KEY_C]])
	add_child(_kit)
	restart()
	Scenes.set_up(self)


func restart() -> void:
	score = 0
	round_number = 0
	over = false
	_used.clear()
	_next()


func _next() -> void:
	round_number += 1
	triple = false
	_deal()
	hud.show_hint({1: "Tap a number, a sign, another number", 2: "Use all four numbers", 3: "Swap gives a harder deal worth three times", 4: "Now with times", 6: "Now make 24, with all four signs"}.get(round_number, ""), 99.0)


func _deal() -> void:
	var kind: String = PLAN[round_number - 1][int(triple)]
	target = 10 if kind in ["a", "b"] else 24
	signs = {"a": 2, "b": 3}.get(kind, 4)
	var all := deals(kind)
	var pick: Array = all[rng.randi_range(0, all.size() - 1)]
	while _used.has(pick):
		pick = all[rng.randi_range(0, all.size() - 1)]
	_used[pick] = true
	pick = pick.duplicate()
	for i in range(3, 0, -1):
		var k := rng.randi_range(0, i)
		var kept: int = pick[i]
		pick[i] = pick[k]
		pick[k] = kept
	cards.clear()
	for i in 4:
		cards.append({"value": Vector2i(pick[i], 1), "spot": i, "text": ""})
	hints = 0
	rest = 0.0
	left = CLOCK
	_past.clear()
	_shown = []
	_last = -1
	_clear_choice()
	_say()


func _clear_choice() -> void:
	first = -1
	sign = -1
	_changed = true


func _say() -> void:
	hud.message.text = "Make %d" % target
	hud.title.text = "Deal %d of %d   Score %d" % [round_number, DEALS, score]
	_changed = true


func worth() -> int:
	return maxi(0, TRIPLE - hints * 10 if triple else EASY - hints * 3)


func card_at(spot: int) -> int:
	for i in cards.size():
		if cards[i].spot == spot:
			return i
	return -1


## A tap on a card: chooses it, or finishes the sum.
func choose(spot: int) -> void:
	var at := card_at(spot)
	if over or rest > 0.0 or at < 0:
		return
	if first < 0 or sign < 0 or first == at:
		first = -1 if first == at and sign < 0 else at
		if first < 0:
			sign = -1
		hud.play("tick", 1.0)
		_changed = true
		return
	_join(first, at, sign)


func choose_sign(which: int) -> void:
	if over or rest > 0.0 or which < 0 or which >= signs:
		return
	if first < 0:
		hud.play("tick", 0.7)
		hud.show_hint("Tap a number first", 4.0)
		return
	sign = -1 if sign == which else which
	hud.play("tick", 1.2)
	_changed = true


func _join(a: int, b: int, op: int) -> void:
	var one: Dictionary = cards[a]
	var two: Dictionary = cards[b]
	var made := Logic.reckon(one.value, two.value, op)
	if made == Logic.NONE:
		hud.play("tick", 0.6)
		hud.show_hint("Nothing can be divided by zero", 4.0)
		_clear_choice()
		return
	_past.append(cards.duplicate())
	var spot: int = two.spot
	cards = cards.filter(func(card: Dictionary) -> bool: return card != one and card != two)
	cards.append({"value": made, "spot": spot, "text": [one.value, op, two.value]})
	_last = spot
	_pop = 0.0
	_shown = []
	_clear_choice()
	hud.buzz(12)
	if cards.size() > 1:
		hud.play("tap", 1.0 + (4 - cards.size()) * 0.15)
		# The result is ready for the next sum.
		first = cards.size() - 1
		if round_number == 1:
			hud.show_hint("Go on until one card is left", 99.0)
		return
	if made == Vector2i(target, 1):
		_solved()
	else:
		_shake = 0.4
		first = -1
		hud.play("hit", 0.8)
		hud.show_hint("That makes %s, not %d. Undo and try again" % [text_of(made), target], 99.0)


func _solved() -> void:
	var paid := worth()
	var fast := timed and left > 0.0 and hints == 0
	if fast:
		paid += (TRIPLE if triple else EASY) / 2
	score += paid
	rest = REST
	hud.play("great", 1.0 + 0.04 * round_number)
	hud.buzz(30)
	hud.burst(_card_rect(_last).get_center(), Ui.ACCENT, 20)
	hud.show_hint("%d! +%d%s" % [target, paid, " with the clock" if fast else ""], 99.0)
	_say()


func undo() -> void:
	if over or rest > 0.0:
		return
	if _past.is_empty():
		if first >= 0:
			_clear_choice()
		return
	cards = _past.pop_back()
	_last = -1
	_shown = []
	_clear_choice()
	hud.play("tick", 0.8)
	hud.show_hint("", 0.0)


## Shows the next step of a way that works, after going back if there is none
## from here. Asked again before the step is made, it costs nothing.
func hint() -> void:
	if over or rest > 0.0 or not _shown.is_empty():
		return
	var back := false
	var step := _step()
	while step.is_empty() and not _past.is_empty():
		cards = _past.pop_back()
		back = true
		step = _step()
	hints += 1
	_shown = step
	_last = -1
	_clear_choice()
	hud.play("good", 0.9)
	var a: Vector2i = cards[step[0]].value
	var b: Vector2i = cards[step[1]].value
	hud.show_hint("%s%s %s %s" % ["Not from there. Go back and try " if back else "Try ", text_of(a), ["plus", "minus", "times", "divided by"][step[2]], text_of(b)], 99.0)
	_say()


func _step() -> Array:
	return Logic.step(cards.map(func(card: Dictionary) -> Vector2i: return card.value), target, signs)


## The harder deal in place of this one, for good.
func swap() -> void:
	if over or rest > 0.0:
		return
	if triple:
		hud.play("tick", 0.7)
		hud.show_hint("Only one swap for every deal", 4.0)
		return
	triple = true
	_deal()
	hud.play("whoosh", 1.1)
	hud.show_hint("Worth %d now. Make %d" % [TRIPLE, target], 99.0)


func clock() -> void:
	if over:
		return
	timed = not timed
	left = CLOCK
	hud.play("tick", 1.1)
	hud.show_hint("Solve in %d seconds for half as much again" % int(CLOCK) if timed else "No clock. Take your time", 5.0)
	_say()


func advance(delta: float) -> void:
	if _pop < 1.0:
		_pop = minf(1.0, _pop + delta * 5.0)
		_changed = true
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta)
		_changed = true
	if over:
		return
	if rest > 0.0:
		rest -= delta
		if rest <= 0.0:
			if round_number >= DEALS:
				over = true
				hud.title.text = "ALL FOUR"
				hud.finish(score)
			else:
				_next()
		return
	if timed and left > 0.0:
		var before := ceili(left)
		left = maxf(0.0, left - delta)
		if ceili(left) != before:
			_changed = true
			if left <= 0.0:
				hud.show_hint("Time is up, but the deal still counts", 4.0)


static func text_of(value: Vector2i) -> String:
	return str(value.x) if value.y == 1 else "%d/%d" % [value.x, value.y]


# --- Input ----------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if _kit.key(event):
		return
	if event is InputEventScreenTouch and event.pressed:
		_show_cursor = false
		_changed = true
		for spot in 4:
			if _card_rect(spot).grow(GAP / 2.0).has_point(event.position):
				choose(spot)
				return
		for which in signs:
			if _sign_rect(which).grow(10.0).has_point(event.position):
				choose_sign(which)
				return
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.unicode:
			43:
				choose_sign(Logic.PLUS)
				return
			45:
				choose_sign(Logic.MINUS)
				return
			42:
				choose_sign(Logic.TIMES)
				return
			47:
				choose_sign(Logic.OVER)
				return
	if event.is_action_pressed("ui_accept"):
		_show_cursor = true
		_changed = true
		if _cursor < 4:
			choose(_cursor)
		else:
			choose_sign(_cursor - 4)
		return
	var way := Kit.way(event)
	if way != Vector2i.ZERO:
		_show_cursor = true
		_changed = true
		if _cursor < 4:
			if way.x != 0:
				_cursor ^= 1
			elif way.y > 0 and _cursor >= 2:
				_cursor = 4 + (_cursor - 2) * (signs - 1)
			else:
				_cursor ^= 2
		elif way.x != 0:
			_cursor = 4 + posmod(_cursor - 4 + way.x, signs)
		else:
			_cursor = (2 if way.y < 0 else 0) + int(_cursor - 4 >= signs / 2.0)


# --- Drawing --------------------------------------------------------------------

func refresh() -> void:
	var room := hud.area()
	if room != _seen:
		_seen = room
		_kit.place(room)
		_changed = true
	if _changed:
		_changed = false
		queue_redraw()


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	_kit.advance(delta)
	refresh()


## The board above the buttons.
func _board() -> Rect2:
	var room := hud.area().grow_side(SIDE_BOTTOM, -Kit.BAR - 20.0)
	var by := minf(room.size.x / ROOM.x, room.size.y / ROOM.y)
	return Rect2(room.get_center() - ROOM * by / 2.0, ROOM * by)


func _card_rect(spot: int) -> Rect2:
	var board := _board()
	var by := board.size.x / ROOM.x
	var at := Vector2(ROOM.x / 2.0 + (spot % 2 - 1) * CARD.x + (spot % 2 - 0.5) * GAP, 100.0 + spot / 2 * (CARD.y + GAP))
	return Rect2(board.position + at * by, CARD * by)


func _sign_rect(which: int) -> Rect2:
	var board := _board()
	var by := board.size.x / ROOM.x
	var at := Vector2(ROOM.x / 2.0 + (which - signs / 2.0) * (SIGN + 22.0) + 11.0, 618.0)
	return Rect2(board.position + at * by, Vector2(SIGN, SIGN) * by)


func _draw() -> void:
	var board := _board()
	var by := board.size.x / ROOM.x
	# What the deal pays, and the clock if somebody wants one.
	var pay := Rect2(board.position + Vector2(ROOM.x / 2.0 - 170.0, 14.0) * by, Vector2(340, 58) * by)
	Shapes.bar(self, pay, 20.0, Ui.ACCENT if triple else Color(0.3, 0.3, 0.3))
	Kit.write(self, pay.get_center(), "Triple: %d points" % worth() if triple else "%d points" % worth(), int(32 * by), Color.BLACK if triple else Color.WHITE)
	if timed:
		var at := board.position + Vector2(ROOM.x - 60.0, 43.0) * by
		draw_arc(at, 34.0 * by, -PI / 2.0, -PI / 2.0 + TAU * maxf(left / CLOCK, 0.001), 40, Color.WHITE, 6.0 * by)
		Kit.write(self, at, str(ceili(left)), int(30 * by), Color.WHITE)
	for spot in 4:
		var rect := _card_rect(spot)
		var at := card_at(spot)
		if at < 0:
			Shapes.bar(self, rect.grow(-CARD.y * 0.28 * by), 14.0, Color(0.14, 0.14, 0.14))
		else:
			_draw_card(cards[at], rect, by, at == first, not _shown.is_empty() and at in _shown.slice(0, 2))
		if _show_cursor and _cursor == spot:
			draw_rect(rect.grow(9.0), Ui.ACCENT, false, 5.0)
	for which in signs:
		var rect := _sign_rect(which)
		var on: bool = which == sign or not _shown.is_empty() and _shown[2] == which
		var ready: bool = first >= 0 or on
		Shapes.bar(self, rect, 26.0 * by, Ui.ACCENT if on else Color.WHITE if ready else Color(0.6, 0.6, 0.6))
		if not on:
			Shapes.bar(self, rect.grow(-5.0 * by), 22.0 * by, Color.BLACK)
		_draw_sign(which, rect.get_center(), 30.0 * by, Color.BLACK if on else Color.WHITE if ready else Color(0.75, 0.75, 0.75))
		if _show_cursor and _cursor == 4 + which:
			draw_rect(rect.grow(9.0), Ui.ACCENT, false, 5.0)


func _draw_card(card: Dictionary, rect: Rect2, by: float, chosen: bool, shown: bool) -> void:
	var box := rect
	if card.spot == _last:
		box = box.grow(sin(_pop * PI) * 12.0)
		if _shake > 0.0:
			box.position.x += sin(_shake * 50.0) * 8.0
	if chosen:
		box.position.y -= 10.0 * by
	if chosen or shown:
		Shapes.bar(self, box.grow(11.0 * by), 34.0 * by, Ui.ACCENT)
		Shapes.bar(self, box.grow(4.0 * by), 28.0 * by, Color.BLACK)
	var solved: bool = rest > 0.0
	Shapes.bar(self, box, 26.0 * by, Ui.ACCENT if solved else Color.WHITE)
	var middle := box.get_center()
	var made: bool = card.text is Array
	if made:
		middle.y -= 20.0 * by
	var value: Vector2i = card.value
	if value.y == 1:
		Kit.write(self, middle, str(value.x), int((112 if absi(value.x) < 100 else 84) * by), Color.BLACK)
	else:
		# A fraction is written over a line.
		Kit.write(self, middle + Vector2(0, -36) * by, str(value.x), int(64 * by), Color.BLACK)
		draw_line(middle + Vector2(-46, 0) * by, middle + Vector2(46, 0) * by, Color.BLACK, 6.0 * by)
		Kit.write(self, middle + Vector2(0, 38) * by, str(value.y), int(64 * by), Color.BLACK)
	if made:
		var foot := Vector2(box.get_center().x, box.end.y - 26.0 * by)
		Kit.write(self, foot + Vector2(-52, 0) * by, text_of(card.text[0]), int(30 * by), Color(0.25, 0.25, 0.25))
		_draw_sign(card.text[1], foot, 10.0 * by, Color(0.25, 0.25, 0.25))
		Kit.write(self, foot + Vector2(52, 0) * by, text_of(card.text[2]), int(30 * by), Color(0.25, 0.25, 0.25))


func _draw_sign(which: int, at: Vector2, size: float, ink: Color) -> void:
	var thick := size * 0.4
	match which:
		Logic.PLUS:
			draw_line(at - Vector2(size, 0), at + Vector2(size, 0), ink, thick)
			draw_line(at - Vector2(0, size), at + Vector2(0, size), ink, thick)
		Logic.MINUS:
			draw_line(at - Vector2(size, 0), at + Vector2(size, 0), ink, thick)
		Logic.TIMES:
			draw_line(at - Vector2(size, size) * 0.75, at + Vector2(size, size) * 0.75, ink, thick)
			draw_line(at - Vector2(size, -size) * 0.75, at + Vector2(size, -size) * 0.75, ink, thick)
		Logic.OVER:
			draw_line(at - Vector2(size, 0), at + Vector2(size, 0), ink, thick)
			for way: float in [-1.0, 1.0]:
				Shapes.disc(self, at + Vector2(0, way * size * 0.72), thick * 0.62, ink)
