extends Node2D
## Line Up: everyone gets a secret number from 1 to 100 and names something that
## fits it, such as an animal between slow and fast. Together they stand in line
## from the lowest to the highest. Turning over a few at a time helps with the
## rest, all in one go is worth one star more.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Pass := preload("res://shared/pass.gd")
const Shapes := preload("res://shared/shapes.gd")
const Page := preload("res://shared/page.gd")
const Shuffle := preload("res://shared/words.gd")
const Scales := preload("res://games/line_up/scales.gd")
const Picks := preload("res://shared/picks.gd")
const Closing := preload("res://shared/closing.gd")

const TOP := 100
const STARS := 3  # for a row in one go with nobody out of place
const FLIP := 0.65  # seconds from card to card
const MISSED := 1.1  # and after one that was out of place
const CARD := Vector2(150, 148)

enum Phase { NONE, SCALE, LOOK, LINE, WHO, AGAIN, TURN, END }

var rng := RandomNumberGenerator.new()
var phase := Phase.NONE
var scale_now: Array = []
var numbers: Array[int] = []  # of each player
var line: Array[int] = []  # players, lowest first
var known := 0  # this many from the left are turned over
var gap := 0  # where the next one goes
var said: Array[int] = []  # the line as they made it, while it is turned over
var missed := {}  # players who were out of place
var one_go := false
var lives := 3
var stars := 0
var won := 0  # stars of the row just ended
var played := 0
var starter := 0
var turn := 0

var hud := Hud.new()
var pass_round := Pass.new()
var picks := Picks.new()
var _deck: Array = []
var _steps: Array = []  # players still to turn over, in the right order
var _wait := 0.0


func _ready() -> void:
	hud.setup(self, "line_up", "LINE UP", "STAND FROM THE LOWEST TO THE HIGHEST")
	Shapes.prepare(self)
	pass_round.setup(hud, "Everyone gets a secret number\nName a thing that fits your number\nTogether, line up from low to high")
	picks.setup(pass_round)
	pass_round.started.connect(_start)
	pass_round.opened.connect(_opened)
	get_viewport().size_changed.connect(func() -> void:
		_lay()
		queue_redraw())
	restart()
	Scenes.set_up(self)


func restart() -> void:
	numbers.clear()
	line.clear()
	_go(Phase.NONE)
	pass_round.lobby()


func _go(to: Phase) -> void:
	phase = to
	picks.lay([])
	queue_redraw()


## Fewer when each takes longer, so a match stays near ten minutes.
func rounds() -> int:
	return 5 if pass_round.people <= 5 else (4 if pass_round.people <= 7 else 3)


func most_lives() -> int:
	return 3 if rounds() == 5 else 2


## So many may be out of place before it costs a life. Turning over a few at a
## time is the safe way: it forgives one more.
func leeway() -> int:
	return (0 if pass_round.people <= 4 else (1 if pass_round.people <= 7 else 2)) + (0 if one_go else 1)


func private() -> bool:
	return phase in [Phase.LOOK, Phase.AGAIN]


func _start() -> void:
	played = 0
	stars = 0
	lives = most_lives()
	starter = rng.randi_range(0, pass_round.people - 1)
	_new_row()


func _new_row() -> void:
	_draw_scale()
	_go(Phase.SCALE)
	hud.message.text = "Row %d of %d" % [played + 1, rounds()]
	_ask_scale()


func _draw_scale() -> void:
	if _deck.is_empty():
		_deck = Scales.LIST.duplicate()
		Shuffle.shuffle(_deck, rng)
	scale_now = _deck.pop_back()


func _ask_scale() -> void:
	pass_round.offer("You each get a secret number from 1 to 100" if played == 0 else "Do you all like this one?",
		[["Another one", _another], ["Use this one", _deal, Ui.Kind.ACCENT]], 2)


func _another() -> void:
	_draw_scale()
	_ask_scale()
	queue_redraw()


## Numbers from 1 to 100, never closer than words can tell apart.
func _deal() -> void:
	var count := pass_round.people
	var least := maxi(5, 40 / count)
	var spare := TOP - 1 - least * (count - 1)
	var cuts := range(count).map(func(_i: int) -> int: return rng.randi_range(0, spare))
	cuts.sort()
	var list := range(count).map(func(i: int) -> int: return 1 + cuts[i] + i * least)
	Shuffle.shuffle(list, rng)
	numbers.assign(list)
	line.clear()
	missed.clear()
	known = 0
	gap = 0
	one_go = false
	turn = 0
	_go(Phase.LOOK)
	_hand()


func _hand() -> void:
	pass_round.hand((starter + turn) % pass_round.people, "Look at your secret number")


func _opened() -> void:
	hud.message.text = "Your number"
	pass_round.offer("Think of %s.\nKeep the number secret!" % scale_now[0], [["Hide it", _seen, Ui.Kind.ACCENT]])
	queue_redraw()


func _seen() -> void:
	turn += 1
	if phase == Phase.LOOK and turn < pass_round.people:
		_hand()
		return
	_go(Phase.LINE)
	_ask_line()


func _ask_line() -> void:
	hud.message.text = "Who is lowest?" if line.is_empty() else "Who is next?"
	var at := picks.focused()
	var list := [["Look again", _who]]
	if line.size() > known:
		list.append(["Turn them over", turn_over, Ui.Kind.ACCENT])
	var text := "All at once: %d stars. A few now: safer" % STARS
	if line.is_empty():
		text = "Say yours aloud. Then tap the lowest player"
	elif line.size() == pass_round.people and known == 0:
		text = "All at once: %d stars if everyone is right" % STARS
	elif known > 0:
		text = "Go on with the next higher player"
	pass_round.offer(text, list, list.size())
	_lay()
	picks.focus(at)


func _who() -> void:
	_go(Phase.WHO)
	hud.message.text = "Look again"
	var list := range(pass_round.people).map(func(who: int) -> Array: return [who, _again.bind(who)])
	list.append(["Back", _back])
	pass_round.offer("Who forgot the number?", list, Pass.columns_for(list.size()))


func _back() -> void:
	_go(Phase.LINE)
	_ask_line()


func _again(who: int) -> void:
	_go(Phase.AGAIN)
	pass_round.hand(who, "Look at your number again")


## Puts a player into the line, or takes one out again. The next one goes where
## the last one was taken out.
func place(who: int) -> void:
	if phase != Phase.LINE:
		return
	var at := line.find(who)
	if at >= 0 and at < known:
		hud.play("bad")
		return
	if at >= 0:
		line.remove_at(at)
		gap = at
		hud.play("tick", 0.7)
	else:
		line.insert(gap, who)
		hud.play("tap", 0.8 + gap * 0.07)
		gap = line.size()
	_ask_line()
	queue_redraw()


func turn_over() -> void:
	if phase != Phase.LINE or line.size() <= known:
		return
	one_go = known == 0 and line.size() >= pass_round.people - 1
	said = line.duplicate()
	var waiting := line.slice(known)
	var rest := range(pass_round.people).filter(func(who: int) -> bool: return not who in line.slice(0, known))
	rest.sort_custom(func(a: int, b: int) -> bool: return numbers[a] < numbers[b])
	_steps.clear()
	for who: int in waiting:
		while who in rest:
			var next: int = rest.pop_front()
			_steps.append([next, next != who])
	if rest.size() == 1:  # the last one can only be the highest
		_steps.append([rest[0], false])
	line.resize(known)
	_go(Phase.TURN)
	pass_round.offer("", [])
	hud.message.text = "Turn them over"
	_wait = FLIP


func _flip() -> void:
	var step: Array = _steps.pop_front()
	line.append(step[0])
	known = line.size()
	gap = known
	_wait = FLIP
	if step[1]:
		missed[step[0]] = true
		_wait = MISSED
		hud.play("bad", 1.1)
		hud.shake(6.0)
	else:
		hud.play("good", 0.8 + known * 0.08)
	queue_redraw()


func _turned() -> void:
	if known < pass_round.people:
		_go(Phase.LINE)
		_ask_line()
		return
	played += 1
	starter = (starter + 1) % pass_round.people
	won = 0
	var text := ""
	if missed.is_empty():
		won = STARS if one_go else STARS - 1
		hud.message.text = "Perfect!"
		text = "All at once: %d stars" % won if one_go else "Everyone is right: %d stars" % won
		hud.play("great")
		hud.burst(hud.area().get_center() - Vector2(0, 200), Ui.ACCENT, 24)
	elif missed.size() <= leeway():
		won = 1
		hud.message.text = "Nearly!"
		text = "%d out of place is fine: 1 star" % missed.size()
		hud.play("good")
	else:
		lives -= 1
		hud.message.text = "Mixed up!"
		text = "%d out of place. You lose a life" % missed.size()
		hud.play("hit", 0.7)
	stars += won
	hud.buzz(30)
	_go(Phase.END)
	if lives == 0:
		text += ", the last one"
	Closing.offer(pass_round, text, lives > 0 and played < rounds(), "Next row", _new_row, _finish)


func _finish() -> void:
	var most := played * STARS
	var share := float(stars) / maxi(1, most)
	var headline := "What a line!" if share > 0.75 else ("Well lined up" if share > 0.4 else "A wild line")
	if lives == 0:
		headline = "No lives left"
	pass_round.played()
	hud.finish_match(headline, "%d of %d stars\nin %d row%s" % [stars, most, played, "" if played == 1 else "s"], lives == 0)


func advance(delta: float) -> void:
	if hud.is_open():
		return
	pass_round.advance(delta)
	picks.advance(delta)
	if phase != Phase.TURN:
		return
	_wait -= delta
	if _wait <= 0.0:
		if _steps.is_empty():
			_turned()
		else:
			_flip()


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))


func refresh() -> void:
	pass


func _stage() -> Rect2:
	return Page.stage(hud, 1)


## Where each place in the line is.
func slots() -> Array[Rect2]:
	var room := _stage()
	var count := pass_round.people
	var tall := 330.0 if count > 5 else 230.0
	return Picks.grid(Rect2(room.position.x, room.position.y + 176.0, room.size.x, tall), count, 5, CARD if count > 5 else CARD * 1.4)


## And each player below it.
func seats() -> Array[Rect2]:
	var room := _stage()
	var count := pass_round.people
	var from := 536.0 if count > 5 else 460.0
	return Picks.grid(Rect2(room.position.x, room.position.y + from, room.size.x, room.size.y - from - 14.0), count, 5 if count > 4 else count, Vector2(150, 116) if count > 5 else Vector2(210, 150))


func _lay() -> void:
	if phase != Phase.LINE:
		return
	var list := []
	var boxes := seats()
	for who in pass_round.people:
		list.append([boxes[who], place.bind(who), "Player %d" % (who + 1)])
	var places := slots()
	for i in pass_round.people:
		list.append([places[i], _tap_slot.bind(i), "Place %d" % (i + 1)])
	picks.lay(list)


func _tap_slot(index: int) -> void:
	if index < line.size():
		place(line[index])


func _draw() -> void:
	if pass_round.covering or phase == Phase.NONE:
		return
	var room := _stage()
	var middle := room.get_center().x
	match phase:
		Phase.SCALE:
			_state(room)
			Page.words(self, Vector2(middle, room.position.y + 150), "Name", 40, Color(1, 1, 1, 0.75))
			_scale(room.position.y + 230, 68)
			if played == 0:
				for i in 3:
					Page.words(self, Vector2(middle, room.position.y + 500 + i * 62), ["1 means: " + scale_now[1], "100 means: " + scale_now[2], "Name something that fits your number"][i], 38, Color(1, 1, 1, 0.85))
		Phase.LOOK, Phase.AGAIN:
			_scale(room.position.y + 40, 52)
			_gauge(room)
		Phase.LINE, Phase.TURN, Phase.END:
			_scale(room.position.y + 24, 46)
			_draw_line()
			if phase == Phase.END:
				_state(Rect2(room.position.x, room.position.y + 600, room.size.x, 0))
			elif phase == Phase.TURN:
				_draw_said()
			else:
				_draw_seats()
		Phase.WHO:
			_scale(hud.area().position.y + 40, 52)


func _state(room: Rect2) -> void:
	Page.words(self, Vector2(room.get_center().x, room.position.y + 26), "%d li%s left     %d star%s" % [
		lives, "fe" if lives == 1 else "ves", stars, "" if stars == 1 else "s"], 36)


## What to name, with an arrow from the low end to the high one below it.
func _scale(y: float, size: int) -> void:
	var room: Rect2 = hud.area()
	var middle := room.get_center().x
	Page.words(self, Vector2(middle, y), Ui.sentence(scale_now[0].to_upper()), size, Ui.ACCENT, room.size.x)
	var below := y + size * 1.55
	var wide := room.size.x / 2.0 - 46.0
	Page.words(self, Vector2(room.position.x + wide / 2.0, below), scale_now[1], int(size * 0.8), Color.WHITE, wide)
	Page.words(self, Vector2(room.end.x - wide / 2.0, below), scale_now[2], int(size * 0.8), Color.WHITE, wide)
	draw_line(Vector2(middle - 28, below), Vector2(middle + 14, below), Color.WHITE, 6.0)
	draw_colored_polygon(PackedVector2Array([Vector2(middle + 30, below), Vector2(middle + 10, below - 14), Vector2(middle + 10, below + 14)]), Color.WHITE)


## The secret number, big, and where it stands between the two ends.
func _gauge(room: Rect2) -> void:
	var number := numbers[pass_round.player]
	var middle := Vector2(room.get_center().x, room.position.y + 370)
	Shapes.bar(self, Rect2(middle - Vector2(190, 140), Vector2(380, 280)), 34.0, Color.WHITE)
	Page.words(self, middle, str(number), 210, Color.BLACK, 340)
	var left := room.get_center().x - 300.0
	var y := room.position.y + 640
	draw_rect(Rect2(left, y - 5, 600, 10), Color.WHITE)
	for x in [left, left + 600.0]:
		draw_rect(Rect2(x - 4, y - 22, 8, 44), Color.WHITE)
	var at := Vector2(left + 600.0 * (number - 1) / (TOP - 1), y)
	Shapes.disc(self, at, 26.0, Color.BLACK)
	Shapes.disc(self, at, 20.0, Ui.ACCENT)
	Page.words(self, Vector2(left, y + 54), "1", 34)
	Page.words(self, Vector2(left + 600, y + 54), str(TOP), 34)


func _draw_line() -> void:
	var boxes := slots()
	for i in boxes.size():
		var box := boxes[i]
		var here := phase == Phase.LINE and i == gap
		if i >= line.size():
			draw_rect(box.grow(-3), Ui.ACCENT if here else Ui.DIM, false, 7.0 if here else 4.0)
			Page.words(self, box.get_center(), str(i + 1), 40, Color(1, 1, 1, 0.6))
			continue
		var who := line[i]
		if i >= known:
			Shapes.bar(self, box, 18.0, Ui.ACCENT if here else Color.WHITE)
			Shapes.bar(self, box.grow(-5), 14.0, Color.BLACK)
			Page.player(self, who, box.get_center(), 25.0)
			continue
		Shapes.bar(self, box, 18.0, Color.WHITE)
		Page.words(self, box.position + Vector2(box.size.x / 2.0, box.size.y * 0.38), str(numbers[who]), int(box.size.y * 0.4), Color.BLACK, box.size.x - 16.0)
		_small_player(who, box.position + Vector2(box.size.x / 2.0, box.size.y * 0.78))
		if missed.has(who):  # a cross and a thick edge: this one was out of place
			var at := box.position + Vector2(box.size.x - 14, 14)
			Shapes.disc(self, at, 21.0, Color.BLACK)
			for way in [Vector2(11, 11), Vector2(11, -11)]:
				draw_line(at - way, at + way, Color.WHITE, 7.0)


func _small_player(who: int, at: Vector2) -> void:
	preload("res://shared/marks.gd").draw(self, who, at - Vector2(15, 0), 15.0, Color.BLACK, Color.WHITE)
	Page.words(self, at + Vector2(18, 0), str(who + 1), 28, Color.BLACK)


## Everyone who is not in the line yet. Their seats stay where they are.
func _draw_seats() -> void:
	var boxes := seats()
	for who in boxes.size():
		var there := who in line
		draw_rect(boxes[who].grow(-3), Ui.DIM if there else Color.WHITE, false, 4.0)
		if not there:
			Page.player(self, who, boxes[who].get_center(), 27.0)


## What they said, below what is true.
func _draw_said() -> void:
	var boxes := seats()
	for i in said.size():
		var there := said[i] in line
		draw_rect(boxes[i].grow(-3), Ui.DIM if there else Color.WHITE, false, 4.0)
		Page.player(self, said[i], boxes[i].get_center(), 27.0, Ui.DIM if there else Color.WHITE)
