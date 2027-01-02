extends Node2D
## Copy a Tune: birds on the wires sing a short tune and fly off. Put your own
## birds where they sat, then let them sing. Higher wires are higher notes, so
## the tune can be seen as well as heard. One hearing earns three stars. On a
## page of its own anybody can write a tune.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")

## HEAR the tune, BUILD it, let it SING; a wrong one is SHOWn right. OWN page.
enum { HEAR, BUILD, SING, CHEER, SHOW, OWN }

const FIELD := Vector2(660, 960)
const BOARD := Rect2(30, 84, 600, 612)
const BUTTONS := [Rect2(14, 798, 204, 150), Rect2(228, 798, 204, 150), Rect2(442, 798, 204, 150)]
const NOTES := [0, 2, 4, 7, 9, 12]  # semitones of the wires, lowest first
const LIVES := 3
const STARS := 3
const MOST := 7  # steps
const LEAD := 0.7  # before the first note
const LINGER := 0.7  # after the last one

var rng := RandomNumberGenerator.new()
var hud := Hud.new()
var score := 0
var over := false
var level := 1
var lives := LIVES
var stars := STARS
var phase := HEAR
var steps := 3
var wires := 3
var tune: Array[int] = []  # wire of each step, 0 is the lowest, -1 is a rest
var birds: Array[int] = []  # what the player built
var own: Array[int] = [-1, -1, -1, -1, -1, -1, -1]
var singing := false  # on the page of one's own
var cursor := Vector2i.ZERO  # below the last wire are the buttons
var show_cursor := false

var _kept := {}  # the tune left behind for the page of one's own
var _step := -1  # the note heard now
var _time := 0.0
var _drag := -1  # step whose bird the finger holds
var _drawn: Array = []
var _font: Font


func _ready() -> void:
	Shapes.prepare(self)
	hud.setup(self, "copy_tune", "COPY A TUNE", "WATCH THE BIRDS SING")
	_font = hud.title.get_theme_font(&"font")
	restart()
	Scenes.set_up(self)


func restart() -> void:
	score = 0
	over = false
	level = 1
	lives = LIVES
	singing = false
	_kept.clear()
	hud.score(0)
	_deal()


static func notes_at(number: int) -> int:
	return mini(3 + (number - 1) / 2, MOST)


static func wires_at(number: int) -> int:
	return mini(3 + number / 2, NOTES.size())


## Seconds from one note to the next.
func beat() -> float:
	return 0.42 if phase == OWN else maxf(0.34, 0.62 - level * 0.02)


## How many of the birds heard stay in sight: all at first, later only some.
func trail() -> int:
	return MOST if level <= 4 else maxi(1, 4 - (level - 5) / 3)


func _deal() -> void:
	var notes := notes_at(level)
	wires = wires_at(level)
	steps = notes
	# Later on some steps are silent.
	if level >= 6 and notes < MOST:
		steps += 1
	tune = _compose(notes)
	birds.clear()
	birds.resize(steps)
	birds.fill(-1)
	stars = STARS
	cursor = Vector2i(0, wires - 1)
	_listen()
	hud.show_hint("WATCH THE BIRDS SING" if level == 1 else "Listen", 9999.0)


## Mostly small steps, a leap now and then that turns back, and a last note
## that sounds like home.
func _compose(notes: int) -> Array[int]:
	var made: Array[int] = [rng.randi_range(0, wires - 1)]
	var last := 0
	while made.size() < notes:
		var chance := rng.randf()
		var leap := clampf(0.1 + level * 0.025, 0.1, 0.45)
		var by := 0 if chance < 0.1 else 1 if chance > 0.1 + leap else 2 if chance > 0.04 + leap * 0.5 else 3
		var up := rng.randf() < 0.5
		if absi(last) > 1:
			up = last < 0
		var to := made[-1] + (by if up else -by)
		if to < 0 or to >= wires:
			to = made[-1] + (-by if up else by)
		if to < 0 or to >= wires or made.size() > 1 and to == made[-1] and to == made[-2]:
			continue
		last = to - made[-1]
		made.append(to)
	if wires > 5:
		made[-1] = 5 if made[-2] > 2 else 0
	elif made[-2] <= 2:
		made[-1] = 0
	# A tune on one wire says nothing.
	if made.count(made[0]) == made.size():
		made[1] = (made[1] + 1) % wires
	if steps > notes:
		made.insert(rng.randi_range(1, notes - 1), -1)
	return made


func _listen() -> void:
	phase = HEAR
	_step = -1
	_time = 0.0


func notes() -> int:
	return steps - tune.count(-1)


func placed() -> int:
	return birds.size() - birds.count(-1)


## Hears the tune again for one star.
func again() -> void:
	if over or phase != BUILD or stars <= 1:
		return
	stars -= 1
	hud.show_hint("Listen", 9999.0)
	hud.play("whoosh")
	_listen()


## Puts a bird on a wire, or takes it off.
func put(step: int, wire: int) -> void:
	if over or not phase in [BUILD, OWN] or step < 0 or step >= birds.size() or wire < 0 or wire >= wires:
		return
	if birds[step] == wire:
		birds[step] = -1
		hud.play("tick", 0.7)
	else:
		if phase == BUILD and birds[step] < 0 and placed() >= notes():
			hud.play("tick", 0.5)
			hud.show_hint("No birds left. Tap one to take it off", 4.0)
			return
		birds[step] = wire
		_sound(wire)
	hud.buzz()
	if phase == BUILD and level <= 2:
		hud.show_hint("Now let them sing" if placed() == notes() else "Put your birds where they sat", 9999.0)


func sing() -> void:
	if over:
		return
	if phase == OWN:
		singing = not singing and placed() > 0
		_step = -1
		_time = 0.0
	elif phase == BUILD:
		if placed() < notes():
			hud.play("tick", 0.5)
			hud.show_hint("%d more to place" % (notes() - placed()), 4.0)
			return
		phase = SING
		_step = -1
		_time = 0.0
		hud.show_hint("", 0.0)


## To the empty page and back.
func write_own() -> void:
	if over:
		return
	if phase == OWN:
		own = birds.duplicate()
		phase = BUILD
		singing = false
		steps = _kept.steps
		wires = _kept.wires
		birds = _kept.birds
		hud.show_hint("Put your birds where they sat", 9999.0)
	elif phase == BUILD:
		_kept = {"steps": steps, "wires": wires, "birds": birds.duplicate()}
		phase = OWN
		steps = MOST
		wires = NOTES.size()
		birds = own.duplicate()
		hud.show_hint("Write your own tune", 9999.0)
	else:
		return
	_step = -1
	cursor = Vector2i(0, wires - 1)
	hud.play("whoosh")


func _sound(wire: int) -> void:
	hud.play("good", pow(2.0, NOTES[wire] / 12.0))


## The tune heard in this phase.
func _part() -> Array[int]:
	return tune if phase in [HEAR, SHOW] else birds


func advance(delta: float) -> void:
	if over or phase == BUILD or phase == OWN and not singing:
		return
	_time += delta
	if phase == CHEER:
		if _time >= 1.5:
			level += 1
			_deal()
		return
	var wait := LEAD if _step < 0 and phase != OWN else beat()
	if _step >= steps:
		wait = LINGER
	elif _step == steps - 1:
		wait = beat() * 1.2
	if _time < wait:
		return
	_time = 0.0
	_step += 1
	if _step < steps:
		if _part()[_step] >= 0:
			_sound(_part()[_step])
		return
	if _step == steps and phase != OWN and phase != SING:
		return
	_step = -1
	match phase:
		HEAR:
			phase = BUILD
			hud.show_hint("Put your birds where they sat" if level <= 2 else "Your turn", 9999.0)
		SING: _judge()
		SHOW: _after_miss()


func _judge() -> void:
	if birds == tune:
		phase = CHEER
		var got := stars * notes()
		score += got
		hud.score(score)
		hud.play("great", 1.0 + minf(level, 8) * 0.06)
		hud.buzz(25)
		hud.burst(_middle(tune.size() - 1, wires / 2), Ui.ACCENT, 8 + stars * 5)
		hud.show_hint("%d bird%s x %d star%s" % [notes(), "" if notes() == 1 else "s", stars, "" if stars == 1 else "s"], 9999.0)
		return
	lives -= 1
	phase = SHOW
	hud.play("hit", 0.8)
	hud.shake(8)
	hud.buzz(40)
	hud.show_hint("It went like this", 9999.0)


func _after_miss() -> void:
	if lives <= 0:
		over = true
		hud.finish(score)
		return
	_deal()  # another tune, as long as this one


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	var now := [hud.fit(FIELD), phase, level, lives, stars, over, birds.hash(), _step, singing, cursor, show_cursor]
	if phase in [HEAR, SING, SHOW] or phase == CHEER or singing or now != _drawn:
		_drawn = now
		queue_redraw()


func to_screen(at: Vector2) -> Vector2:
	var field := hud.fit(FIELD)
	return field.position + at * field.size.x / FIELD.x


## Where a bird sits, in field units.
func spot(step: int, wire: int) -> Vector2:
	return BOARD.position + Vector2((step + 0.5) * BOARD.size.x / steps, (wires - wire) * BOARD.size.y / wires - 12.0)


func _middle(step: int, wire: int) -> Vector2:
	return to_screen(spot(step, wire) - Vector2(0, 30))


## Step and wire under a point, or -1.
func cell_at(at: Vector2) -> Vector2i:
	if not BOARD.grow(14.0).has_point(at):
		return Vector2i(-1, -1)
	var off := (at - BOARD.position) / BOARD.size
	return Vector2i(clampi(int(off.x * steps), 0, steps - 1), clampi(wires - 1 - int(off.y * wires), 0, wires - 1))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		show_cursor = false
		var field := hud.fit(FIELD)
		var at: Vector2 = (event.position - field.position) * FIELD.x / field.size.x
		var cell := cell_at(at)
		if event is InputEventScreenDrag:
			# A held bird follows the finger up and down.
			if _drag >= 0 and _drag < birds.size() and cell.x >= 0 and phase in [BUILD, OWN] and birds[_drag] >= 0 and birds[_drag] != cell.y:
				put(_drag, cell.y)
			return
		_drag = -1
		if not event.pressed:
			return
		if cell.x >= 0:
			put(cell.x, cell.y)
			_drag = cell.x
			return
		for i in 3:
			if BUTTONS[i].grow(5.0).has_point(at):
				_button(i)
	elif event.is_action_pressed("ui_accept"):
		show_cursor = true
		if cursor.y < 0:
			_button(cursor.x)
		else:
			put(cursor.x, cursor.y)
	else:
		for pair in [["ui_left", Vector2i.LEFT], ["ui_right", Vector2i.RIGHT], ["ui_up", Vector2i.DOWN], ["ui_down", Vector2i.UP]]:
			if event.is_action_pressed(pair[0], true):
				_move_cursor(pair[1])


## Wires count upwards. One below the lowest are the three buttons.
func _move_cursor(way: Vector2i) -> void:
	show_cursor = true
	var before := cursor
	cursor.y = clampi(cursor.y + way.y, -1, wires - 1)
	if before.y >= 0 and cursor.y < 0:
		cursor.x = 1
	elif before.y < 0 and cursor.y >= 0:
		cursor.x = 0
	cursor.x = posmod(cursor.x + way.x, 3 if cursor.y < 0 else steps)


func _button(which: int) -> void:
	match which:
		0:
			if phase == OWN:
				birds.fill(-1)
				singing = false
				hud.play("whoosh")
			else:
				again()
		1: sing()
		2: write_own()


func _draw() -> void:
	var field := hud.fit(FIELD)
	var by := field.size.x / FIELD.x
	draw_set_transform(field.position, 0.0, Vector2(by, by))
	_draw_wires()
	var size := minf(minf(BOARD.size.x / steps, BOARD.size.y / wires) / 100.0, 1.25)
	match phase:
		HEAR: _draw_tune(size)
		SHOW:
			_draw_built(size, true)
			_draw_tune(size)
		_: _draw_built(size, false)
	_draw_top()
	_draw_stars()
	for i in 3:
		_draw_button(i)
	if show_cursor and phase in [BUILD, OWN]:
		if cursor.y < 0:
			draw_rect(BUTTONS[cursor.x].grow(6.0), Color.WHITE, false, 6.0)
		else:
			var cell := Vector2(BOARD.size.x / steps, BOARD.size.y / wires)
			draw_rect(Rect2(spot(cursor.x, cursor.y) + Vector2(-cell.x / 2.0, 12.0 - cell.y), cell).grow(-4.0), Ui.ACCENT, false, 6.0)


func _draw_wires() -> void:
	var wood := Color(0.5, 0.5, 0.5)
	for x: float in [BOARD.position.x - 22.0, BOARD.end.x + 8.0]:
		draw_rect(Rect2(x, BOARD.position.y - 10.0, 14.0, BOARD.size.y + 54.0), wood)
	draw_rect(Rect2(0, BOARD.end.y + 40.0, FIELD.x, 5.0), wood)
	for wire in wires:
		var y := spot(0, wire).y + 3.0
		draw_line(Vector2(BOARD.position.x - 8.0, y), Vector2(BOARD.end.x + 8.0, y), Color(0.62, 0.62, 0.62), 4.0)
		for x: float in [BOARD.position.x - 15.0, BOARD.end.x + 15.0]:
			Shapes.disc(self, Vector2(x, y), 9.0, Color.WHITE)
	# Where each step is.
	for step in steps:
		for wire in wires:
			Shapes.disc(self, spot(step, wire) + Vector2(0, 3), 6.0, Color(0.62, 0.62, 0.62))


## The birds of the tune, white, joined by a line that shows its shape.
func _draw_tune(size: float) -> void:
	var from := Vector2.INF
	var first := 0 if phase == SHOW or _step >= steps and level <= 4 else _step - trail() + 1
	for i in steps:
		if i > _step or i < first or tune[i] < 0:
			continue
		var at := spot(i, tune[i])
		var middle := at - Vector2(0, 30.0 * size)
		if from != Vector2.INF:
			draw_line(from, middle, Color(0.45, 0.45, 0.45), 5.0)
		from = middle
	for i in steps:
		if i <= _step and i >= first and tune[i] >= 0:
			var now := i == _step
			_draw_bird(spot(i, tune[i]), size, Color.WHITE, now, _time if now else 9.0)


func _draw_built(size: float, faint: bool) -> void:
	for i in birds.size():
		if birds[i] < 0:
			continue
		var at := spot(i, birds[i])
		if faint:
			# Wrong birds stand aside, crossed out, while the tune is shown right.
			if birds[i] != tune[i]:
				var middle := at - Vector2(0, 30.0 * size)
				_draw_bird(at, size * 0.8, Ui.DIM, false, 9.0)
				for flip: float in [-1.0, 1.0]:
					draw_line(middle + Vector2(-20, -20 * flip), middle + Vector2(20, 20 * flip), Color.WHITE, 7.0)
			continue
		var now := phase in [SING, OWN] and i == _step
		var hop := absf(sin(_time * 9.0 + i)) * 12.0 if phase == CHEER else 0.0
		_draw_bird(at - Vector2(0, hop), size, Ui.ACCENT, now or phase == CHEER, _time if now else 9.0)


## `feet` stand on the wire. A singing bird opens its beak and sends out rings.
func _draw_bird(feet: Vector2, size: float, ink: Color, sings: bool, since: float) -> void:
	var up := 0.0
	if since < 0.2:
		up = sin(since / 0.2 * PI) * 10.0
	var at := feet - Vector2(0, 34.0 * size + up)
	for x: float in [-7.0, 7.0]:
		draw_line(at + Vector2(x, 18) * size, feet + Vector2(x * size, 1.0 - up), ink, 4.0 * size)
	_corner(at + Vector2(-16, 0) * size, at + Vector2(-44, -10) * size, at + Vector2(-40, 10) * size, ink)
	Shapes.disc(self, at, 26.0 * size, ink)
	Shapes.disc(self, at + Vector2(12, -20) * size, 19.0 * size, ink)
	var beak := at + Vector2(28, -21) * size
	if sings:
		_corner(beak + Vector2(-3, -7) * size, beak + Vector2(17, -12) * size, beak + Vector2(-3, 0) * size, ink)
		_corner(beak + Vector2(-3, 1) * size, beak + Vector2(15, 9) * size, beak + Vector2(-4, 8) * size, ink)
	else:
		_corner(beak + Vector2(-3, -7) * size, beak + Vector2(16, 0) * size, beak + Vector2(-3, 7) * size, ink)
	Shapes.disc(self, at + Vector2(16, -23) * size, 4.5 * size, Color.BLACK)
	draw_line(at + Vector2(-14, -2) * size, at + Vector2(-4, 9) * size, Color.BLACK, 4.0 * size)
	draw_line(at + Vector2(-4, 9) * size, at + Vector2(9, 3) * size, Color.BLACK, 4.0 * size)
	if sings:
		for i in 3:
			var way := Vector2.from_angle(-0.9 + i * 0.55)
			draw_line(beak + (way * 26.0 + Vector2(4, 0)) * size, beak + (way * 40.0 + Vector2(4, 0)) * size, ink if ink in [Ui.DIM, Color.BLACK] else Color.WHITE, 4.0 * size)


func _corner(a: Vector2, b: Vector2, c: Vector2, ink: Color) -> void:
	draw_primitive(PackedVector2Array([a, b, c]), PackedColorArray([ink, ink, ink]), PackedVector2Array())


## Birds still to be placed on the left, mistakes left on the right.
func _draw_top() -> void:
	if phase == OWN:
		return
	if phase == BUILD:
		for i in notes() - placed():
			_draw_bird(Vector2(34.0 + i * 52.0, 52.0), 0.62, Ui.ACCENT, false, 9.0)
	for i in LIVES:
		_draw_note(Vector2(628.0 - (LIVES - 1 - i) * 48.0, 26.0), i < lives)


func _draw_note(at: Vector2, there: bool) -> void:
	var ink := Color.WHITE if there else Ui.DIM
	draw_line(at + Vector2(8, 10), at + Vector2(8, -20), ink, 4.0)
	draw_line(at + Vector2(8, -18), at + Vector2(18, -8), ink, 5.0)
	if there:
		Shapes.disc(self, at + Vector2(0, 12), 10.0, ink)
	else:
		Shapes.ring(self, at + Vector2(0, 12), 10.0, 0.3, ink)


func _draw_stars() -> void:
	if phase == OWN:
		return
	for i in STARS:
		var at := Vector2(330.0 + (i - 1) * 56.0, 768.0)
		var big := 1.0 + 0.35 * maxf(0.0, sin(clampf(_time * 4.0 - i * 0.7, 0.0, PI))) if phase == CHEER and i < stars else 1.0
		_star(at, 21.0 * big, Color.WHITE if i < stars else Ui.DIM)


func _star(at: Vector2, r: float, ink: Color) -> void:
	for i in 5:
		var way := -PI / 2.0 + TAU * i / 5.0
		var tip := at + Vector2.from_angle(way) * r
		var a := at + Vector2.from_angle(way - PI / 5.0) * r * 0.45
		var b := at + Vector2.from_angle(way + PI / 5.0) * r * 0.45
		draw_primitive(PackedVector2Array([at, a, tip, b]), PackedColorArray([ink, ink, ink, ink]), PackedVector2Array())


func _draw_button(which: int) -> void:
	var box: Rect2 = BUTTONS[which]
	var on := phase == BUILD or phase == OWN
	if which == 0:
		on = phase == OWN and placed() > 0 or phase == BUILD and stars > 1
	var main := which == 1 and on and (placed() > 0 if phase == OWN else placed() == notes())
	var ink := Color.WHITE if on else Ui.DIM
	Shapes.bar(self, box, 26.0, Ui.ACCENT if main else ink)
	if not main:
		Shapes.bar(self, box.grow(-4.0), 23.0, Color.BLACK)
	else:
		ink = Color.BLACK
	var at := box.get_center() - Vector2(0, 20)
	var word := ""
	match which:
		0:
			if phase == OWN:
				word = "Clear"
				for flip: float in [-1.0, 1.0]:
					draw_line(at + Vector2(-20, -20 * flip), at + Vector2(20, 20 * flip), ink, 9.0)
			else:
				# Hearing it once more costs a star.
				word = "Again"
				_draw_bird(at + Vector2(-34, 30), 0.75, ink, true, 9.0)
				draw_line(at + Vector2(24, 0), at + Vector2(40, 0), ink, 5.0)
				_star(at + Vector2(64, 0), 17.0, ink)
		1:
			word = "Stop" if singing else "Sing"
			if singing:
				draw_rect(Rect2(at - Vector2(22, 22), Vector2(44, 44)), ink)
			else:
				_corner(at + Vector2(-20, -28), at + Vector2(30, 0), at + Vector2(-20, 28), ink)
		2:
			word = "Back" if phase == OWN else "My tune"
			if phase == OWN:
				_corner(at + Vector2(10, -26), at + Vector2(10, 26), at + Vector2(-28, 0), ink)
				draw_rect(Rect2(at + Vector2(10, -9), Vector2(24, 18)), ink)
			else:
				_draw_pencil(at, ink)
	var wide := _font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	draw_string(_font, box.get_center() + Vector2(-wide / 2.0, 54), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, ink)


func _draw_pencil(at: Vector2, ink: Color) -> void:
	var way := Vector2(1, -1).normalized()
	draw_line(at - way * 14.0, at + way * 32.0, ink, 18.0)
	var side := way.orthogonal() * 9.0
	_corner(at - way * 17.0 + side, at - way * 17.0 - side, at - way * 36.0, ink)
