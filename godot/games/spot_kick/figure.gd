extends Node3D
## A football player, about two units tall, with the middle at the origin so it
## can lean and dive. Looks along -z until turned round.

const Person := preload("res://shared/people/person.gd")
const MIDDLE := 0.98

var _all := Node3D.new()
var _who: Array[Person] = []


func _init() -> void:
	add_child(_all)
	for mesh: Mesh in [preload("res://shared/people/footballer.res"), preload("res://shared/people/keeper.res")]:
		var person := Person.new()
		person.setup(mesh, Color.WHITE)
		person.position.y = -MIDDLE
		_all.add_child(person)
		_who.append(person)
	keep(false)


## The side above also wears bands, so the two differ in more than shade.
func wear(material: StandardMaterial3D, band: bool) -> void:
	for person in _who:
		person.look.set_shader_parameter("tint", material.albedo_color)
		person.look.set_shader_parameter("band", band)


## The keeper looks up the field and wears gloves.
func keep(keeps: bool) -> void:
	_all.rotation.y = PI if keeps else 0.0
	_who[0].visible = not keeps
	_who[1].visible = keeps


## `swing` is where the legs are in a step; `up` how far the arms are raised.
func move(swing: float, up: float) -> void:
	for person in _who:
		if not person.visible:
			continue
		# The shoulders turn against the hips, and the head stays on the ball.
		person.turn("hips", Vector3(0, swing * 0.16, 0))
		person.turn("chest", Vector3(-0.10 * absf(swing), -swing * 0.34, 0))
		person.turn("head", Vector3(-0.12, swing * 0.18, 0))
		for i in 2:
			var end := "L" if i == 0 else "R"
			var way := 1.0 if i == 0 else -1.0
			var step := swing * way
			person.turn("leg" + end, Vector3(step, 0, -way * 0.05))
			person.turn("shin" + end, Vector3(-0.14 - maxf(0.0, -step) * 1.3, 0, 0))
			person.turn("foot" + end, Vector3(0.10 - maxf(0.0, -step) * 0.5, 0, 0))
			person.turn("arm" + end, Vector3(-step * 0.8, 0, -way * (up * 2.4 - 0.12)))
			person.turn("fore" + end, Vector3((0.35 + absf(swing) * 0.9) * (1.0 - up), 0, 0))
