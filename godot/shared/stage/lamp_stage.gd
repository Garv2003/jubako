extends Node3D
## A board of tiles in 3D under one lamp, for 2D games: stone walls, a floor of
## slabs, and things to put on it. The game keeps its rules and asks `project` and
## `tile_at` where tiles are on the screen.
##
## Made for phones: walls are one draw call, corners are shaded from a tiny picture
## of the walls, glow is painted. Only the lamp's shadow is real, and it goes too
## when quality.gd has turned the 3D down.

const SHADER := preload("res://shared/stage/surface.gdshader")
const RELIEF := preload("res://shared/stage/relief.png")
const Clay := preload("res://shared/stage/clay.gd")
const FOV := 24.0
const TILT := deg_to_rad(64.0)  # how far the camera looks down
const WALL := 0.40  # height of a wall in tiles
const ROUND := 4  # rows of stone outside the board

var camera := Camera3D.new()
var lamp := SpotLight3D.new()
var tiles := Vector2i.ONE

var _stones := MultiMeshInstance3D.new()
var _ground := MeshInstance3D.new()
var _ground_paint := paint(Color(0.19, 0.19, 0.19), 0.34, 0.8)
var _far := 10.0
var _focal := 1000.0
var _shift := Vector2.ZERO
var _fitted := []
var _shade := _spot([Color(0, 0, 0, 0.85), Color(0, 0, 0, 0.6), Color(0, 0, 0, 0)], BaseMaterial3D.BLEND_MODE_MIX)


func _init() -> void:
	var world := WorldEnvironment.new()
	var look := Environment.new()
	look.background_mode = Environment.BG_COLOR
	look.background_color = Color.BLACK
	look.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	look.ambient_light_color = Color.WHITE
	look.ambient_light_energy = 0.10
	look.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	world.environment = look
	add_child(world)
	camera.rotation.x = -TILT
	add_child(camera)
	lamp.spot_attenuation = 0.0
	lamp.spot_angle_attenuation = 1.3
	lamp.light_energy = 2.1
	lamp.light_specular = 0.35
	lamp.shadow_enabled = true
	lamp.shadow_normal_bias = 5.0
	add_child(lamp)
	_stones.multimesh = MultiMesh.new()
	_stones.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_stones.multimesh.use_colors = true
	_stones.multimesh.mesh = Clay.rounded(Vector3(0.985, 1.0, 0.985), 0.07)
	_stones.material_override = paint(Color(0.50, 0.50, 0.50), 1.0, 0.9)
	add_child(_stones)
	_ground.mesh = PlaneMesh.new()
	_ground.material_override = _ground_paint
	_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground_paint.set_shader_parameter("is_floor", true)
	add_child(_ground)


## Stone or plaster. `bump` is how rough it feels, `rough` how little it shines.
static func paint(color: Color, bump := 0.3, rough := 0.6, moves := false) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = SHADER
	made.set_shader_parameter("relief", RELIEF)
	made.set_shader_parameter("tint", color)
	made.set_shader_parameter("bump", bump)
	made.set_shader_parameter("rough", rough)
	made.set_shader_parameter("moves", moves)
	return made


func _enter_tree() -> void:
	# One lamp, so one shadow picture: a quarter of the usual memory, as sharp.
	var root := get_tree().root
	root.positional_shadow_atlas_size = 2048
	root.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1


## Builds the board. `walls` has a key for each tile with a wall.
func build(size: Vector2i, walls: Dictionary) -> void:
	tiles = size
	_fitted = []
	var map := Image.create_empty(size.x, size.y, false, Image.FORMAT_L8)
	var stones: Array[Vector2i] = []
	for y in range(-ROUND, size.y + ROUND):
		for x in range(-ROUND, size.x + ROUND):
			var tile := Vector2i(x, y)
			var inside := Rect2i(Vector2i.ZERO, size).has_point(tile)
			if not inside or walls.has(tile):
				stones.append(tile)
				if inside:
					map.set_pixelv(tile, Color.WHITE)
	_ground_paint.set_shader_parameter("walls", ImageTexture.create_from_image(map))
	_ground_paint.set_shader_parameter("board", Vector2(size))
	_ground.mesh.size = Vector2(size)
	_stones.multimesh.instance_count = stones.size()
	for i in stones.size():
		# No two stones are quite the same height or tone.
		var odd := absi(hash(stones[i])) % 1000 / 1000.0
		var tone := 0.82 + 0.3 * fmod(odd * 7.0, 1.0)
		# Beyond the board they sink into the dark.
		var gone := (Vector2(-stones[i]).max(Vector2(stones[i] - size + Vector2i.ONE))).max(Vector2.ZERO)
		tone *= [1.0, 1.0, 0.6, 0.25, 0.06][clampi(int(maxf(gone.x, gone.y)), 0, 4)]
		_stones.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, spot(stones[i]) + Vector3(0, WALL - 0.5 + 0.05 * odd, 0)))
		_stones.multimesh.set_instance_color(i, Color(tone, tone, tone))
	var span := float(maxi(size.x, size.y))
	lamp.position = Vector3(-0.30 * span, 1.35 * span + 1.0, 0.10 * span)
	lamp.look_at_from_position(lamp.position, Vector3(0.0, 0.0, 0.02 * span))
	lamp.shadow_bias = 0.11 * span  # a bigger board needs more, or walls get stripes
	lamp.spot_range = lamp.position.length() * 1.7
	lamp.spot_angle = rad_to_deg(atan(0.56 * Vector2(size).length() / lamp.position.length()))


## The middle of a tile, on the floor.
func spot(tile: Vector2) -> Vector3:
	return Vector3(tile.x - (tiles.x - 1) / 2.0, 0.0, tile.y - (tiles.y - 1) / 2.0)


## Fits the board, with half of its outer walls, into a part of the screen.
func fit(room: Rect2, view: Vector2, widest := 140.0) -> void:
	lamp.shadow_enabled = get_tree().root.scaling_3d_scale > 0.9
	if _fitted == [room, view]:
		return
	_fitted = [room, view]
	_focal = view.y / 2.0 / tan(deg_to_rad(FOV) / 2.0)
	_shift = Vector2.ZERO
	var near := _focal / widest
	var far := 200.0
	for i in 24:
		_far = (near + far) / 2.0
		var seen := _outline()
		if seen.size.x > room.size.x or seen.size.y > room.size.y:
			near = _far
		else:
			far = _far
	_far = far
	_shift = room.get_center() - _outline().get_center()
	camera.position = Vector3(0, sin(TILT), cos(TILT)) * _far
	# Shifting the lens, not the camera, keeps the board's shape the same.
	var tall := 2.0 * tan(deg_to_rad(FOV) / 2.0)
	camera.set_frustum(tall, Vector2(view.x / 2.0 - _shift.x, _shift.y - view.y / 2.0) * tall / view.y, 1.0, _far * 3.0)


func _outline() -> Rect2:
	var half := (Vector2(tiles) - Vector2.ONE) / 2.0
	var seen := Rect2(project(Vector3(-half.x, WALL, -half.y)), Vector2.ZERO)
	for corner: Vector2 in [Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		seen = seen.expand(project(Vector3(half.x * corner.x, WALL, half.y * corner.y)))
	return seen


## Where a place on the stage is on the screen.
func project(at: Vector3) -> Vector2:
	var deep := _far - at.y * sin(TILT) - at.z * cos(TILT)
	return Vector2(at.x, at.z * sin(TILT) - at.y * cos(TILT)) * _focal / deep + _shift


## The tile under a finger, or (-1, -1).
func tile_at(point: Vector2) -> Vector2i:
	var q := (point - _shift) / _focal
	var ray := Vector3(q.x, -q.y * cos(TILT) - sin(TILT), q.y * sin(TILT) - cos(TILT))
	if ray.y >= 0.0:
		return Vector2i(-1, -1)
	var hit := camera.position - ray * camera.position.y / ray.y
	var tile := Vector2i((Vector2(hit.x, hit.z) + Vector2(tiles) / 2.0).floor())
	return tile if Rect2i(Vector2i.ZERO, tiles).has_point(tile) else Vector2i(-1, -1)


func put(mesh: Mesh, material: Material, parent: Node3D = self) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	parent.add_child(node)
	return node


## The dark where a thing touches the floor.
func contact(parent: Node3D, wide: float) -> MeshInstance3D:
	return _flat(parent, wide, _shade, 0.006)


## Painted light around something that glows.
func halo(parent: Node3D, wide: float, color: Color) -> MeshInstance3D:
	return _flat(parent, wide, _spot([Color(color, 0.30), Color(color, 0.10), Color(color, 0.0)], BaseMaterial3D.BLEND_MODE_ADD), 0.012)


func _flat(parent: Node3D, wide: float, material: Material, high: float) -> MeshInstance3D:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(wide, wide)
	var node := put(mesh, material, parent)
	node.position.y = high
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


static func _spot(inks: Array, blend: BaseMaterial3D.BlendMode) -> StandardMaterial3D:
	var picture := GradientTexture2D.new()
	picture.fill = GradientTexture2D.FILL_RADIAL
	picture.fill_from = Vector2(0.5, 0.5)
	picture.fill_to = Vector2(1.0, 0.5)
	picture.gradient = Gradient.new()
	picture.gradient.offsets = PackedFloat32Array([0.0, 0.58, 1.0])
	picture.gradient.colors = PackedColorArray(inks)
	var made := StandardMaterial3D.new()
	made.albedo_texture = picture
	made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	made.blend_mode = blend
	return made
