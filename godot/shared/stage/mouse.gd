extends Node3D
## A mouse that runs: big ears, a pointed nose and a tail that swings. It looks
## along x. About one tile long.

const Stage := preload("res://shared/stage/lamp_stage.gd")
const Clay := preload("res://shared/stage/clay.gd")
const BLACK := Color(0.03, 0.03, 0.03)

var _body: MeshInstance3D
var _tail: MeshInstance3D
var _feet: Array[MeshInstance3D] = []


func setup(stage: Stage, ink: Color) -> void:
	stage.contact(self, 0.95)
	var fur := Stage.paint(Color.WHITE, 0.10, 0.6, true)
	fur.set_shader_parameter("spots", 0.15)
	var inner := ink.lerp(Color.WHITE, 0.55)
	var body := Clay.new()
	body.ball(Vector3(-0.10, 0.21, 0), Vector3(0.25, 0.20, 0.19), ink)
	body.ball(Vector3(0.17, 0.22, 0), Vector3(0.19, 0.15, 0.145), ink)
	body.ball(Vector3(0.30, 0.17, 0), Vector3(0.08, 0.07, 0.085), inner)
	body.ball(Vector3(-0.16, 0.30, 0), Vector3(0.13, 0.11, 0.06), ink.darkened(0.3))  # a darker back
	body.ball(Vector3(0.365, 0.20, 0), Vector3(0.045, 0.04, 0.045), BLACK)
	for side: float in [-1.0, 1.0]:
		body.ball(Vector3(0.06, 0.37, 0.17 * side), Vector3(0.055, 0.13, 0.13), ink)
		body.ball(Vector3(0.095, 0.375, 0.17 * side), Vector3(0.04, 0.085, 0.085), inner)
		body.eye(Vector3(0.235, 0.32, 0.085 * side), Vector3(0.045, 0.045, 0.045), Vector3.UP)
		for lift: float in [-0.02, 0.02]:
			body.pill(Vector3(0.30, 0.20, 0.05 * side), Vector3(0.27 + lift * 2.0, 0.21 + lift, 0.22 * side), 0.006, Color.WHITE)
	_body = stage.put(body.mesh(), fur, self)
	var tail := Clay.new()
	var from := Vector3.ZERO
	for i in 5:
		var to := Vector3(-0.09 * (i + 1), 0.02 * i, sin(i * 1.1) * 0.05)
		tail.pill(from, to, 0.028 - i * 0.003, inner)
		from = to
	_tail = stage.put(tail.mesh(), fur, self)
	_tail.position = Vector3(-0.32, 0.12, 0)
	for i in 4:
		var foot := Clay.new()
		foot.ball(Vector3.ZERO, Vector3(0.07, 0.045, 0.05), inner)
		_feet.append(stage.put(foot.mesh(), fur, self))


## `step` swings from -1 to 1 while it runs.
func pose(angle: float, step: float) -> void:
	rotation.y = -angle
	_body.position.y = absf(step) * 0.03
	_body.rotation.z = step * 0.05
	_tail.rotation.y = step * 0.5
	for i in 4:
		var side := -1.0 if i % 2 else 1.0
		var front := 1.0 if i < 2 else -1.0
		_feet[i].position = Vector3(0.13 * front + 0.07 * step * side * front, 0.045, 0.14 * side)
