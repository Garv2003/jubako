extends Node2D
## Going, Going: twelve lots of shapes are for sale, one after another, and each
## gets cheaper tick by tick. The first press buys. Three alike score 3 points,
## two alike 1. Everybody has the same 20 leaves to spend, and the most leaves
## left at the end are worth a point.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Seats := preload("res://shared/seats.gd")
const Shapes := preload("res://shared/shapes.gd")
const Signs := preload("res://shared/signs.gd")
const Thumb := preload("res://shared/thumb.gd")
const Table := preload("res://shared/round_table.gd")

enum { LOBBY, READY, SALE, SOLD, COUNTED }

const PURSE := 20
const KINDS := 4  # ring, cross, heart and star: none looks like a player's mark
const EACH := 6
const SIZES := [1, 1, 1, 2, 2, 2, 2, 2, 2, 3, 3, 3]
const TICK := 0.75
const READY_TIME := 1.3
const REST := 1.7
const COUNT_TIME := 2.6
const PICTURE := 96

var rng := RandomNumberGenerator.new()
var phase := LOBBY
var sale := 0  # from 1
var lots: Array = []  # of each sale: the kinds in it
var clock := 0.0
var price := 0
var leaves: Array[int] = [PURSE, PURSE, PURSE, PURSE]
var owned: Array = []  # of each seat: how many of each kind
var buyers: Array[int] = []
var richest: Array[int] = []
var facts := {"price": 0.0, "unsold": 0}

var hud := Hud.new()
var seats := Seats.new()
var thumbs: Array = [Thumb.new(), Thumb.new(), Thumb.new(), Thumb.new()]

var _hits: Array[int] = []
var _plan := PackedFloat32Array([INF, INF, INF, INF])  # on the clock of the sale
var _pay := PackedInt32Array([0, 0, 0, 0])
var _dear := PackedFloat32Array([0, 0, 0, 0])  # seconds "Too dear" stays

static var _star: Texture2D
static var _leaf: Texture2D


func _ready() -> void:
	hud.setup(self, "going_going", "GOING, GOING", "")
	Shapes.prepare(self)
	seats.setup(hud)
	seats.started.connect(_begin)
	seats.pressed.connect(func(seat: int) -> void: _hits.append(seat))
	_empty()
	restart()
	Scenes.set_up(self)


func restart() -> void:
	phase = LOBBY
	_hits.clear()
	seats.lobby()


func _empty() -> void:
	leaves.fill(PURSE)
	owned = [[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]
	buyers.clear()
	richest.clear()
	_dear.fill(0.0)


func _begin() -> void:
	_empty()
	sale = 0
	facts = {"price": 0.0, "unsold": 0}
	for seat in Seats.COUNT:
		thumbs[seat].computer(seats.skill())
	_pack()
	hud.show_hint("The price falls. The first press buys", 12.0)
	_next()


## The same 24 shapes in every match, in another order. The first lot is a
## single one, so the first sale explains itself.
func _pack() -> void:
	var things: Array[int] = []
	for kind in KINDS:
		for i in EACH:
			things.append(kind)
	var sizes := SIZES.duplicate()
	sizes.pop_front()
	_shuffle(things)
	_shuffle(sizes)
	sizes.push_front(1)
	lots.clear()
	for size: int in sizes:
		var lot: Array[int] = []
		for i in size:
			lot.append(things.pop_back())
		lot.sort()
		lots.append(lot)


func _shuffle(list: Array) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var one: int = list[i]
		list[i] = list[j]
		list[j] = one


func lot() -> Array:
	return lots[sale - 1]


func top_price() -> int:
	return 8 + 2 * lot().size()


func _next() -> void:
	sale += 1
	phase = READY
	clock = 0.0
	price = top_price()
	buyers.clear()
	_hits.clear()
	for seat in Seats.COUNT:
		seats.light(seat, false)
		_think(seat)
	hud.message.text = "Sale %d of %d" % [sale, SIZES.size()]
	hud.play("open", 0.9)
	if sale == 3:
		hud.show_hint("Three alike: 3 points. Two alike: 1", 9.0)
	elif sale == 6:
		hud.show_hint("Most leaves left at the end: 1 point", 7.0)


static func worth(have: Array) -> int:
	var sum := 0
	for count: int in have:
		sum += count / 3 * 3 + int(count % 3 == 2)
	return sum


func advance(delta: float) -> void:
	if phase == LOBBY:
		return
	for seat in Seats.COUNT:
		if not seats.human[seat]:
			seats.act(seat, wish(seat, delta))
		if _dear[seat] > 0.0:
			_dear[seat] -= delta
			if _dear[seat] <= 0.0:
				seats.badge(seat, "")
	# A press buys at the price that was on the table when it came.
	if phase == SALE and not _hits.is_empty():
		_sell()
	_hits.clear()
	clock += delta
	match phase:
		READY:
			if clock >= READY_TIME:
				phase = SALE
				clock = 0.0
				hud.play("tick", 1.5)
		SALE:
			if clock >= (top_price() - price + 1) * TICK:
				price -= 1
				if price > 0:
					hud.play("tick", 0.8 + 0.7 * price / top_price())
				else:
					facts.unsold += 1
					hud.play("tick", 0.4)
					_close()
		SOLD:
			if clock >= REST:
				if sale >= SIZES.size() or leaves.max() < 1:
					_count()
				else:
					_next()
		COUNTED:
			if clock >= COUNT_TIME:
				phase = LOBBY
				for seat in Seats.COUNT:
					seats.light(seat, false)
				seats.finish()


## Everybody who pressed in one frame gets the lot, and everybody pays for it.
func _sell() -> void:
	for seat in _hits:
		if seat in buyers:
			continue
		if leaves[seat] < price:
			if _dear[seat] <= 0.0:
				hud.play("bad", 1.4)
			_dear[seat] = 0.8
			seats.badge(seat, "Too dear")
			continue
		buyers.append(seat)
	if buyers.is_empty():
		return
	for seat in buyers:
		var before := worth(owned[seat])
		leaves[seat] -= price
		facts.price += price / 12.0
		for kind: int in lot():
			owned[seat][kind] += 1
		var gain := worth(owned[seat]) - before
		if gain > 0:
			seats.score(seat, gain)
		seats.light(seat)
		hud.play("great" if gain >= 2 else "good", 1.0)
	hud.buzz(25)
	_close()


func _close() -> void:
	phase = SOLD
	clock = 0.0
	_plan.fill(INF)


## The last point goes to whoever kept the most leaves.
func _count() -> void:
	phase = COUNTED
	clock = 0.0
	richest.clear()
	for seat in Seats.COUNT:
		seats.light(seat, false)
		if leaves[seat] == leaves.max():
			richest.append(seat)
	for seat in richest:
		seats.score(seat, 1)
		seats.light(seat)
	hud.play("good", 1.3)
	hud.show_hint("Most leaves left: 1 point", COUNT_TIME)


# --- The computer -----------------------------------------------------------

func wish(seat: int, _delta: float) -> bool:
	return phase == SALE and clock >= _plan[seat] and clock < _plan[seat] + 0.12


## What the lot is worth to this seat, going by its own shapes and leaves and
## the number of sales left, all of which lie open on the table.
func _think(seat: int) -> void:
	var thumb: Thumb = thumbs[seat]
	var have: Array = owned[seat].duplicate()
	var like := 0.0
	# A poor computer hardly looks at what would match.
	var eye := 1.0 if seats.human[seat] else lerpf(0.2, 0.9, seats.skill())
	for kind: int in lot():
		like += lerpf(1.0, [0.5, 1.3, 2.2][have[kind] % 3], eye)
		have[kind] += 1
	var left := SIZES.size() - sale
	if left < 3:
		# Too late for hopes: only points count now.
		like = lerpf(float(worth(have) - worth(owned[seat])), like, left / 3.0)
	var purse := leaves[seat] / (left / 4.0 + 1.0)
	var pay := int(purse * like * exp(rng.randfn() * (0.16 + thumb.slip * 2.2)))
	pay = mini(pay, leaves[seat])
	_pay[seat] = pay
	if pay < 1:
		_plan[seat] = INF
		return
	# Everybody sees the tick coming, and some are quicker on it than others.
	var wait := absf(thumb.miss(rng)) + thumb.late * rng.randf_range(0.2, 1.3)
	_plan[seat] = maxi(0, top_price() - pay) * TICK + wait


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
	for seat in Seats.COUNT:
		_draw_tray(seat, field, twice)
	if phase == COUNTED:
		Table.say(self, twice, middle, Vector2(0, 60 if twice else 0), "Most leaves left", 48, Color.WHITE)
		return
	var count := lot().size()
	var plate := Vector2(126.0 * count + 34.0, 156.0)
	if phase == SOLD and not buyers.is_empty():
		var part := ease(clampf((clock - 0.25) / 0.6, 0.0, 1.0), -2.0)
		for seat in buyers:
			for i in count:
				var kind: int = lot()[i]
				var spot := middle + Vector2((i - (count - 1) / 2.0) * 126.0, 0)
				if part < 1.0:
					_draw_thing(kind, spot.lerp(_slot(seat, kind, field, twice), part), lerpf(50.0, 21.0, part), Ui.ACCENT)
		var said := "Sold for %d" % price if buyers.size() == 1 else "Together! %d each" % price
		if part > 0.3:
			Table.say(self, twice, middle, Vector2(0, 52 if twice else 0), said, 48, Color.WHITE)
		return
	Shapes.bar(self, Rect2(middle - plate / 2.0, plate), 30.0, Color.WHITE)
	Shapes.bar(self, Rect2(middle - plate / 2.0, plate).grow(-6.0), 25.0, Color.BLACK)
	if phase == SOLD:
		for i in count:
			_draw_thing(lot()[i], middle + Vector2((i - (count - 1) / 2.0) * 126.0, 0), 50.0, Ui.DIM)
		Table.say(self, twice, middle, Vector2(0, 124), "Nobody", 48, Color.WHITE)
		return
	var grow := minf(1.0, 0.6 + clock * 3.0) if phase == READY else 1.0
	for i in count:
		_draw_thing(lot()[i], middle + Vector2((i - (count - 1) / 2.0) * 126.0, 0), 50.0 * grow, Ui.ACCENT)
	_draw_price(middle + Vector2(0, 134), false)
	if twice:
		_draw_price(middle - Vector2(0, 134), true)
	if phase == SALE:
		# How long this price still holds, the same on both sides.
		var left := clampf((top_price() - price + 1) - clock / TICK, 0.0, 1.0)
		for way: float in [-1.0, 1.0]:
			var x := middle.x + way * (plate.x / 2.0 + 24.0)
			var high := maxf(10.0, 150.0 * left)
			Shapes.bar(self, Rect2(x - 5.0, middle.y - high / 2.0, 10.0, high), 5.0, Color.WHITE)


func _draw_price(at: Vector2, turned: bool) -> void:
	draw_set_transform(at, PI if turned else 0.0)
	var font := ThemeDB.fallback_font
	var said := str(price)
	var wide := font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x
	draw_string(font, Vector2(-wide / 2.0 - 34.0, 34), said, HORIZONTAL_ALIGNMENT_LEFT, -1, 96, Color.WHITE)
	_draw_leaf(Vector2(wide / 2.0 + 14.0, 0), 34.0, Color.WHITE)
	draw_set_transform(Vector2.ZERO)


## What somebody has, right in front of their corner and turned towards them.
func _tray(seat: int, field: Rect2) -> Vector2:
	return Vector2(field.position.x + 152.0 if seat < 2 else field.end.x - 152.0,
		field.position.y + 48.0 if seat in [1, 2] else field.end.y - 48.0)


func _slot(seat: int, kind: int, field: Rect2, twice: bool) -> Vector2:
	var off := Vector2(-122.0 + kind * 54.0, -12.0)
	return _tray(seat, field) + (-off if twice and seat in [1, 2] else off)


func _draw_tray(seat: int, field: Rect2, twice: bool) -> void:
	var turned: bool = twice and seat in [1, 2]
	draw_set_transform(_tray(seat, field), PI if turned else 0.0)
	# Bought things count once they have landed.
	var flying: Array = lot() if phase == SOLD and seat in buyers and clock < 0.85 else []
	for kind in KINDS:
		var count: int = owned[seat][kind] - flying.count(kind)
		var spot := Vector2(-122.0 + kind * 54.0, -12.0)
		if count >= 3:
			Shapes.tile(self, spot, 52.0, 0.25, Ui.ACCENT)
		_draw_thing(kind, spot, 21.0, Color.BLACK if count >= 3 else Color.WHITE if count > 0 else Ui.DIM)
		for i in 3:
			var dot := Vector2(spot.x + (i - 1) * 15.0, 27.0)
			Shapes.disc(self, dot, 6.0, Color.WHITE if i < count % 3 or count == 6 else Ui.DIM)
	var font := ThemeDB.fallback_font
	var best := phase == COUNTED and seat in richest
	_draw_leaf(Vector2(110, 26), 15.0, Ui.ACCENT if best else Color.WHITE)
	draw_string(font, Vector2(80, 6), str(leaves[seat]), HORIZONTAL_ALIGNMENT_CENTER, 62, 42, Ui.ACCENT if best else Color.WHITE)
	draw_set_transform(Vector2.ZERO)


func _draw_thing(kind: int, spot: Vector2, radius: float, tone: Color) -> void:
	match kind:
		0:
			Shapes.ring(self, spot, radius * 0.92, 0.4, tone)
		1:
			Signs.draw(self, 2, spot, radius, tone)
		2:
			Signs.draw(self, 4, spot, radius, tone)
		3:
			if _star == null:
				_star = _paint(func(at: Vector2) -> float: return _star_edge(at))
			draw_texture_rect(_star, Rect2(spot.x - radius, spot.y - radius, radius * 2.0, radius * 2.0), false, tone)


func _draw_leaf(spot: Vector2, radius: float, tone: Color) -> void:
	if _leaf == null:
		_leaf = _paint(func(at: Vector2) -> float: return _leaf_edge(at))
	draw_texture_rect(_leaf, Rect2(spot.x - radius, spot.y - radius, radius * 2.0, radius * 2.0), false, tone)


static func _paint(edge: Callable) -> Texture2D:
	var image := Image.create_empty(PICTURE, PICTURE, false, Image.FORMAT_RGBA8)
	var unit := PICTURE / 2.0
	for y in PICTURE:
		for x in PICTURE:
			var far: float = edge.call(Vector2(x + 0.5, y + 0.5) / unit - Vector2.ONE)
			image.set_pixel(x, y, Color(1, 1, 1, clampf(0.5 - far * unit, 0.0, 1.0)))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## Five points: the angle is folded onto one half of one of them.
static func _star_edge(at: Vector2) -> float:
	at.y -= 0.06
	var turn := absf(wrapf(at.angle() + PI / 2.0, -PI / 5.0, PI / 5.0))
	var spot := Vector2.from_angle(turn) * at.length()
	var tip := Vector2(1.0, 0)
	var dent := Vector2.from_angle(PI / 5.0) * 0.46
	var out := (dent - tip).orthogonal().normalized()
	if out.dot(tip) < 0.0:
		out = -out
	return (spot - tip).dot(out)


## Two arcs that meet in points, a stalk and a rib, lying on a slant.
static func _leaf_edge(at: Vector2) -> float:
	at = at.rotated(PI / 4.0)
	var blade := Vector2(at.x - 0.12, absf(at.y) + 0.52).length() - 1.0
	var stalk := maxf(absf(at.y) - 0.06, absf(at.x + 0.86) - 0.14)
	var rib := maxf(absf(at.y) - 0.045, absf(at.x) - 0.5)
	return minf(maxf(blade, -rib), stalk)
