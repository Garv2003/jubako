extends Node2D
## Follow That: a few sheep of the flock are yours. They show their scarves,
## take them off and wander among the others. Let the dog stop them, then tap
## the ones that are yours. The longer they mix, the more each one is worth.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")

enum { MEET, ROAM, PICK, SHOW }

const FIELD := Vector2(660, 960)
const MEADOW := Rect2(16, 56, 628, 716)
const BUTTON := Rect2(130, 802, 400, 150)
const LIVES := 3
const BODY := 36.0
const APART := 74.0  # two sheep never come nearer than this
const SHY := 118.0  # and start to turn away here
const REACH := 74.0  # a finger this near still means that sheep
const MEETING := 2.4
const UP := 1.7  # seconds for one more point
const MOST_WORTH := 8
const LIVELY := 0.27  # how much faster they walk with every point
const CLEAN := 5  # rounds without a mistake that forgive an old one

var rng := RandomNumberGenerator.new()
var hud := Hud.new()
var score := 0
var over := false
var level := 1
var lives := LIVES
var phase := MEET
var pos := PackedVector2Array()
var mine := 2  # the first ones in the list are yours
var picked: Array[int] = []
var worth := 0
var roamed := 0.0
var clean := 0
var cursor := 0
var show_cursor := false

var _way := PackedFloat32Array()  # heading of each sheep
var _bend := PackedFloat32Array()
var _left := PackedByteArray()  # faces left
var _time := 0.0
var _steps := 0.0
var _slips := 0  # mistakes in this round
var _woof := 1.0
var _still := false
var _font: Font


func _ready() -> void:
	Shapes.prepare(self)
	hud.setup(self, "follow_that", "FOLLOW THAT", "KEEP YOUR EYES ON THE SCARVES")
	_font = hud.title.get_theme_font(&"font")
	restart()
	Scenes.set_up(self)


func restart() -> void:
	score = 0
	over = false
	level = 1
	lives = LIVES
	clean = 0
	_woof = 1.0
	hud.score(0)
	_deal()


static func flock_at(number: int) -> int:
	return mini(7 + (number - 1) * 4 / 5, 15)


static func mine_at(number: int) -> int:
	return 2 if number == 1 else 3 if number <= 4 else 4 if number <= 8 else 5


## How fast the flock walks, in units a second.
static func pace_at(number: int) -> float:
	return minf(70.0 + number * 9.0, 170.0)


## The longer they walk, the livelier they get, so waiting is a real risk.
func pace_now() -> float:
	return pace_at(level) * (1.0 + LIVELY * maxf(0.0, roamed - least_at(level)) / UP)


## Seconds they mix before the dog may stop them.
static func least_at(number: int) -> float:
	return minf(1.4 + number * 0.12, 3.0)


func _deal() -> void:
	mine = mine_at(level)
	pos.clear()
	_way.clear()
	_bend.clear()
	_left.clear()
	var room := MEADOW.grow(-52.0)
	while pos.size() < flock_at(level):
		var best := Vector2.ZERO
		var most := -1.0
		for go in 12:
			var at := Vector2(rng.randf_range(room.position.x, room.end.x), rng.randf_range(room.position.y, room.end.y))
			var near := 999.0
			for other in pos:
				near = minf(near, other.distance_to(at))
			if near > most:
				most = near
				best = at
		pos.append(best)
		_way.append(rng.randf() * TAU)
		_bend.append(rng.randf_range(-1.0, 1.0))
		_left.append(int(rng.randf() < 0.5))
	picked.clear()
	phase = MEET
	worth = 0
	roamed = 0.0
	_time = 0.0
	_slips = 0
	_still = false
	if level == 1:
		hud.show_hint("KEEP YOUR EYES ON THE SCARVES", 9999.0)
	else:
		hud.show_hint("%d are yours" % mine, 9999.0)


## The dog barks and everybody stands still.
func stop() -> void:
	if over or phase != ROAM or worth < 1:
		return
	phase = PICK
	_time = 0.0
	_woof = 0.0
	_still = false
	cursor = 0
	hud.play("whoosh", 1.2)
	hud.buzz(20)
	hud.show_hint("Tap your %d sheep" % mine, 9999.0)


func pick(which: int) -> void:
	if over or phase != PICK or which < 0 or which >= pos.size() or which in picked:
		return
	picked.append(which)
	_still = false
	if which < mine:
		score += worth
		hud.score(score)
		hud.play("great" if worth >= 6 else "good", 0.9 + picked.size() * 0.12)
		hud.buzz(15)
		hud.burst(to_screen(pos[which]), Ui.ACCENT, 4 + worth * 2)
	else:
		_slips += 1
		lives -= 1
		hud.play("hit", 0.8)
		hud.buzz(40)
		hud.shake(8)
	if picked.size() >= mine or lives <= 0:
		_end_round()


func _end_round() -> void:
	phase = SHOW
	_time = 0.0
	if _slips > 0:
		clean = 0
		hud.show_hint("These with scarves were yours", 9999.0)
		return
	clean += 1
	var extra := worth * 2
	score += extra
	hud.score(score)
	hud.play("great", 1.0 + minf(clean, 6) * 0.1)
	hud.show_hint("All %d are yours: +%d extra" % [mine, extra], 9999.0)
	if clean >= CLEAN and lives < LIVES:
		clean = 0
		lives += 1
		hud.play("great", 1.2)
		hud.show_hint("%d clean rounds: one mistake forgiven" % CLEAN, 9999.0)


func advance(delta: float) -> void:
	if over:
		return
	_time += delta
	_woof += delta
	match phase:
		MEET:
			if _time >= MEETING:
				phase = ROAM
				_time = 0.0
				hud.play("whoosh", 0.8)
				hud.show_hint("", 0.0)
		ROAM:
			_roam(delta)
			roamed += delta
			var now := clampi(1 + int((roamed - least_at(level)) / UP), 1, MOST_WORTH) if roamed >= least_at(level) else 0
			if now != worth:
				worth = now
				hud.play("tick", 0.8 + worth * 0.12)
				if worth == 1 and level <= 2:
					hud.show_hint("Tap the dog to stop them, or wait for more", 9999.0)
			if roamed >= least_at(level) + UP * MOST_WORTH:
				stop()
		SHOW:
			if _time >= (1.3 if _slips == 0 else 3.0):
				if lives <= 0:
					over = true
					hud.finish(score)
					return
				level += 1
				_deal()


## Everybody wanders, turns away from a neighbour and from the fence. A push
## keeps them apart, so nobody ever vanishes behind another.
func _roam(delta: float) -> void:
	var pace := pace_now() * minf(1.0, 0.25 + roamed * 1.2)
	_steps += delta * pace / 15.0
	var room := MEADOW.grow(-44.0)
	for i in pos.size():
		_bend[i] = clampf(_bend[i] + rng.randf_range(-1.0, 1.0) * delta * 5.0, -1.0, 1.0)
		_way[i] += _bend[i] * delta * 1.3
		var want := Vector2.from_angle(_way[i])
		var turn := Vector2.ZERO
		for j in pos.size():
			if j != i:
				var off := pos[i] - pos[j]
				var far := off.length()
				if far < SHY and far > 0.1:
					turn += off / far * (1.0 - (far - APART) / (SHY - APART)) * 1.1
		var at := pos[i]
		turn.x += clampf((room.position.x + 50.0 - at.x) / 50.0, 0.0, 1.5) - clampf((at.x - room.end.x + 50.0) / 50.0, 0.0, 1.5)
		turn.y += clampf((room.position.y + 50.0 - at.y) / 50.0, 0.0, 1.5) - clampf((at.y - room.end.y + 50.0) / 50.0, 0.0, 1.5)
		if turn != Vector2.ZERO:
			_way[i] = rotate_toward(_way[i], (want + turn).angle(), delta * 5.0)
			want = Vector2.from_angle(_way[i])
		pos[i] = at + want * pace * delta
		if absf(want.x) > 0.25:
			_left[i] = int(want.x < 0.0)
	for go in 2:
		for i in pos.size():
			for j in range(i + 1, pos.size()):
				var off := pos[i] - pos[j]
				var far := off.length()
				if far < APART:
					var push := (off / far if far > 0.1 else Vector2.RIGHT) * (APART - far) * 0.5
					pos[i] += push
					pos[j] -= push
	for i in pos.size():
		pos[i] = pos[i].clamp(room.position, room.end)


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


## While the player chooses, nothing moves and nothing is drawn again.
func refresh() -> void:
	if phase == PICK and _woof > 0.9 or over:
		if _still:
			return
		_still = true
	queue_redraw()


func to_screen(at: Vector2) -> Vector2:
	var field := hud.fit(FIELD)
	return field.position + at * field.size.x / FIELD.x


## The sheep nearest to a finger, or -1.
func sheep_at(at: Vector2) -> int:
	var best := -1
	var near := REACH
	for i in pos.size():
		var far := pos[i].distance_to(at)
		if far < near and not i in picked:
			near = far
			best = i
	return best


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		show_cursor = false
		_still = false
		if event.pressed:
			var field := hud.fit(FIELD)
			var at: Vector2 = (event.position - field.position) * FIELD.x / field.size.x
			if phase == ROAM and BUTTON.grow(20.0).has_point(at):
				stop()
			elif phase == PICK:
				pick(sheep_at(at))
	elif event.is_action_pressed("ui_accept"):
		show_cursor = true
		if phase == ROAM:
			stop()
		elif phase == PICK:
			pick(cursor)
			_step_cursor(Vector2.ZERO)
	else:
		for pair in [["ui_left", Vector2.LEFT], ["ui_right", Vector2.RIGHT], ["ui_up", Vector2.UP], ["ui_down", Vector2.DOWN]]:
			if event.is_action_pressed(pair[0], true):
				_step_cursor(pair[1])


## To the next sheep that way.
func _step_cursor(way: Vector2) -> void:
	show_cursor = true
	_still = false
	var best := cursor
	var least := INF
	for i in pos.size():
		if i == cursor or i in picked:
			continue
		var off := pos[i] - pos[cursor]
		var cost := off.length()
		if way != Vector2.ZERO:
			var ahead := off.dot(way)
			if ahead < 8.0:
				continue
			cost = ahead + absf(off.dot(way.orthogonal())) * 2.0
		if cost < least:
			least = cost
			best = i
	cursor = best


func _draw() -> void:
	var field := hud.fit(FIELD)
	var by := field.size.x / FIELD.x
	draw_set_transform(field.position, 0.0, Vector2(by, by))
	_draw_meadow()
	var order := range(pos.size())
	order.sort_custom(func(a: int, b: int) -> bool: return pos[a].y < pos[b].y)
	for i: int in order:
		_draw_sheep(i)
	for i in LIVES:
		_draw_life(Vector2(620.0 - (LIVES - 1 - i) * 58.0, 20.0), i < lives)
	_draw_button()
	if show_cursor and phase == PICK:
		Shapes.ring(self, pos[cursor], 62.0, 0.1, Ui.ACCENT)
	if _woof < 0.8 and phase == PICK:
		_text(Vector2(330, 420), "Woof!", 88)


func _draw_meadow() -> void:
	var wood := Color(0.5, 0.5, 0.5)
	for y: float in [MEADOW.position.y, MEADOW.end.y]:
		draw_rect(Rect2(MEADOW.position.x, y - 12.0, MEADOW.size.x, 5.0), wood)
		draw_rect(Rect2(MEADOW.position.x, y + 2.0, MEADOW.size.x, 5.0), wood)
		for i in 11:
			draw_rect(Rect2(MEADOW.position.x + i * (MEADOW.size.x - 9.0) / 10.0, y - 20.0, 9.0, 34.0), wood)
	for x: float in [MEADOW.position.x, MEADOW.end.x - 9.0]:
		draw_rect(Rect2(x + 2.0, MEADOW.position.y, 5.0, MEADOW.size.y), wood)
	for i in 16:
		# Tufts of grass, always at the same spots.
		var at := MEADOW.position + Vector2(fmod(i * 0.618 + 0.13, 1.0) * 560.0 + 34.0, (i + 0.5) / 16.0 * 660.0 + 34.0)
		for lean: float in [-6.0, 0.0, 6.0]:
			draw_line(at, at + Vector2(lean, -13.0 + absf(lean) * 0.6), Color(0.27, 0.27, 0.27), 3.0)


func _draw_sheep(i: int) -> void:
	var at := pos[i]
	var side := -1.0 if _left[i] else 1.0
	var own := i < mine
	var scarf := own and (phase == MEET or phase == SHOW or i in picked)
	var lost := i in picked and not own
	var hop := 0.0
	if own and (phase == MEET and _time < MEETING - 0.4 or phase == SHOW and not i in picked):
		hop = absf(sin(_time * 6.5)) * 13.0
	var swing := sin(_steps * 1.7 + i * 2.0) * 6.0 if phase == ROAM else 0.0
	at.y -= hop + (absf(swing) * 0.5)
	if scarf:
		Shapes.ring(self, pos[i] + Vector2(0, -4), 60.0, 0.1, Ui.ACCENT)
	for leg: float in [-14.0, 12.0]:
		draw_rect(Rect2(at.x + leg - 3.5 + swing * signf(leg), at.y + 18.0, 7.0, 21.0), Color(0.62, 0.62, 0.62))
	Shapes.bar(self, Rect2(at.x - 43.0, at.y - 33.0, 86.0, 62.0), 30.0, Color.BLACK)
	for puff: Vector2 in [Vector2(-20, -8), Vector2(20, -8), Vector2(-12, 8), Vector2(12, 8), Vector2(0, -14)]:
		Shapes.disc(self, at + puff, 19.0, Color.WHITE)
	var face := at + Vector2(side * 27.0, -14.0)
	Shapes.disc(self, face, 21.0, Color.BLACK)
	if scarf:
		Shapes.bar(self, Rect2(at.x + side * 20.0 - 18.0, at.y + 1.0, 36.0, 13.0), 6.0, Ui.ACCENT)
		draw_rect(Rect2(at.x + side * 12.0 - 5.0, at.y + 8.0, 11.0, 24.0), Ui.ACCENT)
	Shapes.disc(self, face - Vector2(side * 15.0, 3.0), 6.0, Color(0.72, 0.72, 0.72))
	Shapes.disc(self, face, 16.0, Color(0.72, 0.72, 0.72))
	Shapes.disc(self, face + Vector2(-5, -10), 8.0, Color.WHITE)
	Shapes.disc(self, face + Vector2(5, -10), 8.0, Color.WHITE)
	for eye: float in [0.0, 9.0]:
		draw_rect(Rect2(face.x + side * eye - 2.0, face.y - 3.0, 4.0, 6.0), Color.BLACK)
	if lost:
		for layer: Array in [[Color.BLACK, 24.0, 32.0], [Color.WHITE, 10.0, 26.0]]:
			for flip: float in [-1.0, 1.0]:
				var end := Vector2(layer[2], layer[2] * flip)
				draw_line(at - end, at + end, layer[0], layer[1])
	elif own and i in picked and phase == PICK:
		_text(at - Vector2(0, 54), "+%d" % worth, 36)


## A small sheep's head for every mistake left.
func _draw_life(at: Vector2, there: bool) -> void:
	if not there:
		Shapes.ring(self, at, 15.0, 0.2, Ui.DIM)
		return
	for puff: Vector2 in [Vector2(-9, -8), Vector2(9, -8), Vector2(0, -12)]:
		Shapes.disc(self, at + puff, 9.0, Color.WHITE)
	Shapes.disc(self, at, 14.0, Color(0.72, 0.72, 0.72))
	for eye: float in [-6.0, 3.0]:
		draw_rect(Rect2(at.x + eye, at.y - 3.0, 4.0, 6.0), Color.BLACK)


## The dog waits at the gate. It sleeps until it may bark.
func _draw_button() -> void:
	var middle := BUTTON.get_center()
	if phase == ROAM and worth > 0:
		Shapes.bar(self, BUTTON, 40.0, Ui.ACCENT)
		Shapes.bar(self, BUTTON.grow(-7.0), 34.0, Color.BLACK)
	_draw_dog(middle - Vector2(98, -4), phase == ROAM and worth == 0, phase == PICK and _woof < 0.8)
	if phase == MEET:
		_text(middle + Vector2(74, 0), str(mine), 72)
		return
	if phase == PICK:
		# One ring for each sheep to find.
		for i in mine:
			var spot := middle + Vector2(74.0 + (i - (mine - 1) / 2.0) * 46.0, 0)
			if i >= picked.size():
				Shapes.ring(self, spot, 18.0, 0.2, Color.WHITE)
			elif picked[i] < mine:
				Shapes.disc(self, spot, 18.0, Ui.ACCENT)
			else:
				draw_line(spot - Vector2(12, 12), spot + Vector2(12, 12), Color.WHITE, 6.0)
				draw_line(spot - Vector2(12, -12), spot + Vector2(12, -12), Color.WHITE, 6.0)
		return
	if phase != ROAM:
		return
	var from := least_at(level)
	var share := clampf(roamed / from, 0.0, 1.0) if worth == 0 else 1.0 if worth == MOST_WORTH else fmod(roamed - from, UP) / UP
	if worth > 0:
		_text(middle + Vector2(84, -22), "+%d" % worth, 64)
	draw_rect(Rect2(middle.x + 4.0, middle.y + 34.0, 160.0, 14.0), Ui.DIM)
	draw_rect(Rect2(middle.x + 4.0, middle.y + 34.0, 160.0 * share, 14.0), Color.WHITE)


func _draw_dog(at: Vector2, asleep: bool, barks: bool) -> void:
	for side: float in [-1.0, 1.0]:
		Shapes.bar(self, Rect2(at.x + side * 40.0 - 13.0, at.y - 42.0, 26.0, 60.0), 12.0, Color(0.55, 0.55, 0.55))
	Shapes.disc(self, at, 47.0, Color.BLACK)
	Shapes.disc(self, at, 42.0, Color.WHITE)
	Shapes.disc(self, at + Vector2(17, -10), 17.0, Color(0.55, 0.55, 0.55))
	for side: float in [-17.0, 17.0]:
		if asleep:
			draw_line(at + Vector2(side - 8, -9), at + Vector2(side + 8, -9), Color.BLACK, 4.0)
		else:
			Shapes.disc(self, at + Vector2(side, -10), 6.5, Color.BLACK)
	Shapes.disc(self, at + Vector2(0, 8), 9.0, Color.BLACK)
	if barks:
		Shapes.disc(self, at + Vector2(0, 26), 11.0, Color.BLACK)
	else:
		draw_line(at + Vector2(0, 14), at + Vector2(-9, 24), Color.BLACK, 4.0)
		draw_line(at + Vector2(0, 14), at + Vector2(9, 24), Color.BLACK, 4.0)


func _text(at: Vector2, text: String, points: int) -> void:
	var wide := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	var spot := at + Vector2(-wide / 2.0, points * 0.36)
	draw_string_outline(_font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, 14, Color.BLACK)
	draw_string(_font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, Color.WHITE)
