extends Node3D
## A banded snake for the lamp stage. The body is one ball in many places, so it
## bends anywhere and is one draw call.

const Stage := preload("res://shared/stage/lamp_stage.gd")
const Clay := preload("res://shared/stage/clay.gd")
const MOST := 700
const BAND := 7  # points from one dark band to the next

var _body := MultiMesh.new()
var _head := Node3D.new()
var _tongue: MeshInstance3D
var _wide := 0.46


func setup(stage: Stage, ink: Color, wide: float) -> void:
	_wide = wide
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 14
	ball.rings = 6
	_body.transform_format = MultiMesh.TRANSFORM_3D
	_body.use_colors = true
	_body.mesh = ball
	_body.instance_count = MOST
	var node := MultiMeshInstance3D.new()
	node.multimesh = _body
	node.material_override = Stage.paint(Color.WHITE, 0.25, 0.45)
	node.custom_aabb = AABB(Vector3(-20, -1, -20), Vector3(40, 3, 40))
	add_child(node)
	add_child(_head)
	_head.scale = Vector3.ONE * wide / 0.46
	stage.contact(_head, 1.1)
	var skin := Stage.paint(Color.WHITE, 0.12, 0.35, true)
	skin.set_shader_parameter("spots", 0.25)
	skin.set_shader_parameter("shine", 0.12)
	var pale := ink.lerp(Color.WHITE, 0.55)
	var face := Clay.new()
	# It looks along x.
	face.ball(Vector3(0.02, 0.27, 0), Vector3(0.34, 0.19, 0.29), ink)
	face.ball(Vector3(0.24, 0.23, 0), Vector3(0.24, 0.14, 0.21), ink)
	face.ball(Vector3(0.20, 0.15, 0), Vector3(0.26, 0.09, 0.20), pale)
	face.ball(Vector3(-0.10, 0.42, 0), Vector3(0.14, 0.05, 0.08), ink.darkened(0.45))
	for side: float in [-1.0, 1.0]:
		face.ball(Vector3(0.10, 0.37, 0.17 * side), Vector3(0.105, 0.10, 0.10), Color.WHITE)
		face.ball(Vector3(0.14, 0.42, 0.185 * side), Vector3(0.058, 0.06, 0.05), Color(0.01, 0.01, 0.01))
		face.ball(Vector3(0.12, 0.475, 0.17 * side), Vector3(0.02, 0.014, 0.02), Color.WHITE)
		face.ball(Vector3(0.43, 0.29, 0.07 * side), Vector3(0.022, 0.018, 0.022), Color(0.02, 0.02, 0.02))
	stage.put(face.mesh(), skin, _head)
	var fork := Clay.new()
	fork.pill(Vector3.ZERO, Vector3(0.16, 0, 0), 0.02, Color.WHITE)
	for side: float in [-1.0, 1.0]:
		fork.pill(Vector3(0.16, 0, 0), Vector3(0.24, 0, 0.05 * side), 0.016, Color.WHITE)
	_tongue = stage.put(fork.mesh(), Stage.light(Color.WHITE), _head)
	_tongue.position = Vector3(0.44, 0.20, 0)


## `tail` is on the stage already, oldest first. `laid` is how many points there have
## ever been, so that bands stay where they are while the snake goes on.
func lay(tail: PackedVector3Array, laid: int) -> void:
	var many := mini(tail.size(), MOST)
	var skip := tail.size() - many
	for i in many:
		var wide := _wide * lerpf(0.42, 1.0, smoothstep(0.0, 1.0, minf(1.0, i / 16.0)))
		_body.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(wide, wide * 0.85, wide)), tail[skip + i] + Vector3(0, wide * 0.40, 0)))
		var tone := 0.10 if posmod(laid - many + i, BAND) < 2 else 0.86
		_body.set_instance_color(i, Color(tone, tone, tone))
	_body.visible_instance_count = many


func look(at: Vector3, angle: float, lick: float) -> void:
	_head.position = at
	_head.rotation.y = -angle
	_tongue.visible = lick > 0.0
	_tongue.scale.x = maxf(0.05, lick)
