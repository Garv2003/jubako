extends RefCounted
## The cat burglar and the night guards, for the lamp stage. Both look along z
## when their turn is 0, and lean back a little to show their faces from above.

const Stage := preload("res://shared/stage/lamp_stage.gd")
const Clay := preload("res://shared/stage/clay.gd")
const Person := preload("res://shared/people/person.gd")
const BLACK := Color(0.02, 0.02, 0.02)


class Somebody extends Node3D:
	var turn := Node3D.new()
	var who := Person.new()

	func _make(stage: Stage, wide: float, mesh: Mesh, ink: Color) -> void:
		stage.contact(self, wide)
		var lean := Node3D.new()
		lean.rotation.x = -0.5
		add_child(lean)
		lean.add_child(turn)
		who.setup(mesh, ink)
		who.rotation.y = PI
		turn.add_child(who)

	func _walk(step: float, far: float) -> void:
		who.turn("legL", Vector3(step * far, 0, 0))
		who.turn("legR", Vector3(-step * far, 0, 0))


class Cat extends Somebody:
	func setup(stage: Stage, ink: Color) -> void:
		_make(stage, 0.9, preload("res://shared/people/cat.res"), ink)

	func pose(way: Vector2, step: float, time: float) -> void:
		turn.rotation.y = lerp_angle(turn.rotation.y, atan2(way.x, way.y), 0.3)
		turn.position.y = absf(step) * 0.05
		turn.rotation.z = step * 0.06
		who.turn("tail", Vector3(sin(time * 1.7) * 0.10, sin(time * 2.4) * 0.35 + step * 0.2, 0))
		who.turn("head", Vector3(0, 0, sin(time * 1.3) * 0.05 - step * 0.05))
		_walk(step, 0.7)


class Guard extends Somebody:
	const AWAKE := preload("res://shared/people/guard.res")
	const ASLEEP := preload("res://shared/people/guard_asleep.res")
	var torch := Node3D.new()

	func setup(stage: Stage) -> void:
		_make(stage, 1.0, AWAKE, Color.WHITE)
		turn.add_child(torch)
		var skin := Stage.paint(Color.WHITE, 0.05, 0.5, true)
		skin.set_shader_parameter("spots", 0.0)
		var tube := Clay.new()
		tube.pill(Vector3(-0.22, 0.44, 0.26), Vector3(-0.22, 0.44, 0.40), 0.045, BLACK)
		tube.ball(Vector3(-0.22, 0.44, 0.44), Vector3(0.075, 0.075, 0.05), Color(0.5, 0.5, 0.5))
		stage.put(tube.mesh(), skin, torch)
		var bulb := Clay.new()
		bulb.ball(Vector3(-0.22, 0.44, 0.475), Vector3(0.058, 0.058, 0.03), Color.WHITE)
		stage.put(bulb.mesh(), Stage.light(Color.WHITE), torch)

	func pose(angle: float, asleep: bool, step: float, time: float) -> void:
		turn.rotation.y = 0.0 if asleep else PI / 2.0 - angle
		who.change(ASLEEP if asleep else AWAKE)
		torch.visible = not asleep
		turn.scale.y = 1.0 + (0.025 * sin(time * 1.8) if asleep else 0.0)
		# Asleep the chin goes down, awake the eyes go from side to side.
		who.turn("head", Vector3(-0.22, 0, 0.12) if asleep else Vector3(0, sin(time * 1.1) * 0.12, 0))
		_walk(step, 0.55)
