extends Node2D
## Say It Like: one person reads an ordinary sentence aloud in a secret mood.
## The others show with their fingers which of six moods they heard.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Pass := preload("res://shared/pass.gd")
const Page := preload("res://shared/page.gd")
const Shapes := preload("res://shared/shapes.gd")
const Marks := preload("res://shared/marks.gd")
const Shuffle := preload("res://shared/words.gd")
const Evening := preload("res://shared/evening.gd")
const Lines := preload("res://games/say_it_like/lines.gd")

const CHOICES := 6
const BEAT := 0.8
const MOST := 3  # listeners who earn the reader points

enum Phase { NONE, SECRET, READ, COUNT, FINGERS, JUDGE, POINTS }

var rng := RandomNumberGenerator.new()
var phase := Phase.NONE
var sentence := ""
var moods: Array = []  # the six on show
var offered: Array = []  # the clear and the subtle one the reader may take
var mood := ""
var worth := 1
var order: Array[int] = []
var turn := 0

var hud := Hud.new()
var pass_round := Pass.new()
var ticks := Evening.Ticks.new()
var _fair := Evening.Fair.new()
var _deck: Evening.Deck
var _clear: Evening.Deck
var _subtle: Evening.Deck
var _time := 0.0
var _gains := {}


func _ready() -> void:
	hud.setup(self, "say_it_like", "SAY IT LIKE", "WHICH MOOD DO YOU HEAR?")
	Shapes.prepare(self)
	# Beside the other buttons, for the arrow keys, and below the curtain.
	pass_round.add_child(ticks)
	pass_round.move_child(ticks, 0)
	pass_round.setup(hud, "One reads a sentence in a secret mood\nThe others show which with fingers\nThe reader scores if they are right")
	pass_round.started.connect(_begin)
	pass_round.opened.connect(_opened)
	ticks.changed.connect(hud.play.bind("tick"))
	_deck = Evening.Deck.new("sentences", Lines.LIST, rng)
	_clear = Evening.Deck.new("clear_moods", Lines.CLEAR, rng)
	_subtle = Evening.Deck.new("subtle_moods", Lines.SUBTLE, rng)
	get_viewport().size_changed.connect(_resized)
	restart()
	Scenes.set_up(self)


func restart() -> void:
	sentence = ""
	mood = ""
	_go(Phase.NONE)
	pass_round.lobby()


func _go(to: Phase) -> void:
	phase = to
	_time = 0.0
	ticks.clear()
	queue_redraw()


func rounds() -> int:
	return 3 if pass_round.people <= 4 else 2


func private() -> bool:
	return phase == Phase.SECRET


func _begin() -> void:
	order = Evening.turns(pass_round.people, false, rounds())
	_fair.begin(pass_round, pass_round.people)
	turn = 0
	_next_turn()


func _next_turn() -> void:
	_deal()
	_go(Phase.SECRET)
	pass_round.hand(order[turn])


func _deal() -> void:
	mood = ""
	sentence = _deck.next()
	offered = [_clear.next(), _subtle.next()]
	moods = offered.duplicate()
	for list: Array in [Lines.CLEAR, Lines.SUBTLE]:
		var rest := list.filter(func(one: String) -> bool: return one not in moods)
		Shuffle.shuffle(rest, rng)
		moods.append_array(rest.slice(0, CHOICES / 2 - 1))
	Shuffle.shuffle(moods, rng)


func _opened() -> void:
	hud.message.text = "Pick a mood"
	pass_round.offer("How will you say it? Keep it secret", [
		["%s (1 point)" % offered[0], choose.bind(0)],
		["%s (2 points)" % offered[1], choose.bind(1)],
		["Give me another", again]])
	queue_redraw()


## Another sentence and other moods, at no cost.
func again() -> void:
	_deal()
	_opened()


func choose(which: int) -> void:
	mood = offered[which]
	worth = which + 1
	_go(Phase.READ)
	hud.message.text = "Read it aloud"
	pass_round.offer("Player %d reads, as often as you like" % (order[turn] + 1), [["We all know", _count, Ui.Kind.ACCENT]])
	if turn == 0:
		hud.show_hint("The others: pick a number in your head")


func _count() -> void:
	_go(Phase.COUNT)
	hud.message.text = "Fingers ready"
	pass_round.offer("", [])
	hud.play("tick", 0.8)


func _fingers() -> void:
	_go(Phase.FINGERS)
	hud.play("great")
	hud.buzz(30)
	hud.message.text = "Show fingers!"
	pass_round.offer("Keep them up", [["What was it?", _reveal, Ui.Kind.ACCENT]])


func listeners() -> Array:
	return range(pass_round.people).filter(func(who: int) -> bool: return who != order[turn])


func _reveal() -> void:
	_go(Phase.JUDGE)
	hud.play("good")
	hud.message.text = "Number %d" % (moods.find(mood) + 1)
	pass_round.offer("Tap everyone who showed %d" % (moods.find(mood) + 1), [["Done", _score, Ui.Kind.ACCENT]])
	_place(listeners().map(func(who: int) -> Array: return [who, false]))


func _place(items: Array) -> void:
	var room := Page.stage(hud, 1)
	var across := Pass.columns_for(items.size()) if items.size() <= 6 else 3
	var tall := ceili(float(items.size()) / across) * (Evening.Ticks.TALL + Evening.Ticks.SPACE)
	ticks.fill(items, across, Rect2(room.position.x, room.end.y - tall, room.size.x, tall))


func _score() -> void:
	_gains = {}
	var right := 0
	var who := listeners()
	for i in who.size():
		if ticks.on[i]:
			right += 1
			_gains[who[i]] = worth
	if right > 0:
		_gains[order[turn]] = worth * mini(right, MOST)
	for one: int in _gains:
		pass_round.score(one, _gains[one])
	_fair.turn_done(pass_round)
	for deck: Evening.Deck in [_deck, _clear, _subtle]:
		deck.keep()
	turn += 1
	_go(Phase.POINTS)
	hud.play("great" if right > 0 else "tick")
	hud.message.text = "%d heard it" % right if right > 0 else "Nobody heard it"
	if turn == order.size():
		pass_round.offer("", [["See who won", pass_round.finish, Ui.Kind.ACCENT]])
	else:
		pass_round.offer("Turn %d of %d. Only full rounds count" % [turn + 1, order.size()],
			[["End here", stop], ["Player %d" % (order[turn] + 1), _next_turn, Ui.Kind.ACCENT]], 2)


func stop() -> void:
	_fair.stop(pass_round)


func advance(delta: float) -> void:
	if hud.is_open():
		return
	pass_round.advance(delta)
	ticks.advance(delta)
	if phase == Phase.COUNT:
		var before := int(_time / BEAT)
		_time += delta
		if _time >= BEAT * 3.0:
			_fingers()
		elif int(_time / BEAT) != before:
			hud.play("tick", 0.8 + 0.2 * int(_time / BEAT))
			queue_redraw()


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))


func refresh() -> void:
	pass


func _resized() -> void:
	queue_redraw()
	if phase == Phase.JUDGE:
		var who := listeners()
		var kept := ticks.on.duplicate()
		_place(range(who.size()).map(func(i: int) -> Array: return [who[i], kept[i]]))


func _draw() -> void:
	if pass_round.covering or pass_round.waiting:
		return
	match phase:
		Phase.SECRET:
			var room := Page.stage(hud, 3)
			_bubble(Rect2(room.position + Vector2(0, 20), Vector2(room.size.x, minf(room.size.y - 80.0, 420.0))))
		Phase.READ, Phase.FINGERS:
			var room := Page.stage(hud, 1)
			_bubble(Rect2(room.position + Vector2(0, 10), Vector2(room.size.x, 230)))
			_moods(Rect2(room.position + Vector2(0, 290), room.size - Vector2(0, 290)))
		Phase.COUNT:
			Page.words(self, Page.stage(hud, 1).get_center(), str(3 - int(_time / BEAT)), 300)
		Phase.JUDGE:
			var room := Page.stage(hud, 1)
			var number := moods.find(mood) + 1
			Page.words(self, Vector2(room.get_center().x, room.position.y + 100), str(number), 190, Ui.ACCENT)
			Page.words(self, Vector2(room.get_center().x, room.position.y + 260), mood, 76)
			Page.words(self, Vector2(room.get_center().x, room.position.y + 340), "%d point%s for each who is right" % [worth, "" if worth == 1 else "s"], 36)
		Phase.POINTS:
			Evening.board(self, Page.stage(hud, 1), pass_round, _gains)


## The sentence in a speech bubble whose tail points at the reader's mark.
func _bubble(box: Rect2) -> void:
	Shapes.bar(self, box, 40.0, Color.WHITE)
	var foot := Vector2(box.position.x + 110, box.end.y - 2)
	draw_colored_polygon(PackedVector2Array([foot, foot + Vector2(60, 0), foot + Vector2(-10, 40)]), Color.WHITE)
	Marks.draw(self, order[turn], foot + Vector2(-50, 24), 18.0)
	Evening.large(self, box.get_center(), sentence, box.size - Vector2(60, 40), Color.BLACK, 96)


func _moods(room: Rect2) -> void:
	var tall := minf(room.size.y / CHOICES, 96.0)
	var top := room.position.y + (room.size.y - tall * CHOICES) / 2.0
	for i in CHOICES:
		var at := Vector2(room.position.x + 60, top + (i + 0.5) * tall)
		Shapes.disc(self, at, 33.0, Color.WHITE)
		Page.words(self, at, str(i + 1), 46, Color.BLACK)
		draw_string(ThemeDB.fallback_font, at + Vector2(62, 17), moods[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 48)
