extends Node3D
## A board of tiles in 3D under one lamp, for 2D games: stone walls, a floor of
## slabs, and things to put on it. The game keeps its rules and asks `project` and
## `tile_at` where tiles are on the screen.
##
## Made for phones: walls are one draw call, corners are shaded from a tiny picture
## of the walls, glow is painted. Only the lamp's shadow is real, and it goes too
## when quality.gd has turned the 3D down.

const PIT := preload("res://shared/stage/pit.gdshader")
const STEEL := preload("res://shared/stage/steel.gdshader")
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
## Without depth, every tile is the same size on the screen, so a game can draw on
## the floor in 2D through `floor_2d`. Set it before the stage is added.
var flat := false
var lit := 1.0  # strength of the lamp; 0 leaves it to the game to move it
var floor_paint: ShaderMaterial:
	get:
		return _ground_paint
var trim := 0.5  # tiles at each edge that need not be seen; below 0 leaves a margin

var _stones := MultiMeshInstance3D.new()
var _sky: DirectionalLight3D  # of a backdrop, in place of the lamp's shadow
var _rubble := MultiMeshInstance3D.new()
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
	_stones.material_override = paint(Color(0.50, 0.50, 0.50), 1.1, 0.9)
	_stones.material_override.set_shader_parameter("worn", 0.55)
	add_child(_stones)
	_rubble.multimesh = MultiMesh.new()
	_rubble.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_rubble.multimesh.mesh = Clay.rounded(Vector3.ONE, 0.3)
	_rubble.material_override = paint(Color(0.33, 0.33, 0.33), 0.8, 0.95)
	add_child(_rubble)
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


## Builds the board. `walls` has a key for each tile with a wall. Around it lie
## `rows` of stone. Without `inner` the game puts something else on its walls.
func build(size: Vector2i, walls: Dictionary, rows := ROUND, inner := true) -> void:
	tiles = size
	_fitted = []
	var map := Image.create_empty(size.x, size.y, false, Image.FORMAT_L8)
	var stones: Array[Vector2i] = []
	for y in range(-rows, size.y + rows):
		for x in range(-rows, size.x + rows):
			var tile := Vector2i(x, y)
			var inside := Rect2i(Vector2i.ZERO, size).has_point(tile)
			if not inside or walls.has(tile):
				if inner or not inside:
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
		_stones.multimesh.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3((odd - 0.5) * 0.035, 0, (fmod(odd * 13.0, 1.0) - 0.5) * 0.035)), spot(stones[i]) + Vector3(0, WALL - 0.5 + 0.06 * odd, 0)))
		_stones.multimesh.set_instance_color(i, Color(tone, tone, tone))
	if rows > 0:
		_scatter(size, walls)
	else:
		_rubble.multimesh.instance_count = 0
	if lit <= 0.0:
		return
	lamp.light_energy = 2.1 * lit
	var span := float(maxi(size.x, size.y))
	lamp.position = Vector3(-0.30 * span, 1.35 * span + 1.0, 0.10 * span)
	lamp.look_at_from_position(lamp.position, Vector3(0.0, 0.0, 0.02 * span))
	lamp.shadow_bias = 0.11 * span  # a bigger board needs more, or walls get stripes
	lamp.spot_range = lamp.position.length() * 1.7
	lamp.spot_angle = rad_to_deg(atan(0.56 * Vector2(size).length() / lamp.position.length()))


## Small bits of stone at the foot of some walls. They lie still and mean nothing,
## so they are darker than anything to pick up.
func _scatter(size: Vector2i, walls: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(walls.keys()) + size.x
	var bits: Array[Transform3D] = []
	for y in size.y:
		for x in size.x:
			var tile := Vector2i(x, y)
			for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
				var beside := tile + way
				if walls.has(tile) or Rect2i(Vector2i.ZERO, size).has_point(beside) and not walls.has(beside) or rng.randf() > 0.22:
					continue
				for i in rng.randi_range(1, 3):
					var along := Vector2(way.y, way.x) * rng.randf_range(-0.4, 0.4)
					var wide := rng.randf_range(0.03, 0.085)
					var at := spot(Vector2(tile) + Vector2(way) * (0.5 - wide * 0.6) + along)
					bits.append(Transform3D(Basis.from_euler(Vector3(rng.randf() * 3.0, rng.randf() * 3.0, 0)).scaled(Vector3(wide, wide * 0.7, wide)), at + Vector3(0, wide * 0.25, 0)))
	_rubble.multimesh.instance_count = bits.size()
	for i in bits.size():
		_rubble.multimesh.set_instance_transform(i, bits[i])


## Makes the floor go on past the board, for a place without walls.
func spread(by: float) -> void:
	_ground.mesh.size = Vector2(tiles) + Vector2(by, by) * 2.0


## How light it is where the lamp does not reach.
func gloom(light: float) -> void:
	get_child(0).environment.ambient_light_energy = light


## The same thing in many places. Each place is a tile, `turned` by quarter turns.
func many(mesh: Mesh, material: Material, places: Array, turned := false) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.mesh = mesh
	node.multimesh.instance_count = places.size()
	for i in places.size():
		var quarter := absi(hash(places[i])) % 4 if turned else 0
		node.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, quarter * PI / 2.0), spot(Vector2(places[i]))))
	node.material_override = material
	add_child(node)
	return node


## For games that lay things out on the screen: the floor fills the whole view, and
## `under` says where on it a point of the screen is. True when it was made anew.
func backdrop(view: Vector2, px := 72.0) -> bool:
	if not _fitted.is_empty() and _fitted[1] == view:
		_sky.shadow_enabled = get_tree().root.scaling_3d_scale > 0.9
		return false
	flat = true
	trim = 0.0
	if _sky == null:
		# A lamp's shadow picture is too coarse for so wide a floor and makes stripes.
		_sky = DirectionalLight3D.new()
		_sky.rotation_degrees = Vector3(-58, -38, 0)
		_sky.light_energy = 0.62 * lit
		_sky.light_specular = 0.3
		_sky.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		_sky.directional_shadow_max_distance = 48.0
		_sky.shadow_enabled = get_tree().root.scaling_3d_scale > 0.9
		add_child(_sky)
		lit *= 0.5
	build(Vector2i(ceili(view.x / px) + 1, ceili(view.y / px / sin(TILT)) + 2), {}, 0)
	fit(Rect2(view / 2.0 - Vector2(tiles) * px, Vector2(tiles) * px * 2.0), view, px)
	return true


func under(point: Vector2) -> Vector3:
	var q := (point - _shift) / _focal
	return Vector3(q.x, 0.0, q.y / sin(TILT))


## Up to `most` of one thing, each with a place and a colour of its own.
func copies(mesh: Mesh, material: Material, most: int) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.use_colors = true
	node.multimesh.mesh = mesh
	node.multimesh.instance_count = most
	node.multimesh.visible_instance_count = 0
	node.material_override = material
	node.custom_aabb = AABB(Vector3(-40, -2, -40), Vector3(80, 6, 80))
	add_child(node)
	return node


## Thin walls: each goes from one corner of the tiles to another, in tiles from the
## corner of the board. `set_instance_color` of the answer changes one of them.
func rails(ends: PackedVector2Array, thick := 0.16, high := 0.34) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.use_colors = true
	node.multimesh.mesh = Clay.rounded(Vector3(1.0 + thick, high, thick), thick * 0.3)
	node.multimesh.instance_count = ends.size() / 2
	for i in ends.size() / 2:
		var a := ends[i * 2]
		var b := ends[i * 2 + 1]
		var middle := spot((a + b) / 2.0 - Vector2(0.5, 0.5)) + Vector3(0, high / 2.0, 0)
		# Crossing walls differ by a hair, or their tops would flicker.
		if a.x == b.x:
			middle.y -= 0.004
		node.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, 0.0 if a.y == b.y else PI / 2.0), middle))
		node.multimesh.set_instance_color(i, Color.WHITE)
	node.material_override = paint(Color(0.56, 0.56, 0.56), 1.0, 0.85)
	node.material_override.set_shader_parameter("worn", 0.5)
	add_child(node)
	return node


## The middle of a tile, on the floor.
func spot(tile: Vector2) -> Vector3:
	return Vector3(tile.x - (tiles.x - 1) / 2.0, 0.0, tile.y - (tiles.y - 1) / 2.0)


## Fits the board, with half of its outer walls, into a part of the screen.
func fit(room: Rect2, view: Vector2, widest := 140.0) -> void:
	lamp.shadow_enabled = _sky == null and get_tree().root.scaling_3d_scale > 0.9
	if _fitted == [room, view]:
		return
	_fitted = [room, view]
	_focal = view.y / 2.0 / tan(deg_to_rad(FOV) / 2.0)
	_shift = Vector2.ZERO
	if flat:
		_focal = 1.0
		var whole := _outline()
		_focal = minf(widest, minf(room.size.x / whole.size.x, room.size.y / whole.size.y))
		_shift = room.get_center() - _outline().get_center()
		_far = 30.0
		var off := (view / 2.0 - _shift) / _focal
		camera.set_orthogonal(view.y / _focal, 1.0, 80.0)
		camera.position = Vector3(0, sin(TILT), cos(TILT)) * _far + Vector3(off.x, -off.y * cos(TILT), off.y * sin(TILT))
		return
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


## Turns the look on the board a little, as if the board were tilted.
func lean(by: Vector2) -> void:
	var turn := Basis.from_euler(Vector3(by.y, 0.0, -by.x)).inverse()
	camera.transform = Transform3D(turn, Vector3.ZERO) * Transform3D(Basis(Vector3.RIGHT, -TILT), Vector3(0, sin(TILT), cos(TILT)) * _far)


func _outline() -> Rect2:
	var half := Vector2(tiles) / 2.0 - Vector2(trim, trim)
	var seen := Rect2(project(Vector3(-half.x, WALL, -half.y)), Vector2.ZERO)
	for corner: Vector2 in [Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		seen = seen.expand(project(Vector3(half.x * corner.x, WALL, half.y * corner.y)))
	return seen


## Where a place on the stage is on the screen.
func project(at: Vector3) -> Vector2:
	if flat:
		return Vector2(at.x, at.z * sin(TILT) - at.y * cos(TILT)) * _focal + _shift
	var deep := _far - at.y * sin(TILT) - at.z * cos(TILT)
	return Vector2(at.x, at.z * sin(TILT) - at.y * cos(TILT)) * _focal / deep + _shift


## For drawing flat on the floor of a `flat` stage: takes places in tiles times
## `unit`, from the corner of the board.
func floor_2d(unit := 1.0) -> Transform2D:
	var corner := project(Vector3(-tiles.x / 2.0, 0.0, -tiles.y / 2.0))
	return Transform2D(0.0, Vector2(_focal, _focal * sin(TILT)) / unit, 0.0, corner)


## Pixels across a tile of a `flat` stage.
func tile_px() -> float:
	return _focal


## The tile under a finger, or (-1, -1).
func tile_at(point: Vector2) -> Vector2i:
	var q := (point - _shift) / _focal
	if flat:
		var on := (Vector2(q.x, q.y / sin(TILT)) + Vector2(tiles) / 2.0).floor()
		return Vector2i(on) if Rect2i(Vector2i.ZERO, tiles).has_point(Vector2i(on)) else Vector2i(-1, -1)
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


## A material that shines in the accent, for marks and doors.
static func light(color: Color) -> ShaderMaterial:
	var made := paint(color.darkened(0.8), 0.0, 0.9)
	made.set_shader_parameter("glow", color.darkened(0.08))
	return made


static func steel(color := Color.WHITE, grooves := 1.0) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = STEEL
	made.set_shader_parameter("tint", color)
	made.set_shader_parameter("grooves", grooves)
	return made


## A hole in the floor.
func pit(at: Vector3, r: float) -> MeshInstance3D:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(2.1, 2.1)
	var deep := ShaderMaterial.new()
	deep.shader = PIT
	deep.set_shader_parameter("relief", RELIEF)
	var node := put(mesh, deep)
	node.scale = Vector3.ONE * r
	node.position = at + Vector3(0, 0.008, 0)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
