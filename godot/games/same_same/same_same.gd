extends Node2D
## Same, Same: cards turn over one by one, left and right in turn, so the two on
## the table are always the last two. Press when they are the same in the way
## that counts now: shape, number or fill. A wrong press gives all others a point.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Seats := preload("res://shared/seats.gd")
const Shapes := preload("res://shared/shapes.gd")
const Signs := preload("res://shared/signs.gd")
const Thumb := preload("res://shared/thumb.gd")
const Table := preload("res://shared/round_table.gd")

enum { LOBBY, READY, TURN, SHOWN }

const GOAL := 7
const DEALS := 22  # then the match is over in any case
const RULES := ["Same shape", "Same number", "Same fill"]
const READY_TIME := 1.7
const REST := 1.7
const BLIND := 0.15  # nobody can have seen a card sooner, so such a press is a leftover
const PATIENCE := 2.8  # seconds a pair waits for somebody
const HEAD := 0.15  # seconds of head start for each arrow
const ARROWS := 3
const CARD := Vector2(262, 340)
const PICTURE := 96

var rng := RandomNumberGenerator.new()
var phase := LOBBY
var deal := 0
var rule := 0  # which of the three numbers of a card counts
var cards: Array[Vector3i] = []  # this deal: shape, how many (0 is one), fill
var shown := 0  # how many of them have been turned over
var since := 0.0  # seconds since the last card, or in this phase
var at := PackedFloat32Array([-1, -1, -1, -1])  # when each seat pressed for the pair
var winners: Array[int] = []
var wrong: Array[int] = []
var missed: Array[int] = [0, 0, 0, 0]  # pairs since this seat was first
var facts := {"right": 0, "wrong": 0, "missed": 0}

var hud := Hud.new()
var seats := Seats.new()
var thumbs: Array = [Thumb.new(), Thumb.new(), Thumb.new(), Thumb.new()]

var ahead := Table.new()

var _hits: Array[int] = []  # presses since the last frame
var _plan := PackedFloat32Array([INF, INF, INF, INF])
var _stay := 2.0
var _new_rule := true

static var _made := {}


func _ready() -> void:
	hud.setup(self, "same_same", "SAME, SAME", "")
	Shapes.prepare(self)
	seats.setup(hud)
	seats.started.connect(_begin)
	seats.pressed.connect(func(seat: int) -> void: _hits.append(seat))
	restart()
	Scenes.set_up(self)


func restart() -> void:
	phase = LOBBY
	_hits.clear()
	seats.lobby()


func _begin() -> void:
	deal = 0
	rule = 0
	missed.fill(0)
	facts = {"right": 0, "wrong": 0, "missed": 0}
	for seat in Seats.COUNT:
		thumbs[seat].computer(seats.skill())
		thumbs[seat].late *= 0.74  # this is all looking, no steering
		thumbs[seat].slip *= 0.7
	ahead.begin(seats)
	for seat in Seats.COUNT:
		if ahead.steps[seat] > 0:
			seats.score(seat, ahead.steps[seat])
	hud.message.text = "First to %d" % GOAL
	hud.show_hint("Press when both cards have the same shape", 12.0)
	_deal()


func _deal() -> void:
	deal += 1
	var before := rule
	if deal > 6:
		rule = (rule + rng.randi_range(1, 2)) % 3
	else:
		rule = (deal - 1) / 2
	_new_rule = rule != before or deal == 1
	if _new_rule and deal > 1:
		hud.show_hint("Now: %s" % RULES[rule].to_lower(), 5.0)
		hud.play("open", 0.8 + rule * 0.2)
	elif deal == 2:
		hud.show_hint("Arrows give you a little more time", 5.0)
	cards.clear()
	var before_pair := 1 if deal == 1 else rng.randi_range(1, 5)
	cards.append(Vector3i(rng.randi_range(0, 3), rng.randi_range(0, 2), rng.randi_range(0, 2)))
	for i in before_pair:
		cards.append(_next_card(false))
	cards.append(_next_card(true))
	phase = READY
	since = 0.0
	shown = 0
	_clear()


## A card that fits or does not fit the last one. Later ones that do not fit are
## often alike in the ways that do not count.
func _next_card(fits: bool) -> Vector3i:
	var last := cards[-1]
	var card := Vector3i.ZERO
	var lure := 0.0 if deal == 1 else minf(0.35 + deal * 0.03, 0.6)
	for part in 3:
		var kinds := 4 if part == 0 else 3
		var alike := fits if part == rule else rng.randf() < lure
		card[part] = last[part] if alike else (last[part] + rng.randi_range(1, kinds - 1)) % kinds
	return card


func _clear() -> void:
	_hits.clear()
	winners.clear()
	wrong.clear()
	at.fill(-1.0)
	_plan.fill(INF)
	for seat in Seats.COUNT:
		seats.light(seat, false)
		seats.out[seat] = false
		seats.badge(seat, "")


func is_pair() -> bool:
	return shown >= 2 and cards[shown - 1][rule] == cards[shown - 2][rule]


## Whoever has not been first for a while may press a little later than the
## others: an arrow for every pair missed, worth 0.15 seconds each, and
## everybody can see who has how many.
func arrows(seat: int) -> int:
	return mini(missed[seat], ARROWS)


func advance(delta: float) -> void:
	if phase == LOBBY:
		return
	for seat in Seats.COUNT:
		if not seats.human[seat]:
			seats.act(seat, wish(seat, delta))
	# What came since the last picture is judged by that picture.
	if phase == TURN and not _hits.is_empty():
		_judge()
	_hits.clear()
	if phase == TURN:
		_settle()
	since += delta
	match phase:
		READY:
			if since >= READY_TIME * (1.0 if _new_rule else 0.55):
				phase = TURN
				_turn_over()
		TURN:
			if since >= (PATIENCE if is_pair() else _stay) and at.count(-1.0) == 4:
				if is_pair():
					_nobody()
				else:
					_turn_over()
		SHOWN:
			if since >= REST:
				if seats.points.max() >= GOAL or deal >= DEALS:
					phase = LOBBY
					_clear()
					ahead.after(seats)
					seats.finish()
				else:
					_deal()


func _turn_over() -> void:
	shown += 1
	since = 0.0
	_stay = (2.1 if deal <= 2 else maxf(1.35, 1.9 - deal * 0.04)) if shown > 1 else 1.0
	hud.play("tick", 0.9 if shown % 2 == 0 else 1.0)
	for seat in Seats.COUNT:
		_plan[seat] = _think(seat)


func _judge() -> void:
	if shown < 2 or since < BLIND:
		return
	if is_pair():
		for seat in _hits:
			if at[seat] < 0.0:
				at[seat] = since
				hud.play("tap")
		return
	for seat in _hits:
		if seat not in wrong:
			wrong.append(seat)
	facts.wrong += 1
	for seat in Seats.COUNT:
		if seat in wrong:
			seats.out[seat] = true
			seats.badge(seat, "Oops")
		else:
			seats.score(seat, 1)
	seats.queue_redraw()
	hud.play("bad")
	hud.shake(5)
	hud.buzz(40)
	_show()


## A pair is decided as soon as no head start can change who was first.
func _settle() -> void:
	var best := INF
	for seat in Seats.COUNT:
		if at[seat] >= 0.0:
			best = minf(best, at[seat] - arrows(seat) * HEAD)
	if best == INF:
		return
	for seat in Seats.COUNT:
		if at[seat] < 0.0 and since - arrows(seat) * HEAD < best - 0.001:
			return
	for seat in Seats.COUNT:
		if at[seat] >= 0.0 and at[seat] - arrows(seat) * HEAD <= best + 0.001:
			winners.append(seat)
	for seat in Seats.COUNT:
		missed[seat] = 0 if seat in winners else missed[seat] + 1
	for seat in winners:
		seats.score(seat, 1)
		seats.light(seat)
		hud.burst(seats.corner(seat), Ui.ACCENT, 14)
	facts.right += 1
	hud.play("great", 1.0 + 0.05 * seats.points.max())
	hud.buzz(25)
	_show()


func _nobody() -> void:
	facts.missed += 1
	hud.play("tick", 0.5)
	_show()


func _show() -> void:
	phase = SHOWN
	since = 0.0
	_plan.fill(INF)


# --- The computer -----------------------------------------------------------

func wish(seat: int, _delta: float) -> bool:
	return phase == TURN and since >= _plan[seat] and since < _plan[seat] + 0.12


## When this seat will press for the card just turned, or never.
func _think(seat: int) -> float:
	if shown < 2:
		return INF
	var thumb: Thumb = thumbs[seat]
	var time := maxf(0.3, (0.32 + thumb.late * 2.2) * exp(clampf(rng.randfn() * 0.24, -0.5, 0.7)))
	if _new_rule:
		time += rng.randf() * 0.12
	if is_pair():
		return time + (rng.randf_range(0.5, 1.3) if rng.randf() < thumb.slip * 1.5 else 0.0)
	var alike := 0
	for part in 3:
		alike += int(cards[shown - 1][part] == cards[shown - 2][part])
	# Fooled mostly by cards that are the same in some other way.
	return time if rng.randf() < thumb.slip * [0.08, 0.7, 1.3][alike] else INF


# --- Drawing ----------------------------------------------------------------

func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	queue_redraw()


func _draw() -> void:
	if phase == LOBBY:
		return
	var field := seats.field()
	var middle := field.get_center()
	var twice := Table.both(seats)
	var half := CARD.x / 2.0 + 14.0
	for side in 2:
		var spot := middle + Vector2(-half if side == 0 else half, 0)
		# The newest card lies on side (shown - 1) % 2, the one before on the other.
		var index := shown - 1 if (shown - 1) % 2 == side else shown - 2
		if index < 0 or phase == READY:
			_draw_empty(spot)
			continue
		var turning := clampf(since / 0.12, 0.15, 1.0) if index == shown - 1 and phase == TURN else 1.0
		_draw_card(spot, cards[index], turning)
	if phase == SHOWN and is_pair():
		# A link between the two shows what was the same.
		Shapes.bar(self, Rect2(middle - Vector2(46, 17), Vector2(92, 34)), 17.0, Color.BLACK)
		Shapes.bar(self, Rect2(middle - Vector2(40, 11), Vector2(80, 22)), 11.0, Ui.ACCENT)
	var said: String = RULES[rule]
	var tone := Ui.ACCENT
	if phase == SHOWN:
		tone = Color.WHITE
		if not wrong.is_empty():
			said = "Not the same!"
		elif winners.is_empty():
			said = "Missed it!"
		elif winners.size() > 1:
			said = "Together!"
	var jump := 1.0 + (0.25 * maxf(0.0, 1.0 - since * 3.0) if phase == READY and _new_rule else 0.0)
	var low := Vector2(0, CARD.y / 2.0 + 78.0)
	_draw_rule(middle + low, 1.0, jump, said, tone)
	if twice:
		_draw_rule(middle - low, -1.0, jump, said, tone)
	for seat in Seats.COUNT:
		for i in arrows(seat):
			_draw_arrow(seat, i)


func _draw_rule(at_: Vector2, way: float, jump: float, said: String, tone: Color) -> void:
	draw_set_transform(at_, 0.0 if way > 0.0 else PI, Vector2(jump, jump))
	var font := ThemeDB.fallback_font
	var wide := font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x
	var sign_wide := 150.0
	var left := -(wide + sign_wide) / 2.0
	draw_string(font, Vector2(left + sign_wide, 17), said, HORIZONTAL_ALIGNMENT_LEFT, -1, 48, tone)
	# The rule as a picture, for those who do not read yet.
	for i in 3:
		var here := Vector2(left + 24.0 + i * 44.0, 0)
		match rule:
			0:
				_draw_sign(here, 18.0, [0, 3, 1][i], 0, Color.WHITE)
			1:
				for dot in i + 1:
					Shapes.disc(self, here + Vector2(0, (dot - i / 2.0) * 16.0), 7.0, Color.WHITE)
			2:
				_draw_sign(here, 18.0, 0, i, Color.WHITE)
	draw_set_transform(Vector2.ZERO)


## Beside the corner of whoever is behind, pointing at the middle.
func _draw_arrow(seat: int, i: int) -> void:
	var pad := Rect2(seats.corner(seat) - Seats.PAD / 2.0, Seats.PAD)
	var way := 1.0 if seat < 2 else -1.0
	var x := (pad.end.x if way > 0.0 else pad.position.x) + way * (16.0 + i * 24.0)
	var y := pad.get_center().y
	draw_primitive(PackedVector2Array([Vector2(x + way * 20.0, y), Vector2(x, y - 18.0), Vector2(x, y + 18.0)]),
		PackedColorArray([Color.WHITE]), PackedVector2Array())


func _draw_empty(spot: Vector2) -> void:
	Shapes.bar(self, Rect2(spot - CARD / 2.0, CARD), 30.0, Ui.DIM)
	Shapes.bar(self, Rect2(spot - CARD / 2.0, CARD).grow(-4.0), 26.0, Color.BLACK)


func _draw_card(spot: Vector2, card: Vector3i, turning: float) -> void:
	var size := Vector2(CARD.x * turning, CARD.y)
	var edge := Ui.ACCENT if phase == SHOWN and is_pair() else Color.WHITE
	Shapes.bar(self, Rect2(spot - size / 2.0, size), 30.0, edge)
	Shapes.bar(self, Rect2(spot - size / 2.0, size).grow(-8.0), 24.0, Color.BLACK)
	var count := card.y + 1
	for i in count:
		var up := (i - (count - 1) / 2.0) * 102.0
		_draw_sign(spot + Vector2(0, up), 45.0, card.x, card.z, Color.WHITE, turning)


func _draw_sign(here: Vector2, radius: float, shape: int, fill: int, tone: Color, turning := 1.0) -> void:
	var key := shape * 3 + fill
	if not _made.has(key):
		_made[key] = _make(shape, fill)
	var half := Vector2(radius * turning, radius)
	draw_texture_rect(_made[key], Rect2(here - half, half * 2.0), false, tone)


## Disc, triangle, cross and square; full, empty or with stripes.
static func _make(shape: int, fill: int) -> Texture2D:
	var image := Image.create_empty(PICTURE, PICTURE, false, Image.FORMAT_RGBA8)
	var unit := PICTURE / 2.0
	for y in PICTURE:
		for x in PICTURE:
			var spot := Vector2(x + 0.5, y + 0.5) / unit - Vector2.ONE
			var edge := maxf(absf(spot.x), absf(spot.y)) - 0.82 if shape == 3 else Signs._edge(shape, spot)
			var ink := clampf(0.5 - edge * unit, 0.0, 1.0)
			if fill > 0:
				var line := clampf(0.5 + (edge + 0.15) * unit, 0.0, 1.0)
				if fill == 2:
					# Three dark gaps, the same seen from either side.
					var wave := absf(fposmod(spot.y / 0.4 + 0.5, 1.0) - 0.5) * 0.4
					line = maxf(line, clampf(0.5 + (0.105 - wave) * unit, 0.0, 1.0))
				ink = minf(ink, line)
			image.set_pixel(x, y, Color(1, 1, 1, ink))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
