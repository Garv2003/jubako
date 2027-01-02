extends Node2D
## Real or Made Up?: you look at an odd little picture or at an empty card, and
## describe a picture for twenty seconds either way. All the others vote with
## their thumbs. Nothing outside tells the two cards apart: the same clocks, the
## same sounds, no buttons to press and the same light on your face.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Pass := preload("res://shared/pass.gd")
const Shapes := preload("res://shared/shapes.gd")
const Page := preload("res://shared/page.gd")
const Picture := preload("res://games/real_or_made_up/picture.gd")
const Ink := preload("res://games/real_or_made_up/ink.gd")
const Picks := preload("res://shared/picks.gd")
const Closing := preload("res://shared/closing.gd")

const LOOK := 10.0  # seconds to look, or to think of something
const TELL := 20.0  # and to describe it
const BEAT := 0.8  # between three, two, one
const FLIP := 1.6  # until the card has turned over
const TURN := 0.4  # of which it really turns this long
const LIGHT := 10500.0  # white on every card, in a square of 200

enum Phase { NONE, LOOK, TELL, GATHER, COUNT, VOTE, FLIP, END }

var rng := RandomNumberGenerator.new()
var phase := Phase.NONE
var real := false
var spec: Array[int] = []  # the picture, empty on an empty card
var swapped := false  # another card was taken this turn
var thumbs := {}  # players who say it is real
var starter := 0
var played := 0
var told: Array[int] = []  # how often each has described

var hud := Hud.new()
var pass_round := Pass.new()
var picks := Picks.new()
var _time := 0.0


func _ready() -> void:
	hud.setup(self, "real_or_made_up", "Real or Made Up?", "WAS THERE REALLY A PICTURE?")
	Shapes.prepare(self)
	pass_round.setup(hud, "You see a picture, or an empty card\nDescribe a picture either way\nThe others say: real or made up?")
	picks.setup(pass_round)
	pass_round.started.connect(_start)
	pass_round.opened.connect(_opened)
	pass_round.time_up.connect(_time_up)
	get_viewport().size_changed.connect(func() -> void:
		_lay()
		queue_redraw())
	restart()
	Scenes.set_up(self)


func restart() -> void:
	spec.clear()
	_go(Phase.NONE)
	pass_round.lobby()


func _go(to: Phase) -> void:
	phase = to
	_time = 0.0
	_lay()
	queue_redraw()


func private() -> bool:
	return phase in [Phase.LOOK, Phase.TELL]


## How often everybody describes.
func laps() -> int:
	return 3 if pass_round.people == 3 else (2 if pass_round.people <= 7 else 1)


func teller() -> int:
	return (starter + played) % pass_round.people


func voters() -> Array:
	return range(pass_round.people).filter(func(who: int) -> bool: return who != teller())


func _start() -> void:
	played = 0
	told.resize(pass_round.people)
	told.fill(0)
	starter = rng.randi_range(0, pass_round.people - 1)
	_begin()


func _begin() -> void:
	swapped = false
	thumbs.clear()
	_draw_card()
	_go(Phase.LOOK)
	pass_round.hand(teller(), "Hold it close: only you may look")


## A picture as often as not, whatever came before.
func _draw_card() -> void:
	real = rng.randf() < 0.5
	spec = Picture.pick(rng)
	if not real:
		spec.clear()


func _opened() -> void:
	hud.message.text = "Get ready"
	pass_round.offer("Soon you describe your picture aloud", [["Another card", _swap]])
	pass_round.clock(LOOK)
	_time = 0.0
	queue_redraw()


## Once a turn. The new card is again a picture as often as not, so taking one
## tells nothing about it.
func _swap() -> void:
	if phase != Phase.LOOK or swapped:
		return
	swapped = true
	_draw_card()
	pass_round.offer("A new card. Soon you describe it aloud", [])
	pass_round.clock(LOOK)
	queue_redraw()


func _time_up() -> void:
	if phase == Phase.LOOK:
		_go(Phase.TELL)
		hud.message.text = "Describe it!"
		hud.play("great")
		hud.buzz(30)
		pass_round.offer("Keep talking until the time is up", [])
		pass_round.clock(TELL)
	elif phase == Phase.TELL:
		_go(Phase.GATHER)
		hud.play("whoosh")
		hud.message.text = "Time is up"
		pass_round.say("Real or made up?", "Thumbs up: there was a picture\nThumbs down: the card was empty", teller())
		pass_round.offer("Player %d, put it in the middle" % (teller() + 1), [["Count to three", _count, Ui.Kind.ACCENT]])


func _count() -> void:
	pass_round.say("")
	pass_round.offer("", [])
	hud.message.text = "Get ready"
	_go(Phase.COUNT)
	hud.play("tick", 0.8)


func _vote() -> void:
	pass_round.say("")
	_go(Phase.VOTE)
	hud.message.text = "Thumbs now!"
	hud.play("great")
	hud.buzz(30)
	pass_round.offer("Tap everyone with a thumb up", [["Turn the card over", _flip, Ui.Kind.ACCENT]])
	_lay()


func toggle(who: int) -> void:
	if phase != Phase.VOTE:
		return
	if thumbs.has(who):
		thumbs.erase(who)
	else:
		thumbs[who] = true
	hud.play("tap", 1.2 if thumbs.has(who) else 0.8)
	queue_redraw()


func _flip() -> void:
	_go(Phase.FLIP)
	pass_round.offer("", [])
	hud.message.text = "And it was"
	hud.play("tick", 0.7)


func fooled() -> Array:
	return voters().filter(func(who: int) -> bool: return thumbs.has(who) != real)


func _end() -> void:
	var wrong := fooled()
	for who: int in voters():
		if not who in wrong:
			pass_round.score(who, 1)
	pass_round.score(teller(), wrong.size())
	hud.message.text = "Real!" if real else "Made up!"
	hud.play("great" if real else "good", 1.0 if real else 0.7)
	hud.buzz(30)
	hud.burst(_card_box().get_center(), Ui.ACCENT, 20)
	_go(Phase.END)
	var line := "%d fooled: %d point%s for player %d" % [wrong.size(), wrong.size(), "" if wrong.size() == 1 else "s", teller() + 1]
	told[teller()] += 1
	played += 1
	Closing.offer(pass_round, line, played < laps() * pass_round.people, "Next player", _begin, _finish)


## How many points somebody could have had by now.
func chances(who: int) -> int:
	return told[who] * (pass_round.people - 1) + played - told[who]


## When all have described as often, the points count. Stopped before that, each
## one's points count against the points that person could have had.
func _finish() -> void:
	if played % pass_round.people == 0:
		pass_round.finish()
		return
	var all := range(pass_round.people)
	var share := func(who: int) -> float: return float(pass_round.points[who]) / maxi(1, chances(who))
	var best: float = all.map(share).max()
	var top := all.filter(func(who: int) -> bool: return is_equal_approx(share.call(who), best))
	pass_round.played()
	hud.won(top)
	hud.finish_match("All equal" if top.size() == all.size() else Closing.winners(top), "Points out of all they could get\n"
		+ Closing.table(all.map(func(who: int) -> String: return "%d: %d of %d" % [who + 1, pass_round.points[who], chances(who)]), 3))


func advance(delta: float) -> void:
	if hud.is_open():
		return
	pass_round.advance(delta)
	picks.advance(delta)
	var before := _time
	_time += delta
	if phase == Phase.COUNT:
		if _time >= BEAT * 3.0:
			_vote()
		elif int(before / BEAT) != int(_time / BEAT):
			hud.play("tick", 0.8 + 0.2 * int(_time / BEAT))
			queue_redraw()
	elif phase == Phase.FLIP:
		if _time >= FLIP:
			_end()
		elif _time >= FLIP - TURN:
			queue_redraw()
		elif int(before / 0.4) != int(_time / 0.4):
			hud.play("tick", 0.7 + 0.15 * int(_time / 0.4))


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))


func refresh() -> void:
	pass


func _card_box() -> Rect2:
	var room := Page.stage(hud, 1)
	if phase == Phase.END:
		room = room.grow_individual(0, 0, 0, -308)
	var side := minf(room.size.x, room.size.y) * (0.94 if phase != Phase.END else 1.0)
	return Rect2(room.get_center() - Vector2(side, side) / 2.0, Vector2(side, side))


func seats() -> Array[Rect2]:
	var count := voters().size()
	var room := Page.stage(hud, 1)
	return Picks.grid(room.grow_individual(0, -60, 0, -20), count, 2 if count <= 4 else 3, Vector2(310, 220 if count <= 6 else 210), 16.0)


func _lay() -> void:
	if phase != Phase.VOTE:
		picks.lay([])
		return
	var boxes := seats()
	var who := voters()
	picks.lay(range(who.size()).map(func(i: int) -> Array: return [boxes[i], toggle.bind(who[i]), "Player %d" % (who[i] + 1)]))


func _draw() -> void:
	if pass_round.covering or phase in [Phase.NONE, Phase.GATHER]:
		return
	match phase:
		Phase.LOOK, Phase.TELL:
			_draw_face(_card_box())
		Phase.COUNT:
			Page.words(self, Page.stage(hud, 1).get_center(), str(3 - int(_time / BEAT)), 300)
		Phase.VOTE:
			Page.words(self, Page.stage(hud, 1).position + Vector2(hud.area().size.x / 2.0, 22), "Up: real     Down: made up", 38)
			_draw_votes()
		Phase.FLIP:
			_draw_turning()
		Phase.END:
			_draw_face(_card_box())
			var room := Page.stage(hud, 1)
			Page.scores(self, Rect2(room.position.x, room.end.y - 296, room.size.x, 296), pass_round.points, _gains())


func _gains() -> Dictionary:
	var gains := {}
	var last := (starter + played - 1) % pass_round.people
	for who in pass_round.people:
		if who == last:
			gains[who] = range(pass_round.people).filter(func(one: int) -> bool: return one != last and thumbs.has(one) != real).size()
		elif thumbs.has(who) == real:
			gains[who] = 1
	return gains


## The front of the card. Its border is as wide as it takes to make every card
## as bright as any other.
func _draw_face(box: Rect2) -> void:
	var side := box.size.x
	draw_rect(box, Color.WHITE)
	draw_rect(box.grow(-_border() * side / 200.0), Color.BLACK)
	if real:
		Picture.draw(self, spec, box.get_center(), side * 0.8)
	else:
		Page.words(self, box.get_center() - Vector2(0, 60), "Empty!", 120)
		Page.words(self, box.get_center() + Vector2(0, 50), "Make up a picture", 52)


## Border in 200ths of the card.
func _border() -> float:
	var missing := (LIGHT - (Ink.of(spec) * 0.64 if real else EMPTY)) / 40000.0
	return 100.0 * (1.0 - sqrt(1.0 - missing))


const EMPTY := 2380.0  # the words on an empty card, measured like the pictures


func _draw_turning() -> void:
	var box := _card_box()
	var part := clampf((_time - FLIP + TURN) / TURN, 0.0, 1.0)
	var wide := maxf(8.0, box.size.x * absf(cos(part * PI)))
	var now := Rect2(box.get_center() - Vector2(wide, box.size.y) / 2.0, Vector2(wide, box.size.y))
	draw_rect(now, Color.WHITE)
	if part < 0.5:
		draw_rect(now.grow_individual(-minf(10, wide / 4), -10, -minf(10, wide / 4), -10), Color.BLACK)
		if part < 0.1:
			Page.words(self, box.get_center(), "?", 300)


func _draw_votes() -> void:
	var boxes := seats()
	var who := voters()
	for i in who.size():
		var up := thumbs.has(who[i])
		var box := boxes[i]
		draw_rect(box.grow(-3), Ui.ACCENT if up else Color.WHITE, false, 9.0 if up else 4.0)
		var wide := box.size.x > 280.0
		Page.player(self, who[i], box.position + box.size * (Vector2(0.27, 0.5) if wide else Vector2(0.5, 0.24)), 27.0)
		_thumb(box.position + box.size * (Vector2(0.73, 0.5) if wide else Vector2(0.5, 0.68)), up)


func _thumb(at: Vector2, up: bool) -> void:
	var ink := Ui.ACCENT if up else Color.WHITE
	draw_set_transform(at, 0.0, Vector2(1, 1 if up else -1) * 0.9)
	Shapes.bar(self, Rect2(-24, -12, 56, 48), 14.0, ink)
	draw_colored_polygon(PackedVector2Array([Vector2(-22, 0), Vector2(-4, -44), Vector2(10, -48), Vector2(12, -34), Vector2(6, -6)]), ink)
	draw_rect(Rect2(-46, -10, 16, 48), ink)
	for y in [2.0, 13.0, 24.0]:
		draw_rect(Rect2(8, y - 1.5, 22, 3), Color.BLACK)
	draw_set_transform(Vector2.ZERO)
