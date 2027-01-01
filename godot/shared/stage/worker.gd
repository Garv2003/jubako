extends Node3D
## Somebody in a hard hat who walks, turns and pushes.

const Stage := preload("res://shared/stage/lamp_stage.gd")
const Clay := preload("res://shared/stage/clay.gd")
const WHITE := Color(0.86, 0.86, 0.86)
const BLACK := Color(0.03, 0.03, 0.03)

var _turn := Node3D.new()
var _arms: Array[MeshInstance3D] = []
var _legs: Array[MeshInstance3D] = []
var _way := 0.0


func setup(stage: Stage, ink: Color) -> void:
	stage.contact(self, 1.0)
	# Leaning back towards the camera shows the face from above.
	var lean := Node3D.new()
	lean.rotation.x = -0.42
	add_child(lean)
	lean.add_child(_turn)
	var skin := Stage.paint(Color.WHITE, 0.05, 0.45, true)
	skin.set_shader_parameter("spots", 0.0)
	var body := Clay.new()
	body.ball(Vector3(0, 0.42, 0), Vector3(0.23, 0.25, 0.19), ink)
	body.pill(Vector3(-0.07, 0.40, 0.185), Vector3(0.07, 0.40, 0.185), 0.022, BLACK)
	body.ball(Vector3(0, 0.82, 0), Vector3(0.265, 0.245, 0.245), WHITE)
	for side: float in [-1.0, 1.0]:
		body.ball(Vector3(0.095 * side, 0.77, 0.232), Vector3(0.036, 0.055, 0.03), BLACK)
	body.ball(Vector3(0, 0.94, -0.05), Vector3(0.28, 0.225, 0.26), ink)
	body.disc(Vector3(0, 0.945, -0.02), 0.31, 0.035, ink)
	body.pill(Vector3(0, 1.15, -0.17), Vector3(0, 1.16, 0.06), 0.032, ink)
	stage.put(body.mesh(), skin, _turn)
	for side: float in [-1.0, 1.0]:
		var arm := Clay.new()
		arm.pill(Vector3.ZERO, Vector3(0.09 * side, -0.20, 0.04), 0.07, ink)
		arm.ball(Vector3(0.10 * side, -0.25, 0.05), Vector3.ONE * 0.082, WHITE)
		_arms.append(stage.put(arm.mesh(), skin, _turn))
		_arms[-1].position = Vector3(0.22 * side, 0.55, 0)
		var leg := Clay.new()
		leg.pill(Vector3(0, -0.02, 0), Vector3(0, -0.14, 0), 0.095, ink)
		leg.ball(Vector3(0, -0.19, 0.04), Vector3(0.11, 0.075, 0.15), BLACK)
		_legs.append(stage.put(leg.mesh(), skin, _turn))
		_legs[-1].position = Vector3(0.115 * side, 0.26, 0)


## `push` goes from 0 to 1, `step` swings from -1 to 1 while walking.
func pose(way: Vector2, push: float, step: float) -> void:
	_way = atan2(way.x, way.y)
	_turn.rotation = Vector3(push * 0.28, _way, 0.0)
	_turn.position.y = absf(step) * 0.05
	for i in 2:
		var side := i * 2.0 - 1.0
		_arms[i].rotation.x = -push * 1.35 + step * side * 0.6
		_legs[i].rotation.x = -step * side * 0.7
