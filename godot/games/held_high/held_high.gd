extends Node2D
## Held High: one person holds the device up and cannot see the word on it. The
## others describe it or act it out. Tipping it down means right, tipping it up
## skips; without a sensor a friend taps one half of the screen.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Pass := preload("res://shared/pass.gd")
const Page := preload("res://shared/page.gd")
const Shapes := preload("res://shared/shapes.gd")
const Tilt := preload("res://shared/tilt.gd")
const Evening := preload("res://shared/evening.gd")
const Tip := preload("res://shared/tip.gd")
const Words := preload("res://shared/guess_words.gd")

const SECONDS := 60.0
const FLASH := 0.5  # the clock stands still while the answer shows
const BEAT := 0.8
const TEAMS_FROM := 6
const LEVELS := ["Easy", "Mixed", "Tricky"]
const WORTH := [2, 3, 4]  # points a word
const LOST := 7.0  # seconds without an upright phone before taps are offered

enum Phase { NONE, LEVEL, RAISE, COUNT, PLAY, FLASH, REVIEW, POINTS }

var rng := RandomNumberGenerator.new()
var phase := Phase.NONE
var level := 0
var word := ""
var said: Array = []  # this turn: [word, whether it was guessed]
var order: Array[int] = []
var turn := 0
var tipping := false  # by the sensor, not by a friend's taps
var longways := OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")

var hud := Hud.new()
var pass_round := Pass.new()
var ticks := Evening.Ticks.new()
var tip := Tip.new()
var _tilt := Tilt.new()
var _fair := Evening.Fair.new()
var _decks: Array[Evening.Deck] = []
var _time := 0.0
var _page := 0
var _gains := {}


func _ready() -> void:
	hud.setup(self, "held_high", "HELD HIGH", "ONLY THE OTHERS MAY SEE THE WORD")
	Shapes.prepare(self)
	# Beside the other buttons, for the arrow keys, and below the curtain.
	pass_round.add_child(ticks)
	pass_round.move_child(ticks, 0)
	_tilt.set_process(false)
	_tilt.set_process_unhandled_input(false)
	add_child(_tilt)
	pass_round.setup(hud, "Hold it up so only the others see\nThey describe the word or act it out\nGuess all you can in one minute", 3, TEAMS_FROM)
	pass_round.started.connect(_begin)
	pass_round.opened.connect(_opened)
	pass_round.time_up.connect(_review)
	ticks.changed.connect(_ticked)
	_decks = [Evening.Deck.new("easy", Words.EASY, rng), Evening.Deck.new("middle", Words.MIDDLE, rng), Evening.Deck.new("tricky", Words.TRICKY, rng)]
	get_viewport().size_changed.connect(_resized)
	restart()
	Scenes.set_up(self)


func restart() -> void:
	word = ""
	said.clear()
	_go(Phase.NONE)
	pass_round.lobby()


func _go(to: Phase) -> void:
	phase = to
	_time = 0.0
	ticks.clear()
	queue_redraw()


func rounds() -> int:
	return 2 if pass_round.people <= 4 else 1


## Whether the word is on show, which the one who holds it must not see.
func private() -> bool:
	return phase in [Phase.PLAY, Phase.FLASH]


func _begin() -> void:
	tipping = _tilt.has_sensor()
	order = Evening.turns(pass_round.people, pass_round.teams, rounds())
	_fair.begin(pass_round, 2 if pass_round.teams else pass_round.people)
	turn = 0
	_next_turn()


func _next_turn() -> void:
	word = ""
	said.clear()
	_go(Phase.LEVEL)
	pass_round.hand(order[turn], "You will guess")


func _opened() -> void:
	hud.message.text = "Which words?"
	var list := []
	for i in 3:
		list.append(["%s words: %d points each" % [LEVELS[i], WORTH[i]], choose.bind(i)])
	pass_round.offer("Player %d, you guess. Pick what you like" % (order[turn] + 1), list)
	queue_redraw()


func choose(which: int) -> void:
	level = which
	_raise()


func _raise() -> void:
	_go(Phase.RAISE)
	hud.message.text = "Hold on tight"
	var list := [["Ready", count_down, Ui.Kind.ACCENT]]
	if _tilt.has_sensor():
		list.append(["A friend taps instead" if tipping else "Tip it instead", _swap])
	pass_round.offer("", list)


func _swap() -> void:
	tipping = not tipping
	_raise()


func count_down() -> void:
	_go(Phase.COUNT)
	tip.rest()
	hud.message.text = ""
	pass_round.offer("", [])
	hud.play("tick", 0.8)


func _start() -> void:
	_go(Phase.PLAY)
	hud.play("great")
	hud.buzz(30)
	pass_round.clock(SECONDS)
	_draw_word()


func _draw_word() -> void:
	var which := level if level != 1 else rng.randi_range(0, 2)
	word = _decks[which].next()
	_go(Phase.PLAY)


## The word was guessed, or is skipped. A skipped one costs nothing.
func answer(right: bool) -> void:
	if phase != Phase.PLAY:
		return
	said.append([word, right])
	if right:
		hud.play("good", 1.0 + 0.12 * mini(count_right(), 12))
	else:
		hud.play("whoosh")
	hud.buzz(40 if right else 15)
	_go(Phase.FLASH)


func count_right() -> int:
	return said.filter(func(one: Array) -> bool: return one[1]).size()


func _review() -> void:
	if phase == Phase.PLAY:
		said.append([word, false])
	word = ""
	hud.play("hit")
	hud.buzz(120)
	_page = 0
	_show_page()


func _rows() -> int:
	return maxi(1, int(Page.stage(hud, 1).size.y / (Evening.Ticks.TALL + Evening.Ticks.SPACE)))


func _show_page() -> void:
	_go(Phase.REVIEW)
	var each := _rows() * 2
	ticks.fill(said.slice(_page * each, (_page + 1) * each), 2, Page.stage(hud, 1))
	var list := [["Done", _score, Ui.Kind.ACCENT]]
	if said.size() > each:
		list.push_front(["More words", _turn_page])
	pass_round.offer("Time! Tap a word to put it right", list, list.size())
	_count()


func _turn_page() -> void:
	_page = (_page + 1) % ceili(float(said.size()) / (_rows() * 2))
	_show_page()


func _ticked() -> void:
	for i in ticks.on.size():
		said[_page * _rows() * 2 + i][1] = ticks.on[i]
	hud.play("tick")
	_count()


func _count() -> void:
	hud.message.text = "%d right" % count_right()


func _score() -> void:
	var gain: int = count_right() * WORTH[level]
	var who := order[turn]
	var side := Pass.team_of(who) if pass_round.teams else who
	pass_round.score(side, gain)
	_gains = {side: gain}
	_fair.turn_done(pass_round)
	for deck in _decks:
		deck.keep()
	turn += 1
	_go(Phase.POINTS)
	hud.message.text = "%d point%s" % [gain, "" if gain == 1 else "s"]
	hud.play("great" if gain > 0 else "tick")
	if turn == order.size():
		pass_round.offer("", [["See who won", pass_round.finish, Ui.Kind.ACCENT]])
	else:
		pass_round.offer("Turn %d of %d. Only full rounds count" % [turn + 1, order.size()],
			[["End here", stop], ["Player %d" % (order[turn] + 1), _next_turn, Ui.Kind.ACCENT]], 2)


func stop() -> void:
	_fair.stop(pass_round)


func advance(delta: float, gravity := Vector3.ZERO) -> void:
	if hud.is_open():
		return
	ticks.advance(delta)
	match phase:
		Phase.COUNT:
			_count_down(delta, gravity)
		Phase.PLAY:
			_time += delta
			if tipping:
				var before := tip.turn
				var way := tip.feed(gravity, delta)
				if tip.turn != before:
					queue_redraw()
				if way != 0:
					answer(way > 0)
		Phase.FLASH:
			_time += delta
			if tipping:
				tip.feed(gravity, delta)
			if _time >= FLASH:
				_draw_word()
			return  # the clock waits
	pass_round.advance(delta)


func _count_down(delta: float, gravity: Vector3) -> void:
	var way := tip.turn
	if tipping and not tip.ready:
		tip.feed(gravity, delta)
		if tip.turn != way:
			queue_redraw()
		_time += delta
		if _time >= LOST and pass_round.choices.is_empty():
			pass_round.offer("", [["A friend taps instead", func() -> void:
				tipping = false
				count_down()]])
		if not tip.ready:
			return
		_time = 0.0
		pass_round.offer("", [])
		queue_redraw()
	var before := int(_time / BEAT)
	_time += delta
	if tipping:
		tip.feed(gravity, delta)
	if _time >= BEAT * 3.0:
		if tipping:
			tip.level(gravity)
			tip.rest()
		_start()
	elif int(_time / BEAT) != before:
		hud.play("tick", 0.8 + 0.2 * int(_time / BEAT))
		queue_redraw()


func _process(delta: float) -> void:
	advance(minf(delta, 0.033), Input.get_gravity() if tipping else Vector3.ZERO)


func refresh() -> void:
	pass


## After a pause the phone must be upright before a tip counts.
func _notification(what: int) -> void:
	if what == NOTIFICATION_UNPAUSED:
		tip.rest()


func _unhandled_input(event: InputEvent) -> void:
	if phase != Phase.PLAY or hud.is_open():
		return
	if event is InputEventScreenTouch:
		if event.pressed and not tipping and _time > 0.15:
			answer(_to_reader(event.position).x > 0.0)
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("ui_down") or event.is_action_pressed("ui_accept"):
		answer(true)
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_up"):
		answer(false)


func _resized() -> void:
	queue_redraw()
	if phase == Phase.REVIEW:
		_page = 0
		_show_page()


## How far the words are turned for those who read them.
func facing() -> float:
	return tip.turn if tipping else (-PI / 2.0 if longways else 0.0)


## A point on the screen as those who read the word see it, from the middle.
func _to_reader(at: Vector2) -> Vector2:
	return (at - hud.area().get_center()).rotated(-facing())


func _draw() -> void:
	if pass_round.covering or pass_round.waiting:
		return
	match phase:
		Phase.LEVEL:
			Page.player(self, order[turn], Page.stage(hud, 3).get_center(), 90.0)
		Phase.RAISE:
			_how(Page.stage(hud, 2, false))
		Phase.COUNT, Phase.PLAY, Phase.FLASH:
			_held()
		Phase.POINTS:
			Evening.board(self, Page.stage(hud, 1), pass_round, _gains)


## What the others see, turned to stand on the lower edge.
func _held() -> void:
	var room: Rect2 = hud.area()
	draw_set_transform(room.get_center(), facing())
	var size := room.size if absf(sin(facing())) < 0.5 else Vector2(room.size.y, room.size.x)
	if phase == Phase.COUNT:
		var waits := tipping and not tip.ready
		Evening.large(self, Vector2.ZERO, "Hold it upright" if waits else str(3 - int(_time / BEAT)), size * 0.9)
	elif phase == Phase.FLASH:
		var right: bool = said[-1][1]
		if right:
			Evening.tick(self, Vector2(0, -70), 150.0, Ui.ACCENT)
		else:
			Evening.skip(self, Vector2(0, -70), 130.0, Color.WHITE)
		Page.words(self, Vector2(0, 150), "Right!" if right else "Skipped", 110)
	elif tipping:
		Evening.large(self, Vector2.ZERO, word, size)
	else:
		_halves(size)
	draw_set_transform(Vector2.ZERO)


## The word over both halves, and below it what a tap on each half means.
func _halves(size: Vector2) -> void:
	const FOOT := 150.0
	Evening.large(self, Vector2(0, -FOOT / 2.0), word, size - Vector2(0, FOOT + 20.0))
	var top := size.y / 2.0 - FOOT
	draw_rect(Rect2(-2, top, 4, FOOT), Color.WHITE)
	draw_rect(Rect2(-size.x / 2.0, top, size.x, 4), Color.WHITE)
	var middle := top + FOOT / 2.0 + 4.0
	var wide := size.x / 4.0
	Evening.skip(self, Vector2(-wide - 80, middle), 34.0, Color.WHITE)
	Page.words(self, Vector2(-wide + 40, middle), "Skip", 60)
	Evening.tick(self, Vector2(wide - 90, middle), 38.0, Ui.ACCENT)
	Page.words(self, Vector2(wide + 40, middle), "Right", 60)


## How to hold it, with a picture.
func _how(room: Rect2) -> void:
	var middle := room.get_center().x
	var top := room.position.y
	var lines: Array[String] = ["Lift it to your brow", "The screen faces your friends", "Hold on with both hands"]
	if not longways and not tipping:
		lines = ["Turn your back to the screen", "Your friends look at the word", "Left arrow skips, right arrow counts"]
	elif not tipping:
		lines[0] = "Lift it up high"
	for i in lines.size():
		Page.words(self, Vector2(middle, top + 40 + i * 62), lines[i], 42)
	var at := Vector2(middle, top + 390)
	if tipping:
		_phone(at + Vector2(-room.size.x * 0.25, 0), 1.0)
		Evening.tick(self, at + Vector2(-room.size.x * 0.25 - 122, 185), 26.0, Ui.ACCENT)
		Page.words(self, at + Vector2(-room.size.x * 0.25 + 30, 185), "Down: right", 38, Color.WHITE, 220.0)
		_phone(at + Vector2(room.size.x * 0.25, 0), -1.0)
		Evening.skip(self, at + Vector2(room.size.x * 0.25 - 122, 185), 26.0, Color.WHITE)
		Page.words(self, at + Vector2(room.size.x * 0.25 + 30, 185), "Up: skip", 38, Color.WHITE, 220.0)
	else:
		var box := Rect2(at - Vector2(260, 130), Vector2(520, 260))
		Shapes.bar(self, box, 34.0, Color.WHITE)
		Shapes.bar(self, box.grow(-6), 30.0, Color.BLACK)
		draw_rect(Rect2(at.x - 2, box.position.y, 4, box.size.y), Color.WHITE)
		Evening.skip(self, at + Vector2(-130, -30), 44.0, Color.WHITE)
		Evening.tick(self, at + Vector2(130, -30), 48.0, Ui.ACCENT)
		Page.words(self, at + Vector2(-130, 70), "Skip", 44)
		Page.words(self, at + Vector2(130, 70), "Right", 44)
		Page.words(self, at + Vector2(0, 185), "A friend taps a half", 38)


## A head from the side with the phone at its brow, tipped down or up.
func _phone(at: Vector2, way: float) -> void:
	Shapes.ring(self, at + Vector2(-50, 30), 74.0, 0.1, Color.WHITE)
	Shapes.disc(self, at + Vector2(-8, 26), 7.0, Color.WHITE)
	var hinge := at + Vector2(64, -34)
	var line := Vector2(0, 62)
	draw_line(hinge - line, hinge + line, Ui.DIM, 10.0, true)
	var turned := line.rotated(way * 0.95)
	draw_line(hinge - turned, hinge + turned, Ui.ACCENT, 16.0, true)
	# The arrow on the way the top edge goes.
	var top := hinge - turned
	var side := Vector2(turned.y, -turned.x).normalized() * way
	draw_colored_polygon(PackedVector2Array([top + side * 78, top + side * 20 + turned * 0.26, top + side * 20 - turned * 0.26]), Color.WHITE)
