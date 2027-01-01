extends Node2D
## Long Tail: a smooth ribbon that never stops and grows with every dot. Circle
## a dot before eating it and it pays five times as much, but the circle is
## made of your own tail. Every eighth dot cuts the tail short. When it was
## circled first, the piece falls apart into small bites.

signal exit_requested

const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Stage := preload("res://shared/stage/lamp_stage.gd")
const Clay := preload("res://shared/stage/clay.gd")
const Snake := preload("res://games/long_tail/snake.gd")

const FIELD := Vector2(9.0, 12.4)
const TILE := 8.0 / 9.0  # stones to a unit: the field is then 8 by 11 of them
const WIDTH := 0.46
const GAP := 0.1  # between two points of the tail
const NECK := 13  # points behind the head that can not be hit
const TURN := 0.8  # tightest turning radius
const START_SPEED := 2.2
const MAX_SPEED := 4.8
const START_LENGTH := 2.0
const REACH := 0.62  # how close the head must come to eat
const LOOP := TAU * 0.92
const LOOP_WORTH := 5
const CUTS := 8  # every so many dots, one cuts the tail
const BITE_TIME := 7.0  # seconds the bites stay
const TIP := 0.1  # share of the tail, at its end, that does no harm
const DOT_EDGE := 1.7  # dots stay this far from walls, so all can be circled

var rng := RandomNumberGenerator.new()
var head := Vector2.ZERO
var angle := 0.0
var tail := PackedVector2Array()  # oldest point first
var length := START_LENGTH
var dot := Vector2.ZERO
var turned := 0.0  # signed angle travelled around the dot
var looped := false
var eaten := 0
var loops := 0
var score := 0
var over := false

var hud := Hud.new()

var bites := PackedVector2Array()
var bite_time := 0.0
var _bitten := 0
var _grow := 0.0
var _danger := 0.0
var _finger := -1
var _aim := Vector2.ZERO
var _time := 0.0
var _loop_from := 0.0
var _laid := 0  # points of the tail there have ever been
var _drawn := [-1, -1]
var _stage := Stage.new()
var _snake := Snake.new()
var _berry := Node3D.new()
var _crumbs: MultiMeshInstance3D


func _ready() -> void:
	hud.setup(self, "long_tail", "LONG TAIL", "HOLD WHERE THE RIBBON SHOULD GO")
	_furnish()
	restart()


func restart() -> void:
	head = Vector2(FIELD.x / 2.0, FIELD.y * 0.7)
	angle = -PI / 2
	length = START_LENGTH
	tail.clear()
	for i in range(int(START_LENGTH / GAP), -1, -1):
		tail.append(head + Vector2(0, i * GAP))
	_laid = tail.size()
	_grow = 0.0
	bites.clear()
	bite_time = 0.0
	eaten = 0
	loops = 0
	score = 0
	over = false
	_danger = 0.0
	_finger = -1
	_time = 0.0
	hud.score(0)
	_place_dot()


func speed() -> float:
	return minf(START_SPEED + eaten * 0.055, MAX_SPEED)


## Seconds the ribbon waits at a wall or its tail before the run ends. Turning
## away in time saves it. Long at first, so newcomers get to know the turning.
func grace() -> float:
	return 2.0 if eaten < 3 else maxf(0.8 - (eaten - 3) * 0.05, 0.2)


## True when the dot on the field cuts the tail.
func cuts() -> bool:
	return eaten % CUTS == CUTS - 1


## Worth of the dot right now.
func worth() -> int:
	return LOOP_WORTH if looped else 1


func _place_dot() -> void:
	var best := Vector2.ZERO
	var top := -INF
	for i in 24:
		var at := Vector2(
			rng.randf_range(DOT_EDGE, FIELD.x - DOT_EDGE), rng.randf_range(DOT_EDGE, FIELD.y - DOT_EDGE)
		)
		var room := 9.0
		for j in range(0, tail.size(), 4):
			room = minf(room, at.distance_to(tail[j]))
		room = minf(room, 1.6)
		var value := room - (2.0 if at.distance_to(head) < 2.6 else 0.0)
		if value > top:
			top = value
			best = at
		if value >= 1.6:
			break
	dot = best
	turned = 0.0
	looped = false
	_loop_from = (head - dot).angle()


func touches(at: Vector2, last: int) -> bool:
	# The head may overlap a wall by a third of its width.
	var edge := WIDTH * 0.17
	if at.x < edge or at.y < edge or at.x > FIELD.x - edge or at.y > FIELD.y - edge:
		return true
	var near := WIDTH * 0.7
	for i in range(int(tail.size() * TIP), last):
		if tail[i].distance_squared_to(at) < near * near:
			return true
	return false


## `turn` is -1..1, from full left to full right.
func advance(delta: float, turn: float) -> void:
	if over:
		return
	_time += delta
	angle = wrapf(angle + clampf(turn, -1, 1) * speed() / TURN * delta, -PI, PI)
	var before := (head - dot).angle()
	var to := head + Vector2.from_angle(angle) * speed() * delta

	if touches(to, tail.size() - NECK):
		if _danger == 0.0:
			hud.play("tick", 0.6)
		_danger += delta
		if _danger >= grace():
			over = true
			hud.shake(12)
			hud.burst(to_screen(head), Color.WHITE, 24)
			hud.finish(score)
		return
	_danger = 0.0
	head = to

	if head.distance_to(tail[-1]) >= GAP:
		tail.append(head)
		_laid += 1
		if _grow > 0.0:
			_grow -= GAP
			length += GAP
		while tail.size() * GAP > length:
			tail.remove_at(0)

	_bite(delta)
	turned += angle_difference(before, (head - dot).angle())
	if not looped and absf(turned) >= LOOP:
		looped = true
		hud.play("good", 1.3)
		hud.buzz(8)
		if loops == 0:
			hud.show_hint("Circled! Now it pays 5", 3.0)
	if head.distance_to(dot) < REACH:
		_eat()


func _bite(delta: float) -> void:
	if bites.is_empty():
		return
	bite_time -= delta
	if bite_time <= 0.0:
		bites.clear()
		return
	for i in range(bites.size() - 1, -1, -1):
		if head.distance_to(bites[i]) < REACH:
			hud.burst(to_screen(bites[i]), Ui.ACCENT, 5)
			bites.remove_at(i)
			_bitten += 1
			score += 1
			hud.score(score)
			hud.play("tick", 1.0 + minf(_bitten * 0.08, 0.9))


## The oldest third of the tail comes off and turns into bites if the dot was circled.
func _cut(feast: bool) -> void:
	var off := tail.size() / 3
	bites.clear()
	_bitten = 0
	bite_time = BITE_TIME
	for i in range(2, off, 9):
		if feast:
			bites.append(tail[i])
		hud.burst(to_screen(tail[i]), Color.WHITE, 3)
	tail = tail.slice(off)
	length = tail.size() * GAP
	hud.play("whoosh")
	hud.show_hint("Snip! Eat the pieces" if feast else "Snip! Circle it first, and you can eat the pieces", 3.0)


func _eat() -> void:
	var cut := cuts()
	var was_looped := looped
	score += worth()
	eaten += 1
	loops += int(looped)
	_grow += 1.0 if looped else 0.7
	hud.score(score)
	hud.play("great" if looped else "good", 1.0 + minf(eaten * 0.02, 0.8))
	hud.burst(to_screen(dot), Ui.ACCENT, 20 if looped else 8)
	hud.buzz()
	if cut:
		_cut(was_looped)
	elif eaten in [2, 6, 11] and loops == 0:
		hud.show_hint("CIRCLE A DOT FIRST FOR 5 POINTS", 5.0)
	_place_dot()


## How hard to turn to face a point.
func turn_to(point: Vector2) -> float:
	return clampf(angle_difference(angle, (point - head).angle()) * 3.0, -1.0, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _finger == -1:
			_finger = event.index
			_aim = event.position
		elif not event.pressed and event.index == _finger:
			_finger = -1
	elif event is InputEventScreenDrag and event.index == _finger:
		_aim = event.position


func _process(delta: float) -> void:
	var turn := Input.get_axis("ui_left", "ui_right")
	if turn == 0.0 and _finger != -1:
		var point := _stage.floor_2d(1.0 / TILE).affine_inverse() * _aim
		# Right under the finger the ribbon goes straight on.
		if point.distance_to(head) > 0.5:
			turn = turn_to(point)
	advance(minf(delta, 0.033), turn)
	refresh()


func _furnish() -> void:
	_stage.flat = true
	_stage.trim = -0.1
	add_child(_stage)
	_stage.build(Vector2i((FIELD * TILE).round()), {})
	_stage.add_child(_snake)
	_snake.setup(_stage, Ui.ACCENT, WIDTH * TILE)
	_stage.add_child(_berry)
	_stage.contact(_berry, 0.9)
	_stage.halo(_berry, 1.7, Ui.ACCENT)
	var skin := Stage.paint(Color.WHITE, 0.0, 0.25, true)
	skin.set_shader_parameter("spots", 0.0)
	skin.set_shader_parameter("shine", 0.45)
	var fruit := Clay.new()
	fruit.ball(Vector3(0, 0.25, 0), Vector3(0.27, 0.25, 0.27), Ui.ACCENT)
	fruit.pill(Vector3(0, 0.46, 0), Vector3(0.05, 0.60, 0), 0.025, Color(0.5, 0.5, 0.5))
	for side: float in [-1.0, 1.0]:
		fruit.ball(Vector3(0.11 * side, 0.52, 0.02), Vector3(0.11, 0.025, 0.06), Color(0.85, 0.85, 0.85))
	fruit.ball(Vector3(-0.11, 0.42, 0.06), Vector3(0.05, 0.03, 0.05), Color.WHITE)
	_stage.put(fruit.mesh(), skin, _berry)
	var crumb := Clay.new()
	crumb.ball(Vector3(0, 0.18, 0), Vector3(0.19, 0.18, 0.19), Ui.ACCENT)
	_crumbs = _stage.many(crumb.mesh(), skin, [])
	_crumbs.multimesh.instance_count = 80
	_crumbs.custom_aabb = AABB(Vector3(-20, -1, -20), Vector3(40, 3, 40))


## A place on the field, on the stage.
func _on(at: Vector2) -> Vector3:
	return _stage.spot(at * TILE - Vector2(0.5, 0.5))


func refresh() -> void:
	_stage.fit(hud.area(), get_viewport_rect().size)
	if _drawn != [_laid, tail.size()]:
		_drawn = [_laid, tail.size()]
		var line := PackedVector3Array()
		for at in tail:
			line.append(_on(at))
		_snake.lay(line, _laid)
	_snake.look(_on(head), angle, clampf(sin(_time * 3.0) * 3.0 - 1.8, 0.0, 1.0))
	_berry.position = _on(dot)
	_berry.rotation.y = _time * 0.8
	_berry.scale = Vector3.ONE * TILE * (1.25 + 0.08 * sin(_time * 8.0) if looped else 1.0)
	var left := clampf(bite_time, 0.0, 1.0)
	_crumbs.multimesh.visible_instance_count = mini(bites.size(), 80)
	for i in mini(bites.size(), 80):
		_crumbs.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * maxf(0.05, left)), _on(bites[i])))
	queue_redraw()


func to_screen(at: Vector2) -> Vector2:
	return _stage.project(_on(at))


## For the hand in shared/ghost.gd.
func show_how() -> Array:
	return [PackedVector2Array([to_screen(head + Vector2.from_angle(angle)), to_screen(dot)])]


## What lies flat on the floor: the circle to make, and the edge when it is touched.
func _draw() -> void:
	draw_set_transform_matrix(_stage.floor_2d(1.0 / TILE))
	if _danger > 0.0:
		draw_rect(Rect2(Vector2.ZERO, FIELD), Color.WHITE, false, 0.09)
	if looped:
		draw_arc(dot, 0.62, 0.0, TAU, 48, Ui.ACCENT, 0.1, true)
	else:
		draw_arc(dot, 0.62, 0.0, TAU, 48, Color(0.55, 0.55, 0.55), 0.05, true)
		if absf(turned) > 0.3:
			# The part of the circle already made.
			draw_arc(dot, 0.62, _loop_from, _loop_from + turned, 40, Color.BLACK, 0.2, true)
			draw_arc(dot, 0.62, _loop_from, _loop_from + turned, 40, Ui.ACCENT, 0.1, true)
	if cuts():
		# A cross over it tells it from the others.
		draw_set_transform_matrix(Transform2D(0.0, Vector2.ONE * _stage.tile_px() * TILE, 0.0, _stage.project(_on(dot) + Vector3(0, 0.3, 0))))
		for way: Vector2 in [Vector2(0.3, 0.3), Vector2(0.3, -0.3)]:
			draw_line(-way, way, Color.BLACK, 0.17, true)
			draw_line(-way * 0.9, way * 0.9, Color.WHITE, 0.08, true)
