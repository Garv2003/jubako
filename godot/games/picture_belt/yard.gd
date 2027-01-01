extends RefCounted
## Blocks, carts and the belt for the lamp stage.

const Stage := preload("res://shared/stage/lamp_stage.gd")
const Clay := preload("res://shared/stage/clay.gd")
const LEAN := -0.75
const HIGH := 0.34  # of a block, when it is one wide
const BLACK := Color(0.04, 0.04, 0.04)


static func block() -> ArrayMesh:
	var it := Clay.new()
	it.box(Vector3(0, HIGH / 2.0, 0), Vector3(1.0, HIGH, 1.11), 0.09, Color.WHITE)  # looks square from above
	return it.mesh()


## Its front is a square of one, at z = 0, for the sign and the number.
static func cart() -> ArrayMesh:
	var it := Clay.new()
	for x: float in [-0.27, 0.27]:
		it.wheel(Vector3(x, 0.05, 0.02), 0.13, 0.12, BLACK)
		it.wheel(Vector3(x, 0.05, 0.07), 0.07, 0.07, Color(0.75, 0.75, 0.75))
	it.box(Vector3(0, 0.60, -0.34), Vector3(1.0, 1.0, 0.68), 0.10, Color(0.50, 0.50, 0.50))
	it.box(Vector3(0, 0.59, -0.01), Vector3(0.90, 0.90, 0.05), 0.024, Color.WHITE)
	it.box(Vector3(0, 1.10, -0.34), Vector3(0.84, 0.03, 0.48), 0.0, BLACK)
	for x: float in [-0.455, 0.455]:
		for y: float in [0.16, 1.03]:
			it.ball(Vector3(x, y, 0.0), Vector3(0.028, 0.028, 0.02), Color(0.15, 0.15, 0.15))
	return it.mesh()


class Carts:
	var _stage: Stage
	var _node: MultiMeshInstance3D

	func _init(stage: Stage, most: int) -> void:
		_stage = stage
		var skin := Stage.paint(Color.WHITE, 0.1, 0.5, true)
		skin.set_shader_parameter("spots", 0.1)
		skin.set_shader_parameter("shine", 0.32)
		_node = stage.copies(load("res://games/picture_belt/yard.gd").cart(), skin, most)

	## `list` has [middle on the screen, side, colour].
	func show(list: Array) -> void:
		for i in list.size():
			var size: float = list[i][1] / _stage.tile_px()
			_node.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, LEAN).scaled(Vector3.ONE * size), _stage.under(list[i][0] + Vector2(0, list[i][1] * 0.55))))
			_node.multimesh.set_instance_color(i, list[i][2])
		_node.multimesh.visible_instance_count = list.size()


class Blocks:
	var _stage: Stage
	var _node: MultiMeshInstance3D

	func _init(stage: Stage, most: int) -> void:
		_stage = stage
		var skin := Stage.paint(Color.WHITE, 0.35, 0.6, true)
		skin.set_shader_parameter("spots", 0.15)
		skin.set_shader_parameter("shine", 0.42)
		_node = stage.copies(load("res://games/picture_belt/yard.gd").block(), skin, most)

	## `list` has [middle of the top on the screen, side, colour].
	func show(list: Array) -> void:
		for i in list.size():
			var size: float = list[i][1] / _stage.tile_px()
			_node.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), _stage.under(list[i][0] + Vector2(0, HIGH * list[i][1] * cos(Stage.TILT)))))
			_node.multimesh.set_instance_color(i, list[i][2])
		_node.multimesh.visible_instance_count = list.size()


## Rubber on rollers, round a hole of `inner` tiles, `wide` across.
static func belt(inner: Vector2, wide: float) -> ArrayMesh:
	var it := Clay.new()
	var rubber := Color(0.13, 0.13, 0.13)
	var steel := Color(0.55, 0.55, 0.55)
	var deep := wide * 1.11
	var far := inner / 2.0 + Vector2(wide, deep)
	for side: float in [-1.0, 1.0]:
		it.box(Vector3(0, 0.05, side * (inner.y / 2.0 + deep / 2.0)), Vector3(inner.x + wide * 2.0, 0.10, deep * 0.84), 0.0, rubber)
		it.box(Vector3(side * (inner.x / 2.0 + wide / 2.0), 0.052, 0), Vector3(wide * 0.84, 0.10, inner.y), 0.0, rubber)
		it.box(Vector3(0, 0.09, side * (far.y - 0.03)), Vector3(far.x * 2.0, 0.18, 0.07), 0.024, steel)
		it.box(Vector3(side * (far.x - 0.03), 0.09, 0), Vector3(0.07, 0.18, far.y * 2.0), 0.024, steel)
		it.box(Vector3(0, 0.07, side * (inner.y / 2.0 + 0.04)), Vector3(inner.x + 0.1, 0.14, 0.05), 0.0, steel)
		it.box(Vector3(side * (inner.x / 2.0 + 0.04), 0.07, 0), Vector3(0.05, 0.14, inner.y + 0.1), 0.0, steel)
		for i in 15:
			var along := (i - 7) / 7.5
			it.box(Vector3(along * inner.x / 2.0, 0.104, side * (inner.y / 2.0 + deep / 2.0)), Vector3(0.03, 0.01, deep * 0.80), 0.0, Color(0.06, 0.06, 0.06))
			it.box(Vector3(side * (inner.x / 2.0 + wide / 2.0), 0.106, along * inner.y / 2.0), Vector3(wide * 0.80, 0.01, 0.03), 0.0, Color(0.06, 0.06, 0.06))
	return it.mesh()


static func pad() -> ArrayMesh:
	var it := Clay.new()
	it.box(Vector3(0, 0.04, 0), Vector3(1.10, 0.08, 0.50), 0.03, Color(0.50, 0.50, 0.50))
	it.box(Vector3(0, 0.085, 0), Vector3(0.92, 0.01, 0.34), 0.0, Color(0.10, 0.10, 0.10))
	return it.mesh()
