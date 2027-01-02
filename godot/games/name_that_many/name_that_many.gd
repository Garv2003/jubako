extends Node2D
## Name That Many: two teams bid how many things of a kind they can name before
## the time is up. The team that is dared must do it, and the rivals count.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Pass := preload("res://shared/pass.gd")
const Page := preload("res://shared/page.gd")
const Shapes := preload("res://shared/shapes.gd")
const Evening := preload("res://shared/evening.gd")
const Topics := preload("res://shared/topics.gd")

const SECONDS := 30.0
const HELP := 5.0  # more seconds for the smaller team
const GOAL := 5
const OPENINGS := [4, 6, 8]
const RAISES := [1, 2, 4]
const HIGHEST := 40

enum Phase { NONE, BID, READY, NAMING, VERDICT, POINTS }

var rng := RandomNumberGenerator.new()
var phase := Phase.NONE
var topic := ""
var bid := 0
var bids: Array[int] = []
var first := 0  # the team that opened this topic
var count := 0
var round_number := 0

var hud := Hud.new()
var pass_round := Pass.new()
var _fair := Evening.Fair.new()
var _deck: Evening.Deck
var _left := 0.0  # seconds that were left when the bid was met
var _gains := {}
var _age := 0.0


func _ready() -> void:
	hud.setup(self, "name_that_many", "NAME SO MANY", "BID HIGH, OR DARE THEM TO DO IT")
	Shapes.prepare(self)
	pass_round.setup(hud, "Two teams: how many can you name?\nBid higher, or dare the others to do it\nFirst team to five points wins", 4, 4)
	pass_round.started.connect(_begin)
	pass_round.opened.connect(_opened)
	pass_round.time_up.connect(_time_up)
	_deck = Evening.Deck.new("topics", Topics.LIST, rng)
	get_viewport().size_changed.connect(queue_redraw)
	restart()
	Scenes.set_up(self)


func restart() -> void:
	topic = ""
	bids.clear()
	_go(Phase.NONE)
	pass_round.lobby()


func _go(to: Phase) -> void:
	phase = to
	_age = 0.0
	queue_redraw()


## Nothing here is secret.
func private() -> bool:
	return false


func _begin() -> void:
	round_number = 0
	first = rng.randi_range(0, 1)
	_fair.begin(pass_round, 2)
	_next_topic()


func _next_topic() -> void:
	topic = _deck.next()
	bids.clear()
	_ask()


## The team whose turn it is to bid. After a dare this is the one that dared.
func bidder() -> int:
	return (first + bids.size()) % 2


func highest() -> int:
	return bids[-1] if not bids.is_empty() else 0


func _ask() -> void:
	_go(Phase.BID)
	hud.message.text = Pass.TEAMS[bidder()]
	var list := []
	for i in 3:
		var number: int = OPENINGS[i] if bids.is_empty() else highest() + RAISES[i]
		if number <= HIGHEST:
			list.append(["Bid %d" % number, say_bid.bind(number)])
	if bids.is_empty():
		list.append(["Other topic", _next_topic])
	else:
		list.append(["Undo", undo])
		list.append(["Dare them", dare, Ui.Kind.ACCENT])
	var line := "How many can you name in %d seconds?" % seconds_for(bidder())
	pass_round.offer(line, list, 3)
	if round_number == 0:
		hud.show_hint("Put it in the middle. Your team bids together" if bids.is_empty() else "Bid more, or dare them to do it")


func say_bid(number: int) -> void:
	bids.append(number)
	hud.play("good", 0.8 + bids.size() * 0.1)
	_ask()


func undo() -> void:
	bids.pop_back()
	_ask()


## Members of a team.
func members(team: int) -> Array:
	return range(team, pass_round.people, 2)


func seconds_for(team: int) -> int:
	return int(SECONDS + (HELP if members(team).size() < members(1 - team).size() else 0.0))


## The team that has to name them.
func dared() -> int:
	return 1 - bidder()


func dare() -> void:
	bid = highest()
	count = 0
	var rivals := members(bidder())
	_go(Phase.READY)
	pass_round.hand(rivals[round_number % rivals.size()], "You count for your team")


func _opened() -> void:
	hud.message.text = "You count"
	pass_round.offer("%s must name %d" % [Pass.TEAMS[dared()], bid], [["Start the clock", _start, Ui.Kind.ACCENT]])
	queue_redraw()


func _start() -> void:
	_go(Phase.NAMING)
	hud.play("great")
	hud.message.text = "Name %d" % bid
	pass_round.clock(seconds_for(dared()))
	_offer_count()


func _offer_count() -> void:
	pass_round.offer("Tap for every good one. No repeats", [["Count one", count_one, Ui.Kind.ACCENT], ["Take one back", take_back]], 2)


## One more named. Also when it was seen only after the time was up.
func count_one() -> void:
	if phase != Phase.NAMING:
		return
	count += 1
	hud.play("tick", 0.8 + minf(float(count) / bid, 1.0) * 0.8)
	queue_redraw()
	if count >= bid:
		_left = maxf(pass_round.time_left, 0.05)
		pass_round.stop_clock()
		_verdict()


func take_back() -> void:
	if phase == Phase.NAMING and count > 0:
		count -= 1
		hud.play("back")
		queue_redraw()


func _time_up() -> void:
	hud.play("hit")
	hud.buzz(120)
	_left = 0.0
	_verdict()


## Who counted may still put one right before the point is given.
func _verdict() -> void:
	_go(Phase.VERDICT)
	var made := count >= bid
	hud.message.text = "Done it!" if made else "Time!"
	if made:
		hud.play("great")
	var list := [["Correct", _score, Ui.Kind.ACCENT]]
	if made and _left > 0.0:
		list.push_front(["One was wrong", _go_on])
	elif made:
		list.push_front(["One less", _late.bind(-1)])
	else:
		list.push_front(["One more", _late.bind(1)])
	pass_round.offer("%d of %d. A point for %s" % [count, bid, Pass.TEAMS[winner()].to_lower()], list, 2)


func winner() -> int:
	return dared() if count >= bid else bidder()


func _late(by: int) -> void:
	count += by
	_verdict()


## The clock runs on from where it stood.
func _go_on() -> void:
	count -= 1
	_go(Phase.NAMING)
	hud.message.text = "Name %d" % bid
	var whole := seconds_for(dared())
	pass_round.clock(whole)
	pass_round.time_left = _left
	_offer_count()


func _score() -> void:
	_gains = {winner(): 1}
	pass_round.score(winner(), 1)
	_fair.turn_done(pass_round)
	_deck.keep()
	round_number += 1
	first = 1 - first
	_go(Phase.POINTS)
	hud.message.text = "Points"
	hud.play("great")
	if pass_round.points.max() >= GOAL:
		pass_round.offer("", [["See who won", pass_round.finish, Ui.Kind.ACCENT]])
	else:
		# Both teams must have opened as often.
		pass_round.offer("First to %d" % GOAL if round_number % 2 == 0 else "First to %d. If you stop, this topic is dropped" % GOAL,
			[["End here", stop], ["Next topic", _next_topic, Ui.Kind.ACCENT]], 2)


func stop() -> void:
	_fair.stop(pass_round)


func advance(delta: float) -> void:
	if not hud.is_open():
		_age += delta
		pass_round.advance(delta)


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))


func refresh() -> void:
	pass


## The whole picture is a button while somebody counts.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed and phase == Phase.NAMING and not hud.is_open() \
			and _age > Pass.GUARD and Page.stage(hud, 1).has_point(event.position):
		count_one()


func _draw() -> void:
	if pass_round.covering or pass_round.waiting:
		return
	match phase:
		Phase.BID:
			var room := Page.stage(hud, 2)
			_topic(Rect2(room.position, Vector2(room.size.x, room.size.y * 0.5)))
			_ladder(Rect2(room.position + Vector2(0, room.size.y * 0.5 + 20), Vector2(room.size.x, room.size.y * 0.5 - 20)))
		Phase.READY:
			var room := Page.stage(hud, 1)
			_topic(Rect2(room.position, Vector2(room.size.x, 330)))
			Page.words(self, Vector2(room.get_center().x, room.position.y + 430), "Read the topic to them", 40)
			Page.words(self, Vector2(room.get_center().x, room.position.y + 500), "They have %d seconds" % seconds_for(dared()), 40)
			Page.words(self, Vector2(room.get_center().x, room.position.y + 570), "Tap once for every good one", 40)
		Phase.NAMING, Phase.VERDICT:
			var room := Page.stage(hud, 1)
			_topic(Rect2(room.position, Vector2(room.size.x, 210)))
			_tally(Rect2(room.position + Vector2(0, 230), room.size - Vector2(0, 230)))
		Phase.POINTS:
			Evening.board(self, Page.stage(hud, 1), pass_round, _gains)


func _topic(box: Rect2) -> void:
	Shapes.bar(self, box, 34.0, Color.WHITE)
	Evening.large(self, box.get_center(), topic, box.size - Vector2(60, 40), Color.BLACK, 104)


## The bids so far, each a step higher.
func _ladder(room: Rect2) -> void:
	if bids.is_empty():
		Page.words(self, room.get_center() - Vector2(0, 30), "Who can name more?", 52)
		Page.words(self, room.get_center() + Vector2(0, 40), "%s open" % Pass.TEAMS[bidder()], 40)
		return
	var shown := mini(bids.size(), 5)
	var wide := room.size.x / shown if shown > 3 else 200.0
	var left := room.get_center().x - wide * shown / 2.0
	for i in shown:
		var place := bids.size() - shown + i
		var top := i == shown - 1
		var tall := room.size.y * lerpf(0.45, 0.95, float(i + 1) / shown)
		var box := Rect2(left + i * wide + 5, room.end.y - tall, wide - 10, tall)
		Shapes.bar(self, box, 18.0, Ui.ACCENT if top else Color.WHITE)
		Shapes.bar(self, box.grow(-5), 14.0, Color.BLACK)
		Page.words(self, Vector2(box.get_center().x, box.position.y + 56), str(bids[place]), 78 if top else 58)
		Page.words(self, Vector2(box.get_center().x, box.end.y - 26), "Odd" if (first + place) % 2 == 0 else "Even", 30)


## The number, and one box to fill for each that is still to come.
func _tally(room: Rect2) -> void:
	var high := room.size.y * 0.55
	Page.words(self, Vector2(room.get_center().x, room.position.y + high * 0.5), "%d" % count, int(minf(high * 0.95, 300.0)),
		Ui.ACCENT if count >= bid else Color.WHITE)
	var across := clampi(ceili(bid / 2.0), 5, 10) if bid > 5 else bid
	var rows := ceili(float(bid) / across)
	var cell := minf(minf(room.size.x / across, (room.size.y - high) / rows), 92.0)
	for i in bid:
		var in_row := mini(across, bid - i / across * across)
		var at := Vector2(room.get_center().x + (i % across - (in_row - 1) / 2.0) * cell, room.position.y + high + (i / across + 0.5) * cell)
		if i < count:
			Shapes.tile(self, at, cell - 12.0, 0.2, Color.WHITE)
		else:
			Shapes.tile(self, at, cell - 12.0, 0.2, Ui.DIM)
			Shapes.tile(self, at, cell - 20.0, 0.2, Color.BLACK)
