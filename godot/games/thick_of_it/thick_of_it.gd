extends Node2D
## The Thick of It: a firefly lights up a big shy bud, which scatters seeds in
## slow patterns. The nearer the firefly, the more light the bud gets. Only the
## white heart of the firefly can be hit, and seeds that only brush it give light.

signal exit_requested

const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Stage := preload("res://shared/stage/lamp_stage.gd")
const Garden := preload("res://games/thick_of_it/garden.gd")
const Shapes := preload("res://shared/shapes.gd")

enum { RINGS, SPIRAL, FAN, CURTAIN, PETALS, BENDS, BREATH, LATTICE }

const FIELD := Vector2(660, 960)
const UNIT := 60.0  # of the field to a tile of the stage
const MOST := 150  # seeds at once
const SEED := 11.0  # drawn
const TOUCH := 13.0  # a seed's middle this near the heart is a hit
const TOP := 296.0  # the firefly stays below
const EDGE := 26.0
const BUD := Vector2(330, 176)
const SWAY := 95.0
const MOUTH := 58.0  # where seeds come out
const SPEED := 340.0  # by keys
const FASTEST := 1100.0  # by finger, so nobody jumps through a wall of seeds
const ZONES := [185.0, 285.0, 395.0, 525.0]  # within these the light counts x5, x4, x3 and x2
const LIGHT := 6.5  # light a second at x1
const HEARTS := 2
const CALM := 1.7  # seconds nothing can hit after a hit
const BREAK := 1.7  # between two waves
const LEAVES := 8  # of the bud
const ALONE := 3  # waves with a single pattern
const BRUSH := 36.0  # a seed passing this near pays once
const GIFT := 3  # every so many blooms light rains down
const GIFT_TIME := 5.2
const ORDER := [RINGS, FAN, SPIRAL, PETALS, CURTAIN, BENDS, BREATH, LATTICE]

var rng := RandomNumberGenerator.new()
var score := 0
var wave := 0
var over := false
var hearts := HEARTS
var shield := true
var pos := Vector2.ZERO
var safe := 0.0
var rest := 0.0  # until the next wave starts
var light := 0.0  # the bud has had
var need := 1.0
var bud := BUD
var voices: Array[Dictionary] = []  # patterns playing now
var count := 0  # seeds in the air
var seeds := PackedVector2Array()
var ways := PackedVector2Array()  # speed of each seed
var turns := PackedFloat32Array()  # how much it bends, radians a second
var ages := PackedFloat32Array()  # -1 for seeds that do not breathe

var eased := 0.0  # waves taken back after a heart is lost
var drops := PackedVector2Array()  # of light, after some blooms
var hud := Hud.new()
var _deck: Array = []
var _brushed := PackedByteArray()  # seeds that have paid
var _brushes := 0  # one after another
var _since := 9.0  # the last one
var _sparks: Array = []  # [place, age]
var _caught := 0

var _clock := 0.0
var _points := 0.0
var _zone := 1
var _leaf := 0
var _hit := 1.0
var _faded: Array[Vector2] = []  # seeds that just turned to light
var _fade := 1.0
var _finger := -1
var _last := Vector2.ZERO
var _drag := Vector2.ZERO
var _many := MultiMesh.new()
var _numbers := PackedFloat32Array()
var _picture: Texture2D
var _stage := Stage.new()
var _flower := Garden.Bud.new()
var _fly_3d := Garden.Firefly.new()
var _ground := Node2D.new()  # the rings, drawn again only when one lights up


func _ready() -> void:
	Shapes.prepare(self)
	seeds.resize(MOST)
	ways.resize(MOST)
	turns.resize(MOST)
	ages.resize(MOST)
	_brushed.resize(MOST)
	_prepare_seeds()
	_stage.flat = true
	_stage.lit = 0.0
	_stage.trim = 0.0
	add_child(_stage)
	_stage.build(Vector2i(FIELD / UNIT), {}, 0)
	_stage.spread(24.0)
	_stage.gloom(0.14)
	_stage.floor_paint.set_shader_parameter("joints", 0.0)
	_stage.floor_paint.set_shader_parameter("tint", Color(0.13, 0.13, 0.13))
	_stage.lamp.rotation.x = -PI / 2.0
	_stage.lamp.light_color = Ui.ACCENT.lerp(Color.WHITE, 0.55)
	_stage.lamp.light_energy = 2.2
	_stage.lamp.spot_angle = 62.0
	_stage.lamp.spot_angle_attenuation = 0.9
	_stage.lamp.spot_range = 12.0
	_stage.lamp.shadow_bias = 0.2
	Garden.grass(_stage, Vector2(FIELD / UNIT) + Vector2(3, 6), 420)
	_stage.add_child(_flower)
	_flower.setup(_stage, Ui.ACCENT, LEAVES)
	_stage.add_child(_fly_3d)
	_fly_3d.setup(_stage, Ui.ACCENT)
	_ground.show_behind_parent = true
	_ground.draw.connect(_draw_ground)
	add_child(_ground)
	hud.setup(self, "thick_of_it", "THICK OF IT", "Drag the firefly near the bud")
	restart()


func restart() -> void:
	score = 0
	_points = 0.0
	wave = 0
	eased = 0.0
	drops.clear()
	_deck.clear()
	_sparks.clear()
	_brushes = 0
	over = false
	rest = 0.0
	hearts = HEARTS
	pos = Vector2(330, 800)
	safe = 0.0
	count = 0
	bud = BUD
	_clock = 0.0
	_hit = 1.0
	_fade = 1.0
	_faded.clear()
	_zone = 1
	_ground.queue_redraw()
	_finger = -1
	_drag = Vector2.ZERO
	hud.score(0)
	hud.show_hint("Drag the firefly near the bud", 6.0)
	_next_wave()


## How dense the patterns are, from 0 towards 1.
func thick() -> float:
	return 1.0 - exp(-maxf(0.0, wave - 1 - eased) / 2.8)


func _quick() -> float:
	return (96.0 + 114.0 * thick()) * (1.0 + 0.035 * clampf(wave - 6 - eased, 0.0, 16.0))


func _next_wave() -> void:
	wave += 1
	light = 0.0
	need = minf(130.0 + 45.0 * wave, 760.0)
	shield = true
	_leaf = 0
	start_patterns([ORDER[wave - 1] if wave < 3 else _deal()])
	if wave > ALONE:
		# Two together, each with fewer seeds. Which two changes all the time.
		var one: int = voices[0].kind
		var other: int = _deal()
		start_patterns([one, other])
	if wave > 1:
		hud.show_hint({2: "Only its white heart can be hit", 3: "A new shield every wave", 4: "Closer is quicker, and pays more"}.get(wave, "Wave %d" % wave), 2.5)


## Patterns come from a shuffled deck, so no two runs are alike and none comes
## twice running.
func _deal() -> int:
	if _deck.is_empty():
		var last: int = voices[-1].kind if not voices.is_empty() else -1
		_deck = ORDER.duplicate()
		for i in range(_deck.size() - 1, 0, -1):
			var k := rng.randi_range(0, i)
			var kept: int = _deck[i]
			_deck[i] = _deck[k]
			_deck[k] = kept
		if _deck[-1] == last:
			_deck.push_front(_deck.pop_back())
	return _deck.pop_back()


func start_patterns(kinds: Array) -> void:
	voices.clear()
	for i in kinds.size():
		voices.append({"kind": kinds[i], "wait": 0.5 + i * 0.9, "turn": rng.randf() * TAU, "beat": 0, "spot": 330.0, "thin": lerpf(0.55, 0.8, clampf((wave - ALONE) / 10.0, 0.0, 1.0)) if kinds.size() > 1 else 1.0})


# --- Patterns -----------------------------------------------------------------

func _sow(from: Vector2, way: Vector2, bend := 0.0, breath := -1.0) -> void:
	if count >= MOST:
		return
	seeds[count] = from
	ways[count] = way
	turns[count] = bend
	ages[count] = breath
	_brushed[count] = 0
	count += 1


func _ring(many: int, from: float, speed: float, bend := 0.0, breath := -1.0) -> void:
	for i in many:
		var way := Vector2.from_angle(from + TAU * i / many)
		_sow(bud + way * MOUTH, way * speed, bend, breath)


## One beat of a pattern. Every pattern leaves lanes at least three times as
## wide as the heart, and test.gd plays them all to prove it.
func _beat(voice: Dictionary) -> void:
	var d := thick()
	var speed := _quick()
	var thin: float = voice.thin
	voice.beat += 1
	var beat: int = voice.beat
	match voice.kind:
		RINGS:
			var many := int((10 + 14 * d) * thin)
			_ring(many, voice.turn + (PI / many if beat % 2 else 0.0), speed)
			voice.wait = lerpf(1.6, 0.8, d)
		SPIRAL:
			var arms := 2 if thin < 1.0 or d < 0.3 else 3 if d < 0.7 else 4
			_ring(arms, voice.turn, speed)
			voice.turn += 0.27
			voice.wait = lerpf(0.24, 0.17, d) / thin
		FAN:
			var many := int((4 + 4 * d) * (0.8 if thin < 1.0 else 1.0)) + beat % 2
			var at := (pos - bud).angle()
			for i in many:
				var way := Vector2.from_angle(at + (i - (many - 1) / 2.0) * 0.23)
				_sow(bud + way * MOUTH, way * speed * 1.12)
			voice.wait = lerpf(1.25, 0.62, d) / thin
		CURTAIN:
			# A row falls from the top. Its gap is never far from the last one.
			var step := 60.0
			voice.spot = clampf(voice.spot + rng.randf_range(-1.0, 1.0) * lerpf(110.0, 190.0, d), 110.0, FIELD.x - 110.0)
			var half := lerpf(98.0, 72.0, d)
			for i in 12:
				var x := i * step + (30.0 if beat % 2 else 0.0)
				if absf(x - voice.spot) > half and x <= FIELD.x:
					_sow(Vector2(x, -10), Vector2(0, speed * 1.15))
			voice.wait = lerpf(1.9, 1.05, d) / thin
		PETALS:
			var many := int((22 + 16 * d) * thin)
			for i in many:
				var turned := TAU * i / many
				var way := Vector2.from_angle(voice.turn + turned)
				_sow(bud + way * MOUTH, way * speed * (0.62 + 0.62 * absf(cos(turned * 2.5))))
			voice.turn += 0.4
			voice.wait = lerpf(2.4, 1.4, d)
		BENDS:
			_ring(int((10 + 12 * d) * thin), voice.turn, speed * 1.1, 0.42 if beat % 2 else -0.42)
			voice.turn += 0.17
			voice.wait = lerpf(1.5, 0.8, d)
		BREATH:
			_ring(int((11 + 11 * d) * thin), voice.turn + beat * 0.31, speed * 1.1, 0.0, 0.0)
			voice.wait = lerpf(1.5, 0.95, d)
		LATTICE:
			_ring(2, voice.turn, speed)
			_ring(2, -voice.turn, speed)
			voice.turn += 0.29
			voice.wait = lerpf(0.4, 0.2, d) / thin


# --- Rules ----------------------------------------------------------------------

## 1 far away to 5 right under the bud.
func zone() -> int:
	var far := pos.distance_to(bud)
	for i in ZONES.size():
		if far < ZONES[i]:
			return 5 - i
	return 1


## `move` is how far the firefly wants to go now, in field units.
func advance(delta: float, move: Vector2) -> void:
	_hit += delta
	_fade += delta
	if over:
		return
	_clock += delta
	_since += delta
	for i in range(_sparks.size() - 1, -1, -1):
		_sparks[i][1] += delta
		if _sparks[i][1] > 0.35:
			_sparks.remove_at(i)
	safe = maxf(0.0, safe - delta)
	pos = (pos + move.limit_length(FASTEST * delta)).clamp(Vector2(EDGE, TOP), FIELD - Vector2(EDGE, EDGE))
	bud.x = BUD.x + sin(_clock * 0.45) * SWAY
	if rest > 0.0:
		rest -= delta
		_gather(delta)
		if rest <= 0.0:
			_next_wave()
		return
	for voice in voices:
		voice.wait -= delta
		if voice.wait <= 0.0:
			_beat(voice)
	if _fly(delta) and safe <= 0.0:
		_struck()
		if over:
			return
	_shine(delta)


## Moves all seeds. True when one of them touches the heart.
func _fly(delta: float) -> bool:
	var touched := false
	var i := 0
	while i < count:
		var way := ways[i]
		if turns[i] != 0.0:
			way = way.rotated(turns[i] * delta)
			ways[i] = way
			turns[i] = move_toward(turns[i], 0.0, delta * 0.1)
		var at: Vector2
		if ages[i] >= 0.0:
			ages[i] += delta
			at = seeds[i] + way * delta * breath(ages[i])
		else:
			at = seeds[i] + way * delta
		if at.y > 975.0 or at.y < -15.0 or at.x < -15.0 or at.x > 675.0:
			count -= 1
			seeds[i] = seeds[count]
			ways[i] = ways[count]
			turns[i] = turns[count]
			ages[i] = ages[count]
			_brushed[i] = _brushed[count]
			continue
		seeds[i] = at
		if absf(at.x - pos.x) < TOUCH and absf(at.y - pos.y) < TOUCH and at.distance_to(pos) < TOUCH:
			touched = true
		elif _brushed[i] == 0 and safe <= 0.0 and at.distance_squared_to(pos) < BRUSH * BRUSH:
			_brushed[i] = 1
			_brush(at)
		i += 1
	return touched


## A seed that only just misses gives light, more of it one after another.
func _brush(at: Vector2) -> void:
	_brushes = mini(_brushes + 1, 10) if _since < 1.5 else 1
	if _since > 0.06:
		hud.play("tick", 1.1 + _brushes * 0.07)
	_since = 0.0
	light += 1.0 + _brushes * 0.2
	_points += 1.0 + _brushes * 0.2
	if _sparks.size() < 12:
		_sparks.append([at, 0.0])


## Light rains from the bud for a while, and nothing can hit.
func _rain() -> void:
	_caught = 0
	drops.clear()
	var x := rng.randf_range(160.0, 500.0)
	for i in 16:
		x = clampf(x + rng.randf_range(-90.0, 90.0), 70.0, 590.0)
		drops.append(Vector2(x, 200.0 - i * 62.0))


func _gather(delta: float) -> void:
	for i in range(drops.size() - 1, -1, -1):
		drops[i].y += 290.0 * delta
		if drops[i].y > 190.0 and drops[i].distance_to(pos) < 58.0:
			_caught += 1
			_points += 4.0
			score = int(_points)
			hud.message.text = str(score)
			hud.play("tick" if _caught < 16 else "great", 0.9 + _caught * 0.06)
			hud.burst(to_screen(drops[i]), Ui.ACCENT, 4)
			drops.remove_at(i)
		elif drops[i].y > 990.0:
			drops.remove_at(i)


## Breathing seeds go fast, nearly stop, and go on.
static func breath(age: float) -> float:
	return 1.0 + 0.72 * cos(age * 2.4)


func _shine(delta: float) -> void:
	var now := zone()
	if now != _zone:
		if now > _zone:
			hud.play("tick", 0.9 + now * 0.13)
		_zone = now
		_ground.queue_redraw()
	var given := LIGHT * now * delta
	light += given
	_points += given
	if int(_points) > score:
		score = int(_points)
		hud.message.text = str(score)
	var leaf := mini(LEAVES, int(light / need * LEAVES))
	if leaf > _leaf:
		_leaf = leaf
		hud.play("good" if leaf == LEAVES / 2 else "tap", 0.8 + leaf * 0.1)
		hud.burst(to_screen(leaf_at(leaf - 1)), Ui.ACCENT, 4)
	if light >= need:
		_bloom()


func _bloom() -> void:
	var prize := 20 + 10 * wave + (15 if shield else 0)
	_points += prize
	score = int(_points)
	hud.score(score)
	hud.play("great", 0.9 + (wave % 6) * 0.1)
	hud.buzz(25)
	hud.burst(to_screen(bud), Ui.ACCENT, 22)
	var note := "In bloom: +%d" % prize
	if wave % 4 == 0 and hearts < HEARTS:
		hearts += 1
		note = "In bloom: one heart back"
	hud.show_hint(note, 2.0)
	_melt(5000.0)
	rest = BREAK
	if wave % GIFT == 0:
		rest = GIFT_TIME
		_rain()
		hud.show_hint("Catch the light", 3.0)


## Seeds near the firefly turn to light and are gone.
func _melt(reach: float) -> void:
	_faded.clear()
	_fade = 0.0
	var i := 0
	while i < count:
		if seeds[i].distance_to(pos) < reach:
			_faded.append(seeds[i])
			count -= 1
			seeds[i] = seeds[count]
			ways[i] = ways[count]
			turns[i] = turns[count]
			ages[i] = ages[count]
			_brushed[i] = _brushed[count]
		else:
			i += 1


func _struck() -> void:
	_hit = 0.0
	safe = CALM
	hud.shake(8)
	hud.buzz(40)
	if shield:
		shield = false
		hud.play("whoosh", 0.8)
		hud.show_hint("The shield is gone until the next wave", 2.5)
	else:
		hearts -= 1
		eased = minf(eased + 1.5, 4.0)
		if hearts <= 0:
			over = true
			hud.finish(score)
			return
		hud.play("hit")
		hud.show_hint("One heart left. Stay back to be safe", 2.5)
	hud.burst(to_screen(pos), Color.WHITE, 10)
	_melt(190.0)


# --- Input ----------------------------------------------------------------------

func _process(delta: float) -> void:
	delta = minf(delta, 0.033)
	var keys := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var move := _drag.limit_length(FASTEST * delta)
	_drag -= move
	advance(delta, move + keys * SPEED * delta)
	refresh()


## The firefly goes as the finger goes, wherever the finger is, so a hand never
## covers it.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _finger == -1:
			_finger = event.index
			_last = event.position
			_drag = Vector2.ZERO
		elif not event.pressed and event.index == _finger:
			_finger = -1
	elif event is InputEventScreenDrag and event.index == _finger:
		_drag += (event.position - _last) / _stage.tile_px() * UNIT * 1.15
		_last = event.position


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_finger = -1
		_drag = Vector2.ZERO


# --- Drawing ----------------------------------------------------------------------

func refresh() -> void:
	_stage.fit(hud.area(), get_viewport_rect().size)
	_ground.transform = _stage.floor_2d(UNIT) * Transform2D(0.0, bud)
	var open := sin(clampf(1.0 - rest / BREAK, 0.0, 1.0) * PI) if rest > 0.0 else 0.0
	_flower.position = _on(bud)
	_flower.pose(_leaf, open, (pos - bud).normalized(), _clock, rest > 0.0)
	_fly_3d.position = _on(pos)
	_fly_3d.pose(sin(_clock * 26.0), (0.85 + 0.15 * sin(_clock * 4.0)) * (0.5 if safe > 0.0 else 1.0))
	_stage.lamp.position = _on(pos) + Vector3(0, 2.4, 0)
	if not over or _hit < 1.0:
		queue_redraw()


## A place in field units, on the stage.
func _on(at: Vector2) -> Vector3:
	return _stage.spot(at / UNIT - Vector2(0.5, 0.5))


func to_screen(at: Vector2) -> Vector2:
	return _stage.project(_on(at))


func leaf_at(leaf: int) -> Vector2:
	return bud + Vector2.from_angle(-PI / 2.0 + TAU * (leaf + 0.5) / LEAVES) * 62.0


## All seeds are one mesh, copied by the graphics chip: one draw call.
func _prepare_seeds() -> void:
	var side := 48
	var image := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	for y in side:
		for x in side:
			var far := Vector2(x + 0.5 - side / 2.0, y + 0.5 - side / 2.0).length()
			var tone := lerpf(0.42, 1.0, clampf(far - 8.0, 0.0, 1.0))
			image.set_pixel(x, y, Color(tone, tone, tone, clampf(22.5 - far, 0.0, 1.0)))
	image.generate_mipmaps()
	_picture = ImageTexture.create_from_image(image)
	var square := QuadMesh.new()
	square.size = Vector2(SEED, SEED) * 2.0 * 24.0 / 22.5
	_many.transform_format = MultiMesh.TRANSFORM_2D
	_many.mesh = square
	_many.instance_count = MOST
	_numbers.resize(MOST * 8)
	for i in MOST:
		_numbers[i * 8] = 1.0
		_numbers[i * 8 + 5] = 1.0


## Rings on the ground show where the light counts more.
func _draw_ground() -> void:
	for i in ZONES.size():
		var bright := 5 - i == _zone
		var tone := Color(0.46, 0.46, 0.46) if bright else Color(0.22, 0.22, 0.22)
		var low := asin(clampf((TOP - 40.0 - BUD.y) / ZONES[i], 0.0, 1.0))
		_ground.draw_arc(Vector2.ZERO, ZONES[i], low, PI - low, 28, tone, 4.0 if bright else 3.0)
		_ground.draw_string(ThemeDB.fallback_font, Vector2(-30, ZONES[i] - 9.0), "x%d" % (5 - i), HORIZONTAL_ALIGNMENT_CENTER, 60, 28, Color(0.8, 0.8, 0.8) if bright else Color(0.45, 0.45, 0.45))


## For the hand in shared/ghost.gd.
func show_how() -> Array:
	var near := to_screen(pos.lerp(bud, 0.45))
	return [PackedVector2Array([to_screen(pos), near, near + Vector2(110, 30)])]


func _draw() -> void:
	draw_set_transform_matrix(_stage.floor_2d(UNIT))
	if rest <= 0.0 and not over:
		# Light runs from the firefly to the bud, more of it when near.
		for i in _zone:
			var part := fposmod(_clock * 1.7 + float(i) / _zone, 1.0)
			Shapes.disc(self, pos.lerp(bud, part), 4.0 + _zone * 0.6, Ui.ACCENT)
	for drop in drops:
		if drop.y > 190.0:
			Shapes.disc(self, drop, 13.0, Ui.ACCENT)
			Shapes.disc(self, drop, 5.0, Color.WHITE)
	if shield:
		Shapes.ring(self, pos, 46.0, 0.1, Color.WHITE)
	elif safe > 0.0:
		Shapes.ring(self, pos, 38.0, 0.1, Color(1, 1, 1, 0.6))
	for spark: Array in _sparks:
		var part: float = spark[1] / 0.35
		Shapes.disc(self, spark[0].lerp(pos, part * part), 9.0 * (1.0 - part), Ui.ACCENT)
	if count > 0:
		for i in count:
			var at := seeds[i]
			_numbers[i * 8 + 3] = at.x
			_numbers[i * 8 + 7] = at.y
		_many.buffer = _numbers
		_many.visible_instance_count = count
		draw_multimesh(_many, _picture)
	if not over:
		Shapes.disc(self, pos, 10.0, Color.BLACK)
		Shapes.disc(self, pos, 7.0, Color.WHITE)
	if _fade < 0.6:
		for at in _faded:
			Shapes.disc(self, at.lerp(pos, _fade * _fade * 2.0), 8.0 * (1.0 - _fade / 0.6), Ui.ACCENT)
	if _hit < 0.5:
		Shapes.ring(self, pos, 40.0 + _hit * 260.0, 0.1, Color(1, 1, 1, 1.0 - _hit * 2.0))
	# What is left: hearts, and the shield as a ring.
	for i in HEARTS:
		_heart(Vector2(34.0 + i * 46.0, 934.0), i < hearts)


func _heart(at: Vector2, full: bool) -> void:
	var tone := Color.WHITE if full else Ui.DIM
	for side: float in [-1.0, 1.0]:
		Shapes.disc(self, at + Vector2(side * 7.5, -5), 9.5, tone)
	draw_primitive(PackedVector2Array([at + Vector2(-15.5, 0), at + Vector2(0, -6), at + Vector2(15.5, 0), at + Vector2(0, 17)]), PackedColorArray([tone, tone, tone, tone]), PackedVector2Array())
	if not full:
		Shapes.disc(self, at, 6.0, Color.BLACK)
