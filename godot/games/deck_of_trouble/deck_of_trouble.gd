extends Node2D
## Deck of Trouble: the deck is a dungeon, and four cards make a room. Deal with
## three, and the fourth waits next door. Swords go blunt with every fight, so
## it can be wiser to take a small monster by hand.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Cards := preload("res://shared/cards.gd")
const Save := preload("res://shared/save.gd")
const Kit := preload("res://shared/level_kit.gd")
const Logic := preload("res://games/deck_of_trouble/logic.gd")
const Art := preload("res://games/deck_of_trouble/creatures.gd")

const HINTS := [
	"Tap a monster, then sword or hands",
	"Every fight makes the sword blunt by 2",
	"Tap the bottle to drink. 20 is full",
	"A small monster? Spare the sword",
	"Too much trouble? Sneak past the room",
]
const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
const BELT := 164.0
const SIDE := 104.0
const GAP := 14.0
const TAP := 18.0
const AWAY := 0.45
const WELL := [15, 7]  # health left for three and for two stars

static var _list: PackedStringArray

var level := 1
var deck: Array = []
var slots: Array = [-1, -1, -1, -1]
var state := PackedInt32Array([20, 0, 0])
var candles := 2
var taken := 0  # cards dealt with in this room
var need := 3
var total := 52
var picked := -1  # a monster that waits for sword or hands
var over := false
var won := false
var hinted := 0

var hud := Hud.new()

var _trail: Array = []  # states since the room was dealt
var _first: Array = []  # [state, room] when it was
var _shown: Array = []  # the step a hint shows, [["sneak"]] or [["undo"]]
var _stuck := false
var _seen := {}  # card -> where it is drawn
var _gone: Array = []  # [card, place, age]
var _pulse := 9.0  # since the health changed
var _hurt := 0
var _finish := -1.0
var _finger := -1
var _from := Vector2.ZERO
var _hand := Vector2.ZERO
var _held := -1
var _dragging := false
var _fresh := false
var _cursor := -1  # 0 to 3 cards, 4 sword, 5 heart, 6 bottle, 7 sneak
var _keys := false
var _card := Vector2(200, 284)
var _places: Array[Rect2] = []
var _boxes: Array[Rect2] = []  # sword, heart, bottle
var _pile := Rect2()
var _sneak := Rect2()
var _area := Rect2()
var _moving := true
var _gliding := false
var _desk := Node2D.new()  # the pile, the door and the belt, drawn only on a change
var _kit := Kit.new()


static func list() -> PackedStringArray:
	if _list.is_empty():
		_list = FileAccess.get_file_as_string("res://games/deck_of_trouble/decks.txt").replace("\r", "").split("\n", false)
	return _list


## The cards of a dungeon. Past the list the later ones come back with spades
## and clubs traded, which is the same trouble with other faces.
static func cards_of(number: int) -> Array:
	var found := Kit.pick(number, list().size())
	var cards := []
	for letter in list()[found[0]]:
		var card := LETTERS.find(letter)
		if found[1] % 2 == 1 and card / 13 % 2 == 0:
			card = (card + 26) % 52
		cards.append(card)
	return cards


func _ready() -> void:
	Shapes.prepare(self)
	Cards.prepare(self)
	Shapes.prepare(_desk)
	Cards.prepare(_desk)
	_desk.show_behind_parent = true
	_desk.draw.connect(_draw_desk)
	add_child(_desk)
	hud.setup(self, "deck_of_trouble", "DECK OF TROUBLE", HINTS[0])
	hud.next.connect(func() -> void: deal(level + 1))
	_kit.setup(hud, [["Undo", undo, KEY_Z], ["Hint", hint, KEY_H]])
	_kit.finished.connect(_end)
	add_child(_kit)
	deal(Save.best("deck_of_trouble") + 1)
	refresh()
	Scenes.set_up(self)


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	deck = cards_of(level)
	total = deck.size()
	slots = [-1, -1, -1, -1]
	state = PackedInt32Array([Logic.FULL, 0, 0])
	candles = Logic.CANDLES
	over = false
	won = false
	hinted = 0
	picked = -1
	_seen.clear()
	_gone.clear()
	_pulse = 9.0
	_finish = -1.0
	_finger = -1
	_held = -1
	_dragging = false
	_cursor = -1
	_keys = false
	_kit.reset()
	hud.title.text = "DUNGEON %d" % level
	hud.play("whoosh")
	_layout()
	_open_room()


## Fills the empty places from the deck.
func _open_room() -> void:
	for i in 4:
		if slots[i] < 0 and not deck.is_empty():
			slots[i] = deck.pop_front()
			_seen[slots[i]] = _pile.position
	taken = 0
	need = Logic.to_take(room().size(), deck.size())
	_trail.clear()
	_first = [state, room()]
	_changed()


func room() -> Array:
	return slots.filter(func(card: int) -> bool: return card >= 0)


func left() -> int:
	return room().size() + deck.size()


func can_sneak() -> bool:
	return not over and candles > 0 and taken == 0 and room().size() == 4 and deck.size() >= 4


func _changed() -> void:
	picked = -1
	_shown = []
	_moving = true
	hud.message.text = "%d cards left" % left() if left() != 1 else "1 card left"
	_stuck = false
	if over:
		return
	if room().is_empty() and deck.is_empty():
		over = true
		won = true
		hud.message.text = "All clear"
		hud.show_hint("", 0.0)
		hud.burst(_boxes[1].get_center(), Ui.ACCENT, 18)
		_kit.celebrate(rating())
		return
	if Logic.plan(state, room(), need - taken, true)[0] <= Logic.LOST:
		_stuck = true
		if can_sneak():
			hud.show_hint("Too much trouble. Sneak past", 9999.0)
		elif taken > 0 and Logic.plan(_first[0], _first[1], need, true)[0] > Logic.LOST:
			hud.show_hint("No way on like this. Take it back", 9999.0)
		else:
			over = true
			_finish = 0.0
			hud.show_hint("", 0.0)
			hud.play("bad", 0.8)
		return
	_tell()


func _tell() -> void:
	hud.show_hint(HINTS[level - 1] if level <= HINTS.size() else "Deal with %d of them" % (need - taken), 9999.0)


# --- Moves ---

## Deals with a card. Monsters are fought with the sword unless `hands`.
func take(card: int, hands := false) -> bool:
	if over or not card in slots:
		return false
	var monster := Logic.kind(card) == Logic.MONSTER
	var after := Logic.deal_with(state, card, hands or state[1] == 0)
	if after.is_empty():
		hud.play("hit", 0.7)
		hud.show_hint("That would be too much for you", 4.0)
		return false
	_keep()
	var at := slots.find(card)
	_gone.append([card, _seen[card], 0.0])
	slots[at] = -1
	_hurt = state[0] - after[0]
	if _hurt != 0:
		_pulse = 0.0
	if monster:
		hud.play("hit" if _hurt > 0 else "good", 1.2 - _hurt * 0.04 if _hurt > 0 else 1.0 + Logic.value(card) * 0.03)
		hud.buzz(20 if _hurt > 0 else 8)
		if _hurt > 5:
			hud.shake(_hurt * 0.8)
		hud.burst(_seen[card] + _card / 2.0, Color.WHITE, 8)
	else:
		hud.play("good" if Logic.kind(card) == Logic.SWORD else "great" if _hurt < 0 else "tap", 1.1)
	state = after
	taken += 1
	if taken >= need:
		_open_room()
	else:
		_changed()
	return true


func _keep() -> void:
	_trail.append([state, slots.duplicate(), taken])


func drink() -> bool:
	if over or state[2] == 0:
		return false
	if state[0] >= Logic.FULL:
		hud.play("tick", 0.7)
		hud.show_hint("You are in full health", 3.0)
		return false
	_keep()
	var before := state[0]
	state = Logic.drink(state)
	_hurt = before - state[0]
	_pulse = 0.0
	hud.play("great", 1.2)
	_changed()
	return true


## Past an untouched room, which goes under the deck.
func sneak() -> bool:
	if not can_sneak():
		hud.play("bad", 1.2)
		if not over:
			hud.show_hint("No candle left" if candles == 0 else "Only before you touch a room" if taken > 0 else "There is nowhere to sneak to", 4.0)
		return false
	candles -= 1
	deck.append_array(room())
	slots = [-1, -1, -1, -1]
	hud.play("whoosh", 0.8)
	_open_room()
	return true


## Back to the start of the room at most: what the deck has shown stays shown.
func undo() -> void:
	if over:
		return
	if _trail.is_empty():
		hud.play("tick", 0.6)
		hud.show_hint("Undo ends at the door of a room", 4.0)
		return
	var kept: Array = _trail.pop_back()
	state = kept[0]
	for i in 4:
		if kept[1][i] != slots[i]:
			for gone: Array in _gone:
				if gone[0] == kept[1][i]:
					gone[2] = AWAY
	slots = kept[1]
	taken = kept[2]
	hud.play("tick", 0.8)
	_changed()


## The first press shows a good step, the second takes it.
func hint() -> void:
	if over:
		return
	if not _shown.is_empty():
		var step: Array = _shown[0]
		if step.is_empty():
			drink()
		elif step[0] is String:
			if step[0] == "sneak":
				sneak()
			else:
				undo()
		else:
			take(step[0], step.size() > 1 and step[1])
		return
	hinted += 1
	_shown = [advice()]
	var step: Array = _shown[0]
	picked = -1
	hud.play("tick", 1.3)
	var text := "Drink now"
	if not step.is_empty():
		if step[0] is String:
			text = "Sneak past this room" if step[0] == "sneak" else "Take the last step back"
		elif step.size() == 1:
			text = "Take this"
		else:
			text = "Bare hands will do" if step[1] and state[1] > 0 else "Fight this one"
	hud.show_hint(text, 9999.0)
	_moving = true


func advice() -> Array:
	var found := Logic.plan(state, room(), need - taken)
	if can_sneak() and Logic.should_sneak(state, room(), deck.size(), found):
		return ["sneak"]
	if found[0] <= Logic.LOST:
		return ["undo"]
	return found[1][0]


func rating() -> int:
	var count := 3 if state[0] >= WELL[0] else 2 if state[0] >= WELL[1] else 1
	return count if hinted == 0 else mini(count, 2 if hinted <= 3 else 1)


func _end() -> void:
	hud.cleared(level, "You made it", "%d health left. Three stars: %d, no hints" % [state[0], WELL[0]] if _kit.stars < 3 else "%d health left" % state[0])


func advance(delta: float) -> void:
	for gone: Array in _gone:
		if gone[2] < AWAY:
			gone[2] += delta
			_gliding = true
	while not _gone.is_empty() and _gone[0][2] >= AWAY:
		_gone.pop_front()
		_gliding = true
	if _pulse < 1.0:
		_pulse += delta
		_moving = true
	for i in 4:
		var card: int = slots[i]
		if card >= 0 and not (_dragging and card == _held):
			var to := _places[i].position
			if _seen[card] != to:
				_seen[card] = to if _seen[card].distance_to(to) < 1.0 else _seen[card].lerp(to, 1.0 - exp(-14.0 * delta))
				_gliding = true
	if _finish >= 0.0:
		_finish += delta
		if _finish >= 0.9:
			_finish = -1.0
			hud.finish_match("Chased out", "%d cards were left. The same deck waits for you" % left(), true)
	_kit.advance(delta)


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	if hud.area() != _area:
		_layout()
	if _moving:
		_desk.queue_redraw()
	if _moving or _gliding:
		_moving = false
		_gliding = false
		queue_redraw()


func _layout() -> void:
	_area = hud.area()
	_moving = true
	var space := _kit.place(_area)
	var wide := minf(space.size.x, 700.0)
	var left_edge := space.get_center().x - wide / 2.0
	_boxes.clear()
	for i in 3:
		_boxes.append(Rect2(left_edge + i * (wide + GAP) / 3.0, space.end.y - BELT, (wide - GAP * 2.0) / 3.0, BELT))
	space = space.grow_side(SIDE_BOTTOM, -BELT - 22.0)
	var across := minf((wide - SIDE * 2.0 - GAP * 3.0) / 2.0, (space.size.y - GAP) / 2.0 / Cards.TALL)
	_card = Vector2(across, across * Cards.TALL)
	var corner := space.get_center() - _card - Vector2(GAP, GAP) / 2.0
	_places.clear()
	for i in 4:
		_places.append(Rect2(corner + Vector2(i % 2, i / 2) * (_card + Vector2(GAP, GAP)), _card))
	_pile = Rect2(left_edge, corner.y, SIDE, SIDE * Cards.TALL)
	_sneak = Rect2(left_edge + wide - SIDE, corner.y, SIDE, 236.0)
	for i in 4:
		if slots[i] >= 0:
			_seen[slots[i]] = _places[i].position


# --- Input ---

func _spot(point: Vector2) -> int:
	for i in 4:
		if slots[i] >= 0 and _places[i].grow(5.0).has_point(point):
			return i
	for i in 3:
		if _boxes[i].grow(5.0).has_point(point):
			return 4 + i
	return 7 if _sneak.grow(6.0).has_point(point) else -1


## A tap, or Space on the same thing.
func press(spot: int) -> void:
	if over or spot < 0:
		return
	_shown = []
	_moving = true
	if spot < 4:
		var card: int = slots[spot]
		if card < 0:
			return
		if Logic.kind(card) != Logic.MONSTER or state[1] == 0:
			take(card)
		elif picked == card:
			take(card)
		else:
			picked = card
			hud.play("tick", 1.1)
			hud.show_hint("Sword or bare hands?", 9999.0)
	elif spot == 4:
		if picked >= 0:
			take(picked)
		else:
			hud.play("tick", 0.8)
			hud.show_hint("It takes %d off the next monster" % state[1] if state[1] else "Take a sword to fight better", 4.0)
	elif spot == 5:
		if picked >= 0:
			take(picked, true)
		else:
			hud.play("tick", 0.8)
			hud.show_hint("Your health. Do not let it run out", 4.0)
	elif spot == 6:
		if state[2] == 0:
			hud.play("tick", 0.7)
			hud.show_hint("The flask holds one potion", 4.0)
		else:
			drink()
	else:
		sneak()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_keys = false
		_moving = true
		if event.pressed and _finger == -1:
			_finger = event.index
			_from = event.position
			_hand = _from
			_dragging = false
			var spot := _spot(_from)
			_held = slots[spot] if spot >= 0 and spot < 4 and not over else -1
		elif not event.pressed and event.index == _finger:
			_finger = -1
			var held := _held
			var dragged := _dragging
			_held = -1
			_dragging = false
			if not dragged:
				if _spot(event.position) == _spot(_from):
					press(_spot(_from))
				elif _spot(event.position) < 0 and picked >= 0:
					picked = -1
				return
			# Dropped on the belt: on the sword, or on oneself.
			var on := _spot(event.position)
			if on >= 4 and on <= 6 and held in slots:
				take(held, Logic.kind(held) == Logic.MONSTER and on != 4)
	elif event is InputEventScreenDrag and event.index == _finger:
		_hand = event.position
		if _held >= 0 and not _dragging and _hand.distance_to(_from) > TAP:
			_dragging = true
			picked = _held if Logic.kind(_held) == Logic.MONSTER else -1
			_shown = []
			hud.play("tick")
		_gliding = _gliding or _dragging
	elif _kit.key(event):
		pass
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_C:
		sneak()
	elif event.is_action_pressed("ui_accept"):
		_keys = true
		if _cursor < 0:
			_go(Vector2.ZERO)
		else:
			press(_cursor)
			# A picked monster leads on to the sword.
			if picked >= 0:
				_cursor = 4
			elif _cursor < 4 and slots[_cursor] < 0 or _cursor == 4 or _cursor == 5:
				_go(Vector2.ZERO)
	else:
		var way := Kit.way(event)
		if way != Vector2i.ZERO:
			_keys = true
			_go(Vector2(way))


func _rect(spot: int) -> Rect2:
	return _places[spot] if spot < 4 else _boxes[spot - 4] if spot < 7 else _sneak


func _go(way: Vector2) -> void:
	_moving = true
	if way == Vector2.ZERO or _cursor < 0:
		for i in 4:
			if slots[i] >= 0:
				_cursor = i
				return
		return
	var least := INF
	var best := _cursor
	for spot in 8:
		if spot == _cursor or spot < 4 and slots[spot] < 0:
			continue
		var by := _rect(spot).get_center() - _rect(_cursor).get_center()
		var along := by.dot(way)
		var far := along + absf(by.dot(way.orthogonal())) * 1.6
		if along > 8.0 and far < least:
			least = far
			best = spot
	_cursor = best
	hud.play("tick", 1.2)


# --- Drawing ---

func _draw() -> void:
	var asked := -1
	if not _shown.is_empty() and not _shown[0].is_empty() and _shown[0][0] is int:
		asked = _shown[0][0]
	for i in 4:
		if slots[i] < 0:
			Shapes.bar(self, _places[i].grow(-3.0), 18.0, Color(0.1, 0.1, 0.1))
	for i in 4:
		var card: int = slots[i]
		if card < 0 or _dragging and card == _held:
			continue
		var rect := Rect2(_seen[card], _card)
		_draw_card(rect, card)
		if card == picked or card == asked:
			Cards.outline(self, rect.grow(-5.0), Ui.ACCENT)
	for gone: Array in _gone:
		var part: float = gone[2] / AWAY
		if part >= 1.0:
			continue
		var size := _card * (1.0 - part * 0.6)
		var to := _boxes[[1, 0, 2][Logic.kind(gone[0])]].get_center()
		var middle: Vector2 = gone[1] + _card / 2.0
		if Logic.kind(gone[0]) == Logic.MONSTER:
			# It takes to its heels.
			middle += Vector2((1.0 if middle.x > _area.get_center().x else -1.0) * part * part * 420.0, -absf(sin(part * PI * 2.0)) * 50.0)
			Shapes.disc(self, middle, size.y * 0.33, Color.WHITE)
			Art.monster(self, middle, size.y * 0.27, gone[0] >= 26, Logic.value(gone[0]))
		else:
			_draw_card(Rect2(middle.lerp(to, part) - size / 2.0, size), gone[0])
	if _keys and _cursor >= 0 and not over:
		Cards.outline(self, _rect(_cursor), Ui.ACCENT)
	if _dragging:
		var rect := Rect2(_hand - _card * Vector2(0.5, 0.62), _card)
		_seen[_held] = rect.position
		Cards.frame(self, rect, Ui.ACCENT)
		_draw_card(rect, _held)


## The number is what counts, so it is big. The suit is there as well.
func _draw_card(rect: Rect2, card: int) -> void:
	var wide := rect.size.x
	Shapes.bar(self, rect, wide * 0.1, Color.BLACK)
	Shapes.bar(self, rect.grow(-3.0), wide * 0.09, Color.WHITE)
	var number := Logic.value(card)
	Cards.text_at(self, rect.position + Vector2(wide * (0.21 if number > 9 else 0.17), wide * 0.19), str(number), int(wide * 0.3), Color.BLACK)
	Cards.pip(self, rect.position + Vector2(wide * 0.84, wide * 0.17), wide * 0.2, Cards.suit(card), Color.BLACK)
	var middle := rect.position + Vector2(wide * 0.5, rect.size.y * 0.6)
	match Logic.kind(card):
		Logic.MONSTER:
			Art.monster(self, middle, wide * 0.4, card >= 26, number)
		Logic.SWORD:
			Art.sword(self, middle, wide * 0.44, number)
		Logic.POTION:
			Art.bottle(self, middle, wide * 0.42, number)


func _draw_desk() -> void:
	_draw_pile()
	_draw_sneak()
	if not won:
		_draw_belt()


func _draw_pile() -> void:
	var count := deck.size()
	for i in mini(3, ceili(count / 12.0)):
		Cards.back(_desk, Rect2(_pile.position + Vector2(i * 4.0, -i * 5.0), _pile.size))
	if count == 0:
		Cards.slot(_desk, _pile, 0.3)
	var top := Vector2(maxi(0, mini(3, ceili(count / 12.0)) - 1) * 4.0, 0)
	Cards.text_at(_desk, _pile.get_center() + top, str(count), 38, Color.WHITE if count else Color(0.6, 0.6, 0.6))
	# What is still to do in this room.
	var y := _pile.end.y + 34.0
	for i in need:
		var at := Vector2(_pile.get_center().x + (i % 3 - (mini(need, 3) - 1) / 2.0) * 32.0, y + i / 3 * 32.0)
		Shapes.disc(_desk, at, 11.0, Color.WHITE if i < taken else Ui.DIM)
		if i >= taken:
			Shapes.disc(_desk, at, 7.0, Color.BLACK)


func _draw_sneak() -> void:
	var can := can_sneak()
	var lit: bool = _shown == [["sneak"]] or _stuck and can
	Shapes.bar(_desk, _sneak, 22.0, Ui.ACCENT if lit else Color.WHITE if can else Ui.DIM)
	if not lit:
		Shapes.bar(_desk, _sneak.grow(-4.0), 18.0, Color.BLACK)
	var ink := Color.BLACK if lit else Color.WHITE if can else Color(0.55, 0.55, 0.55)
	for i in Logic.CANDLES:
		Art.candle(_desk, Vector2(_sneak.get_center().x + (i - 0.5) * 42.0, _sneak.position.y + 52.0), 28.0, i < candles, ink)
	# A door ajar.
	var at := Vector2(_sneak.get_center().x, _sneak.position.y + 140.0)
	_desk.draw_rect(Rect2(at - Vector2(26, 34), Vector2(52, 70)), ink, false, 5.0)
	Kit.four(_desk, at + Vector2(-26, -34), at + Vector2(6, -22), at + Vector2(6, 46), at + Vector2(-26, 36), ink)
	Cards.text_at(_desk, Vector2(at.x, _sneak.end.y - 27.0), "Sneak", 28, ink)


## Sword, health and flask. With a monster picked they say what it will cost.
func _draw_belt() -> void:
	var asked: Array = _shown[0] if not _shown.is_empty() else ["none"]
	var by_hand: bool = asked.size() == 2 and asked[1] and state[1] > 0
	var by_sword: bool = asked.size() == 2 and not asked[1]
	for i in 3:
		var box := _boxes[i]
		var on := picked >= 0 and i < 2 or i == 0 and by_sword or i == 1 and by_hand or i == 2 and asked.is_empty()
		Shapes.bar(_desk, box, 24.0, Ui.ACCENT if on else Color(0.42, 0.42, 0.42))
		if not on:
			Shapes.bar(_desk, box.grow(-3.0), 21.0, Color(0.1, 0.1, 0.1))
		var ink := Color.BLACK if on else Color.WHITE
		var middle := box.get_center()
		match i:
			0:
				if state[1] > 0:
					Art.sword(_desk, middle + Vector2(-52, -16), 50.0, state[1], ink, 0.5)
					Cards.text_at(_desk, middle + Vector2(38, -20), str(state[1]), 66, ink)
				else:
					Art.sword(_desk, middle + Vector2(0, -16), 46.0, 6, Color(0.4, 0.4, 0.4), 0.5)
			1:
				Cards.pip(_desk, middle + Vector2(-50, -20), 74.0 + (sin(clampf(_pulse / 0.4, 0.0, 1.0) * PI) * 18.0), 1, ink)
				Cards.text_at(_desk, middle + Vector2(40, -20), str(state[0]), 62, ink)
				if _pulse < 1.0 and not on:
					var up := _pulse * 40.0
					Cards.text_at(_desk, Vector2(middle.x + 40, box.position.y - 14.0 - up), "%+d" % -_hurt, 46, Color.WHITE)
			2:
				if state[2] > 0:
					Art.bottle(_desk, middle + Vector2(-46, -20), 46.0, state[2], ink, Ui.ACCENT if on else Color(0.1, 0.1, 0.1))
					Cards.text_at(_desk, middle + Vector2(40, -20), str(state[2]), 62, ink)
				else:
					Art.bottle(_desk, middle + Vector2(0, -20), 42.0, 0, Color(0.4, 0.4, 0.4), Color(0.1, 0.1, 0.1))
		var foot := box.end.y - 26.0
		var text: String = ["Sword" if state[1] else "No sword", "", "Drink" if state[2] else "No potion"][i]
		if picked >= 0 and i < 2:
			var cost := Logic.loss(state, picked, i == 1)
			text = "%s: -%d" % [["Sword", "Hands"][i], cost] if cost > 0 else "No harm"
			if cost >= state[0]:
				text = "Too much"
		if text != "":
			Cards.text_at(_desk, Vector2(middle.x, foot), text, 30, ink if on or i == 0 and state[1] or i == 2 and state[2] else Color(0.65, 0.65, 0.65))
		else:
			var bar := Rect2(box.position.x + 22, foot - 9, box.size.x - 44, 18)
			Shapes.bar(_desk, bar, 9.0, Color(0.36, 0.36, 0.36))
			Shapes.bar(_desk, Rect2(bar.position, Vector2(maxf(18.0, bar.size.x * state[0] / Logic.FULL), 18)), 9.0, Color.WHITE)
