extends RefCounted
## People, buses and the kerb for the lamp stage. Everybody leans back, so that
## from above one sees faces and the plate each holds, where the sign goes.

const Stage := preload("res://shared/stage/lamp_stage.gd")
const Clay := preload("res://shared/stage/clay.gd")
const LEAN := -0.75
const KINDS := 6
const BLACK := Color(0.03, 0.03, 0.03)


static func person(kind: int) -> ArrayMesh:
	var it := Clay.new()
	it.smooth = 0.7
	var skin := Color(0.84, 0.84, 0.84)
	var coat := Color.WHITE * ([0.50, 0.34, 0.62, 0.42, 0.30, 0.56][kind] as float)
	coat.a = 1.0
	var dark := coat.darkened(0.55)
	for side: float in [-1.0, 1.0]:
		it.pill(Vector3(0.10 * side, 0.06, 0), Vector3(0.10 * side, 0.18, 0), 0.075, dark)
		it.ball(Vector3(0.10 * side, 0.03, 0.05), Vector3(0.09, 0.05, 0.12), BLACK)
		it.pill(Vector3(0.24 * side, 0.52, 0), Vector3(0.29 * side, 0.32, 0.14), 0.065, coat)
		it.ball(Vector3(0.27 * side, 0.30, 0.20), Vector3.ONE * 0.062, skin)
		it.ball(Vector3(0.085 * side, 0.83, 0.20), Vector3(0.030, 0.040, 0.02), BLACK)
		it.ball(Vector3(0.14 * side, 0.76, 0.18), Vector3(0.039, 0.025, 0.02), skin.darkened(0.2))
	it.ball(Vector3(0, 0.38, 0), Vector3(0.27, 0.27, 0.20), coat)
	it.box(Vector3(0, 0.34, 0.20), Vector3(0.50, 0.44, 0.04), 0.0, Color(0.25, 0.25, 0.25))
	it.box(Vector3(0, 0.34, 0.215), Vector3(0.46, 0.40, 0.04), 0.0, Color.WHITE)
	it.ball(Vector3(0, 0.82, 0), Vector3(0.235, 0.225, 0.21), skin)
	it.ball(Vector3(0, 0.79, 0.21), Vector3(0.032, 0.026, 0.03), skin.darkened(0.15))
	it.pill(Vector3(-0.035, 0.725, 0.19), Vector3(0.035, 0.725, 0.19), 0.012, BLACK)
	match kind:
		0:  # a woolly hat
			it.ball(Vector3(0, 0.95, -0.02), Vector3(0.24, 0.15, 0.22), Color(0.28, 0.28, 0.28))
			it.hoop(Vector3(0, 0.90, -0.01), 0.215, 0.04, Color(0.75, 0.75, 0.75))
			it.ball(Vector3(0, 1.10, -0.02), Vector3.ONE * 0.065, Color.WHITE)
		1:  # long hair
			it.ball(Vector3(0, 0.90, -0.06), Vector3(0.265, 0.20, 0.21), BLACK)
			for side: float in [-1.0, 1.0]:
				it.pill(Vector3(0.22 * side, 0.88, -0.03), Vector3(0.25 * side, 0.60, -0.02), 0.07, BLACK)
			it.ball(Vector3(0.15, 1.02, 0.06), Vector3(0.06, 0.05, 0.04), Color.WHITE)
		2:  # a cap
			it.ball(Vector3(0, 0.94, -0.01), Vector3(0.24, 0.14, 0.22), Color(0.15, 0.15, 0.15))
			it.ball(Vector3(0, 0.91, 0.20), Vector3(0.17, 0.025, 0.13), Color(0.15, 0.15, 0.15))
		3:  # glasses and little hair
			for side: float in [-1.0, 1.0]:
				it.ball(Vector3(0.21 * side, 0.86, -0.04), Vector3(0.07, 0.09, 0.12), Color(0.5, 0.5, 0.5))
				it.box(Vector3(0.09 * side, 0.83, 0.225), Vector3(0.13, 0.11, 0.01), 0.0, Color(0.22, 0.22, 0.22))
				it.box(Vector3(0.09 * side, 0.835, 0.232), Vector3(0.09, 0.07, 0.01), 0.0, Color(0.9, 0.9, 0.9))
				it.ball(Vector3(0.09 * side, 0.83, 0.238), Vector3(0.022, 0.028, 0.01), BLACK)
		4:  # a bun
			it.ball(Vector3(0, 0.93, -0.05), Vector3(0.25, 0.165, 0.20), Color(0.62, 0.62, 0.62))
			it.ball(Vector3(0, 1.10, -0.05), Vector3(0.10, 0.09, 0.10), Color(0.62, 0.62, 0.62))
		5:  # a round hat with a band
			it.disc(Vector3(0, 0.95, 0), 0.32, 0.03, Color(0.22, 0.22, 0.22))
			it.ball(Vector3(0, 1.00, 0), Vector3(0.19, 0.14, 0.18), Color(0.22, 0.22, 0.22))
			it.hoop(Vector3(0, 0.98, 0), 0.185, 0.025, Color(0.8, 0.8, 0.8))
	return it.mesh()


## Everybody of one place: a lot of them, in six draw calls.
class People:
	var _stage: Stage
	var _kinds: Array[MultiMeshInstance3D] = []

	func _init(stage: Stage, most: int) -> void:
		_stage = stage
		var skin := Stage.paint(Color.WHITE, 0.05, 0.6, true)
		skin.set_shader_parameter("spots", 0.0)
		skin.set_shader_parameter("shine", 0.3)
		for kind in KINDS:
			_kinds.append(stage.copies(load("res://games/bus_queue/street.gd").person(kind), skin, most))

	## `list` has [middle on the screen, sign, colour, who], `side` is their room.
	func show(list: Array, side: float) -> void:
		var counts := PackedInt32Array()
		counts.resize(KINDS)
		var size := side * 0.82 / _stage.tile_px()
		var turn := Basis(Vector3.RIGHT, LEAN).scaled(Vector3.ONE * size)
		for one in list:
			var kind: int = posmod(one[3], KINDS)
			var many := _kinds[kind].multimesh
			many.set_instance_transform(counts[kind], Transform3D(turn, _stage.under(one[0] + Vector2(0, side * 0.40))))
			many.set_instance_color(counts[kind], one[2])
			counts[kind] += 1
		for kind in KINDS:
			_kinds[kind].multimesh.visible_instance_count = counts[kind]


## In hundreds of units on the screen: 3.8 long, 1.28 high, its side at z = 0.
class Bus extends Node3D:
	var heads: Array[Node3D] = []
	var _stage: Stage

	func setup(stage: Stage, ink: Color, seats: int) -> void:
		_stage = stage
		var skin := Stage.paint(Color.WHITE, 0.0, 0.3, true)
		skin.set_shader_parameter("spots", 0.06)
		skin.set_shader_parameter("shine", 0.28)
		var it := Clay.new()
		it.box(Vector3(1.9, 0.74, -0.45), Vector3(3.8, 1.16, 0.9), 0.16, ink)
		it.box(Vector3(1.9, 1.36, -0.45), Vector3(3.4, 0.10, 0.74), 0.045, ink.darkened(0.3))
		it.box(Vector3(1.9, 0.24, 0.005), Vector3(3.7, 0.12, 0.05), 0.0, ink.darkened(0.5))
		it.box(Vector3(2.37, 0.48, 0.005), Vector3(2.5, 0.03, 0.03), 0.0, ink.lightened(0.5))
		for i in seats:
			it.box(Vector3(1.58 + i * 0.78, 0.86, 0.0), Vector3(0.70, 0.62, 0.05), 0.024, ink.darkened(0.45))
			it.box(Vector3(1.58 + i * 0.78, 0.86, 0.015), Vector3(0.60, 0.52, 0.05), 0.024, Color(0.05, 0.05, 0.05))
		for x: float in [0.10, 3.70]:
			it.ball(Vector3(x, 0.42, 0.0), Vector3(0.07, 0.07, 0.05), Color.WHITE)
		for x: float in [0.90, 2.90]:
			it.wheel(Vector3(x, 0.16, 0.0), 0.26, 0.14, BLACK)
			it.wheel(Vector3(x, 0.16, 0.05), 0.15, 0.10, Color(0.8, 0.8, 0.8))
			it.wheel(Vector3(x, 0.16, 0.09), 0.05, 0.06, BLACK)
		it.wheel(Vector3(0.68, 0.79, 0.01), 0.50, 0.06, ink.darkened(0.45))
		it.wheel(Vector3(0.68, 0.79, 0.03), 0.46, 0.06, Color(0.02, 0.02, 0.02))
		var turn := Node3D.new()
		turn.rotation.x = LEAN
		add_child(turn)
		stage.put(it.mesh(), skin, turn)
		var head := Clay.new()
		head.ball(Vector3(0, 0.08, 0), Vector3(0.15, 0.15, 0.06), Color(0.9, 0.9, 0.9))
		head.ball(Vector3(0, -0.17, 0), Vector3(0.22, 0.10, 0.05), Color(0.6, 0.6, 0.6))
		for side: float in [-1.0, 1.0]:
			head.ball(Vector3(0.05 * side, 0.09, 0.055), Vector3(0.02, 0.028, 0.012), BLACK)
		var mesh := head.mesh()
		for i in seats:
			var one := stage.put(mesh, skin, turn)
			one.position = Vector3(1.58 + i * 0.78, 0.84, 0.05)
			heads.append(one)

	## `box` is its side on the screen.
	func park(box: Rect2, seated: int) -> void:
		position = _stage.under(Vector2(box.position.x, box.end.y))
		scale = Vector3.ONE * box.size.x / 3.8 / _stage.tile_px()
		for i in heads.size():
			heads[i].visible = i < seated


## A flower tub in the way.
static func tub() -> ArrayMesh:
	var it := Clay.new()
	it.box(Vector3(0, 0.20, 0), Vector3(0.72, 0.40, 0.72), 0.06, Color(0.34, 0.34, 0.34))
	it.box(Vector3(0, 0.40, 0), Vector3(0.60, 0.04, 0.60), 0.0, Color(0.06, 0.06, 0.06))
	for i in 7:
		var way := Vector2.from_angle(TAU * i / 7.0) * (0.17 if i else 0.0)
		it.ball(Vector3(way.x, 0.45, way.y), Vector3(0.14, 0.10, 0.14), Color(0.10, 0.10, 0.10))
		for k in 7:
			var out := Vector2.from_angle(TAU * (k + i * 0.3) / 7.0)
			it.blade(Vector3(way.x, 0.50, way.y), Vector3(way.x + out.x * 0.16, 0.66, way.y + out.y * 0.16), 0.09, Color(0.55, 0.55, 0.55) if k % 2 else Color(0.36, 0.36, 0.36))
	return it.mesh()


static func stool() -> ArrayMesh:
	var it := Clay.new()
	it.box(Vector3(0, 0.14, 0), Vector3(1.0, 0.10, 0.44), 0.035, Color(0.62, 0.62, 0.62))
	for x: float in [-0.38, 0.38]:
		it.box(Vector3(x, 0.05, 0), Vector3(0.08, 0.12, 0.34), 0.0, Color(0.2, 0.2, 0.2))
	return it.mesh()
