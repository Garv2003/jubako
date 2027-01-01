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


## With `beam` the hat has a lamp that shines, and there is a pack on the back.
func setup(stage: Stage, ink: Color, beam := false) -> void:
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
	var dim := ink.darkened(0.45)
	body.box(Vector3(0, 0.45, 0.165), Vector3(0.17, 0.11, 0.05), 0.02, dim)  # a pocket
	body.hoop(Vector3(0, 0.30, 0), 0.20, 0.028, BLACK)
	body.box(Vector3(0, 0.30, 0.215), Vector3(0.07, 0.055, 0.03), 0.012, WHITE)
	body.ball(Vector3(0, 0.735, 0.245), Vector3(0.03, 0.025, 0.025), Color(0.62, 0.62, 0.62))  # a nose
	body.ball(Vector3(0, 0.82, 0), Vector3(0.265, 0.245, 0.245), WHITE)
	for side: float in [-1.0, 1.0]:
		body.eye(Vector3(0.095 * side, 0.78, 0.225), Vector3(0.042, 0.062, 0.035))
		# Straps over the shoulders, with a button each.
		body.pill(Vector3(0.12 * side, 0.625, -0.12), Vector3(0.115 * side, 0.55, 0.155), 0.03, dim)
		body.ball(Vector3(0.115 * side, 0.535, 0.175), Vector3(0.028, 0.028, 0.02), WHITE)
		body.ball(Vector3(0.265 * side, 0.80, 0.0), Vector3(0.035, 0.055, 0.045), WHITE)
	body.ball(Vector3(0, 0.94, -0.05), Vector3(0.28, 0.225, 0.26), ink)
	body.disc(Vector3(0, 0.945, -0.02), 0.31, 0.035, ink)
	for side: float in [-1.0, 0.0, 1.0]:
		body.pill(Vector3(0.085 * side, 1.15 - absf(side) * 0.025, -0.17), Vector3(0.085 * side, 1.155 - absf(side) * 0.025, 0.05), 0.022, ink.lightened(0.25))
	body.ball(Vector3(0, 1.02, 0.205), Vector3(0.05, 0.05, 0.03), WHITE)
	if beam:
		body.box(Vector3(0, 0.50, -0.24), Vector3(0.34, 0.34, 0.16), 0.05, Color(0.55, 0.55, 0.55))
		body.pill(Vector3(-0.17, 0.72, -0.24), Vector3(0.17, 0.72, -0.24), 0.07, Color(0.75, 0.75, 0.75))
		var bulb := Clay.new()
		bulb.ball(Vector3(0, 1.03, 0.20), Vector3(0.085, 0.085, 0.06), Color.WHITE)
		stage.put(bulb.mesh(), Stage.light(Color.WHITE), _turn)
	stage.put(body.mesh(), skin, _turn)
	for side: float in [-1.0, 1.0]:
		var arm := Clay.new()
		arm.pill(Vector3.ZERO, Vector3(0.09 * side, -0.20, 0.04), 0.07, ink)
		arm.ball(Vector3(0.10 * side, -0.25, 0.05), Vector3.ONE * 0.088, WHITE)
		arm.ball(Vector3(0.05 * side, -0.25, 0.10), Vector3.ONE * 0.04, WHITE)
		arm.hoop(Vector3(0.088 * side, -0.185, 0.035), 0.062, 0.022, BLACK)
		_arms.append(stage.put(arm.mesh(), skin, _turn))
		_arms[-1].position = Vector3(0.22 * side, 0.55, 0)
		var leg := Clay.new()
		leg.pill(Vector3(0, -0.02, 0), Vector3(0, -0.14, 0), 0.095, ink)
		leg.ball(Vector3(0, -0.19, 0.04), Vector3(0.11, 0.075, 0.15), BLACK)
		_legs.append(stage.put(leg.mesh(), skin, _turn))
		_legs[-1].position = Vector3(0.115 * side, 0.26, 0)


## `push` goes from 0 to 1, `step` swings from -1 to 1 while walking.
func pose(way: Vector2, push: float, step: float) -> void:
	if way != Vector2.ZERO:
		_way = atan2(way.x, way.y)
	_turn.rotation = Vector3(push * 0.28, _way, 0.0)
	_turn.position.y = absf(step) * 0.05
	for i in 2:
		var side := i * 2.0 - 1.0
		_arms[i].rotation.x = -push * 1.35 + step * side * 0.6
		_legs[i].rotation.x = -step * side * 0.7
