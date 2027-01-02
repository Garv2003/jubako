extends Node2D
## Add a Beat: tap the tune on four pads, add one note of your own and pass it
## on. A mistake costs a life and makes the tune shorter. Whoever is out still
## adds a note on every turn. The last one with a life wins, and the longest
## tune plays once more.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Pass := preload("res://shared/pass.gd")
const Shapes := preload("res://shared/shapes.gd")
const Signs := preload("res://shared/signs.gd")
const Marks := preload("res://shared/marks.gd")
const Page := preload("res://shared/page.gd")
const Closing := preload("res://shared/closing.gd")

const PADS := 4  # up, right, down, left, like the arrow keys
const WAYS := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
const KEYS := ["ui_up", "ui_right", "ui_down", "ui_left"]
const SIGN := [1, 3, 0, 2]  # triangle, frame, disc and cross
const NOTES := [12, 7, 0, 4]  # semitones, so higher pads are higher notes
const BEAT := 0.55  # from note to note when the device plays
const GLOW := 0.38  # a pad stays lit this long
const LEAD := 0.8  # before the first note
const BOUNCE := 0.06  # the same pad again this soon is one shaky finger
const EARLY := 0.25  # presses this soon after a cover are stray ones
const PAUSE := 0.7  # after the added note, before the device goes on
const WRONG := 2.4  # the right pad blinks this long
const MOST := 40  # notes, far more than anybody keeps in mind

enum Phase { NONE, PLAY, REPEAT, ADD, ADDED, WRONG, LOST, SONG, OVER }

var rng := RandomNumberGenerator.new()
var phase := Phase.NONE
var tune: Array[int] = []
var longest: Array[int] = []
var lives: Array[int] = []
var plays: Array[int] = []  # how often each may still ask for the tune
var turns: Array[int] = []
var out: Array[int] = []  # in the order they went out
var starter := 0
var turn := 0
var at := 0  # notes repeated so far
var closing := false  # somebody asked to stop, the lap is played to its end
var last := -1  # who made the last mistake

var hud := Hud.new()
var pass_round := Pass.new()
var _time := 0.0
var _step := -1  # note of the tune the device plays
var _lit := -1
var _glow := 0.0
var _since := 1.0  # since the last press
var _pressed := -1
var _hear_first := false  # the tune was cut, so the next one hears it once
var _to_song := false


func _ready() -> void:
	hud.setup(self, "add_a_beat", "ADD A BEAT", "REPEAT THE TUNE, THEN ADD ONE NOTE")
	Shapes.prepare(self)
	pass_round.setup(hud, "Repeat the tune, then add one note\nA mistake costs a life\nThe last one with a life wins")
	pass_round.started.connect(_start)
	pass_round.opened.connect(_opened)
	get_viewport().size_changed.connect(queue_redraw)
	restart()
	Scenes.set_up(self)


func restart() -> void:
	tune.clear()
	_go(Phase.NONE)
	pass_round.lobby()


func _go(to: Phase) -> void:
	phase = to
	_time = 0.0
	queue_redraw()


func private() -> bool:
	return false


## More for a few people, whose match would be over too soon.
func most_lives() -> int:
	return 3 if pass_round.people <= 5 else 2


func _start() -> void:
	var count := pass_round.people
	for list: Array[int] in [lives, plays, turns]:
		list.resize(count)
	lives.fill(most_lives())
	plays.fill(1)
	turns.fill(0)
	out.clear()
	tune.clear()
	longest.clear()
	closing = false
	last = -1
	turn = 0
	_hear_first = false
	_to_song = false
	starter = rng.randi_range(0, count - 1)
	_hand()


func player() -> int:
	return (starter + turn) % pass_round.people


func alive() -> Array:
	return range(pass_round.people).filter(func(who: int) -> bool: return lives[who] > 0)


func _hand() -> void:
	_go(Phase.NONE)
	var note := "Repeat the tune, then add a note"
	if tune.is_empty():
		note = "Tap the first note"
	elif lives[player()] == 0:
		note = "You are out, but you still add a note"
	pass_round.hand(player(), note)


func _opened() -> void:
	_lit = -1
	_since = 1.0
	_pressed = -1
	at = 0
	pass_round.say("")
	if tune.is_empty() or lives[player()] == 0:
		_adding()
	elif _hear_first:
		_hear_first = false
		_play("The tune is shorter now")
	else:
		_repeat()


func _play(line: String) -> void:
	_step = -1
	_go(Phase.PLAY)
	hud.message.text = "Listen"
	pass_round.offer(line, [])


func _repeat() -> void:
	at = 0
	_go(Phase.REPEAT)
	hud.message.text = "Your turn"
	_ask()


func _ask() -> void:
	pass_round.offer("Hold it so that all can see. Tap %s" % ("the note" if tune.size() == 1 else "the %d notes" % tune.size()),
		[["Play it to me, once a match", _hear]] if plays[player()] > 0 else [["I forgot it", _forgot]])
	_no_focus()


## The arrow keys belong to the pads, so the button must not catch them.
func _no_focus() -> void:
	for button: Control in pass_round._grid.get_children():
		button.focus_mode = Control.FOCUS_NONE


func _hear() -> void:
	if phase != Phase.REPEAT or plays[player()] == 0:
		return
	plays[player()] -= 1
	_play("Then it is your turn")


func _forgot() -> void:
	if phase == Phase.REPEAT:
		_mistake()


func _adding() -> void:
	_go(Phase.ADD)
	hud.message.text = "Add one!"
	pass_round.offer("Any pad you like, easy or nasty" if not tune.is_empty() else "Any pad you like. The others repeat it", [])


func _sound(pad: int, lit := GLOW) -> void:
	_lit = pad
	_glow = lit
	hud.play("good", pow(2.0, NOTES[pad] / 12.0))
	queue_redraw()


## A finger or a key on a pad. Only the order counts, never the speed.
func press(pad: int) -> void:
	if pass_round.covering or hud.is_open() or not phase in [Phase.REPEAT, Phase.ADD] or _time < EARLY and at == 0:
		return
	if pad == _pressed and _since < BOUNCE:
		return
	_pressed = pad
	_since = 0.0
	hud.buzz()
	if phase == Phase.ADD:
		_sound(pad)
		tune.append(pad)
		if tune.size() > longest.size():
			longest = tune.duplicate()
		_go(Phase.ADDED)
		hud.message.text = "%d note%s" % [tune.size(), "" if tune.size() == 1 else "s"]
		pass_round.offer("", [])
		return
	if pad != tune[at]:
		_mistake()
		return
	_sound(pad)
	at += 1
	if at == tune.size():
		_adding()
	elif at == 1:
		pass_round.offer("Go on, there is no hurry", [["I forgot it", _forgot]])
		_no_focus()


func _mistake() -> void:
	last = player()
	lives[last] -= 1
	if lives[last] == 0:
		out.append(last)
	_go(Phase.WRONG)
	_lit = -1
	hud.play("hit", 0.7)
	hud.shake(8.0)
	hud.buzz(50)
	hud.message.text = "Oh no!"
	pass_round.offer("It was this pad", [])


func _after_wrong() -> void:
	_go(Phase.LOST)
	# Many people keep more of it, or a match would take too long.
	tune = tune.slice(0, maxi(1, tune.size() * 3 / 4 if pass_round.people >= 8 else tune.size() / 2))
	_hear_first = true
	turns[last] += 1
	turn += 1
	if alive().size() == 1:
		hud.message.text = "Player %d wins!" % (alive()[0] + 1)
		hud.play("great")
		pass_round.offer("Player %d is out. Here is your longest tune" % (last + 1), [["Play it", _song, Ui.Kind.ACCENT]])
		return
	var line := "Player %d is out, but still adds notes" % (last + 1) if lives[last] == 0 else "Player %d has %d li%s left" % [last + 1, lives[last], "fe" if lives[last] == 1 else "ves"]
	if closing:
		pass_round.offer(line, [["Go on", _next, Ui.Kind.ACCENT]])
	else:
		Closing.offer(pass_round, line, true, "Go on", _next, _stop)


## Stops after this lap, so that all have had as many turns.
func _stop() -> void:
	closing = true
	if turn % pass_round.people == 0:
		_song()
		return
	pass_round.offer("We finish this lap, so all have as many turns", [["Go on", _next, Ui.Kind.ACCENT]])


func _next() -> void:
	if closing and turn % pass_round.people == 0:
		_song()
	else:
		_hand()


func _song() -> void:
	_step = -1
	_go(Phase.SONG)
	hud.message.text = "Your tune"
	pass_round.offer("%d notes, made by all of you" % longest.size(), [["See the result", _finish, Ui.Kind.ACCENT]])


func _finish() -> void:
	_go(Phase.OVER)
	var most: int = lives.max()
	var top := range(pass_round.people).filter(func(who: int) -> bool: return lives[who] == most)
	var notes := range(pass_round.people).map(func(who: int) -> String: return "%d: %s" % [who + 1, "out" if lives[who] == 0 else "%d li%s" % [lives[who], "fe" if lives[who] == 1 else "ves"]])
	pass_round.played()
	hud.won(top)
	hud.finish_match("All equal" if top.size() == pass_round.people else Closing.winners(top),
		"Longest tune: %d notes\n%s" % [longest.size(), Closing.table(notes, 4)])


func advance(delta: float) -> void:
	if hud.is_open():
		return
	pass_round.advance(delta)
	if pass_round.covering or pass_round.waiting:
		return
	_time += delta
	_since += delta
	if _lit >= 0:
		_glow -= delta
		if _glow <= 0.0:
			_lit = -1
			queue_redraw()
	match phase:
		Phase.PLAY, Phase.SONG:
			_playing()
		Phase.ADDED:
			if _time >= PAUSE:
				turns[player()] += 1
				turn += 1
				if closing and turn % pass_round.people == 0 or tune.size() >= MOST:
					_song()
				else:
					_hand()
		Phase.WRONG:
			var blink := int(_time / 0.4)
			if _time >= WRONG:
				_after_wrong()
			elif blink % 2 == 1 and int((_time - delta) / 0.4) != blink:
				_sound(tune[at])


## The device plays the tune, note after note.
func _playing() -> void:
	var list := tune if phase == Phase.PLAY else longest
	var wait := LEAD if _step < 0 else (BEAT if phase == Phase.PLAY else 0.42)
	if _time < wait or _step >= list.size():
		return
	_time = 0.0
	_step += 1
	if _step < list.size():
		_sound(list[_step], minf(GLOW, wait - 0.1))
	elif phase == Phase.PLAY:
		_repeat()


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))


func refresh() -> void:
	pass


## The pads stand like the four arrow keys on their tips.
func pad_box(pad: int) -> Rect2:
	var room := Page.stage(hud, 1).grow_individual(0, -84, 0, 0)
	var side := minf(minf(room.size.x, room.size.y), 760.0)
	var size := side * 0.35
	var middle: Vector2 = room.get_center() + WAYS[pad] * side * 0.325
	return Rect2(middle - Vector2(size, size) / 2.0, Vector2(size, size))


## The pad nearest to a finger, a little outside of it too.
func pad_at(point: Vector2) -> int:
	for pad in PADS:
		if pad_box(pad).grow(12.0).has_point(point):
			return pad
	return -1


func _unhandled_input(event: InputEvent) -> void:
	if pass_round.covering or not phase in [Phase.REPEAT, Phase.ADD]:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			var pad := pad_at(event.position)
			if pad >= 0:
				press(pad)
		return
	for pad in PADS:
		if event.is_action_pressed(KEYS[pad]):
			get_viewport().set_input_as_handled()
			press(pad)
			return
	if event.is_action_pressed("ui_accept") and at == 0:
		_hear()


func _draw() -> void:
	if pass_round.covering or phase in [Phase.NONE, Phase.OVER]:
		return
	_draw_people()
	for pad in PADS:
		_draw_pad(pad)
	var middle := (pad_box(0).get_center() + pad_box(2).get_center()) / 2.0
	match phase:
		Phase.REPEAT:  # how many are left
			Page.words(self, middle, str(tune.size() - at), 110)
		Phase.ADD:
			for size: Vector2 in [Vector2(84, 20), Vector2(20, 84)]:
				draw_rect(Rect2(middle - size / 2.0, size), Ui.ACCENT)
		Phase.PLAY, Phase.SONG:
			if _step >= 0:
				Page.words(self, middle, str(mini(_step + 1, longest.size() if phase == Phase.SONG else tune.size())), 90, Color(1, 1, 1, 0.75))


func _draw_pad(pad: int) -> void:
	var box := pad_box(pad)
	var on := pad == _lit
	var show_right := phase == Phase.WRONG and pad == tune[at]
	var ready := phase in [Phase.REPEAT, Phase.ADD]
	if on:
		box = box.grow(box.size.x * 0.05)
	Shapes.bar(self, box, 40.0, Ui.ACCENT if on else (Color.WHITE if ready or show_right else Color(0.6, 0.6, 0.6)))
	if not on:
		Shapes.bar(self, box.grow(-14.0 if show_right else -6.0), 34.0, Color.BLACK)
	Signs.draw(self, SIGN[pad], box.get_center(), box.size.x * (0.33 if on else 0.27), Color.BLACK if on else Color.WHITE)


## Everybody's mark with the lives left below, and whose turn it is.
func _draw_people() -> void:
	var room: Rect2 = hud.area()
	var count := pass_round.people
	var step := minf(room.size.x / count, 110.0)
	var left := room.get_center().x - step * (count - 1) / 2.0
	var now := last if phase in [Phase.WRONG, Phase.LOST] else (player() if phase != Phase.SONG else -1)
	for who in count:
		var spot := Vector2(left + who * step, room.position.y + 24)
		var ink := Ui.ACCENT if who == now else (Color.WHITE if lives[who] > 0 else Ui.DIM)
		Marks.draw(self, who, spot, 20.0, ink)
		if who == now:
			draw_rect(Rect2(spot + Vector2(-22, 60), Vector2(44, 6)), Ui.ACCENT)
		for i in most_lives():
			var dot := spot + Vector2((i - (most_lives() - 1) / 2.0) * 19.0, 42)
			if i < lives[who]:
				Shapes.disc(self, dot, 7.5, ink)
			else:
				draw_line(dot - Vector2(6, 0), dot + Vector2(6, 0), Ui.DIM, 4.0)
