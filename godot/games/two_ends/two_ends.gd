extends Node2D
## Two Ends: a ball lies on a bar in front of a wall full of holes. One person
## lifts the left end, the other the right one. Roll it up to the lit hole.
## Alone you hold both ends, or give one of them to the robot.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Shapes := preload("res://shared/shapes.gd")
const Wall := preload("res://games/two_ends/wall.gd")

enum Hold { BOTH, LEFT, RIGHT }

const BALL := 21.0
const BALLS := 3
const LOW := 886.0  # where the bar begins
const HIGH := 20.0
const FAST := 330.0  # most an end can move, in a second
const STEEP := 210.0  # most one end can be above the other
const PULL := 1500.0  # how the ball gathers speed on a slope
const DRAG := 0.35
const KEYS := 0.62
const GOAL_POINTS := 10
const QUICK := 10  # more for being quick
const LONG := 44.0  # seconds the first hole stays lit
const SHORT := 13.0  # and the last ones
const SOONER := 2.4  # less with every wall
const RAYS := 12
const EDGE := 13.0  # this close past a hole is brave
const STAR := 5
const REST := 1.15

var rng := RandomNumberGenerator.new()
var over := false
var score := 0
var level := 1
var balls := BALLS
var ends: Array[float] = [LOW, LOW]
var along := 320.0  # where on the bar the ball is
var speed := 0.0
var wall := Wall.new()
var clock := 0.0  # on this wall
var rest := 0.0
var home := false  # the last ball went into the lit hole
var hold := Hold.BOTH

var hud := Hud.new()
var _switch := Ui.button("", Ui.Kind.OUTLINE)
var _want: Array[float] = [0.0, 0.0]  # finger travel still to follow
var _fingers := {}
var _sunk := Vector2.ZERO
var _seen: Array[Vector2] = []  # what the robot saw
var _wobble := 0.0
var _age := 0.0
var _said := ""
var _top := 0  # stretches climbed on this wall
var _phew := 9.0  # since the last close call
var _phew_at := Vector2.ZERO
var _dark := false  # the light went out


func _ready() -> void:
	hud.setup(self, "two_ends", "TWO ENDS", "EACH LIFT ONE END, REACH THE LIT HOLE")
	Shapes.prepare(self)
	_switch.custom_minimum_size = Vector2(196, Ui.TOUCH)
	_switch.add_theme_font_size_override("font_size", 28)
	_switch.focus_mode = Control.FOCUS_NONE
	_switch.process_mode = Node.PROCESS_MODE_PAUSABLE
	_switch.pressed.connect(func() -> void:
		hold = (hold + 1) % 3 as Hold
		hud.play("tap")
		restart())
	hud.add_child(_switch)
	restart()
	Scenes.set_up(self)


func restart() -> void:
	over = false
	score = 0
	level = 1
	balls = BALLS
	hud.score(0)
	_switch.visible = true
	_switch.text = ["Robot: off", "Robot: right", "Robot: left"][hold]
	hud.show_hint(["Each lift one end, reach the lit hole", "You lift the left end", "You lift the right end"][hold], 9.0)
	_new_wall()


func _new_wall() -> void:
	along = 160.0 if level % 2 == 1 else Wall.SIZE.x - 160.0
	wall.build(level, Vector2(along, LOW - BALL), rng)
	_new_ball()


func _new_ball() -> void:
	along = 160.0 if level % 2 == 1 else Wall.SIZE.x - 160.0
	speed = 0.0
	clock = 0.0
	_top = 0
	for hole in wall.holes:
		hole.erase("brave")
	_dark = false
	ends = [LOW, LOW]
	rest = 0.0
	home = false
	_age = 0.0
	_said = ""
	_seen.clear()


func ball() -> Vector2:
	if rest > 0.0:
		return _sunk
	return Vector2(along, lerpf(ends[0], ends[1], along / Wall.SIZE.x) - BALL)


## What reaching the lit hole now brings on top.
func bonus() -> int:
	return ceili(QUICK * clampf(1.15 - clock / lit_for(), 0.0, 1.0))


## Seconds the hole stays lit on this wall.
func lit_for() -> float:
	return maxf(SHORT, LONG - SOONER * (level - 1))


## `lift` is how fast each end goes, from -1 (down) to 1 (up): left and right.
func advance(delta: float, lift: Vector2) -> void:
	if over:
		return
	_age += delta
	_phew += delta
	if rest > 0.0:
		rest -= delta
		# The bar sinks back by itself.
		for i in 2:
			ends[i] = move_toward(ends[i], LOW, 900.0 * delta)
		if rest <= 0.0:
			if home:
				level += 1
				_new_wall()
			elif balls == 0:
				over = true
				hud.finish(score)
			else:
				_new_ball()
		return
	clock += delta
	if hold != Hold.BOTH:
		var robot := 1 if hold == Hold.LEFT else 0
		lift[robot] = _robot(robot, delta)
	for i in 2:
		var to := clampf(ends[i] - clampf(lift[i], -1.0, 1.0) * FAST * delta, HIGH, LOW)
		ends[i] = clampf(to, ends[1 - i] - STEEP, ends[1 - i] + STEEP)
	speed += PULL * (ends[1] - ends[0]) / Wall.SIZE.x * delta
	speed *= exp(-DRAG * delta)
	along += speed * delta
	if along < BALL or along > Wall.SIZE.x - BALL:
		along = clampf(along, BALL, Wall.SIZE.x - BALL)
		if absf(speed) > 60.0:
			hud.play("tap", 0.8 + absf(speed) / 900.0)
		speed *= -0.3
	_look()


func _look() -> void:
	var at := ball()
	if wall.star != Vector2.INF and at.distance_to(wall.star) < BALL + 26.0:
		wall.star = Vector2.INF
		score += STAR
		hud.score(score)
		hud.play("good", 1.3)
		hud.burst(_on_screen(at), Color.WHITE, 14)
	if at.distance_to(wall.goal) < Wall.GOAL_CATCH:
		_sink(wall.goal, true)
		return
	for hole in wall.holes:
		var spot := Wall.place(hole, clock)
		var far := at.distance_to(spot)
		if far < Wall.CATCH:
			_sink(spot, false)
			return
		# Past the very edge of a hole: a small prize for each, once.
		if far < Wall.CATCH + EDGE:
			hole["brave"] = true
		elif far > Wall.CATCH + EDGE + 14.0 and hole.get("brave", false) and not hole.has("paid"):
			hole["paid"] = true
			score += 1
			hud.score(score)
			_phew = 0.0
			_phew_at = spot
			hud.play("good", 1.6)
	# Every stretch upwards is a note higher.
	var step := int((LOW - at.y) / 80.0)
	if step > _top:
		_top = step
		hud.play("tick", 0.8 + step * 0.1)
	if clock >= lit_for():
		# Too slow: the light goes out, and the ball rolls off in a sulk.
		_sink(at, false)
		_dark = true
		_said = "The light went out!"


func _sink(spot: Vector2, good: bool) -> void:
	home = good
	_sunk = spot
	rest = REST
	_age = 0.0
	_dark = false
	_switch.visible = false
	if good:
		var more := bonus()
		score += GOAL_POINTS + more
		hud.score(score)
		_said = "+%d" % (GOAL_POINTS + more)
		hud.play("great", 0.9 + minf(level, 10) * 0.07)
		hud.burst(_on_screen(spot), Ui.ACCENT, 26)
		hud.buzz(30)
	else:
		balls -= 1
		_said = ["Last one gone!", "Plop! One ball left", "Plop! Two balls left"][balls]
		hud.play("bad")
		hud.shake(8)
		hud.buzz(50)


# --- The way up -------------------------------------------------------------

## The point of the way up to roll to next.
func ahead() -> Vector2:
	var at := ball()
	var best := 1
	var least := INF
	for i in range(1, wall.way.size()):
		var near := Geometry2D.get_closest_point_to_segment(at, wall.way[i - 1], wall.way[i])
		if near.distance_to(at) < least - 0.01:
			least = near.distance_to(at)
			best = i
	var spot := Geometry2D.get_closest_point_to_segment(at, wall.way[best - 1], wall.way[best])
	var left := 34.0
	while best < wall.way.size():
		var part := spot.distance_to(wall.way[best])
		if part >= left:
			return spot.move_toward(wall.way[best], left)
		left -= part
		spot = wall.way[best]
		best += 1
	return wall.goal


## How to move both ends to follow the way, for the robot and for the tests.
## `careful` from 0 to 1 is how slowly to climb.
func guide(careful: float) -> Vector2:
	var at := ball()
	var to := ahead()
	var off := to.x - at.x
	var slope := clampf((off * 5.0 - speed * 3.2) / PULL, -0.16, 0.16)
	var climb := clampf((to.y - at.y) * 4.0, -lerpf(190.0, 80.0, careful), 90.0)
	if absf(off) > 40.0:
		climb *= 0.25
	var middle := at.y + BALL + climb * 0.1
	var goal := Vector2(middle - slope * along, middle + slope * (Wall.SIZE.x - along))
	return Vector2(ends[0] - goal.x, ends[1] - goal.y) * 9.0 / FAST


## The robot minds only the slope: the person decides how fast to climb. It sees
## things a little late, and shakes.
func _robot(side: int, delta: float) -> float:
	var to := ahead().x - along
	var slope := clampf((to * 5.0 - speed * 3.2) / PULL, -0.15, 0.15)
	_seen.append(Vector2(slope, ends[1 - side]))
	if _seen.size() > 9:
		_seen.pop_front()
	_wobble = lerpf(_wobble, rng.randf_range(-1.0, 1.0), delta * 3.0)
	var mine := _seen[0].y + (_seen[0].x + _wobble * 0.03) * Wall.SIZE.x * (1.0 if side == 1 else -1.0)
	return clampf((ends[side] - mine) * 7.0 / FAST, -0.85, 0.85)


# --- Input ------------------------------------------------------------------

func _process(delta: float) -> void:
	delta = minf(delta, 0.033)
	var lift := Vector2.ZERO
	for i in 2:
		# The end follows the finger, no faster than it can.
		var by := clampf(_want[i], -FAST * delta, FAST * delta)
		_want[i] -= by
		lift[i] = by / (FAST * delta) if delta > 0.0 else 0.0
		var keys := [KEY_W, KEY_S] if i == 0 else [KEY_UP, KEY_DOWN]
		lift[i] += (float(Input.is_physical_key_pressed(keys[0])) - float(Input.is_physical_key_pressed(keys[1]))) * KEYS
	advance(delta, lift)
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_fingers[event.index] = side_at(event.position)
		elif _fingers.has(event.index):
			_want[_fingers[event.index]] = 0.0
			_fingers.erase(event.index)
	elif event is InputEventScreenDrag and _fingers.has(event.index) and rest <= 0.0:
		var side: int = _fingers[event.index]
		# A little is kept for later, so a quick pull is not lost.
		_want[side] = clampf(_want[side] - event.relative.y / _by(), -90.0, 90.0)


## With the robot holding the other end, any place on the screen is yours.
func side_at(at: Vector2) -> int:
	if hold != Hold.BOTH:
		return 0 if hold == Hold.LEFT else 1
	return int(at.x > hud.area().get_center().x)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_fingers.clear()
		_want = [0.0, 0.0]


# --- Drawing ----------------------------------------------------------------

func refresh() -> void:
	queue_redraw()


func _box() -> Rect2:
	return hud.fit(Wall.SIZE + Vector2(24, 36))


func _by() -> float:
	return _box().size.x / (Wall.SIZE.x + 24.0)


func _on_screen(at: Vector2) -> Vector2:
	return _box().position + (at + Vector2(12, 0)) * _by()


func _draw() -> void:
	_switch.position = Vector2(hud.area().end.x + 28.0 - 220.0, hud.area().position.y - Hud.TOP + 40.0)
	var by := _by()
	draw_set_transform(_box().position + Vector2(12, 0) * by, 0.0, Vector2(by, by))
	# The wall is grey, so that the holes are truly holes.
	Shapes.bar(self, Rect2(Vector2(-12, 0), Wall.SIZE + Vector2(24, 0)), 26.0, Color(0.2, 0.2, 0.2))
	for hole in wall.holes:
		var spot := Wall.place(hole, clock)
		if hole.slide > 0.0:
			draw_line(hole.at - Vector2(hole.slide, 0), hole.at + Vector2(hole.slide, 0), Color(0.42, 0.42, 0.42), 6.0)
		Shapes.disc(self, spot, Wall.HOLE + 4.0, Color(0.5, 0.5, 0.5))
		Shapes.disc(self, spot, Wall.HOLE, Color.BLACK)
	_draw_goal()
	if wall.star != Vector2.INF:
		_draw_star(wall.star, 24.0 + sin(clock * 4.0) * 2.0)
	if _phew < 0.7:
		draw_string(ThemeDB.fallback_font, _phew_at + Vector2(-30, 12 - _phew * 30.0), "+1", HORIZONTAL_ALIGNMENT_CENTER, 60, 34)
	var sinking := rest > 0.0
	if sinking:
		_draw_ball()
	_draw_bar()
	if not sinking:
		_draw_ball()
	for i in BALLS:
		var spot := Vector2(66.0 + i * 34.0, Wall.SIZE.y - 13.0)
		if i < balls:
			Shapes.disc(self, spot, 10.0, Color.WHITE)
		else:
			Shapes.ring(self, spot, 10.0, 0.3, Color(0.5, 0.5, 0.5))
	draw_set_transform(Vector2.ZERO)
	if sinking and _said != "":
		var middle := _on_screen(Vector2(Wall.SIZE.x / 2.0, clampf(_sunk.y - 90.0, 60.0, 800.0) if _sunk.y > 200.0 else _sunk.y + 110.0))
		var size := 56 if home else 44
		var wide := ThemeDB.fallback_font.get_string_size(_said, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		Shapes.bar(self, Rect2(middle - Vector2(wide / 2.0 + 24.0, 40), Vector2(wide + 48.0, 80)), 20.0, Color.BLACK)
		draw_string(ThemeDB.fallback_font, middle + Vector2(-wide / 2.0, size * 0.35), _said, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Ui.ACCENT if home else Color.WHITE)


## A ring with rays: one after the other goes out as time runs.
func _draw_goal() -> void:
	var spot := wall.goal
	Shapes.disc(self, spot, Wall.GOAL + 20.0, Color.BLACK)
	if _dark:
		Shapes.disc(self, spot, Wall.GOAL, Color(0.5, 0.5, 0.5))
		Shapes.disc(self, spot, Wall.GOAL - 8.0, Color.BLACK)
		return
	var left := ceili(RAYS * (1.0 - clock / lit_for()))
	for i in left:
		var way := Vector2.from_angle(-PI / 2.0 - i * TAU / RAYS)
		draw_line(spot + way * (Wall.GOAL + 6.0), spot + way * (Wall.GOAL + 18.0), Ui.ACCENT, 8.0)
	# Nearly out: it blinks slowly.
	Shapes.disc(self, spot, Wall.GOAL, Color.WHITE if left <= 3 and fmod(clock, 0.7) < 0.35 else Ui.ACCENT)
	Shapes.disc(self, spot, Wall.GOAL - 8.0, Color.BLACK)
	var more := bonus()
	if more > 0 and rest <= 0.0:
		draw_string(ThemeDB.fallback_font, spot + Vector2(-34, 11), "+%d" % (GOAL_POINTS + more), HORIZONTAL_ALIGNMENT_CENTER, 68, 28, Color.WHITE)


func _draw_star(at: Vector2, radius: float) -> void:
	Shapes.disc(self, at, radius + 6.0, Color.BLACK)
	for i in 5:
		var way := Vector2.from_angle(i * TAU / 5.0 - PI / 2.0)
		var side := way.orthogonal() * radius * 0.36
		draw_primitive(PackedVector2Array([at + way * radius, at + side - way * radius * 0.2, at - side - way * radius * 0.2]), PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE]), PackedVector2Array())


func _draw_bar() -> void:
	var left := Vector2(0, ends[0])
	var right := Vector2(Wall.SIZE.x, ends[1])
	draw_line(left + Vector2(0, 7), right + Vector2(0, 7), Color.BLACK, 24.0)
	draw_line(left + Vector2(0, 7), right + Vector2(0, 7), Color.WHITE, 13.0)
	# A handle at each end: round on the left, square on the right.
	for i in 2:
		var at := (left if i == 0 else right) + Vector2(0, 7)
		var mine := hold == Hold.BOTH or (hold == Hold.LEFT) == (i == 0)
		var tone := Ui.ACCENT if mine else Color(0.75, 0.75, 0.75)
		if i == 0:
			Shapes.disc(self, at, 27.0, Color.BLACK)
			Shapes.disc(self, at, 21.0, tone)
		else:
			Shapes.tile(self, at, 52.0, 0.15, Color.BLACK)
			Shapes.tile(self, at, 40.0, 0.15, tone)
		if not mine:
			# The robot: two eyes and an aerial.
			draw_line(at + Vector2(0, -20), at + Vector2(0, -36), tone, 5.0)
			Shapes.disc(self, at + Vector2(0, -38), 6.0, tone)
			for x: float in [-8.0, 8.0]:
				draw_rect(Rect2(at + Vector2(x - 4.0, -7), Vector2(8, 10)), Color.BLACK)


## A ball with eyes: they look ahead, and grow wide near a hole.
func _draw_ball() -> void:
	var at := ball()
	var size := BALL
	if rest > 0.0:
		size *= maxf(0.0, 1.0 - _age * 1.8)
		if size < 1.0:
			return
	var fear := 0.0
	for hole in wall.holes:
		fear = maxf(fear, 1.0 - (at.distance_to(Wall.place(hole, clock)) - Wall.CATCH) / 40.0)
	Shapes.disc(self, at, size + 5.0, Color.BLACK)
	Shapes.disc(self, at, size, Color.WHITE)
	var look := Vector2(clampf(speed / 200.0, -1.0, 1.0) * 4.0, -3.0)
	for x: float in [-7.0, 7.0]:
		Shapes.disc(self, at + (Vector2(x, 0) + look) * size / BALL, (4.0 + clampf(fear, 0.0, 1.0) * 2.5) * size / BALL, Color.BLACK)
