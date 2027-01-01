extends Node2D
## Tilt Maze: roll the marble to the ring without dropping into a pit. A gem off
## the short way takes two seconds off the clock.

signal exit_requested

const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Figures := preload("res://shared/figures.gd")
const Tilt := preload("res://shared/tilt.gd")
const Save := preload("res://shared/save.gd")
const Level := preload("res://games/maze/level.gd")
const Marble := preload("res://games/maze/physics.gd")

const FRAME := 14.0
const REST := 0.2  # wall height while level, in cells
const LEAN := 0.28  # how far the tops slide at full tilt, in cells
const COUNTDOWN := 1.35
const GEM := 2.0  # seconds it takes off
const DETOUR := 8  # most cells a gem may lie out of the way
const SINK := 0.6  # seconds the marble rolls into the ring at the end
const DEATH_PAUSE := 0.48
const WALL_HIT_FELT := 4.0
const WALL_HIT_GAP := 0.16

enum Phase { COUNTDOWN, PLAYING, DEAD, WON }

var level_index := 0
var phase := Phase.COUNTDOWN
var marble := Marble.new()

var _levels := Level.load_all()
var _level: Level
var _tilt := Tilt.new()
var _smooth := Vector2.ZERO
var hud := Hud.new()
var _timer := 0.0
var _run := 0.0
var _falls := 0
var _last_hit := -1.0
var _box := StyleBoxFlat.new()
var gem := Vector2.INF  # in cells; INF when there is none left
var _roll := Basis.IDENTITY  # how the marble has turned so far
var _rolled := Vector2.ZERO  # where it was then


func _ready() -> void:
	add_child(_tilt)
	hud.setup(self, "maze", "TILT MAZE", "ROLL TO THE RING, AVOID THE PITS")
	hud.next.connect(func() -> void: start_level((level_index + 1) % _levels.size()))
	start_level(Save.best("maze") % _levels.size())


func restart() -> void:
	start_level(level_index)


func start_level(index: int) -> void:
	level_index = index
	_level = Level.new(_levels[index])
	gem = gem_spot(_level)
	hud.title.text = "%d  %s" % [index + 1, _level.name.to_upper()]
	_run = 0.0
	_falls = 0
	_last_hit = -1.0
	_timer = COUNTDOWN
	phase = Phase.COUNTDOWN
	_place_marble()


func _place_marble() -> void:
	marble.pos = _level.start
	marble.vel = Vector2.ZERO


func _process(delta: float) -> void:
	advance(minf(delta, 0.033), _tilt.value)
	refresh()


func refresh() -> void:
	var by := marble.pos - _rolled
	_rolled = marble.pos
	if by.length() > 0.0001 and by.length() < 1.0:
		_roll = (Basis(Vector3(-by.y, by.x, 0).normalized(), by.length() / Marble.RADIUS) * _roll).orthonormalized()
	queue_redraw()


func advance(delta: float, tilt: Vector2) -> void:
	_smooth += (tilt - _smooth) * minf(1.0, delta * 12.0)
	match phase:
		Phase.COUNTDOWN:
			_timer -= delta
			hud.message.text = str(ceili(_timer / COUNTDOWN * 3.0))
			if _timer <= 0.0:
				_tilt.calibrate()
				_smooth = Vector2.ZERO
				phase = Phase.PLAYING
		Phase.PLAYING:
			_run += delta
			_play(delta)
		Phase.WON:
			if _timer > 0.0:
				_timer -= delta
				marble.pos = marble.pos.lerp(_level.goal, 1.0 - exp(-delta * 14.0))
				if _timer <= 0.0:
					var earned := stars(_run, _falls, _level.par)
					hud.cleared(level_index + 1, ["", "CLEARED", "GREAT", "PERFECT"][earned], "%.1f SECONDS   %d OF 3 STARS" % [_run, earned])
		Phase.DEAD:
			_run += delta
			_timer -= delta
			if _timer <= 0.0:
				_place_marble()
				phase = Phase.PLAYING


func _play(dt: float) -> void:
	hud.message.text = "%.1f" % _run
	var knock := marble.step_frame(_level.walls, _smooth, dt)
	if knock > WALL_HIT_FELT and _run - _last_hit > WALL_HIT_GAP:
		_last_hit = _run
		hud.play("hit", 1.4)
		hud.buzz()
	if gem != Vector2.INF and marble.pos.distance_to(gem) < 0.62:
		hud.burst(_seen_at(gem), Ui.ACCENT, 14)
		gem = Vector2.INF
		_run = maxf(0.0, _run - GEM)
		_last_hit = -1.0
		hud.play("good", 1.3)
		hud.buzz(15)
		hud.show_hint("A gem: 2 seconds off", 2.0)
	if _level.fell(marble.pos):
		_falls += 1
		_timer = DEATH_PAUSE
		phase = Phase.DEAD
		hud.play("bad")
		hud.shake(10)
		hud.buzz(60)
	elif _level.won(marble.pos):
		phase = Phase.WON
		_timer = SINK
		hud.message.text = "%.1f" % _run
		hud.play("great")
		hud.buzz(30)
		hud.burst(_seen_at(_level.goal), Ui.ACCENT, 22)


## The floor cell farthest off the short way, yet not too far. Beside a pit is
## better still, as it takes some nerve.
static func gem_spot(level: Level) -> Vector2:
	var from := _steps(level, Vector2i(level.start))
	var to := _steps(level, Vector2i(level.goal))
	var short: int = from.get(Vector2i(level.goal), 0)
	var best := Vector2.INF
	var top := 2.0
	for cell: Vector2i in from:
		if not to.has(cell) or from[cell] < 2 or to[cell] < 2:
			continue
		var extra: int = from[cell] + to[cell] - short
		if extra < 2 or extra > DETOUR:
			continue
		var value := extra + 0.0
		for hole in level.holes:
			if hole.distance_to(Vector2(cell) + Vector2(0.5, 0.5)) < 1.5:
				value += 1.5
				break
		if value > top:
			top = value
			best = Vector2(cell) + Vector2(0.5, 0.5)
	return best


static func _steps(level: Level, from: Vector2i) -> Dictionary:
	var far := {from: 0}
	var queue: Array[Vector2i] = [from]
	var i := 0
	while i < queue.size():
		var at := queue[i]
		i += 1
		for way: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var to := at + way
			if not far.has(to) and level.grid[to.y][to.x] not in ["#", "O"]:
				far[to] = far[at] + 1
				queue.append(to)
	return far


func _seen_at(place: Vector2) -> Vector2:
	var inner := Vector2(_level.size - Vector2i(2, 2))
	var board := hud.fit(inner).grow(-FRAME - 6.0)
	var cell := minf(board.size.x / inner.x, board.size.y / inner.y)
	return board.get_center() - inner * cell / 2.0 + (place - Vector2.ONE) * cell


## Three stars: inside par with no falls. Two: within half as long again.
static func stars(seconds: float, falls: int, par: float) -> int:
	if seconds <= par and falls == 0:
		return 3
	return 2 if seconds <= par * 1.5 else 1


## For the hand in shared/ghost.gd.
func show_how() -> Array:
	if _tilt.has_sensor():
		return ["tilt"]
	var at := hud.area().get_center() + Vector2(0, hud.area().size.y * 0.25)
	return [PackedVector2Array([at, at + Vector2(130, 0), at + Vector2(130, 120)])]


func _draw() -> void:
	# The outer ring of cells is the frame, so only the inside is drawn.
	var inner := Vector2(_level.size - Vector2i(2, 2))
	var board := hud.fit(inner).grow(-FRAME - 6.0)
	var cell := minf(board.size.x / inner.x, board.size.y / inner.y)
	var origin := board.get_center() - inner * cell / 2.0 - Vector2(cell, cell)
	var area := Rect2(origin + Vector2(cell, cell), inner * cell)
	var lift := -Vector2(_smooth.x * LEAN, REST + _smooth.y * LEAN) * cell
	var sink := -lift * 0.4

	_rounded(area.grow(FRAME), cell * 0.5, 2, false)
	for hole in _level.holes:
		# The far rim is lower and smaller, so a pit looks deep.
		var rim := origin + hole * cell
		draw_circle(rim, Level.HOLE_RADIUS * cell, Color(0.3, 0.3, 0.3), true, -1.0, true)
		draw_circle(rim + sink * 0.5, Level.HOLE_RADIUS * cell * 0.8, Color.BLACK, true, -1.0, true)
		draw_circle(rim, Level.HOLE_RADIUS * cell, Color.WHITE, false, 3.0, true)
	var goal := origin + _level.goal * cell
	var pulse := 0.41 + 0.11 * sin(Time.get_ticks_msec() / 480.0)
	draw_circle(goal, Level.GOAL_RADIUS * cell, Ui.ACCENT, false, 5.0, true)
	draw_circle(goal, Level.GOAL_RADIUS * cell * pulse, Ui.ACCENT, true, -1.0, true)
	if gem != Vector2.INF:
		var at := origin + gem * cell
		var wide := cell * (0.2 + 0.02 * sin(Time.get_ticks_msec() / 260.0))
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -wide * 1.25), at + Vector2(wide, 0), at + Vector2(0, wide * 1.25), at + Vector2(-wide, 0)]), Ui.ACCENT)
		draw_polyline(PackedVector2Array([at + Vector2(-wide, 0), at + Vector2(wide, 0)]), Color.BLACK, 3.0)

	var tops: Array[Rect2] = []
	for wall in _level.walls:
		var seen := Rect2(origin + wall.position * cell, wall.size * cell).intersection(area)
		if seen.has_area():
			tops.append(seen)
			_rounded(seen, cell * 0.12, 2, false)

	for top in tops:
		top.position += lift
		_rounded(top, cell * 0.12, 0, true)
	var raised := area.grow(FRAME)
	raised.position += lift
	_rounded(raised, cell * 0.45, int(FRAME), false)

	# Last, so a raised wall never hides the marble. The black edge keeps it
	# readable against white.
	var big := 1.0
	if phase == Phase.DEAD:
		big = clampf(_timer / DEATH_PAUSE * 1.6 - 0.6, 0.0, 1.0)  # it drops out of sight
	elif phase == Phase.WON:
		big = lerpf(0.55, 1.0, clampf(_timer / SINK, 0.0, 1.0))
	if big > 0.0:
		var at := origin + marble.pos * cell
		var unit := cell * big
		draw_circle(at, Marble.RADIUS * unit + 3.0, Color.BLACK, true, -1.0, true)
		draw_circle(at, Marble.RADIUS * unit, Color.WHITE, true, -1.0, true)
		# Three spots on the ball, so you see it roll.
		for spot: Vector3 in [Vector3(0, 0, 1), Vector3(0.94, 0, -0.34), Vector3(-0.47, 0.82, -0.34), Vector3(-0.47, -0.82, -0.34)]:
			var on := _roll * spot
			if on.z > 0.05:
				var place := Transform2D(Vector2(on.x, on.y).angle(), Vector2(maxf(on.z, 0.15), 1.0), 0.0, at + Vector2(on.x, on.y) * Marble.RADIUS * unit * 0.86)
				Figures.spot(self, place.scaled_local(Vector2.ONE * Marble.RADIUS * unit * 0.3), Color.BLACK)
		draw_circle(at - Vector2(0.3, 0.4) * Marble.RADIUS * unit, Marble.RADIUS * unit * 0.13, Color.WHITE, true, -1.0, true)


func _rounded(rect: Rect2, radius: float, border: int, filled: bool) -> void:
	_box.bg_color = Color.WHITE
	_box.border_color = Color.WHITE
	_box.draw_center = filled
	_box.set_border_width_all(border)
	_box.set_corner_radius_all(int(radius))
	draw_style_box(_box, rect)
