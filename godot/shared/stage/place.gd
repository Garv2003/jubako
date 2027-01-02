extends RefCounted
## Where a 3D game happens: the sky and what stands far away. All of it is made
## by code and carries its own light, so a game keeps its lamp and its fog.

const MountainLook := preload("res://shared/stage/mountain.gdshader")
const SkyLook := preload("res://shared/stage/sky.gdshader")
const SnowLook := preload("res://shared/stage/snow.gdshader")
const SeaLook := preload("res://shared/stage/sea.gdshader")
const MistLook := preload("res://shared/stage/mist.gdshader")
const CityLook := preload("res://shared/stage/city.gdshader")
const Grain := preload("res://shared/stage/grain.png")
const Clay := preload("res://shared/stage/clay.gd")
const Ui := preload("res://shared/ui.gd")
const Look := preload("res://shared/stage/mountains.png")
const Tall := preload("res://shared/stage/mountains_tall.png")
const Drifts := preload("res://shared/stage/drifts.png")
const Mason := preload("res://shared/stage/mason.gd")
const Relief := preload("res://shared/stage/relief.png")
const Grass := preload("res://shared/stage/grass.png")
const Soil := preload("res://shared/stage/soil.png")
const Powder := preload("res://shared/stage/powder.png")

static var _ranges := {}  # the same mountains are only made once


## Stars, cloud and a moon. `moon` is the way to it, or Vector3.ZERO for none.
static func sky(moon := Vector3(0.3, 0.25, -1.0), far := 300.0, lights := 1.0) -> MeshInstance3D:
	var ball := SphereMesh.new()
	ball.radius = far
	ball.height = far * 2.0
	ball.radial_segments = 32
	ball.rings = 16
	var paint := ShaderMaterial.new()
	paint.shader = SkyLook
	paint.set_shader_parameter("relief", Relief)
	paint.set_shader_parameter("moon_at", moon if moon != Vector3.ZERO else Vector3.UP)
	paint.set_shader_parameter("moon_size", 0.036 if moon != Vector3.ZERO else 0.0)
	paint.set_shader_parameter("lights", lights)
	paint.set_shader_parameter("night", Ui.ACCENT.h * 9.0)
	paint.set_shader_parameter("steps", 12 if (Engine.get_main_loop() as SceneTree).root.scaling_3d_scale < 0.95 else 26)
	paint.render_priority = -10
	return _node(ball, paint)


## Mountains in a part of a ring, `near` to `far` from the middle, in front (-z).
## `wide` is the part in degrees, `start` picks which mountains (0 to 1).
static func mountains(near := 90.0, far := 210.0, tall := 62.0, wide := 150.0, start := 0.0) -> MeshInstance3D:
	var paint := ShaderMaterial.new()
	paint.shader = MountainLook
	paint.set_shader_parameter("look", Look)
	paint.set_shader_parameter("relief", Relief)
	paint.set_shader_parameter("mist_top", tall * 0.2)
	return _node(_range(near, far, tall, wide, start), paint)


## The tone of a ground picture alone, without its slopes, for flat games that
## draw the ground cut open.
static func tone(picture: Texture2D) -> ImageTexture:
	var image := picture.get_image()
	image.decompress()
	image.convert(Image.FORMAT_RGB8)
	var bytes := image.get_data()
	for i in range(0, bytes.size(), 3):
		bytes[i] = bytes[i + 2]
		bytes[i + 1] = bytes[i + 2]
	return ImageTexture.create_from_image(Image.create_from_data(image.get_width(), image.get_height(), image.has_mipmaps(), Image.FORMAT_RGB8, bytes))


## A castle on a crag, far off. 0 has round towers, 1 a square keep.
static func castle(which := 0, haze := 0.12) -> MeshInstance3D:
	return _node(Mason.on_crag(which), Mason.paint(Ui.ACCENT, haze, 4.5))


static func snow(tint := Color(0.62, 0.62, 0.62)) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = SnowLook
	paint.set_shader_parameter("relief", Powder)
	paint.set_shader_parameter("tint", tint)
	return paint


## Flakes, dust or sparks in a box. `go` is the way and speed they drift.
static func drift(box: Vector3, count := 120, go := Vector3(0.6, -1.6, 0), size := 0.05, ink := Color(1, 1, 1, 0.8)) -> CPUParticles3D:
	var flakes := CPUParticles3D.new()
	flakes.amount = count
	flakes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flakes.emission_box_extents = box / 2.0
	flakes.direction = go.normalized()
	flakes.spread = 14.0
	flakes.gravity = Vector3.ZERO
	flakes.initial_velocity_min = go.length() * 0.6
	flakes.initial_velocity_max = go.length() * 1.3
	flakes.lifetime = maxf(2.0, box.y / maxf(0.5, go.length()))
	flakes.preprocess = flakes.lifetime
	flakes.scale_amount_min = 0.5
	flakes.scale_amount_max = 1.3
	flakes.mesh = _flake(size, ink)
	flakes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return flakes


## Snow, sand or water thrown up. Turn it on with `emitting`, `amount_ratio` is not
## in this kind, so set the speed instead.
static func spray(count := 50, size := 0.13, ink := Color(1, 1, 1, 0.55)) -> CPUParticles3D:
	var dust := CPUParticles3D.new()
	dust.amount = count
	dust.local_coords = false
	dust.lifetime = 0.7
	dust.direction = Vector3(0, 0.7, 1)
	dust.spread = 24.0
	dust.gravity = Vector3(0, -7, 0)
	dust.initial_velocity_min = 2.0
	dust.initial_velocity_max = 5.0
	dust.scale_amount_min = 0.4
	dust.scale_amount_max = 1.4
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	dust.color_ramp = fade
	dust.mesh = _flake(size, ink)
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return dust


## Flat water round the game.
static func sea(moon := Vector3(0.3, 0.25, -1.0), waves := 1.0, wide := 420.0) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * wide
	var paint := ShaderMaterial.new()
	paint.shader = SeaLook
	paint.set_shader_parameter("drifts", Drifts)
	paint.set_shader_parameter("moon_at", moon)
	paint.set_shader_parameter("waves", waves)
	paint.set_shader_parameter("edge", wide * 0.5)
	paint.set_shader_parameter("accent", Color.BLACK.lerp(Ui.ACCENT, 0.3))
	return _node(plane, paint)


## Cloud lying in a valley, seen from above.
static func mist(wide := 160.0, size := 1.0, tint := Color(0.34, 0.34, 0.34), thick := 0.95) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * wide
	var paint := ShaderMaterial.new()
	paint.shader = MistLook
	paint.set_shader_parameter("drifts", Drifts)
	paint.set_shader_parameter("tint", tint)
	paint.set_shader_parameter("thick", thick)
	paint.set_shader_parameter("size", size)
	return _node(plane, paint)


## Ground of any kind: `relief` is Relief for stone and tar, Drifts for grass,
## sand and snow.
static func ground(wide: Vector2, tint: Color, relief: Texture2D = Relief, glitter := 0.0) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = wide
	var paint := snow(tint)
	paint.set_shader_parameter("relief", relief)
	paint.set_shader_parameter("glitter", glitter)
	return _node(plane, paint)


## Houses with lit windows in a part of a ring, like mountains().
static func city(near := 60.0, far := 130.0, tall := 34.0, wide := 150.0, count := 130, number := 3) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var all: Array[Transform3D] = []
	for i in count:
		var part := (i + rng.randf()) / count
		var way := deg_to_rad((fposmod(part * 7.0, 1.0) - 0.5) * wide)
		var r := lerpf(near, far, part)
		var high := tall * (0.25 + 0.75 * rng.randf() * rng.randf()) * lerpf(0.55, 1.0, part)
		var size := Vector3(rng.randf_range(4, 10), high, rng.randf_range(4, 10)) * Vector3(far / 130.0, 1, far / 130.0)
		all.append(Transform3D(Basis(Vector3.UP, -way).scaled_local(size), Vector3(sin(way) * r, high / 2.0, -cos(way) * r)))
	var paint := ShaderMaterial.new()
	paint.shader = CityLook
	paint.set_shader_parameter("accent", Ui.ACCENT)
	paint.set_shader_parameter("mist_top", tall * 0.22)
	return houses(all, paint)


## Four kinds of house, in turn, each stretched to the size of its transform. They
## share one paint; the first kind is the node that is returned.
static func houses(all: Array[Transform3D], paint: Material) -> MultiMeshInstance3D:
	var first: MultiMeshInstance3D
	for kind in 4:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = Mason.block(kind)
		many.instance_count = (all.size() + 3 - kind) / 4
		for i in many.instance_count:
			many.set_instance_transform(i, all[i * 4 + kind])
		var node := _many(many, paint)
		if first == null:
			first = node
		else:
			first.add_child(node)
	return first


## Firs in a ring or a part of one. `snowy` from 0 to 1 is how white they are.
static func forest(near: float, far: float, count := 60, size := 1.0, wide := 360.0, snowy := 1.0, number := 4) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = fir()
	many.instance_count = count
	for i in count:
		var way := deg_to_rad(((i + rng.randf()) / count - 0.5) * wide)
		var r := lerpf(near, far, sqrt(rng.randf()))
		var big := size * rng.randf_range(0.75, 1.4)
		many.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(big, big * rng.randf_range(0.9, 1.3), big)), Vector3(sin(way) * r, 0, -cos(way) * r)))
	var node := _many(many, bark(snowy, false, Color(0.50, 0.50, 0.50).lerp(Color(0.30, 0.30, 0.30), 1.0 - snowy)))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return node


## A fir of cards with needles on them, in five tiers that hang down.
static func fir() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_trunk(tool, 3.0, 0.11)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	for tier in 8:
		var part := tier / 7.0
		var high := lerpf(0.55, 2.95, part)
		var long := lerpf(1.25, 0.30, pow(part, 0.9))
		var count := 8 - int(part * 3.5)
		for i in count:
			var way := TAU * (i + tier * 0.5 + rng.randf_range(-0.12, 0.12)) / count
			var out := Vector3(sin(way), 0, cos(way))
			_card(tool, Vector3(0, high, 0), out, long * rng.randf_range(0.88, 1.1), lerpf(0.42, 0.85, part), long * 0.42)
	# The top is two small ones that stand up.
	for i in 2:
		var out := Vector3(1 - i, 0, i)
		var side := out * 0.16
		_quad(tool, [Vector3(0, 2.85, 0) - side, Vector3(0, 3.45, 0) - side, Vector3(0, 2.85, 0) + side, Vector3(0, 3.45, 0) + side], out.cross(Vector3.UP), 0.3)
	return tool.commit()


## A branch from `from` along `out`: it falls by `drop` of its length, lifts its
## tip a little, and both halves hang down from the middle.
static func _card(tool: SurfaceTool, from: Vector3, out: Vector3, long: float, drop: float, wide: float) -> void:
	var side := out.cross(Vector3.UP)
	var middle := from + out * long * 0.55 + Vector3.DOWN * long * drop * 0.66
	var tip := from + out * long + Vector3.DOWN * long * drop
	for half: float in [-1.0, 1.0]:
		var hang := side * wide * half + Vector3.DOWN * wide * 0.42
		var lit := (Vector3.UP * 0.75 + out * 0.55 + side * half * 0.35).normalized()
		for part in 2:
			var a := from if part == 0 else middle
			var b := middle if part == 0 else tip
			for k: int in [0, 1, 2, 2, 1, 3]:
				var along := (part + (k & 1)) / 2.0
				tool.set_color(Color.WHITE)
				tool.set_normal(lit)
				tool.set_uv(Vector2(along, 0.5 - half * 0.28 * (k >> 1)))
				tool.set_uv2(Vector2(1, along))
				tool.add_vertex((b if k & 1 else a) + (hang if k >> 1 else Vector3.ZERO))


static func _quad(tool: SurfaceTool, corners: Array, lit: Vector3, sway: float) -> void:
	for k: int in [0, 1, 2, 2, 1, 3]:
		tool.set_color(Color.WHITE)
		tool.set_normal((lit + Vector3.UP * 0.4).normalized())
		tool.set_uv(Vector2(k & 1, 0.22 + 0.56 * (k >> 1)))
		tool.set_uv2(Vector2(1, sway))
		tool.add_vertex(corners[k])


static func _trunk(tool: SurfaceTool, high: float, thick: float, from := Vector3.ZERO, to := Vector3.ZERO) -> void:
	var top := to if to != Vector3.ZERO else from + Vector3.UP * high
	var along := (top - from).normalized()
	var side := along.cross(Vector3.BACK if absf(along.z) < 0.9 else Vector3.UP).normalized()
	for i in 7:
		for k: int in [0, 1, 2, 2, 1, 3]:
			var out := side.rotated(along, TAU * (i + (k >> 1)) / 7.0)
			tool.set_color(Color.WHITE)
			tool.set_normal(out)
			tool.set_uv(Vector2.ZERO)
			tool.set_uv2(Vector2.ZERO)
			tool.add_vertex((top if k & 1 else from) + out * thick * (0.25 if k & 1 else 1.0))


## A tree with leaves: a trunk, five limbs and a round crown of twigs.
static func oak(number := 1) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_trunk(tool, 1.7, 0.17)
	for i in 5:
		var way := TAU * (i + rng.randf() * 0.5) / 5.0
		_trunk(tool, 0, 0.08, Vector3(0, 0.85 + i * 0.12, 0), Vector3(sin(way) * 0.85, 1.9 + rng.randf() * 0.5, cos(way) * 0.85))
	var middle := Vector3(0, 2.15, 0)
	for i in 64:
		# Evenly round a ball, most of them near its skin.
		var y := 1.0 - 1.75 * (i + 0.5) / 64.0
		var way := i * 2.39996
		var out := Vector3(cos(way) * sqrt(1.0 - y * y), y, sin(way) * sqrt(1.0 - y * y))
		var at := middle + out * Vector3(1.15, 0.95, 1.15) * rng.randf_range(0.62, 1.0)
		var face := (out + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.3, 0.6), rng.randf_range(-0.6, 0.6))).normalized()
		var a := face.cross(Vector3.UP).normalized().rotated(face, rng.randf() * TAU) * 0.52
		var b := face.cross(a)
		for k: int in [0, 1, 2, 2, 1, 3]:
			var corner := Vector2(k & 1, k >> 1)
			tool.set_color(Color.WHITE * (0.72 + 0.28 * y))
			tool.set_normal(out)
			tool.set_uv(corner)
			tool.set_uv2(Vector2(1, 1))
			tool.add_vertex(at + a * (corner.x * 2.0 - 1.0) + b * (corner.y * 2.0 - 1.0))
	return tool.commit()


## What a fir() or, with `leafy`, an oak() is painted with.
static func bark(snowy := 0.0, leafy := false, tint := Color(0.50, 0.50, 0.50)) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shared/stage/tree.gdshader")
	paint.set_shader_parameter("card", load("res://shared/stage/%s.png" % ("leaves" if leafy else "branch")))
	paint.set_shader_parameter("snowy", snowy)
	paint.set_shader_parameter("tint", tint)
	return paint


## Grass from above. `stripe` points across mown stripes and is as long as there
## are stripes in a unit; `worn` lists [x, z, how wide, how bare] of earth.
static func field(wide: Vector2, tint := Color(0.46, 0.46, 0.46), stripe := Vector2.ZERO, worn := []) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = wide
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shared/stage/field.gdshader")
	paint.set_shader_parameter("grass", Grass)
	paint.set_shader_parameter("soil", Soil)
	paint.set_shader_parameter("tint", tint)
	paint.set_shader_parameter("stripe", stripe)
	var bare := PackedVector4Array()
	for i in 4:
		bare.append(Vector4(worn[i][0], worn[i][1], worn[i][2], worn[i][3]) if i < worn.size() else Vector4.ZERO)
	paint.set_shader_parameter("worn", bare)
	return _node(plane, paint)


static func earth(wide: Vector2, tint := Color(0.40, 0.40, 0.40), size := 1.8, rough := 1.0) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = wide
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shared/stage/earth.gdshader")
	paint.set_shader_parameter("soil", Soil)
	paint.set_shader_parameter("tint", tint)
	paint.set_shader_parameter("size", size)
	paint.set_shader_parameter("rough", rough)
	return _node(plane, paint)


## Blades that stand up in `where`. Weak phones get a third of them. `free` lists
## [x, z, how wide] where nothing grows.
static func blades(where: Rect2, count := 2600, high := 0.10, tint := Color(0.46, 0.46, 0.46), stripe := Vector2.ZERO, free := []) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var way := rng.randf() * TAU
		var root := Vector3(rng.randf_range(-0.07, 0.07), 0, rng.randf_range(-0.07, 0.07))
		var side := Vector3(cos(way), 0, sin(way)) * 0.0065
		var lean := Vector3(-sin(way), 0, cos(way)) * rng.randf_range(0.15, 0.6)
		var tall := rng.randf_range(0.55, 1.0)
		var tone := rng.randf_range(0.7, 1.15)
		var middle := root + (Vector3.UP * 0.55 + lean * 0.3) * tall * high
		var tip := root + (Vector3.UP + lean) * tall * high
		for corner: Array in [[root - side, 0.0], [middle - side * 0.8, 0.55], [root + side, 0.0], [root + side, 0.0], [middle - side * 0.8, 0.55], [middle + side * 0.8, 0.55], [middle - side * 0.8, 0.55], [tip, 1.0], [middle + side * 0.8, 0.55]]:
			tool.set_color(Color(tone, tone, tone))
			tool.set_uv(Vector2(0, corner[1]))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(corner[0])
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = tool.commit()
	if (Engine.get_main_loop() as SceneTree).root.scaling_3d_scale < 0.95:
		count /= 3
	many.instance_count = count
	for i in count:
		var at := Vector2.ZERO
		for again in 12:
			at = where.position + Vector2(rng.randf(), rng.randf()) * where.size
			if not free.any(func(one: Array) -> bool: return at.distance_to(Vector2(one[0], one[1])) < one[2] * rng.randf_range(0.7, 1.1)):
				break
		many.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.25)), Vector3(at.x, 0, at.y)))
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shared/stage/blade.gdshader")
	paint.set_shader_parameter("tint", tint)
	paint.set_shader_parameter("stripe", stripe)
	return _many(many, paint)


static func _many(many: MultiMesh, paint: Material) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## Boards side by side, `across` of them in one unit, waxed if `shiny`.
static func wood(tint: Color, across := 4.0, shiny := 0.35) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shared/stage/surface.gdshader")
	paint.set_shader_parameter("relief", Relief)
	paint.set_shader_parameter("tint", tint)
	paint.set_shader_parameter("is_floor", true)
	paint.set_shader_parameter("slabs", Vector2(across, 0.34))
	paint.set_shader_parameter("joints", 0.7)
	paint.set_shader_parameter("spots", 0.35)
	paint.set_shader_parameter("bump", 0.35)
	paint.set_shader_parameter("rough", shiny)
	return paint


static func wood_floor(wide: Vector2, tint: Color, across := 1.0) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = wide
	return _node(plane, wood(tint, across, 0.6))


## A lamp that hangs at `at` and shines on `to`.
static func lamp(at: Vector3, to: Vector3, wide := 35.0, power := 2.0, shadow := false) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.position = at
	light.basis = Basis.looking_at(to - at, Vector3.UP if absf((to - at).normalized().y) < 0.98 else Vector3.FORWARD)
	light.spot_angle = wide
	light.spot_range = (to - at).length() * 2.2
	light.spot_attenuation = 0.4
	light.light_energy = power
	light.shadow_enabled = shadow
	return light


## The shine round a lamp that is in the picture.
static func glow(at: Vector3, size := 3.0, ink := Color(1, 1, 1, 0.5)) -> MeshInstance3D:
	var quad := _flake(size, ink)
	var paint: StandardMaterial3D = quad.material
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var node := _node(quad, paint)
	node.position = at
	return node


## Does `what` each frame, for things that go with the camera.
static func each_frame(game: Node, what: Callable) -> void:
	var runner := Runner.new()
	runner.what = what
	game.add_child(runner)
	what.call()


class Runner extends Node:
	var what: Callable

	func _process(_delta: float) -> void:
		what.call()


## Takes something off the picture that the game still moves and shows.
static func unseen(node: Variant) -> void:
	if node is VisualInstance3D:
		node.layers = 0


# ---- Light for a game made of plain shapes ----

## Gives a finished 3D game real light: its flat paints become stone that takes
## light, and things throw shadows. Call it at the end of _ready(). Options:
##   sun     way the light comes from, in degrees
##   power   of that light, `fill` of the light from everywhere
##   grain   pictures of stone for one unit of length, 0 for smooth
##   reach   how far from the camera shadows are drawn
##   shine   how much of the accent colour glows by itself
##   lift    how much paler dark floors get, as light takes some away
##   world   true if the stone stays put while things are stretched
##   keep    nodes or paints to leave alone
static func dress(game: Node3D, how := {}) -> DirectionalLight3D:
	for node in game.get_children():
		if node is WorldEnvironment or node is DirectionalLight3D:
			game.remove_child(node)
			node.queue_free()
	var world := WorldEnvironment.new()
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = how.get("back", Color.BLACK)
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color.WHITE
	air.ambient_light_energy = how.get("fill", 0.30)
	if how.has("fog"):  # [begin, end, colour]
		air.fog_enabled = true
		air.fog_mode = Environment.FOG_MODE_DEPTH
		air.fog_depth_begin = how.fog[0]
		air.fog_depth_end = how.fog[1]
		air.fog_light_color = how.fog[2]
		air.fog_sky_affect = 0.0
	world.environment = air
	game.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = how.get("sun", Vector3(-48, -38, 0))
	sun.light_energy = how.get("power", 0.62)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = how.get("reach", 45.0)
	sun.shadow_blur = 1.4
	sun.shadow_bias = 0.08
	sun.shadow_normal_bias = 2.5
	sun.add_to_group("shadows")
	sun.shadow_enabled = game.get_tree().root.scaling_3d_scale > 0.9
	game.add_child(sun)
	_dress_all(game, how)
	# What the game makes later gets the same, once it has its paint.
	var tree := game.get_tree()
	var late := func(node: Node) -> void:
		if node is GeometryInstance3D and game.is_ancestor_of(node):
			_dress_one.call_deferred(node, how)
	tree.node_added.connect(late)
	game.tree_exiting.connect(func() -> void: tree.node_added.disconnect(late))
	return sun


static func _dress_all(node: Node, how: Dictionary) -> void:
	if node in how.get("keep", []):
		return
	if node is GeometryInstance3D:
		_dress_one(node, how)
	for child in node.get_children():
		_dress_all(child, how)


static func _dress_one(node: Variant, how: Dictionary) -> void:
	if not is_instance_valid(node) or node in how.get("keep", []):
		return
	_real(node.material_override, how)
	var mesh: Mesh = null
	if node is MeshInstance3D:
		mesh = node.mesh
		for i in node.get_surface_override_material_count():
			_real(node.get_surface_override_material(i), how)
	elif node is MultiMeshInstance3D and node.multimesh != null:
		mesh = node.multimesh.mesh
	if mesh != null:
		for i in mesh.get_surface_count():
			_real(mesh.surface_get_material(i), how)


static func _real(from: Material, how: Dictionary) -> void:
	var paint := from as StandardMaterial3D
	if paint == null or paint.has_meta("real") or paint in how.get("keep", []):
		return
	if paint.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or paint.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
		return
	paint.set_meta("real", true)
	var ink := paint.albedo_color
	var coloured := ink.s > 0.25
	if not coloured and ink.v < 0.3 and ink.v > 0.06:
		paint.albedo_color = ink * how.get("lift", 1.5)
	elif ink.v > 0.6:
		paint.albedo_color = Color(ink * 0.84, ink.a)
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	paint.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	paint.metallic_specular = 0.45
	paint.roughness = 0.45 if coloured else 0.75
	if coloured:
		paint.emission_enabled = true
		paint.emission = ink
		paint.emission_energy_multiplier = how.get("shine", 0.28)
	var grain: float = how.get("grain", 0.5)
	if grain > 0.0:
		paint.uv1_triplanar = true
		paint.uv1_world_triplanar = how.get("world", false)
		paint.uv1_scale = Vector3.ONE * grain
		paint.normal_enabled = true
		paint.normal_texture = Relief
		paint.normal_scale = 0.35 if coloured else 0.7
		if not coloured:
			paint.albedo_texture = Grain


static func _flake(size: float, ink: Color) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.vertex_color_use_as_albedo = true
	paint.disable_fog = true
	paint.albedo_color = ink
	var round_one := GradientTexture2D.new()
	round_one.width = 32
	round_one.height = 32
	round_one.fill = GradientTexture2D.FILL_RADIAL
	round_one.fill_from = Vector2(0.5, 0.5)
	round_one.fill_to = Vector2(1.0, 0.5)
	round_one.gradient = Gradient.new()
	round_one.gradient.set_color(0, Color.WHITE)
	round_one.gradient.set_color(1, Color(1, 1, 1, 0))
	paint.albedo_texture = round_one
	quad.material = paint
	return quad


static func _node(mesh: Mesh, paint: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return node


static func _range(near: float, far: float, tall: float, wide: float, start: float) -> ArrayMesh:
	var key := [near, far, tall, wide, start]
	if _ranges.has(key):
		return _ranges[key]
	var picture := Tall.get_image()
	if picture.is_compressed():
		picture.decompress()
	picture.convert(Image.FORMAT_RGB8)
	var bytes := picture.get_data()
	var w := picture.get_width()
	var h := picture.get_height()
	const ACROSS := 200
	const DEEP := 60
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var inks := PackedColorArray()
	var corners := PackedInt32Array()
	for j in DEEP + 1:
		var back := 1.0 - float(j) / DEEP  # 1 is the far edge
		for i in ACROSS + 1:
			var part := float(i) / ACROSS
			var at := (mini(h - 1, roundi(float(j) / DEEP * (h - 1))) * w + (int(part * (w - 1)) + int(start * w)) % w) * 3
			var high := (bytes[at] * 256 + bytes[at + 1]) / 65535.0
			# Low in front and highest two thirds of the way back.
			var rise := smoothstep(0.0, 0.65, back) * 0.85 + 0.15
			var way := deg_to_rad((part - 0.5) * wide)
			var r := lerpf(near, far, back)
			points.append(Vector3(sin(way) * r, high * tall * rise - tall * 0.06, -cos(way) * r))
			uvs.append(Vector2(part * (w - 1) / w + start, float(j) / DEEP))
			inks.append(Color(back, 0, 0))
	for j in DEEP:
		for i in ACROSS:
			var a := j * (ACROSS + 1) + i
			var b := a + ACROSS + 1
			corners.append_array([a, a + 1, b, a + 1, b + 1, b])
	var parts := []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = points
	parts[Mesh.ARRAY_TEX_UV] = uvs
	parts[Mesh.ARRAY_COLOR] = inks
	parts[Mesh.ARRAY_INDEX] = corners
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	_ranges[key] = mesh
	return mesh
