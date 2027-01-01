extends Node3D
## Somebody in a hard hat who walks, turns and pushes.

const Stage := preload("res://shared/stage/lamp_stage.gd")
const Clay := preload("res://shared/stage/clay.gd")
const Person := preload("res://shared/people/person.gd")

var _turn := Node3D.new()
var _who := Person.new()
var _way := 0.0


## With `beam` the hat has a lamp that shines, and there is a pack on the back.
func setup(stage: Stage, ink: Color, beam := false) -> void:
	stage.contact(self, 1.0)
	# Leaning back towards the camera shows the face from above.
	var lean := Node3D.new()
	lean.rotation.x = -0.42
	add_child(lean)
	lean.add_child(_turn)
	_who.setup(preload("res://shared/people/worker.res"), ink)
	_who.rotation.y = PI
	_turn.add_child(_who)
	if beam:
		var pack := Clay.new()
		pack.box(Vector3(0, 0.44, -0.24), Vector3(0.32, 0.30, 0.15), 0.05, Color(0.55, 0.55, 0.55))
		pack.pill(Vector3(-0.15, 0.62, -0.25), Vector3(0.15, 0.62, -0.25), 0.06, Color(0.75, 0.75, 0.75))
		stage.put(pack.mesh(), Stage.paint(Color.WHITE, 0.05, 0.45, true), _turn)
		var bulb := Clay.new()
		bulb.ball(Vector3(0, 1.063, 0.27), Vector3(0.075, 0.075, 0.06), Color.WHITE)
		stage.put(bulb.mesh(), Stage.light(Color.WHITE), _turn)


## `push` goes from 0 to 1, `step` swings from -1 to 1 while walking.
func pose(way: Vector2, push: float, step: float) -> void:
	if way != Vector2.ZERO:
		_way = atan2(way.x, way.y)
	_turn.rotation = Vector3(push * 0.20, _way, 0.0)
	_turn.position.y = absf(step) * 0.05
	_who.turn("chest", Vector3(-push * 0.12, step * 0.14, 0))
	_who.turn("head", Vector3(push * 0.15, -step * 0.10, step * 0.04))
	for i in 2:
		var end := "L" if i == 0 else "R"
		var side := i * 2.0 - 1.0
		_who.turn("arm" + end, Vector3(push * 1.25 - step * side * 0.6, 0, 0))
		_who.turn("fore" + end, Vector3(0.25 * (1.0 - push), 0, 0))
		_who.turn("leg" + end, Vector3(step * side * 0.7, 0, 0))
		_who.turn("shin" + end, Vector3(-maxf(0.0, -step * side) * 0.5, 0, 0))
