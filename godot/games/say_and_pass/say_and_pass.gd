extends Node2D
## Say & Pass: name something from the topic, tap and hand the device on. A
## hidden timer runs; whoever holds the device when it ends takes a mark.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Pass := preload("res://shared/pass.gd")
const Page := preload("res://shared/page.gd")
const Shapes := preload("res://shared/shapes.gd")
const Settings := preload("res://shared/settings.gd")
const Marks := preload("res://shared/marks.gd")
const Evening := preload("res://shared/evening.gd")
const Topics := preload("res://shared/topics.gd")

const SHORTEST := 10.0
const HOLD := 3.5  # seconds people keep it, about
const LAPS := 2.0  # laps between the shortest and the longest timer
const BLINK := 0.35  # white and black in turn, slow enough for every eye
const NOTICE := 1.4  # the end fills the screen this long and no tap counts

enum Phase { NONE, TOPIC, RUN, BUZZ, VERDICT }

var rng := RandomNumberGenerator.new()
var phase := Phase.NONE
var topic := ""
var holder := 0
var said := 0  # answers in this topic
var starter := 0
var played := 0
var fuse := 0.0  # seconds left, never shown

var hud := Hud.new()
var pass_round := Pass.new()
var _deck: Evening.Deck
var _time := 0.0


func _ready() -> void:
	hud.setup(self, "say_and_pass", "SAY & PASS", "SAY ONE, TAP, HAND IT ON")
	Shapes.prepare(self)
	pass_round.setup(hud, "Name something that fits the topic\nTap and hand it to the next person\nDo not hold it when the time is up!")
	pass_round.started.connect(_begin)
	pass_round.opened.connect(_opened)
	# The same deck as Name That Many, so an evening with both does not repeat.
	_deck = Evening.Deck.new("topics", Topics.LIST, rng)
	get_viewport().size_changed.connect(queue_redraw)
	restart()
	Scenes.set_up(self)


func restart() -> void:
	topic = ""
	_go(Phase.NONE)
	pass_round.lobby()


func _go(to: Phase) -> void:
	phase = to
	_time = 0.0
	queue_redraw()


## Nobody may know when the timer ends, but nothing on the screen tells.
func private() -> bool:
	return false


func topics() -> int:
	return 9 if pass_round.people <= 7 else 12


func _begin() -> void:
	played = 0
	starter = rng.randi_range(0, pass_round.people - 1)
	_next_topic()


func _next_topic() -> void:
	topic = _deck.next()
	_go(Phase.TOPIC)
	pass_round.hand(starter, "You start")


func _opened() -> void:
	hud.message.text = "Topic %d of %d" % [played + 1, topics()]
	pass_round.offer("Read it out. No answer may come twice", [["Other topic", _other], ["Go", run_topic, Ui.Kind.ACCENT]], 2)
	queue_redraw()


func _other() -> void:
	topic = _deck.next()
	_opened()


## The timer is drawn evenly over whole laps round the table, so that no seat is
## hit more often than another.
func draw_fuse() -> float:
	return SHORTEST + rng.randf() * LAPS * HOLD * pass_round.people


func run_topic() -> void:
	fuse = draw_fuse()
	holder = starter
	said = 0
	hud.play("great")
	_hold()


func _hold() -> void:
	_go(Phase.RUN)
	hud.message.text = ""
	var list := [["Said it, pass it on", pass_on, Ui.Kind.ACCENT]]
	if said > 0:
		list.append(["Does not count, back to %d" % (before(holder) + 1), give_back])
	pass_round.offer("", list)
	if played == 0 and said == 0:
		hud.show_hint("Tap anywhere, then hand it to player %d" % (after(holder) + 1))


func after(who: int) -> int:
	return (who + 1) % pass_round.people


func before(who: int) -> int:
	return posmod(who - 1, pass_round.people)


func pass_on() -> void:
	if phase != Phase.RUN:
		return
	said += 1
	holder = after(holder)
	hud.play("tap", 0.9 + 0.12 * (said % 6))
	_hold()


## The answer was a repeat or did not fit: the one before must find another.
func give_back() -> void:
	if phase != Phase.RUN or said == 0:
		return
	said -= 1
	holder = before(holder)
	hud.play("back")
	_hold()


func _buzz() -> void:
	_go(Phase.BUZZ)
	hud.message.text = ""
	hud.hint.text = ""
	pass_round.offer("", [])
	hud.play("hit", 0.7)
	hud.play("bad", 0.7)
	hud.buzz(400)
	hud.shake(14.0)


func _verdict() -> void:
	_go(Phase.VERDICT)
	hud.message.text = "Player %d" % (holder + 1)
	var list := [["It was player %d" % (before(holder) + 1), _blame.bind(-1)], ["Right", _score, Ui.Kind.ACCENT]]
	pass_round.offer("Player %d had it and takes a mark" % (holder + 1), list, 2)


## The tap came a moment too early or too late.
func _blame(by: int) -> void:
	holder = posmod(holder + by, pass_round.people)
	_go(Phase.VERDICT)
	hud.message.text = "Player %d" % (holder + 1)
	pass_round.offer("Player %d takes the mark" % (holder + 1),
		[["It was player %d" % (posmod(holder - by, pass_round.people) + 1), _blame.bind(-by)], ["Right", _score, Ui.Kind.ACCENT]], 2)


func _score() -> void:
	pass_round.score(holder, 1)
	_deck.keep()
	played += 1
	starter = (starter + step()) % pass_round.people
	_go(Phase.NONE)
	hud.message.text = "Fewest marks win"
	if played == topics():
		pass_round.offer("", [["See who won", finish, Ui.Kind.ACCENT]])
	else:
		pass_round.offer("%d of %d topics played" % [played, topics()],
			[["End here", finish], ["Next: player %d" % (starter + 1), _next_topic, Ui.Kind.ACCENT]], 2)


## The first turn moves on by a bit more than half the table, in a step that
## reaches everybody once before anybody twice.
func step() -> int:
	var by := pass_round.people / 2 + 1
	while _common(by, pass_round.people) > 1:
		by += 1
	return by


static func _common(a: int, b: int) -> int:
	while b > 0:
		var rest := a % b
		a = b
		b = rest
	return a


## Fewest marks win, so the end of pass.gd does not fit. Any number of topics is
## fair, as every one of them could hit anybody.
func finish() -> void:
	var points := pass_round.points
	var best := range(points.size()).filter(func(who: int) -> bool: return points[who] == points.min())
	var names := best.map(func(who: int) -> String: return str(who + 1))
	var headline := "Player %s wins" % names[0]
	if best.size() == points.size():
		headline = "All equal"
	elif best.size() > 1:
		headline = "Players %s and %s win" % [", ".join(names.slice(0, -1)), names[-1]]
	var rows := PackedStringArray()
	for from in range(0, points.size(), 5):
		rows.append("    ".join(range(from, mini(from + 5, points.size())).map(func(who: int) -> String: return "%d: %d" % [who + 1, points[who]])))
	pass_round.played()
	hud.won(best)
	hud.finish_match(headline, "Marks\n" + "\n".join(rows))


func advance(delta: float) -> void:
	if hud.is_open():
		return
	pass_round.advance(delta)
	_time += delta
	if phase == Phase.RUN:
		fuse -= delta
		if fuse <= 0.0:
			_buzz()
	elif phase == Phase.BUZZ:
		if int((_time - delta) / BLINK) != int(_time / BLINK):
			queue_redraw()
		if _time >= NOTICE:
			_verdict()


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))


func refresh() -> void:
	pass


## In a hurry the whole picture is the button.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed and phase == Phase.RUN and not hud.is_open() \
			and _time > Pass.GUARD and Page.stage(hud, 2).has_point(event.position):
		pass_on()


func _draw() -> void:
	if pass_round.covering or pass_round.waiting:
		return
	match phase:
		Phase.TOPIC:
			var room := Page.stage(hud, 1)
			_topic(Rect2(room.position + Vector2(0, 40), Vector2(room.size.x, 420)))
			_circle(Vector2(room.get_center().x, room.position.y + 620), room.size.x, starter)
		Phase.RUN:
			var room := Page.stage(hud, 2, false)
			_topic(Rect2(room.position, Vector2(room.size.x, 230)))
			var middle := Vector2(room.get_center().x, room.position.y + 400)
			Page.player(self, holder, middle, 95.0, Ui.ACCENT)
			_circle(Vector2(middle.x, room.end.y - 100), room.size.x, holder)
		Phase.BUZZ:
			# White on black, black on white: seen without looking or hearing.
			var bright := int(_time / BLINK) % 2 == 0 or not Settings.effects
			var ink := Color.BLACK if bright else Color.WHITE
			var view := get_viewport_rect()
			draw_rect(view.grow(40.0), Color.WHITE if bright else Color.BLACK)
			Page.words(self, view.get_center() - Vector2(0, 200), "Time!", 210, ink)
			Marks.draw(self, holder, view.get_center() + Vector2(-90, 130), 100.0, ink, Color.WHITE if bright else Color.BLACK)
			Page.words(self, view.get_center() + Vector2(120, 130), str(holder + 1), 160, ink)
		Phase.VERDICT:
			Page.player(self, holder, Page.stage(hud, 1).get_center(), 120.0, Ui.ACCENT)
		Phase.NONE:
			if not topic.is_empty():
				Evening.board(self, Page.stage(hud, 1), pass_round, {holder: 1}, "Marks")


func _topic(box: Rect2) -> void:
	Shapes.bar(self, box, 34.0, Color.WHITE)
	Evening.large(self, box.get_center(), topic, box.size - Vector2(60, 40), Color.BLACK, 120)


## Everybody in the order the device goes round, with who has it.
func _circle(at: Vector2, wide: float, now: int) -> void:
	var step := minf(wide / pass_round.people, 110.0)
	for who in pass_round.people:
		var spot := at + Vector2((who - (pass_round.people - 1) / 2.0) * step, 0)
		var ink := Ui.ACCENT if who == now else Color.WHITE
		Marks.draw(self, who, spot, 20.0, ink)
		Page.words(self, spot + Vector2(0, 44), str(who + 1), 28, ink)
		if who == now:
			draw_rect(Rect2(spot + Vector2(-20, 68), Vector2(40, 6)), ink)
