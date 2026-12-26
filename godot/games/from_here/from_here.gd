extends Node2D
## From Here: bits of wire hang in the air. Turn them until, from one place,
## they line up into a picture. Whoever names the picture before that goes on
## two pictures instead of one.

signal exit_requested

const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Save := preload("res://shared/save.gd")
const Shapes := preload("res://shared/shapes.gd")
const Pictures := preload("res://games/from_here/pictures.gd")

enum { TURN, NAME, GLIDE, SEEN }

const FIELD := Vector2(660, 960)
const FRAME := Rect2(16, 14, 628, 640)
const MIDDLE := Vector2(330, 334)
const BIG := 4.3  # screen units for one of the picture's
const KNOW := Rect2(236, 690, 410, 130)
const HELP := Rect2(236, 834, 410, 112)
const CLICK := 6.0  # degrees off that still snap
const LET_GO := 10.0  # and when the finger is lifted
const DRAG := 0.36  # degrees for one unit
const KEYS := 75.0  # degrees a second
const STEEP := 65.0
const GLIDING := 0.9
const GAZE := 1.5  # seconds the picture is looked at before the panel

var rng := RandomNumberGenerator.new()
var hud := Hud.new()
var level := 1
var phase := TURN
var picture := 0
var pieces: Array[PackedVector3Array] = []
var joins: Array = []  # [piece, piece] that touch in the picture
var rods := 0  # how many of the pieces, at the end, do not belong
var goal := Vector2.ZERO  # degrees round and up
var view := Vector2.ZERO
var names: Array[int] = []
var crossed := -1  # a wrong name
var star := true  # still to be had
var named := false
var turned := false

var _time := 0.0
var _from := Vector2.ZERO  # of a glide
var _to := Vector2.ZERO
var _lands := false  # the glide ends in the picture
var _finger := -1
var _held := 0.0  # seconds a key is down
var _cursor := 0
var _show_cursor := false
var _drawn: Array = []
var _font: Font


func _ready() -> void:
	Shapes.prepare(self)
	hud.setup(self, "from_here", "FROM HERE", "Drag to turn. Find the picture")
	hud.next.connect(func() -> void: deal(level + gain()))
	_font = hud.title.get_theme_font(&"font")
	deal(Save.best("from_here") + 1)


func restart() -> void:
	deal(level)


## Pictures come in a mixed order, and in another one the next time round.
static func picture_at(number: int) -> int:
	var count := Pictures.LIST.size()
	var turn := (number - 1) / count
	if number <= 14:
		return number - 1
	return ((number - 1) % count * [1, 7, 11, 17][turn % 4] + turn * 5) % count


func deal(number: int) -> void:
	level = number
	rng.seed = 4000 + number
	picture = picture_at(number)
	var hard := clampf((number - 1) / 24.0, 0.0, 1.0)
	_cut(lerpf(26.0, 62.0, hard), lerpf(0.4, 1.0, hard))
	rods = 0 if number < 6 else mini(1 + (number - 4) / 3, 9)
	for i in rods:
		# Seen from the right place a rod is only a point.
		var at := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(12.0, 46.0)
		var low := rng.randf_range(-50.0, 0.0)
		pieces.append(PackedVector3Array([Vector3(at.x, at.y, low), Vector3(at.x, at.y, low + rng.randf_range(35.0, 55.0))]))
	goal = Vector2(rng.randf_range(-180.0, 180.0), rng.randf_range(-38.0, 38.0))
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var off := Vector2(side * 48.0, 0.0)
	if number > 1:
		off = Vector2(side * rng.randf_range(50.0, lerpf(65.0, 88.0, hard)), rng.randf_range(12.0, lerpf(18.0, 42.0, hard)) * (-1.0 if goal.y > 0.0 else 1.0))
	view = goal + off
	names.assign([picture])
	while names.size() < 4:
		var other := rng.randi_range(0, Pictures.LIST.size() - 1)
		if not other in names:
			names.append(other)
	for i in range(3, 0, -1):
		var j := rng.randi_range(0, i)
		var kept := names[i]
		names[i] = names[j]
		names[j] = kept
	phase = TURN
	crossed = -1
	star = true
	named = false
	turned = false
	_time = 0.0
	_finger = -1
	_cursor = 0
	_drawn.clear()
	hud.message.text = "Picture %d" % level
	hud.show_hint("Drag to turn. Find the picture" if level <= 3 else "Turn until it lines up", 9999.0)


## Cuts the lines into bits and pushes each one nearer or farther. That cannot
## be seen from the front, and from anywhere else nothing fits.
func _cut(depth: float, slope: float) -> void:
	pieces.clear()
	joins.clear()
	for line in Pictures.lines(picture):
		var at := 0
		var first := pieces.size()
		var last := 99.0
		while at < line.size() - 1:
			var count := rng.randi_range(3, 5)
			if line.size() - 1 - at - count < 2:
				count = line.size() - 1 - at
			# Two neighbours never lie at nearly the same depth.
			var far := rng.randf_range(-depth, depth)
			for go in 8:
				if absf(far - last) > depth * 0.55:
					break
				far = rng.randf_range(-depth, depth)
			var lean := rng.randf_range(-1.0, 1.0) * slope * 7.0
			var bit := PackedVector3Array()
			for i in count + 1:
				bit.append(Vector3(line[at + i].x, line[at + i].y, far + lean * (i - count / 2.0)))
			last = bit[-1].z
			if pieces.size() > first:
				joins.append([pieces.size() - 1, pieces.size()])
			pieces.append(bit)
			at += count


static func _look(angles: Vector2) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(angles.x)) * Basis(Vector3.RIGHT, deg_to_rad(angles.y))


## From the picture's own space to the screen.
func lens() -> Basis:
	return _look(view).inverse() * _look(goal)


## Degrees between here and the right place. From behind the wires line up just
## as well, the other way round, so that counts too.
func off() -> float:
	return rad_to_deg(acos(clampf(absf((lens() * Vector3.BACK).z), 0.0, 1.0)))


## The nearest place that shows the picture.
func _right_view() -> Vector2:
	var front := goal + Vector2(roundf((view.x - goal.x) / 360.0) * 360.0, 0)
	var back := Vector2(goal.x + 180.0, -goal.y)
	back.x += roundf((view.x - back.x) / 360.0) * 360.0
	return front if (lens() * Vector3.BACK).z > 0.0 else back


## How far apart the ends that belong together are seen, in picture units.
func gaps() -> float:
	var by := lens()
	var sum := 0.0
	for pair in joins:
		var a := by * pieces[pair[0]][-1]
		var b := by * pieces[pair[1]][0]
		sum += Vector2(a.x - b.x, a.y - b.y).length()
	return sum / maxi(1, joins.size())


## Turns by so many degrees round and up.
func turn(by: Vector2) -> void:
	if phase != TURN:
		return
	turned = true
	view.x += by.x
	view.y = clampf(view.y + by.y, -STEEP, STEEP)
	if off() < CLICK:
		_snap()


func let_go() -> void:
	if phase == TURN and turned and off() < LET_GO:
		_snap()


func _snap() -> void:
	_glide(_right_view(), true)


func _glide(to: Vector2, lands: bool) -> void:
	phase = GLIDE
	_time = 0.0
	_from = view
	_to = to
	_lands = lands


## "a cat", "an owl", "glasses".
static func a_name(which: int) -> String:
	var name: String = Pictures.LIST[which][0]
	if name in ["glasses", "scissors", "cherries"]:
		return name
	return ("an " if name[0] in "aeiou" else "a ") + name


## Opens the four names.
func know() -> void:
	if phase == TURN and star:
		phase = NAME
		_cursor = 0
		_finger = -1
		hud.play("tap")
		hud.show_hint("What will it be? One guess", 9999.0)
	elif phase == NAME:
		phase = TURN
		hud.play("tap", 0.8)
		hud.show_hint("Turn until it lines up", 9999.0)


func say(which: int) -> void:
	if phase != NAME or which < 0 or which >= names.size():
		return
	if names[which] == picture:
		named = true
		hud.play("good", 1.2)
		hud.buzz(20)
		hud.show_hint("Yes! Look", 9999.0)
		_snap()
		return
	crossed = names[which]
	star = false
	phase = TURN
	hud.play("hit", 0.9)
	hud.buzz(30)
	hud.show_hint("Not %s. Turn on and see" % a_name(crossed), 9999.0)


## Turns half of the way. The star is gone then.
func help() -> void:
	if phase != TURN:
		return
	star = false
	turned = true
	hud.play("whoosh")
	hud.show_hint("A little nearer", 5.0)
	_glide(view.lerp(_right_view(), 0.55), false)


## Pictures gone on: two for a name said early.
func gain() -> int:
	return 2 if named else 1


func advance(delta: float) -> void:
	_time += delta
	if phase == GLIDE:
		var share := clampf(_time / (GLIDING if (_from - _to).length() > 12.0 else 0.25), 0.0, 1.0)
		view = _from.lerp(_to, smoothstep(0.0, 1.0, share))
		if share >= 1.0:
			view = _to
			_time = 0.0
			phase = SEEN if _lands else TURN
			if _lands:
				hud.play("great", 1.0 if not named else 1.2)
				hud.buzz(30)
				hud.burst(to_screen(MIDDLE), Ui.ACCENT, 26 if named else 14)
				hud.show_hint("", 0.0)
	elif phase == SEEN and _time >= GAZE and not hud.is_open():
		hud.cleared(level + gain() - 1, a_name(picture).left(1).to_upper() + a_name(picture).substr(1),
			"Named early: two pictures on" if named else "Name it early to go on two pictures")


func _process(delta: float) -> void:
	var keys := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if keys != Vector2.ZERO and phase == TURN:
		_held += delta
		# Slow at first, for the last few degrees.
		turn(Vector2(keys.x, -keys.y) * -KEYS * minf(1.0, 0.25 + _held) * minf(delta, 0.033))
	elif _held > 0.0:
		_held = 0.0
		let_go()
	advance(minf(delta, 0.033))
	refresh()



func to_screen(at: Vector2) -> Vector2:
	var field := hud.fit(FIELD)
	return field.position + at * field.size.x / FIELD.x


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_show_cursor = false
		var field := hud.fit(FIELD)
		var at: Vector2 = (event.position - field.position) * FIELD.x / field.size.x
		if event.pressed and _finger == -1:
			if phase == NAME:
				for i in 4:
					if name_box(i).grow(4.0).has_point(at):
						say(i)
						return
				if at.y < FRAME.end.y:
					know()
			elif phase == TURN:
				if star and KNOW.grow(5.0).has_point(at):
					know()
				elif HELP.grow(5.0).has_point(at):
					help()
				else:
					_finger = event.index
		elif not event.pressed and event.index == _finger:
			_finger = -1
			let_go()
	elif event is InputEventScreenDrag and event.index == _finger:
		var by: float = DRAG * FIELD.x / hud.fit(FIELD).size.x
		# What is near follows the finger.
		turn(Vector2(-event.relative.x, event.relative.y) * by)
	elif event.is_action_pressed("ui_accept"):
		_show_cursor = true
		if phase == NAME:
			say(_cursor)
		else:
			know()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_H:
		help()
	elif phase == NAME:
		for pair in [["ui_left", 1], ["ui_right", 1], ["ui_up", 2], ["ui_down", 2]]:
			if event.is_action_pressed(pair[0]):
				_show_cursor = true
				_cursor ^= pair[1]


static func name_box(i: int) -> Rect2:
	return Rect2(8 + (i % 2) * 326, 682 + (i / 2) * 136, 318, 126)


## Nothing is drawn again while the player only looks. Before the first touch
## of a first picture it sways, to show that it is not flat.
func refresh() -> void:
	var sway := phase == TURN and not turned and level <= 3
	var now := [hud.fit(FIELD), view, phase, level, star, crossed, _cursor, _show_cursor, hud.is_open()]
	if sway or phase == GLIDE or phase == SEEN and _time < GAZE or now != _drawn:
		_drawn = now
		queue_redraw()


func _draw() -> void:
	var field := hud.fit(FIELD)
	var by := field.size.x / FIELD.x
	draw_set_transform(field.position, 0.0, Vector2(by, by))
	_draw_frame()
	_draw_wires()
	if phase == NAME:
		for i in 4:
			var box := name_box(i)
			Shapes.bar(self, box, 26.0, Ui.ACCENT if _show_cursor and _cursor == i else Color.WHITE)
			Shapes.bar(self, box.grow(-7.0 if _show_cursor and _cursor == i else -4.0), 22.0, Color.BLACK)
			_text(box.get_center(), Pictures.LIST[names[i]][0].capitalize(), 40, Color.WHITE)
		return
	_draw_visitor(Vector2(118, 946))
	if phase == SEEN or phase == GLIDE and _lands:
		if phase == SEEN:
			_text(Vector2(440, 770), Pictures.LIST[picture][0].capitalize(), 64, Color.WHITE)
			if named:
				for i in 2:
					_star(Vector2(408 + i * 64, 850), 26.0)
		return
	if star:
		Shapes.bar(self, KNOW, 30.0, Ui.ACCENT)
		_text(KNOW.get_center() - Vector2(34, 0), "I know it!", 42, Color.BLACK)
		_text(KNOW.get_center() + Vector2(134, 0), "+2", 42, Color.BLACK)
	elif crossed >= 0:
		_text(KNOW.get_center(), "Not %s" % a_name(crossed), 36, Color(0.7, 0.7, 0.7))
	Shapes.bar(self, HELP, 30.0, Color.WHITE)
	Shapes.bar(self, HELP.grow(-4.0), 27.0, Color.BLACK)
	_text(HELP.get_center(), "Help me turn", 36, Color.WHITE)


## A heavy frame on the wall of a gallery.
func _draw_frame() -> void:
	var wood := Color(0.42, 0.42, 0.42) if phase != SEEN else Ui.ACCENT
	draw_rect(FRAME, wood, false, 12.0)
	draw_rect(FRAME.grow(-14.0), Color(0.22, 0.22, 0.22), false, 3.0)
	draw_rect(Rect2(0, 951, 660, 5), Color(0.42, 0.42, 0.42))


func _draw_wires() -> void:
	var by := lens()
	if phase == TURN and not turned and level <= 3:
		by = Basis(Vector3.UP, sin(_time * 1.8) * 0.16) * by
	var lit := phase == SEEN
	var wide := 9.0 if lit else 7.0
	for i in pieces.size():
		var rod := i >= pieces.size() - rods
		if rod and lit:
			continue
		var line := PackedVector2Array()
		var deep := 0.0
		for point in pieces[i]:
			var at := by * point
			line.append(MIDDLE + Vector2(at.x, at.y) * BIG)
			deep += at.z
		# What is near is bright, what is far is grey.
		var ink := Ui.ACCENT if lit else Color.WHITE.darkened(clampf(0.28 - deep / pieces[i].size() / 170.0, 0.0, 0.58))
		draw_polyline(line, ink, wide)
		Shapes.disc(self, line[0], wide * 0.62, ink)
		Shapes.disc(self, line[-1], wide * 0.62, ink)


## Somebody looks at the wires with a crooked head. The straighter the head,
## the nearer the picture.
func _draw_visitor(feet: Vector2) -> void:
	var lost := clampf(off() / 70.0, 0.0, 1.0)
	var glad := phase == SEEN or phase == GLIDE and _lands
	var hop := absf(sin(_time * 8.0)) * 14.0 if phase == SEEN and _time < 1.2 else 0.0
	var at := feet - Vector2(0, hop)
	for side: float in [-18.0, 18.0]:
		draw_line(at + Vector2(side, -30), at + Vector2(side, 0), Color.WHITE, 12.0)
	Shapes.bar(self, Rect2(at.x - 44, at.y - 118, 88, 96), 30.0, Color.WHITE)
	if glad:
		for side: float in [-1.0, 1.0]:
			draw_line(at + Vector2(side * 38, -92), at + Vector2(side * 74, -142), Color.WHITE, 13.0)
	else:
		draw_line(at + Vector2(40, -90), at + Vector2(62, -62), Color.WHITE, 13.0)
		draw_line(at + Vector2(62, -62), at + Vector2(34, -128), Color.WHITE, 13.0)
	var lean := 0.0 if glad else lost * 0.5
	var head := at + Vector2(0, -118) + Vector2(0, -44).rotated(lean)
	Shapes.disc(self, head, 58.0, Color.BLACK)
	Shapes.disc(self, head, 52.0, Color.WHITE)
	for side: float in [-1.0, 1.0]:
		Shapes.disc(self, head + Vector2(side * 18, -8).rotated(lean), 7.5 if not glad else 9.0, Color.BLACK)
	if glad:
		Shapes.disc(self, head + Vector2(0, 18), 13.0, Color.BLACK)
	else:
		draw_line(head + Vector2(-9, 18).rotated(lean), head + Vector2(9, 18 + lost * 5.0).rotated(lean), Color.BLACK, 5.0)
	# A tuft of hair.
	for x: float in [-10.0, 0.0, 10.0]:
		draw_line(head + Vector2(x * 0.6, -50).rotated(lean), head + Vector2(x * 1.6, -68).rotated(lean), Color.WHITE, 6.0)


func _star(at: Vector2, r: float) -> void:
	for i in 5:
		var way := -PI / 2.0 + TAU * i / 5.0
		draw_primitive(PackedVector2Array([at, at + Vector2.from_angle(way - PI / 5.0) * r * 0.45, at + Vector2.from_angle(way) * r, at + Vector2.from_angle(way + PI / 5.0) * r * 0.45]),
			PackedColorArray([Ui.ACCENT, Ui.ACCENT, Ui.ACCENT, Ui.ACCENT]), PackedVector2Array())


func _text(at: Vector2, text: String, points: int, ink: Color) -> void:
	var wide := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	draw_string(_font, at + Vector2(-wide / 2.0, points * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, ink)
