extends RefCounted
## The night garden: the big shy bud, the firefly, and the grass it lights up.

const Stage := preload("res://shared/stage/lamp_stage.gd")
const Clay := preload("res://shared/stage/clay.gd")
const BLACK := Color(0.02, 0.02, 0.02)


static func grass(stage: Stage, wide: Vector2, count: int) -> void:
	var it := Clay.new()
	for i in 6:
		var way := Vector2.from_angle(TAU * i / 6.0 + 0.4)
		it.blade(Vector3(way.x * 0.03, 0, way.y * 0.03), Vector3(way.x * 0.20, 0.24 + 0.08 * (i % 3), way.y * 0.20), 0.05, Color.WHITE if i % 2 else Color(0.7, 0.7, 0.7))
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var node := stage.many(it.mesh(), Stage.paint(Color(0.30, 0.30, 0.30), 0.0, 0.9), [])
	node.multimesh.instance_count = count
	for i in count:
		var size := rng.randf_range(0.6, 1.3)
		node.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), Vector3(rng.randf_range(-0.5, 0.5) * wide.x, 0, rng.randf_range(-0.5, 0.5) * wide.y)))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


class Bud extends Node3D:
	var petals: Array[MeshInstance3D] = []
	var _lit: ShaderMaterial
	var _dark := Stage.paint(Color(0.46, 0.46, 0.46), 0.25, 0.6, true)
	var _eyes: MeshInstance3D
	var _glad: MeshInstance3D
	var _halo: MeshInstance3D

	func setup(stage: Stage, ink: Color, count: int) -> void:
		stage.contact(self, 3.2)
		_halo = stage.halo(self, 5.0, ink)
		_lit = Stage.paint(ink, 0.2, 0.4, true)
		_lit.set_shader_parameter("spots", 0.2)
		_lit.set_shader_parameter("shine", 0.75)
		_dark.set_shader_parameter("shine", 0.35)
		var green := Clay.new()
		for i in 5:
			var way := Vector3(1, 0, 0).rotated(Vector3.UP, TAU * i / 5.0 + 0.3)
			green.turned_ball(way * 1.15 + Vector3(0, 0.07, 0), Vector3(0.62, 0.05, 0.24), TAU * i / 5.0 + 0.3, Color(0.20, 0.20, 0.20))
			green.pill(way * 0.6 + Vector3(0, 0.12, 0), way * 1.6 + Vector3(0, 0.10, 0), 0.02, Color(0.42, 0.42, 0.42))
		var leaves := Stage.paint(Color.WHITE, 0.2, 0.7, true)
		leaves.set_shader_parameter("shine", 0.3)
		stage.put(green.mesh(), leaves, self)
		var leaf := Clay.new()
		leaf.ball(Vector3(0.22, 0.22, 0), Vector3(0.46, 0.13, 0.33), Color.WHITE)
		leaf.pill(Vector3(-0.05, 0.345, 0), Vector3(0.48, 0.325, 0), 0.018, Color(0.45, 0.45, 0.45))
		for side: float in [-1.0, 1.0]:
			leaf.pill(Vector3(0.15, 0.34, 0.03 * side), Vector3(0.38, 0.31, 0.15 * side), 0.013, Color(0.55, 0.55, 0.55))
		var mesh := leaf.mesh()
		for i in count:
			petals.append(stage.put(mesh, _dark, self))
		var heart := Clay.new()
		heart.ball(Vector3(0, 0.34, 0), Vector3(0.70, 0.36, 0.70), Color(0.88, 0.88, 0.88))
		for i in 22:
			var way := Vector2.from_angle(TAU * i / 22.0) * 0.68
			heart.ball(Vector3(way.x, 0.42, way.y), Vector3(0.07, 0.07, 0.07), Color(0.62, 0.62, 0.62) if i % 2 else Color(0.95, 0.95, 0.95))
		for side: float in [-1.0, 1.0]:
			heart.ball(Vector3(0.36 * side, 0.62, 0.20), Vector3(0.11, 0.03, 0.07), Color(0.66, 0.66, 0.66))
		var skin := Stage.paint(Color.WHITE, 0.2, 0.6, true)
		skin.set_shader_parameter("shine", 0.85)
		skin.set_shader_parameter("spots", 0.2)
		stage.put(heart.mesh(), skin, self)
		var face := Clay.new()
		var glad := Clay.new()
		for side: float in [-1.0, 1.0]:
			face.ball(Vector3(0.23 * side, 0.69, -0.05), Vector3(0.095, 0.05, 0.12), BLACK)
			face.ball(Vector3(0.23 * side - 0.03, 0.745, -0.10), Vector3(0.032, 0.02, 0.036), Color.WHITE)
			glad.arc(Vector3(0.23 * side, 0.71, 0.02), 0.10, PI, TAU, 0.03, BLACK)
		for one: Clay in [face, glad]:
			one.arc(Vector3(0, 0.72, 0.16), 0.11 if one == face else 0.15, 0.2, PI - 0.2, 0.027, BLACK)
		var shade := Stage.paint(Color.WHITE, 0.0, 0.4, true)
		shade.set_shader_parameter("shine", 0.5)
		_eyes = stage.put(face.mesh(), shade, self)
		_glad = stage.put(glad.mesh(), shade, self)

	## `open` is from 0 to 1 and back while it blooms.
	func pose(lit: int, open: float, look: Vector2, clock: float, glad: bool) -> void:
		for i in petals.size():
			var angle := -PI / 2.0 + TAU * (i + 0.5) / petals.size()
			var far := 0.84 + 0.38 * open + 0.04 * sin(clock * 2.0 + i)
			petals[i].position = Vector3(cos(angle) * far, 0, sin(angle) * far)
			petals[i].rotation = Vector3(0, -angle, 0.10 + 0.05 * sin(clock * 2.0 + i))
			petals[i].scale = Vector3.ONE * (1.0 + 0.5 * open)
			petals[i].material_override = _lit if i < lit or glad else _dark
		_halo.visible = lit > 0 or glad
		_halo.scale = Vector3.ONE * (0.5 + 0.5 * lit / petals.size() + 0.4 * open)
		_eyes.visible = not glad
		_glad.visible = glad
		for one in [_eyes, _glad]:
			one.position = Vector3(look.x, 0, look.y) * 0.11


class Firefly extends Node3D:
	var _wings: Array[Node3D] = []
	var _tail: ShaderMaterial
	var _ink: Color

	func setup(stage: Stage, ink: Color) -> void:
		_ink = ink
		stage.halo(self, 3.4, ink)
		var skin := Stage.paint(Color.WHITE, 0.1, 0.4, true)
		skin.set_shader_parameter("spots", 0.1)
		skin.set_shader_parameter("shine", 0.35)
		var body := Clay.new()
		body.ball(Vector3(0, 0.22, -0.34), Vector3(0.20, 0.17, 0.18), Color(0.30, 0.30, 0.30))
		body.ball(Vector3(0, 0.20, -0.08), Vector3(0.20, 0.16, 0.20), ink.darkened(0.45))
		for side: float in [-1.0, 1.0]:
			body.ball(Vector3(0.105 * side, 0.31, -0.40), Vector3(0.085, 0.075, 0.085), Color.WHITE)
			body.ball(Vector3(0.11 * side, 0.365, -0.42), Vector3(0.042, 0.03, 0.045), BLACK)
			body.pill(Vector3(0.07 * side, 0.30, -0.49), Vector3(0.17 * side, 0.42, -0.66), 0.016, Color(0.75, 0.75, 0.75))
			body.ball(Vector3(0.17 * side, 0.43, -0.67), Vector3.ONE * 0.035, ink)
			for z: float in [-0.16, 0.0, 0.14]:
				body.pill(Vector3(0.14 * side, 0.14, z), Vector3(0.33 * side, 0.04, z + 0.05), 0.016, Color(0.5, 0.5, 0.5))
		stage.put(body.mesh(), skin, self)
		var tail := Clay.new()
		tail.ball(Vector3(0, 0.20, 0.24), Vector3(0.19, 0.16, 0.27), Color.WHITE)
		for z: float in [0.10, 0.24, 0.37]:
			tail.pill(Vector3(-0.10, 0.335 - absf(z - 0.2) * 0.3, z), Vector3(0.10, 0.335 - absf(z - 0.2) * 0.3, z), 0.02, BLACK)
		_tail = Stage.light(ink)
		stage.put(tail.mesh(), _tail, self)
		var glass := StandardMaterial3D.new()
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glass.albedo_color = Color(1, 1, 1, 0.42)
		for side: float in [-1.0, 1.0]:
			var wing := Clay.new()
			wing.turned_ball(Vector3(0.32 * side, 0, 0.10), Vector3(0.34, 0.012, 0.15), -0.45 * side, Color.WHITE)
			var joint := Node3D.new()
			joint.position = Vector3(0.08 * side, 0.34, -0.06)
			add_child(joint)
			stage.put(wing.mesh(), glass, joint).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_wings.append(joint)

	func pose(flap: float, tone: float) -> void:
		for i in 2:
			_wings[i].rotation.z = (0.25 + 0.45 * flap) * (1.0 if i else -1.0)
		_tail.set_shader_parameter("glow", _ink * tone)
