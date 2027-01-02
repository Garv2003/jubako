extends Node2D
## Best to Worst: one person secretly puts five small things in order, from the
## one they like best to the one they like least. The others agree on the order
## they expect, then play two sure places or all five. The points show who is
## known best.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Pass := preload("res://shared/pass.gd")
const Shapes := preload("res://shared/shapes.gd")
const Page := preload("res://shared/page.gd")
const Shuffle := preload("res://shared/words.gd")
const Things := preload("res://games/best_to_worst/things.gd")
const Picks := preload("res://shared/picks.gd")
const Closing := preload("res://shared/closing.gd")

const COUNT := 5
const SURE := 2  # places the safe way asks for, a point each
const ALL_RIGHT := 5  # points for all five, or none
const STEP := 0.9  # seconds from place to place at the end

enum Phase { NONE, RANK, GATHER, GUESS, CHOOSE, SURE, SHOW, END }

var rng := RandomNumberGenerator.new()
var phase := Phase.NONE
var things: Array = []
var truth: Array[int] = []  # things in the order of the one who ranks
var guess: Array[int] = []  # and as the others expect it
var sure: Array[int] = []  # places they are sure of; empty when they play all
var held := -1  # the place about to be swapped
var shown := COUNT  # places from here on are turned over
var got := 0
var played := 0
var starter := 0
var turns: Array[int] = []  # how often each has ranked

var hud := Hud.new()
var pass_round := Pass.new()
var picks := Picks.new()
var _deck: Array = []
var _wait := 0.0


func _ready() -> void:
	hud.setup(self, "best_to_worst", "BEST TO WORST", "HOW WELL DO YOU KNOW EACH OTHER?")
	Shapes.prepare(self)
	pass_round.setup(hud, "One of you puts five things in order\nThe others agree on the same order\nWho is known best?")
	picks.setup(pass_round)
	pass_round.started.connect(_start)
	pass_round.opened.connect(_opened)
	get_viewport().size_changed.connect(func() -> void:
		_lay()
		queue_redraw())
	restart()
	Scenes.set_up(self)


func restart() -> void:
	truth.clear()
	_go(Phase.NONE)
	pass_round.lobby()


func _go(to: Phase) -> void:
	phase = to
	held = -1
	_lay()
	queue_redraw()


func private() -> bool:
	return phase == Phase.RANK


## Everybody ranks twice when there are few.
func rounds() -> int:
	return pass_round.people * (2 if pass_round.people <= 4 else 1)


## Who ranks, or has just ranked.
func ranker() -> int:
	return (starter + played - (1 if phase == Phase.END else 0)) % pass_round.people


func _start() -> void:
	played = 0
	turns.resize(pass_round.people)
	turns.fill(0)
	starter = rng.randi_range(0, pass_round.people - 1)
	_begin()


func _begin() -> void:
	_go(Phase.RANK)
	truth.clear()
	pass_round.hand(ranker(), "Put five things in order, in secret")


func _deal() -> void:
	if _deck.is_empty():
		_deck = Things.deck(rng, Shuffle.shuffle)
	things = _deck.pop_back()
	truth.clear()


func _opened() -> void:
	_deal()
	hud.message.text = "Best to worst"
	_ask()
	_lay()
	queue_redraw()


## The order being made just now.
func order() -> Array[int]:
	return truth if phase == Phase.RANK else guess


func _ask() -> void:
	var list := order()
	var full := list.size() == COUNT
	var at := picks.focused()
	if phase == Phase.RANK:
		var text: String = ["Tap what you like best", "Tap the next best", "And the next", "One more", ""][mini(list.size(), 4)]
		pass_round.offer("To change it, tap two and they swap" if full else text,
			[["Start again", _again], ["Hide it", _ranked, Ui.Kind.ACCENT]] if full else ([["Other things", _other]] if list.is_empty() else [["Start again", _again]]), 2 if full else 1)
	else:
		var text := "Agree: what does player %d like best?" % (ranker() + 1)
		if not list.is_empty():
			text = "And then?" if not full else "To change it, tap two and they swap"
		pass_round.offer(text, [["Start again", _again], ["We agree", _agreed, Ui.Kind.ACCENT]] if full else ([] if list.is_empty() else [["Start again", _again]]), 2 if full else 1)
	picks.focus(at)


func _other() -> void:
	_deal()
	_ask()
	queue_redraw()


func _again() -> void:
	order().clear()
	held = -1
	_ask()
	queue_redraw()


## The things in the rows: as dealt while the order is made, then in order.
func thing_in(row: int) -> int:
	var list := order()
	return list[row] if list.size() == COUNT else row


## A finger on a row.
func touch(row: int) -> void:
	if phase == Phase.SURE:
		if row in sure:
			sure.erase(row)
		elif sure.size() < SURE:
			sure.append(row)
		else:
			hud.play("bad")
			return
		hud.play("tap", 0.9 + sure.size() * 0.1)
		_ask_sure()
		queue_redraw()
		return
	if not phase in [Phase.RANK, Phase.GUESS]:
		return
	var list := order()
	if list.size() == COUNT:
		if held < 0:
			held = row
		else:
			var kept := list[held]
			list[held] = list[row]
			list[row] = kept
			held = -1
		hud.play("tick")
	else:
		if row in list:
			list.erase(row)
		else:
			list.append(row)
		hud.play("tap", 0.8 + list.size() * 0.08)
		if list.size() == COUNT - 1:  # only one thing can be the last
			for i in COUNT:
				if not i in list:
					list.append(i)
					break
			picks.lay([])  # the rows move: a finger must not hit the wrong one
			_lay()
		_ask()
	queue_redraw()


func _ranked() -> void:
	_go(Phase.GATHER)
	hud.message.text = "Gather round"
	pass_round.say("Player %d chose" % (ranker() + 1), "Do not help them, player %d!\nAll the others agree on the order" % (ranker() + 1), ranker())
	pass_round.offer("", [["Begin", _guess, Ui.Kind.ACCENT]])


func _guess() -> void:
	guess.clear()
	sure.clear()
	pass_round.say("")
	_go(Phase.GUESS)
	hud.message.text = "Player %d likes" % (ranker() + 1)
	_ask()


func _agreed() -> void:
	_go(Phase.CHOOSE)
	hud.message.text = "How sure?"
	pass_round.offer("%d sure places: 1 point each.\nAll five: %d points if every one is right, or none" % [SURE, ALL_RIGHT],
		[["%d sure ones" % SURE, _play_sure], ["All five", _show]], 2)


func _play_sure() -> void:
	_go(Phase.SURE)
	hud.message.text = "Which two?"
	_ask_sure()


func _ask_sure() -> void:
	var at := picks.focused()
	pass_round.offer("Tap the two places you are sure of",
		[["Back", _back]] + ([["Turn over", _show, Ui.Kind.ACCENT]] if sure.size() == SURE else []), 2 if sure.size() == SURE else 1)
	picks.focus(at)


func _back() -> void:
	sure.clear()
	_agreed()


func _show() -> void:
	shown = COUNT
	_go(Phase.SHOW)
	hud.message.text = "Player %d says" % (ranker() + 1)
	pass_round.offer("", [])
	_wait = STEP


func right(place: int) -> bool:
	return truth[place] == guess[place]


## What these places are worth, played the way the others chose.
func worth() -> int:
	if not sure.is_empty():
		return sure.filter(right).size()
	return ALL_RIGHT if range(COUNT).all(right) else 0


func _turn_one() -> void:
	shown -= 1
	_wait = STEP
	if right(shown) and (sure.is_empty() or shown in sure):
		hud.play("good", 0.9 + (COUNT - shown) * 0.1)
		hud.burst(rows()[shown].get_center(), Ui.ACCENT, 8)
	else:
		hud.play("tick", 0.7)
	queue_redraw()


func _end() -> void:
	got = worth()
	var who := ranker()
	pass_round.score(who, got)
	turns[who] += 1
	hud.message.text = "Well known!" if got >= SURE else ("Not bad" if got > 0 else "A mystery!")
	hud.play("great" if got > 0 else "bad")
	hud.buzz(30)
	played += 1
	_go(Phase.END)
	var line := "%d point%s: how well you know player %d" % [got, "" if got == 1 else "s", who + 1]
	Closing.offer(pass_round, line, played < rounds(), "Next player", _begin, _finish)


## Points for each time somebody ranked, so that it is fair to stop early too.
func _finish() -> void:
	var share := func(who: int) -> float: return float(pass_round.points[who]) / turns[who]
	var all := range(pass_round.people).filter(func(who: int) -> bool: return turns[who] > 0)
	var best: float = all.map(share).max()
	var top := all.filter(func(who: int) -> bool: return is_equal_approx(share.call(who), best))
	var names := " and ".join(top.map(func(who: int) -> String: return str(who + 1)))
	var headline := "Player %s is known best" % names if top.size() == 1 else "Players %s are known best" % names
	if top.size() > 3 or top.size() == all.size():
		headline = "All known alike" if top.size() == all.size() else "%d are known best" % top.size()
	if turns.min() == 0:  # nobody can win before all have had a turn
		headline = "Not all had a turn"
	var most := turns.max() as int
	var same := all.all(func(who: int) -> bool: return turns[who] == most)
	var notes := all.map(func(who: int) -> String:
		return "%d: %d" % [who + 1, pass_round.points[who]] + ("" if same else " in %d" % turns[who]))
	pass_round.played()
	hud.won(top)
	hud.finish_match(headline, ("Points" if same else "Points and turns") + "\n" + Closing.table(notes, 5 if same else 3))


func advance(delta: float) -> void:
	if hud.is_open():
		return
	pass_round.advance(delta)
	picks.advance(delta)
	if phase != Phase.SHOW:
		return
	_wait -= delta
	if _wait <= 0.0:
		if shown == 0:
			_end()
		else:
			_turn_one()


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))


func refresh() -> void:
	pass


func rows() -> Array[Rect2]:
	var room := Page.stage(hud, 1)
	return Picks.grid(room.grow_individual(0, -70, 0, 0) if phase in [Phase.SHOW, Phase.END] else room.grow_individual(0, -44, 0, -20),
		COUNT, 1, Vector2(860, 160), 14.0)


func _lay() -> void:
	if not phase in [Phase.RANK, Phase.GUESS, Phase.SURE] or pass_round.covering:
		picks.lay([])
		return
	var boxes := rows()
	picks.lay(range(COUNT).map(func(row: int) -> Array: return [boxes[row], touch.bind(row), "Row %d" % (row + 1)]))


func _draw() -> void:
	if pass_round.covering or phase in [Phase.NONE, Phase.GATHER]:
		return
	var boxes := rows()
	if phase in [Phase.SHOW, Phase.END]:
		var y := boxes[0].position.y - 34.0
		Page.words(self, Vector2(_left(boxes[0]).get_center().x, y), "You all said", 32, Color(1, 1, 1, 0.8))
		Page.words(self, Vector2(_right(boxes[0]).get_center().x, y), "Player %d" % (ranker() + 1), 32, Color(1, 1, 1, 0.8))
		for place in COUNT:
			_draw_result(boxes[place], place)
		return
	if order().size() == COUNT and phase != Phase.CHOOSE:
		Page.words(self, Vector2(boxes[0].get_center().x, boxes[0].position.y - 28.0), "Best", 32, Color(1, 1, 1, 0.8))
		Page.words(self, Vector2(boxes[-1].get_center().x, boxes[-1].end.y + 26.0), "Worst", 32, Color(1, 1, 1, 0.8))
	for row in COUNT:
		_draw_row(boxes[row], row)


func _draw_row(box: Rect2, row: int) -> void:
	var list := order()
	var place := row if list.size() == COUNT else list.find(row)
	var bright := row == held or (phase == Phase.SURE and row in sure)
	Shapes.bar(self, box, 24.0, Ui.ACCENT if bright else Color.WHITE)
	Shapes.bar(self, box.grow(-12.0 if bright else -4.0), 18.0, Color.BLACK)
	var at := box.position + Vector2(68, box.size.y / 2.0)
	if place >= 0:
		Shapes.disc(self, at, 36.0, Ui.ACCENT if bright else Color.WHITE)
		Page.words(self, at, str(place + 1), 46, Color.BLACK)
	else:
		Shapes.ring(self, at, 36.0, 0.1, Color(1, 1, 1, 0.6))
	var from := 116.0
	var wide := box.size.x - from - (96.0 if bright and phase == Phase.SURE else 26.0)
	Page.words(self, Vector2(box.position.x + from + wide / 2.0, at.y), things[thing_in(row)], 52, Color.WHITE, wide)
	if bright and phase == Phase.SURE:
		_tick(Vector2(box.end.x - 58, at.y), 22.0, Ui.ACCENT)


func _left(box: Rect2) -> Rect2:
	return Rect2(box.position + Vector2(56, 0), Vector2((box.size.x - 56.0) / 2.0 - 34.0, box.size.y))


func _right(box: Rect2) -> Rect2:
	var part := _left(box)
	part.position.x = box.end.x - part.size.x
	return part


func _draw_result(box: Rect2, place: int) -> void:
	var counts := sure.is_empty() or place in sure
	Page.words(self, box.position + Vector2(24, box.size.y / 2.0), str(place + 1), 44)
	var said := _left(box)
	draw_rect(said.grow(-2), Color.WHITE if counts else Ui.DIM, false, 4.0)
	_two_lines(said, things[guess[place]], Color(1, 1, 1, 1.0 if counts else 0.6))
	var told := _right(box)
	var middle := Vector2((said.end.x + told.position.x) / 2.0, box.get_center().y)
	if place < shown:
		draw_rect(told.grow(-2), Ui.DIM, false, 4.0)
		Page.words(self, told.get_center(), "?", 60, Color(1, 1, 1, 0.6))
		return
	var hit := right(place)
	Shapes.bar(self, told, 18.0, Ui.ACCENT if hit else Color.WHITE)
	_two_lines(told, things[truth[place]], Color.BLACK)
	if hit:
		_tick(middle, 19.0, Color.WHITE)
	else:
		for way in [Vector2(14, 14), Vector2(14, -14)]:
			draw_line(middle - way, middle + way, Color(1, 1, 1, 0.75), 6.0)


func _two_lines(box: Rect2, text: String, ink: Color) -> void:
	var lines := Page.folded(text, 13)
	for i in lines.size():
		Page.words(self, box.get_center() + Vector2(0, (i - (lines.size() - 1) / 2.0) * 38.0), lines[i], 36 if lines.size() < 3 else 32, ink, box.size.x - 20.0)


func _tick(at: Vector2, r: float, ink: Color) -> void:
	draw_polyline(PackedVector2Array([at + Vector2(-r, 0), at + Vector2(-r * 0.3, r * 0.7), at + Vector2(r, -r * 0.8)]), ink, 8.0)
