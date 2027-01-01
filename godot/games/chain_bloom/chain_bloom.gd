extends Node2D
## One Tap Bloom: seeds drift about, and there is one tap a round. It opens a
## bloom, and every seed the bloom touches opens too. Wait for a good crowd.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")

const FIELD := Vector2(660, 960)
const ROOM := Vector2(660, 1010)  # with the row of taps under it
const SEED := 10.0
const BIG := 17.0
const MORE := 1.5  # how much wider the bloom of a big seed is
const GROW := 0.5
const HOLD := 1.35
const FADE := 0.45
const LIFE := GROW + HOLD + FADE
const SPARES := 2  # rounds that may be missed
const REST := 1.5
const KEYS := 480.0  # speed of the ring by keys

enum { WAIT, OPEN, REVIEW }

var rng := RandomNumberGenerator.new()
var score := 0
var round_number := 0
var spares := SPARES
var over := false
var phase := WAIT
var target := 1
var count := 0  # blooms this round
var wide := 90.0  # of a bloom
var seeds := PackedVector2Array()
var ways := PackedVector2Array()
var big := PackedByteArray()
var blooms: Array[Dictionary] = []  # {at, wide, age, kind, mine}

var hud := Hud.new()

var _rest := 0.0
var _clock := 0.0
var _aim := Vector2.INF  # where the tap would go, INF when not shown
var _finger := -1
var _hit := false
var _flowers: Array[Texture2D] = []


func _ready() -> void:
	Shapes.prepare(self)
	for petals in [5, 6, 8]:
		_flowers.append(_flower(petals))
	hud.setup(self, "chain_bloom", "ONE TAP BLOOM", "One tap. Every seed it touches blooms")
	restart()
	Scenes.set_up(self)


func restart() -> void:
	score = 0
	round_number = 0
	spares = SPARES
	over = false
	_aim = Vector2.INF
	_finger = -1
	_deal(1)


# --- Rounds. How many seeds, how wide and how many must bloom was chosen by
# trying thousands of taps; see test.gd ------------------------------------------

static func many(number: int) -> int:
	return mini(12 + number * 2, 52)


static func reach(number: int) -> float:
	return maxf(104.0 - number * 1.6, 72.0)


## The share of all seeds that must bloom: from a fifth to three fifths.
static func share(number: int) -> float:
	return minf(0.14 + 0.035 * number, 0.62)


func _deal(number: int) -> void:
	var again := number == round_number
	round_number = number
	wide = reach(number)
	target = maxi(2, roundi(many(number) * share(number)))
	seeds.clear()
	ways.clear()
	big.clear()
	blooms.clear()
	count = 0
	_hit = false
	phase = WAIT
	var quick := minf(52.0 + number * 3.0, 105.0)
	for i in many(number):
		seeds.append(Vector2(rng.randf_range(20, FIELD.x - 20), rng.randf_range(20, FIELD.y - 20)))
		ways.append(Vector2.from_angle(rng.randf() * TAU) * quick * rng.randf_range(0.7, 1.3))
		big.append(int(number >= 4 and i % 9 == 0))
	_say()
	if again:
		hud.show_hint("The same round once more", 3.0)
	else:
		hud.show_hint({1: "One tap. Every seed it touches blooms", 2: "Wait until many are close together", 3: "Every bloom above the target counts three times", 4: "Big seeds bloom wide"}.get(number, "Round %d" % number), 6.0 if number < 5 else 2.0)


func _say() -> void:
	hud.message.text = "%d of %d" % [count, target]
	hud.title.text = "Round %d   Score %d" % [round_number, score]


## The one tap of the round.
func tap(at: Vector2) -> void:
	if over or phase != WAIT:
		return
	phase = OPEN
	_aim = Vector2.INF
	blooms.append({"at": at.clamp(Vector2.ZERO, FIELD), "wide": wide, "age": 0.0, "kind": 2, "mine": true})
	hud.play("whoosh", 1.1)
	hud.buzz(15)
	hud.show_hint("", 0.0)


## How wide a bloom is at some age, as a share of its full width.
static func size_at(age: float) -> float:
	if age < GROW:
		var part := age / GROW
		return part * (2.0 - part)
	return 1.0 if age < GROW + HOLD else maxf(0.0, 1.0 - (age - GROW - HOLD) / FADE)


func advance(delta: float) -> void:
	_clock += delta
	if over:
		return
	drift(seeds, ways, delta)
	for i in range(blooms.size() - 1, -1, -1):
		blooms[i].age += delta
		if blooms[i].age >= LIFE:
			blooms.remove_at(i)
	if phase == OPEN:
		_touch()
		if blooms.is_empty():
			_end()
	elif phase == REVIEW:
		_rest -= delta
		if _rest <= 0.0:
			_deal(round_number + int(_hit))


static func drift(all: PackedVector2Array, how: PackedVector2Array, delta: float) -> void:
	for i in all.size():
		var at := all[i] + how[i] * delta
		if at.x < SEED and how[i].x < 0.0 or at.x > FIELD.x - SEED and how[i].x > 0.0:
			how[i].x = -how[i].x
		if at.y < SEED and how[i].y < 0.0 or at.y > FIELD.y - SEED and how[i].y > 0.0:
			how[i].y = -how[i].y
		all[i] = at


func _touch() -> void:
	var i := 0
	while i < seeds.size():
		var at := seeds[i]
		var open := false
		for bloom in blooms:
			var far: float = bloom.wide * size_at(bloom.age) + (BIG if big[i] else SEED) * 0.6
			if at.distance_squared_to(bloom.at) < far * far:
				open = true
				break
		if not open:
			i += 1
			continue
		count += 1
		blooms.append({"at": at, "wide": wide * (MORE if big[i] else 1.0), "age": 0.0, "kind": count % 3, "mine": false})
		seeds.remove_at(i)
		ways.remove_at(i)
		big.remove_at(i)
		hud.play("good" if count == target else "tap", 0.7 + minf(count, 24) * 0.08)
		if count == target:
			_hit = true
			hud.buzz(25)
			hud.burst(to_screen(at), Ui.ACCENT, 16)
			hud.show_hint("Target reached", 2.0)
		hud.score("%d of %d" % [count, target])


func _end() -> void:
	phase = REVIEW
	_rest = REST
	var extra := maxi(0, count - target)
	var paid := count + extra * 2
	if seeds.is_empty():
		paid += 10
	if _hit:
		score += paid
		hud.play("great", 0.9 + (round_number % 6) * 0.1)
		hud.show_hint(("Every single one! +%d" if seeds.is_empty() else "+%d") % paid, 2.0)
	else:
		if spares <= 0:
			over = true
			hud.title.text = "ONE TAP BLOOM"
			hud.finish(score)
			return
		spares -= 1
		hud.play("hit", 0.8)
		hud.show_hint("%d short. %s" % [target - count, "%d more misses allowed" % spares if spares > 1 else "One more miss allowed" if spares == 1 else "The next miss ends it"], 2.5)
	_say()


# --- Trying a tap without playing it, for the tests ----------------------------

## How many would bloom if somebody tapped at `at` after `later` seconds.
static func outcome(from: PackedVector2Array, how: PackedVector2Array, large: PackedByteArray, bloom: float, at: Vector2, later: float) -> int:
	var all := from.duplicate()
	var by := how.duplicate()
	const DT := 1.0 / 20
	for i in int(later / DT):
		drift(all, by, DT)
	var open := PackedByteArray()
	open.resize(all.size())
	var spots := PackedVector2Array([at])
	var sizes := PackedFloat32Array([bloom])
	var ages := PackedFloat32Array([0.0])
	var found := 0
	var first := 0
	while first < spots.size():
		drift(all, by, DT)
		for k in range(first, ages.size()):
			ages[k] += DT
		while first < spots.size() and ages[first] >= LIFE:
			first += 1
		for i in all.size():
			if open[i]:
				continue
			for k in range(first, spots.size()):
				var far := sizes[k] * size_at(ages[k]) + (BIG if large[i] else SEED) * 0.6
				if all[i].distance_squared_to(spots[k]) < far * far:
					open[i] = 1
					found += 1
					spots.append(all[i])
					sizes.append(bloom * (MORE if large[i] else 1.0))
					ages.append(0.0)
					break
	return found


# --- Input ----------------------------------------------------------------------

func _process(delta: float) -> void:
	delta = minf(delta, 0.033)
	var keys := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if keys != Vector2.ZERO and phase == WAIT and _finger == -1:
		if _aim == Vector2.INF:
			_aim = FIELD / 2.0
		_aim = (_aim + keys * KEYS * delta).clamp(Vector2.ZERO, FIELD)
	advance(delta)
	refresh()


## A ring shows how far the bloom will reach while the finger is down; letting
## go is the tap.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _finger == -1 and phase == WAIT:
			_finger = event.index
			_aim = _field_at(event.position)
		elif not event.pressed and event.index == _finger:
			_finger = -1
			if _aim != Vector2.INF:
				tap(_aim)
	elif event is InputEventScreenDrag and event.index == _finger:
		_aim = _field_at(event.position)
	elif event is InputEventMouseMotion and _finger == -1 and phase == WAIT and event.device != InputEvent.DEVICE_ID_EMULATION:
		_aim = _field_at(event.position)
	elif event.is_action_pressed("ui_accept") and phase == WAIT:
		if _aim == Vector2.INF:
			_aim = FIELD / 2.0  # the first press only shows the ring
		else:
			tap(_aim)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_finger = -1
		_aim = Vector2.INF


func _field_at(at: Vector2) -> Vector2:
	var field := hud.fit(ROOM)
	return ((at - field.position) / field.size.x * FIELD.x).clamp(Vector2.ZERO, FIELD)


func to_screen(at: Vector2) -> Vector2:
	var field := hud.fit(ROOM)
	return field.position + at * field.size.x / FIELD.x


# --- Drawing --------------------------------------------------------------------

func refresh() -> void:
	if not over:
		queue_redraw()


## A flower as one small picture, so a bloom costs one draw.
static func _flower(petals: int) -> Texture2D:
	var side := 128
	var image := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	for y in side:
		for x in side:
			var off := Vector2(x + 0.5 - side / 2.0, y + 0.5 - side / 2.0) / (side / 2.0 - 2.0)
			var far := off.length()
			var wave := absf(cos(off.angle() * petals / 2.0))
			var edge := 0.62 + 0.38 * sqrt(wave)
			var alpha := clampf((edge - far) * 60.0, 0.0, 1.0)
			# Light rims, darker petals, a clear heart.
			var tone := 1.0 if edge - far < 0.07 else lerpf(0.34, 0.6, wave * far)
			if far < 0.2:
				tone = 1.0
			elif far < 0.27:
				tone = 0.1
			image.set_pixel(x, y, Color(tone, tone, tone, alpha))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _draw() -> void:
	var field := hud.fit(ROOM)
	var by := field.size.x / FIELD.x
	draw_set_transform(field.position, 0.0, Vector2(by, by))
	draw_rect(Rect2(Vector2.ZERO, FIELD), Ui.DIM, false, 4.0)
	for bloom in blooms:
		var half: float = bloom.wide * size_at(bloom.age) * 1.04
		var fade := clampf((LIFE - bloom.age) / FADE, 0.3, 1.0)
		var ink: Color = Ui.ACCENT if bloom.mine else Color.WHITE
		draw_texture_rect(_flowers[bloom.kind], Rect2(bloom.at - Vector2(half, half), Vector2(half, half) * 2.0), false, Color(ink, fade))
	for i in seeds.size():
		if big[i]:
			Shapes.ring(self, seeds[i], BIG, 0.3, Color.WHITE)
			Shapes.disc(self, seeds[i], 6.0, Color.WHITE)
		else:
			Shapes.disc(self, seeds[i], SEED, Color.WHITE)
	if phase == WAIT and _aim != Vector2.INF:
		draw_arc(_aim, wide, 0.0, TAU, 48, Ui.ACCENT, 5.0)
		Shapes.disc(self, _aim, 6.0, Ui.ACCENT)
	# Misses still allowed.
	for i in SPARES + 1:
		var at := Vector2(330.0 + (i - 1) * 50.0, ROOM.y - 20.0)
		var full := i <= spares
		Shapes.disc(self, at, 14.0, Color.WHITE if full else Ui.DIM)
		if not full:
			Shapes.disc(self, at, 9.0, Color.BLACK)
