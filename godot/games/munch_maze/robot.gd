extends Node3D
## A round cleaning robot of steel. The lamp on its lid has the shape of what it
## does; it looks along x.

const Stage := preload("res://shared/stage/lamp_stage.gd")
const Clay := preload("res://shared/stage/clay.gd")
const WHITE := Color.WHITE

var _shell: ShaderMaterial
var _lamp: ShaderMaterial
var _eyes: ShaderMaterial
var _sign: MeshInstance3D
var _cross: MeshInstance3D
var _brushes: Array[MeshInstance3D] = []


func setup(stage: Stage, mind: int) -> void:
	stage.contact(self, 1.05)
	_shell = Stage.steel(WHITE, 0.0)
	_shell.set_shader_parameter("brushed", 1.0)
	var shell := Clay.new()
	shell.disc(Vector3(0, 0.13, 0), 0.36, 0.20, WHITE)
	shell.disc(Vector3(0, 0.26, 0), 0.30, 0.07, WHITE)
	stage.put(shell.mesh(), _shell, self)
	var band := Clay.new()
	band.hoop(Vector3(0, 0.10, 0), 0.355, 0.03, WHITE)
	stage.put(band.mesh(), Stage.paint(Color(0.05, 0.05, 0.05), 0.0, 0.8, true), self)
	# A visor in front with two eyes that shine.
	var face := Clay.new()
	face.box(Vector3(0.335, 0.17, 0), Vector3(0.07, 0.13, 0.36), 0.03, Color(0.03, 0.03, 0.03))
	stage.put(face.mesh(), Stage.paint(WHITE, 0.0, 0.3, true), self)
	_eyes = Stage.light(WHITE)
	var eyes := Clay.new()
	for side: float in [-1.0, 1.0]:
		eyes.ball(Vector3(0.365, 0.20, 0.09 * side), Vector3(0.025, 0.035, 0.04), WHITE)
	stage.put(eyes.mesh(), _eyes, self)
	_lamp = Stage.paint(Color(0.03, 0.03, 0.03), 0.0, 0.5, true)
	var sign := Clay.new()
	match mind:
		0:
			sign.disc(Vector3.ZERO, 0.13, 0.05, WHITE)
		1:
			sign.box(Vector3(0.05, 0, 0), Vector3(0.10, 0.05, 0.34), 0.02, WHITE)
		2:
			sign.box(Vector3.ZERO, Vector3(0.24, 0.05, 0.24), 0.02, WHITE)
		3:
			for side: float in [-1.0, 1.0]:
				sign.disc(Vector3(0, 0, 0.12 * side), 0.085, 0.05, WHITE)
	_sign = stage.put(sign.mesh(), _lamp, self)
	_sign.position.y = 0.31
	var cross := Clay.new()
	for turn: float in [PI / 4.0, -PI / 4.0]:
		cross.add(Clay.rounded(Vector3(0.36, 0.05, 0.08), 0.02), Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO), WHITE)
	_cross = stage.put(cross.mesh(), _lamp, self)
	_cross.position.y = 0.31
	var hairs := Stage.paint(Color(0.75, 0.75, 0.75), 0.0, 0.9, true)
	for side: float in [-1.0, 1.0]:
		var brush := Clay.new()
		for turn: float in [0.0, PI / 3.0, PI * 2.0 / 3.0]:
			brush.add(Clay.rounded(Vector3(0.28, 0.03, 0.035), 0.01), Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO), WHITE)
		_brushes.append(stage.put(brush.mesh(), hairs, self))
		_brushes[-1].position = Vector3(0.25, 0.04, 0.24 * side)


## `tone` is how bright its steel is, `weak` shows a cross, `alarm` lights its sign.
func pose(way: Vector2, tone: float, weak: bool, alarm: bool, spin: float) -> void:
	if way != Vector2.ZERO:
		rotation.y = -way.angle()
	_shell.set_shader_parameter("tint", Color(tone, tone, tone))
	_lamp.set_shader_parameter("glow", Color.WHITE if alarm else Color.BLACK)
	_eyes.set_shader_parameter("glow", Color(0.15, 0.15, 0.15) if weak else Color(0.9, 0.9, 0.9) * minf(tone, 1.0))
	_sign.visible = not weak
	_cross.visible = weak
	for i in 2:
		_brushes[i].rotation.y = spin * (1.0 if i else -1.0)
