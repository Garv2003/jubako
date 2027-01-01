extends Node2D
## Tilt Maze: roll the marble to the ring without dropping into a pit. A gem off
## the short way takes two seconds off the clock.

signal exit_requested

const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Stage := preload("res://shared/stage/lamp_stage.gd")
const Clay := preload("res://shared/stage/clay.gd")
const Things := preload("res://shared/stage/things.gd")
const Tilt := preload("res://shared/tilt.gd")
const Save := preload("res://shared/save.gd")
const Level := preload("res://games/maze/level.gd")
const Marble := preload("res://games/maze/physics.gd")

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
var _stage := Stage.new()
var _ball := Node3D.new()
var _steel := Stage.steel()
var _ring: MeshInstance3D
var _stone: MeshInstance3D
var _things: Array[Node3D] = []  # of this level
var gem := Vector2.INF  # in cells; INF when there is none left
var _roll := Basis.IDENTITY  # how the marble has turned so far
var _rolled := Vector2.ZERO  # where it was then


func _ready() -> void:
	add_child(_tilt)
	_stage.trim = 0.75
	add_child(_stage)
	var round := SphereMesh.new()
	round.radius = Marble.RADIUS
	round.height = Marble.RADIUS * 2.0
	round.radial_segments = 32
	round.rings = 16
	_stage.add_child(_ball)
	_stage.put(round, _steel, _ball).position.y = Marble.RADIUS
	_stage.contact(_ball, 1.15)
	hud.setup(self, "maze", "TILT MAZE", "ROLL TO THE RING, AVOID THE PITS")
	hud.next.connect(func() -> void: start_level((level_index + 1) % _levels.size()))
	start_level(Save.best("maze") % _levels.size())


func restart() -> void:
	start_level(level_index)


func start_level(index: int) -> void:
	level_index = index
	_level = Level.new(_levels[index])
	gem = gem_spot(_level)
	_furnish()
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
		_roll = (Basis(Vector3(by.y, 0, -by.x).normalized(), by.length() / Marble.RADIUS) * _roll).orthonormalized()
	_show()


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
	return _stage.project(_on(place))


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


## The pieces of an unfinished game.
func resumed() -> void:
	_furnish()


## Pits, ring and gem for a new level.
func _furnish() -> void:
	for node in _things:
		node.queue_free()
	_things.clear()
	var walls := {}
	for y in _level.size.y:
		for x in _level.size.x:
			if _level.grid[y][x] == "#":
				walls[Vector2i(x, y)] = true
	_stage.build(_level.size, walls)
	for hole in _level.holes:
		_things.append(_stage.pit(_on(hole), Level.HOLE_RADIUS * 1.08))
	var ring := Clay.new()
	ring.hoop(Vector3(0, 0.02, 0), Level.GOAL_RADIUS, 0.045, Color.WHITE)
	_ring = _stage.put(ring.mesh(), Stage.light(Ui.ACCENT))
	_ring.position = _on(_level.goal)
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.halo(_ring, 1.9, Ui.ACCENT)
	_stone = Things.gem(_stage, Ui.ACCENT)
	_things.append_array([_ring, _stone])
	if gem != Vector2.INF:
		_stone.position = _on(gem)


## A place in cells, on the stage.
func _on(place: Vector2) -> Vector3:
	return _stage.spot(place - Vector2(0.5, 0.5))


func _show() -> void:
	var time := Time.get_ticks_msec() / 1000.0
	_stage.fit(hud.area(), get_viewport_rect().size, 110.0)
	_stage.lean(_smooth * 0.11)
	_ring.scale = Vector3.ONE * (1.0 + 0.05 * sin(time * 2.1))
	_stone.visible = gem != Vector2.INF
	_stone.rotation.y = time * 1.6
	var big := 1.0
	if phase == Phase.DEAD:
		big = clampf(_timer / DEATH_PAUSE * 1.6 - 0.6, 0.0, 1.0)  # it drops out of sight
	elif phase == Phase.WON:
		big = lerpf(0.55, 1.0, clampf(_timer / SINK, 0.0, 1.0))
	_ball.visible = big > 0.0
	_ball.position = _on(marble.pos)
	_ball.scale = Vector3.ONE * maxf(big, 0.01)
	_steel.set_shader_parameter("dark", 1.0 - big if phase == Phase.DEAD else 0.0)
	_ball.get_child(0).basis = _roll
