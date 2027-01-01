extends Node2D
## Munch Maze: a mouse clears a maze of crumbs while cleaning robots roll after
## it, rest for a moment in their corners, and come again. A piece of cheese makes it bold enough to tip them over for a while.

signal exit_requested

const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Figures := preload("res://shared/figures.gd")
const Shapes := preload("res://shared/shapes.gd")
const Stage := preload("res://shared/stage/lamp_stage.gd")
const Clay := preload("res://shared/stage/clay.gd")
const Mouse := preload("res://shared/stage/mouse.gd")
const Machine := preload("res://games/munch_maze/robot.gd")
const Maze := preload("res://games/munch_maze/maze.gd")

const PACE := 4.3  # cells a second
const LIVES := 3
const TOUCH := 0.52  # cells between middles when caught
const TIP := 0.66  # and when tipping a robot over, which is easier
const SWIPE := 26.0
const LATE := 0.24  # share of a cell a turn may come too late
const DOCK := Vector2i(4, 6)
const START := Vector2i(4, 12)
const CHEESE := 5
const TREAT := 25
const TREAT_TIME := 10.0
const CLOSE := 1.05  # cells: getting away from this near is worth a little
const ESCAPE := 3
const LAST := 0.12  # share of the crumbs left when the mouse smells them
const SWEEP := 6  # crumbs that sweep themselves up at the very end
const HURRY := 1.3  # and how much faster it runs then
const STEPS := 25  # crumbs between two small cheers
const CHEER := 5
const REST := 5.0  # seconds the robots go to their corners
const HUNT := 20.0  # and then hunt
const NERVE := 5  # most that narrow escapes multiply
const CORNERS := [Vector2i(0, 0), Vector2i(8, 0), Vector2i(0, 12), Vector2i(8, 12)]
const AWAY := 4.0  # seconds before a tipped robot is back

## What a robot does. Each looks different too.
enum Mind { SNIFFER, SPOTTER, GUARD, HERDER }
enum Phase { READY, PLAY, CAUGHT, CLEARED, OVER }


class Walker:
	var cell := Vector2i.ZERO
	var way := Vector2i.ZERO  # zero while standing still
	var part := 0.0  # of the way to the next cell

	func at() -> Vector2:
		return Vector2(cell) + Vector2(way) * part


class Robot extends Walker:
	var mind := Mind.SNIFFER
	var wait := 0.0  # seconds before it leaves the dock
	var goal := Vector2i(-1, -1)
	var rushing := false
	var near := false  # it came close, and has not caught the mouse yet


var rng := RandomNumberGenerator.new()
var phase := Phase.READY
var score := 0
var level := 1
var lives := LIVES
var maze: Maze
var mouse := Walker.new()
var wish := Vector2i.ZERO  # the way to take at the next corner
var robots: Array[Robot] = []
var crumbs := {}  # in half cells
var cheese := {}
var treat := 0.0  # seconds the treat in the middle is still there
var bold := 0.0  # seconds the robots can still be tipped
var tipped := 0  # with this cheese

var nerve := 0  # narrow escapes since the last try
var hunted := 0.0  # seconds since everyone set off
var hud := Hud.new()
var _wait := 0.0
var _clock := 0.0
var _scent := {}  # cell -> when the mouse was last there
var _all := 0
var _finger := -1
var _from := Vector2.ZERO
var _angle := 0.0
var _stage := Stage.new()
var _me := Mouse.new()
var _brave: MeshInstance3D  # shines round the mouse while it is bold
var _things: Array[Node3D] = []  # of this maze
var _grains: MultiMeshInstance3D
var _pieces := {}  # cell -> cheese
var _wedge: ArrayMesh
var _gold: ShaderMaterial
var _crumb: ShaderMaterial
var _prize: MeshInstance3D
var _machines: Array[Node3D] = []
var _minds: Array[int] = []
var _food_changed := true
var _room := Rect2()
var _spare := -1  # lives as last drawn


func _ready() -> void:
	hud.setup(self, "munch_maze", "MUNCH MAZE", "Swipe to eat every crumb")
	Shapes.prepare(self)
	_stage.flat = true
	_stage.trim = -0.12
	_stage.tiles = Maze.SIZE
	add_child(_stage)
	_models()
	_stage.add_child(_me)
	_me.setup(_stage, Ui.ACCENT)
	_brave = _stage.halo(_me, 1.7, Color.WHITE)
	restart()


func restart() -> void:
	score = 0
	level = 1
	lives = LIVES
	_finger = -1
	_clock = 0.0
	hud.message.text = "0"
	_deal()


func _deal() -> void:
	maze = Maze.new(level if level > 1 else rng.randi_range(1000, 1019))
	crumbs.clear()
	cheese.clear()
	for y in Maze.SIZE.y:
		for x in Maze.SIZE.x:
			var cell := Vector2i(x, y)
			if cell != DOCK and cell != START:
				crumbs[cell * 2] = true
			for way in [Vector2i.RIGHT, Vector2i.DOWN]:
				if maze.is_open(cell, way):
					crumbs[cell * 2 + way] = true
	# One piece above, a pair lower down, never the same places twice running.
	var low := Vector2i(rng.randi_range(0, 1), rng.randi_range(8, 11))
	for cell in [Vector2i(4, rng.randi_range(0, 1)), low, Vector2i(8 - low.x, low.y)]:
		crumbs.erase(cell * 2)
		cheese[cell] = true
	_all = crumbs.size()
	treat = 0.0
	_place()
	_furnish()


## Everyone back where they start; the crumbs stay eaten.
func _place() -> void:
	mouse = Walker.new()
	mouse.cell = START
	wish = Vector2i.ZERO
	bold = 0.0
	nerve = 0
	hunted = 0.0
	_scent.clear()
	robots.clear()
	var count := 2 if level == 1 else 3 if level < 4 else 4
	for i in count:
		_send((i + level - 1) % 4 as Mind, 1.0 + i * (5.0 if level == 1 else 2.5))
	phase = Phase.READY


func _send(mind: Mind, wait: float) -> void:
	var robot := Robot.new()
	robot.cell = DOCK
	robot.mind = mind
	robot.wait = wait
	robots.append(robot)


## Up to nearly as fast as the mouse, never faster except when rushing.
func robot_pace() -> float:
	# In the first maze they ease off after every try lost.
	var ease_off := 0.07 * (LIVES - lives) if level == 1 else 0.0
	# The cleaner the maze, the quicker they roll.
	var clean := 0.1 * (1.0 - float(crumbs.size()) / maxi(1, _all))
	return PACE * (minf(0.95, 0.59 + 0.06 * level + clean) - ease_off)


## Robots take turns between hunting and resting in their corners.
func resting() -> bool:
	return fmod(hunted, REST + HUNT) < REST


func bold_time() -> float:
	return maxf(3.0, 9.0 - level * 0.8)


## Few crumbs are left: they light up and the mouse hurries, so the end never drags.
func nearly() -> bool:
	return crumbs.size() <= _all * LAST


## The mouse sets off with the first turn and keeps the last one in mind.
func turn(way: Vector2i) -> void:
	if phase == Phase.READY:
		if maze.is_open(mouse.cell, way):
			phase = Phase.PLAY
			hud.play("open")
			if level == 1 and score == 0:
				hud.show_hint("CHEESE LETS YOU TIP THE ROBOTS", 6.0)
		else:
			return
	if phase == Phase.PLAY:
		wish = way


func advance(delta: float) -> void:
	_clock += delta
	match phase:
		Phase.PLAY:
			_run_mouse(delta * PACE * (HURRY if nearly() else 1.0))
			if phase == Phase.PLAY:
				_run_robots(delta)
				_meet()
		Phase.CAUGHT:
			_wait -= delta
			if _wait <= 0.0:
				if lives > 0:
					_place()
				else:
					phase = Phase.OVER
					hud.finish(score)
		Phase.CLEARED:
			_wait -= delta
			if _wait <= 0.0:
				level += 1
				_deal()
				hud.show_hint("MAZE %d" % level, 4.0)


func _run_mouse(by: float) -> void:
	if wish != Vector2i.ZERO and wish == -mouse.way:
		# Turning back works anywhere.
		mouse.cell += mouse.way
		mouse.way = wish
		mouse.part = 1.0 - mouse.part
	elif mouse.way != Vector2i.ZERO and wish != mouse.way and mouse.part < LATE and maze.is_open(mouse.cell, wish):
		mouse.way = wish
		mouse.part = 0.0
	if mouse.way == Vector2i.ZERO:
		if not maze.is_open(mouse.cell, wish):
			return
		mouse.way = wish
		mouse.part = 0.0
	var before := mouse.part
	mouse.part += by
	if before < 0.5 and mouse.part >= 0.5:
		_eat(mouse.cell * 2 + mouse.way)
	if mouse.part < 1.0:
		return
	mouse.part -= 1.0
	mouse.cell += mouse.way
	_scent[mouse.cell] = _clock
	_eat(mouse.cell * 2)
	if maze.is_open(mouse.cell, wish):
		mouse.way = wish
	elif not maze.is_open(mouse.cell, mouse.way):
		mouse.way = Vector2i.ZERO
		mouse.part = 0.0


func _add(points: int, big := true) -> void:
	score += points
	if big:
		hud.score(score)
	else:
		hud.message.text = str(score)


func _eat(place: Vector2i) -> void:
	var cell := place / 2
	var before := nearly()
	if crumbs.erase(place):
		_add(1, false)
		if nearly() and not before:
			hud.play("open", 1.3)
			hud.show_hint("NEARLY CLEAN, FASTER NOW", 3.0)
		_food_changed = true
		if (_all - crumbs.size()) % STEPS == 0 and not crumbs.is_empty():
			_add(CHEER)
			hud.play("good", 0.9 + 0.3 * (1.0 - float(crumbs.size()) / _all))
			hud.burst(_screen(Vector2(place) / 2.0), Ui.ACCENT, 10)
		elif crumbs.size() % 2 == 0:
			hud.play("tick", 0.9 + 0.5 * (1.0 - float(crumbs.size()) / _all))
		if crumbs.size() in [_all * 7 / 10, _all * 3 / 10]:
			treat = TREAT_TIME
			hud.show_hint("A TREAT IN THE MIDDLE", 4.0)
	elif place == cell * 2 and cheese.erase(cell):
		_add(CHEESE)
		bold = bold_time()
		tipped = 0
		hud.play("great")
		hud.buzz(20)
		hud.burst(_screen(Vector2(cell)), Ui.ACCENT, 14)
		_food_changed = true
		for robot in robots:
			_turn_back(robot)
	if place == DOCK * 2 and treat > 0.0:
		treat = 0.0
		_add(TREAT)
		hud.play("great", 1.2)
		hud.burst(_screen(Vector2(DOCK)), Ui.ACCENT, 18)
	# Hunting for the last few is no fun and gets people caught.
	if crumbs.size() <= SWEEP:
		for left in crumbs:
			hud.burst(_screen(Vector2(left) / 2.0), Ui.ACCENT, 6)
		_add(20 + crumbs.size() + CHEESE * cheese.size())
		crumbs.clear()
		cheese.clear()
		_food_changed = true
		phase = Phase.CLEARED
		_wait = 1.3
		hud.play("win")
		hud.show_hint("ALL CLEAN", 2.0)


func _turn_back(robot: Robot) -> void:
	if robot.wait > 0.0 or robot.way == Vector2i.ZERO:
		return
	robot.cell += robot.way
	robot.way = -robot.way
	robot.part = 1.0 - robot.part
	robot.rushing = false


func _run_robots(delta: float) -> void:
	treat = maxf(0.0, treat - delta)
	var before := resting()
	hunted += delta
	if before and not resting() and bold <= 0.0:
		hud.play("tick", 0.6)
	if bold > 0.0:
		bold -= delta
		if bold <= 0.0:
			hud.play("tick", 0.6)
	for robot in robots:
		if robot.wait > 0.0:
			robot.wait -= delta
			continue
		if robot.way == Vector2i.ZERO:
			robot.way = _choose(robot)
		robot.part += delta * robot_pace() * (0.55 if bold > 0.0 else 1.3 if robot.rushing else 1.0)
		while robot.part >= 1.0:
			robot.part -= 1.0
			robot.cell += robot.way
			robot.way = _choose(robot)


## The way a robot takes from its cell. It never turns round by itself.
func _choose(robot: Robot) -> Vector2i:
	var free := maze.open_ways(robot.cell)
	if free.size() > 1:
		free.erase(-robot.way)
	if bold > 0.0:
		return _best(robot, free, mouse.cell, -1)
	if resting():
		robot.rushing = false
		return _best(robot, free, CORNERS[robots.find(robot) % 4], 1)
	match robot.mind:
		Mind.SNIFFER:
			# Follows where the mouse has been, however winding.
			var freshest := _clock - 9.0
			var found := Vector2i.ZERO
			for way in free:
				var when: float = _scent.get(robot.cell + way, -1.0)
				if when > freshest:
					freshest = when
					found = way
			return found if found != Vector2i.ZERO else _best(robot, free, mouse.cell, 1)
		Mind.SPOTTER:
			# Strolls until it sees the mouse down a corridor, then rushes there.
			robot.rushing = false
			for way in free:
				var cell := robot.cell
				while maze.is_open(cell, way):
					cell += way
					if cell == mouse.cell:
						robot.rushing = true
						return way
		Mind.GUARD:
			# Goes round what is left to eat, and leaves it only for a mouse close by.
			if maze.steps(robot.cell, mouse.cell) <= 4:
				return _best(robot, free, mouse.cell, 1)
			if robot.goal == robot.cell or not Maze.inside(robot.goal):
				var left := cheese.keys() if not cheese.is_empty() and rng.randf() < 0.6 else [crumbs.keys()[rng.randi_range(0, crumbs.size() - 1)] / 2] if not crumbs.is_empty() else [START]
				robot.goal = left[rng.randi_range(0, left.size() - 1)]
			return _best(robot, free, robot.goal, 1)
		Mind.HERDER:
			# Waits for the mouse at the far side of the next crossing.
			var ahead := mouse.cell
			var way := mouse.way
			for i in 5:
				if way == Vector2i.ZERO or not maze.is_open(ahead, way):
					break
				ahead += way
				if maze.open_ways(ahead).size() > 2 and i > 0:
					break
			if maze.steps(robot.cell, mouse.cell) <= 2:
				ahead = mouse.cell
			return _best(robot, free, ahead, 1)
	return free[rng.randi_range(0, free.size() - 1)]


## Of these ways, the one that ends nearest to a cell, or farthest from it.
func _best(robot: Robot, free: Array[Vector2i], goal: Vector2i, sign: int) -> Vector2i:
	var found := free[0]
	var least := 9999
	for way in free:
		var steps := maze.steps(robot.cell + way, goal) * sign
		if steps < least:
			least = steps
			found = way
	return found


func _meet() -> void:
	for robot in robots:
		if robot.wait > 0.0:
			continue
		var gap := robot.at().distance_to(mouse.at())
		if bold > 0.0 and gap < TIP:
			tipped += 1
			_add(10 << mini(tipped - 1, 3))
			hud.show_hint("+%d" % (10 << mini(tipped - 1, 3)), 1.2)
			hud.play("hit", 0.9 + tipped * 0.15)
			hud.buzz(30)
			hud.shake(5.0)
			hud.burst(_screen(robot.at()), Color.WHITE, 16)
			robot.cell = DOCK
			robot.way = Vector2i.ZERO
			robot.part = 0.0
			robot.wait = AWAY
		elif bold <= 0.0 and gap < TOUCH:
			lives -= 1
			phase = Phase.CAUGHT
			_wait = 1.1
			hud.play("hit", 0.7)
			hud.buzz(80)
			hud.shake(12.0)
			hud.burst(_screen(mouse.at()), Ui.ACCENT, 24)
			if lives > 0:
				hud.show_hint("%d MORE %s" % [lives, "TRY" if lives == 1 else "TRIES"], 3.0)
			return
		elif bold <= 0.0 and gap < CLOSE:
			robot.near = true
		elif robot.near and gap > CLOSE * 1.6:
			robot.near = false
			if bold <= 0.0:
				nerve = mini(nerve + 1, NERVE)
				_add(ESCAPE * nerve)
				hud.play("good", 1.0 + nerve * 0.12)
				hud.burst(_screen(mouse.at()), Ui.ACCENT, 4 + nerve * 2)
				hud.show_hint("Close! +%d" % (ESCAPE * nerve), 1.5)


func _process(delta: float) -> void:
	if not hud.is_open():
		advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	var room := hud.area()
	if room != _room or _spare != lives:
		_room = room
		_spare = lives
		queue_redraw()
	if mouse.way != Vector2i.ZERO:
		_angle = lerp_angle(_angle, Vector2(mouse.way).angle(), 0.35)
	_show()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _finger < 0:
			_finger = event.index
			_from = event.position
		elif not event.pressed and event.index == _finger:
			_finger = -1
	elif event is InputEventScreenDrag and event.index == _finger:
		# One finger can stay down and draw turn after turn.
		var by: Vector2 = event.position - _from
		if by.length() > SWIPE:
			_from = event.position
			turn(Vector2i(int(signf(by.x)), 0) if absf(by.x) > absf(by.y) else Vector2i(0, int(signf(by.y))))
	else:
		for pair in [["ui_left", Vector2i.LEFT], ["ui_right", Vector2i.RIGHT], ["ui_up", Vector2i.UP], ["ui_down", Vector2i.DOWN]]:
			if event.is_action_pressed(pair[0]):
				turn(pair[1])


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_finger = -1


func _screen(at: Vector2) -> Vector2:
	return _stage.project(_stage.spot(at))


## For the hand in shared/ghost.gd.
func show_how() -> Array:
	var at := _screen(mouse.at())
	for way: Vector2i in [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]:
		if maze.is_open(Vector2i(mouse.at().round()), way):
			return [PackedVector2Array([at, at + Vector2(way) * 190.0])]
	return []


## Tries left, level with the score.
func _draw() -> void:
	for i in LIVES:
		var at := Vector2(hud.area().end.x - 24.0 - i * 44.0, hud.area().position.y - 70.0)
		if i < lives:
			Figures.mouse(self, Figures.place(at, -PI / 2.0, 52.0), Ui.ACCENT)
		else:
			Shapes.ring(self, at, 9.0, 0.3, Ui.DIM)


## The pieces of an unfinished game.
func resumed() -> void:
	for machine in _machines:
		if machine != null:
			machine.queue_free()
	_machines.clear()
	_minds.clear()
	_furnish()


## Walls, crumbs and cheese of a new maze.
func _furnish() -> void:
	for node in _things:
		node.queue_free()
	_things.clear()
	_stage.build(Maze.SIZE, {})
	var ends := PackedVector2Array()
	for y in Maze.SIZE.y:
		for x in Maze.SIZE.x:
			for way: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				var here := Vector2i(x, y)
				if Maze.inside(here + way) and not maze.is_open(here, way):
					var middle := Vector2(here) + Vector2(0.5, 0.5) + Vector2(way) * 0.5
					var along := Vector2(way.y, way.x) * 0.5
					ends.append_array([middle - along, middle + along])
	_things.append(_stage.rails(ends))
	_grains = MultiMeshInstance3D.new()
	_grains.multimesh = MultiMesh.new()
	_grains.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	var grain := SphereMesh.new()
	grain.radius = 0.075
	grain.height = 0.12
	grain.radial_segments = 8
	grain.rings = 4
	_grains.multimesh.mesh = grain
	_grains.multimesh.instance_count = crumbs.size()
	_grains.material_override = _crumb
	_grains.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(_grains)
	_things.append(_grains)
	_pieces.clear()
	for cell: Vector2i in cheese:
		var piece := _stage.put(_wedge, _gold)
		piece.position = _stage.spot(cell)
		_stage.halo(piece, 1.3, Ui.ACCENT)
		_pieces[cell] = piece
		_things.append(piece)
	_food_changed = true


func _models() -> void:
	# A wedge of cheese with holes.
	var wedge := Clay.new()
	wedge.slab(PackedVector2Array([Vector2(-0.30, 0.20), Vector2(0.30, 0.02), Vector2(-0.30, -0.24)]), 0.03, 0.27, Color.WHITE)
	for hole: Vector3 in [Vector3(-0.17, 0.27, 0.06), Vector3(0.04, 0.27, 0.0), Vector3(-0.16, 0.27, -0.11), Vector3(-0.12, 0.15, 0.165), Vector3(0.10, 0.17, 0.09)]:
		wedge.ball(hole, Vector3(0.055, 0.03, 0.055) if hole.y > 0.2 else Vector3(0.05, 0.05, 0.03), Color(0.25, 0.25, 0.25))
	_wedge = wedge.mesh()
	_gold = Stage.paint(Ui.ACCENT, 0.05, 0.5)
	_gold.set_shader_parameter("glow", Ui.ACCENT.darkened(0.7))
	_crumb = Stage.paint(Color(0.9, 0.9, 0.9), 0.0, 0.9)
	var berries := Clay.new()
	for i in 3:
		var way := Vector2.UP.rotated(TAU * i / 3.0) * 0.14
		berries.ball(Vector3(way.x, 0.17, way.y), Vector3.ONE * 0.16, Color.WHITE)
	_prize = _stage.put(berries.mesh(), _gold)
	_prize.position = _stage.spot(Vector2(DOCK)) + Vector3(0, 0.06, 0)
	_stage.halo(_prize, 1.6, Ui.ACCENT)
	var dock := Clay.new()
	dock.box(Vector3(0, 0.01, 0), Vector3(0.78, 0.07, 0.78), 0.025, Color.WHITE)
	_stage.put(dock.mesh(), Stage.paint(Color(0.30, 0.30, 0.30), 0.3, 0.5)).position = _stage.spot(Vector2(DOCK))


func _show() -> void:
	_stage.fit(hud.area(), get_viewport_rect().size)
	var last := nearly()
	if _food_changed:
		_food_changed = false
		var shown := 0
		for place: Vector2i in crumbs:
			_grains.multimesh.set_instance_transform(shown, Transform3D(Basis.from_scale(Vector3.ONE * (1.6 if last else 1.0)), _stage.spot(Vector2(place) / 2.0) + Vector3(0, 0.05, 0)))
			shown += 1
		_grains.multimesh.visible_instance_count = shown
		_crumb.set_shader_parameter("glow", Ui.ACCENT.darkened(0.1) if last else Color(0.42, 0.42, 0.42))
		for cell: Vector2i in _pieces:
			_pieces[cell].visible = cheese.has(cell)
	_prize.visible = treat > 0.0 and (treat > 3.0 or fmod(treat, 0.4) > 0.15)
	for i in robots.size():
		_robot(i)
	for i in range(robots.size(), _machines.size()):
		_machines[i].hide()
	_me.visible = not (phase == Phase.OVER or phase == Phase.CAUGHT and fmod(_wait, 0.24) > 0.12)
	_me.position = _stage.spot(mouse.at())
	_me.pose(_angle, sin(_clock * 18.0) if mouse.way != Vector2i.ZERO else 0.0)
	_brave.visible = bold > 0.0


func _robot(i: int) -> void:
	var robot := robots[i]
	while _machines.size() <= i:
		_machines.append(null)
		_minds.append(-1)
	if _minds[i] != robot.mind:
		if _machines[i] != null:
			_machines[i].queue_free()
		_machines[i] = Machine.new()
		_stage.add_child(_machines[i])
		_machines[i].setup(_stage, robot.mind)
		_minds[i] = robot.mind
	var machine := _machines[i]
	var at := robot.at()
	var weak := bold > 0.0 and robot.wait <= 0.0
	if robot.wait > 0.0:
		var others := robots.filter(func(other: Robot) -> bool: return other.wait > 0.0)
		at.x += (others.find(robot) - (others.size() - 1) / 2.0) * 0.5
	var tone := 1.15
	if weak:
		# Blinks before it is itself again, and shakes until then.
		tone = 0.75 if bold > 1.6 or fmod(bold, 0.32) > 0.16 else 1.15
		at.x += sin(_clock * 40.0) * 0.03
	elif resting():
		tone = 0.8
	machine.show()
	machine.position = _stage.spot(at)
	machine.scale = Vector3.ONE * (1.0 if robot.wait <= 0.0 else 0.55)
	machine.pose(Vector2(robot.way), tone, weak, robot.rushing and not weak, 0.0 if weak or robot.wait > 0.0 else _clock * (22.0 if robot.rushing else 11.0))
