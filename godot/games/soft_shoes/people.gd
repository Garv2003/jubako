extends RefCounted
## The cat burglar and the night guards, for the lamp stage. Both look along z
## when their turn is 0, and lean back a little to show their faces from above.

const Stage := preload("res://shared/stage/lamp_stage.gd")
const Clay := preload("res://shared/stage/clay.gd")
const WHITE := Color(0.86, 0.86, 0.86)
const BLACK := Color(0.02, 0.02, 0.02)


class Somebody extends Node3D:
	var turn := Node3D.new()
	var legs: Array[MeshInstance3D] = []
	var skin := Stage.paint(Color.WHITE, 0.05, 0.5, true)

	func _make(stage: Stage, wide: float) -> void:
		skin.set_shader_parameter("spots", 0.0)
		stage.contact(self, wide)
		var lean := Node3D.new()
		lean.rotation.x = -0.5
		add_child(lean)
		lean.add_child(turn)

	func _leg(stage: Stage, side: float, ink: Color, shoe: Color) -> void:
		var leg := Clay.new()
		leg.pill(Vector3.ZERO, Vector3(0, -0.13, 0), 0.075, ink)
		leg.ball(Vector3(0, -0.18, 0.04), Vector3(0.095, 0.065, 0.13), shoe)
		legs.append(stage.put(leg.mesh(), skin, turn))
		legs[-1].position = Vector3(0.11 * side, 0.24, 0)

	func _walk(step: float, far: float) -> void:
		for i in 2:
			legs[i].rotation.x = step * far * (1.0 if i else -1.0)


class Cat extends Somebody:
	var tail: MeshInstance3D

	func setup(stage: Stage, ink: Color) -> void:
		_make(stage, 0.9)
		var pale := ink.lerp(Color.WHITE, 0.65)
		var body := Clay.new()
		body.ball(Vector3(0, 0.38, 0), Vector3(0.20, 0.23, 0.17), ink)
		body.ball(Vector3(0, 0.37, 0.07), Vector3(0.13, 0.17, 0.12), pale)
		body.ball(Vector3(0, 0.76, 0), Vector3(0.27, 0.22, 0.23), ink)
		# The band of a thief, tied at the back.
		body.ball(Vector3(0, 0.79, 0.015), Vector3(0.272, 0.085, 0.235), BLACK)
		for side: float in [-1.0, 1.0]:
			body.pill(Vector3(0.02 * side, 0.79, -0.24), Vector3(0.10 * side, 0.70, -0.34), 0.03, BLACK)
			body.pill(Vector3(0.14 * side, 0.90, 0), Vector3(0.185 * side, 1.03, 0), 0.075, ink)
			body.pill(Vector3(0.145 * side, 0.92, 0.045), Vector3(0.18 * side, 1.01, 0.045), 0.045, pale)
			body.ball(Vector3(0.10 * side, 0.79, 0.215), Vector3(0.065, 0.06, 0.035), Color.WHITE)
			body.ball(Vector3(0.10 * side, 0.79, 0.245), Vector3(0.022, 0.048, 0.016), BLACK)
			body.ball(Vector3(0.05 * side, 0.665, 0.20), Vector3(0.065, 0.045, 0.05), pale)
			for lift: float in [-0.02, 0.025]:
				body.pill(Vector3(0.10 * side, 0.67, 0.21), Vector3(0.29 * side, 0.67 + lift, 0.19), 0.007, Color.WHITE)
			body.pill(Vector3(0.19 * side, 0.50, 0.02), Vector3(0.22 * side, 0.36, 0.11), 0.055, ink)
			body.ball(Vector3(0.22 * side, 0.34, 0.13), Vector3.ONE * 0.062, pale)
		body.ball(Vector3(0, 0.70, 0.245), Vector3(0.03, 0.022, 0.02), BLACK)
		stage.put(body.mesh(), skin, turn)
		for side: float in [-1.0, 1.0]:
			_leg(stage, side, ink, pale)
		var long := Clay.new()
		var from := Vector3.ZERO
		for i in 7:
			var to := Vector3(sin(i * 0.55) * 0.10, 0.05 * i + 0.012 * i * i * 0.5, -0.07 * (i + 1) + 0.006 * i * i)
			long.pill(from, to, 0.05, pale if i == 6 else ink)
			from = to
		tail = stage.put(long.mesh(), skin, turn)
		tail.position = Vector3(0, 0.28, -0.14)

	func pose(way: Vector2, step: float, time: float) -> void:
		turn.rotation.y = lerp_angle(turn.rotation.y, atan2(way.x, way.y), 0.3)
		turn.position.y = absf(step) * 0.05
		turn.rotation.z = step * 0.06
		tail.rotation.y = sin(time * 2.4) * 0.35 + step * 0.2
		_walk(step, 0.7)


class Guard extends Somebody:
	var head: MeshInstance3D
	var shut: MeshInstance3D
	var eyes: MeshInstance3D
	var torch: Node3D

	func setup(stage: Stage) -> void:
		_make(stage, 1.0)
		var coat := Color(0.46, 0.46, 0.46)
		var body := Clay.new()
		body.ball(Vector3(0, 0.42, 0), Vector3(0.24, 0.27, 0.19), coat)
		body.pill(Vector3(0, 0.60, 0.145), Vector3(0, 0.36, 0.195), 0.03, BLACK)  # a tie
		for y: float in [0.36, 0.47, 0.57]:
			body.ball(Vector3(0.075, y, 0.185), Vector3(0.02, 0.02, 0.015), WHITE)
		body.ball(Vector3(-0.105, 0.53, 0.165), Vector3(0.042, 0.042, 0.02), WHITE)  # a badge
		body.hoop(Vector3(0, 0.29, 0), 0.205, 0.03, BLACK)
		body.pill(Vector3(-0.22, 0.56, 0), Vector3(-0.29, 0.34, 0.04), 0.07, coat)
		body.ball(Vector3(-0.30, 0.29, 0.05), Vector3.ONE * 0.072, WHITE)
		stage.put(body.mesh(), skin, turn)
		var face := Clay.new()
		face.ball(Vector3(0, 0.83, 0), Vector3(0.235, 0.215, 0.215), WHITE)
		face.ball(Vector3(0, 0.79, 0.215), Vector3(0.042, 0.038, 0.04), Color(0.7, 0.7, 0.7))
		for side: float in [-1.0, 1.0]:
			face.pill(Vector3(0.015 * side, 0.745, 0.215), Vector3(0.10 * side, 0.725, 0.19), 0.026, BLACK)  # a moustache
			face.ball(Vector3(0.235 * side, 0.82, 0), Vector3(0.035, 0.05, 0.04), WHITE)
		face.disc(Vector3(0, 0.945, 0.03), 0.245, 0.075, BLACK)
		face.disc(Vector3(0, 1.01, -0.02), 0.30, 0.09, coat)
		face.ball(Vector3(0, 0.935, 0.15), Vector3(0.20, 0.022, 0.15), BLACK)  # the peak
		face.ball(Vector3(0, 0.99, 0.265), Vector3(0.045, 0.045, 0.025), WHITE)
		head = stage.put(face.mesh(), skin, turn)
		var open := Clay.new()
		var lids := Clay.new()
		for side: float in [-1.0, 1.0]:
			open.eye(Vector3(0.085 * side, 0.855, 0.20), Vector3(0.034, 0.045, 0.03))
			lids.pill(Vector3(0.05 * side, 0.85, 0.215), Vector3(0.12 * side, 0.845, 0.20), 0.013, BLACK)
		eyes = stage.put(open.mesh(), skin, turn)
		shut = stage.put(lids.mesh(), skin, turn)
		for side: float in [-1.0, 1.0]:
			_leg(stage, side, coat, BLACK)
		torch = Node3D.new()
		turn.add_child(torch)
		var arm := Clay.new()
		arm.pill(Vector3(0.22, 0.56, 0), Vector3(0.22, 0.44, 0.22), 0.07, coat)
		arm.ball(Vector3(0.22, 0.43, 0.27), Vector3.ONE * 0.075, WHITE)
		arm.pill(Vector3(0.22, 0.44, 0.26), Vector3(0.22, 0.44, 0.40), 0.045, BLACK)
		arm.ball(Vector3(0.22, 0.44, 0.44), Vector3(0.075, 0.075, 0.05), Color(0.5, 0.5, 0.5))
		stage.put(arm.mesh(), skin, torch)
		var bulb := Clay.new()
		bulb.ball(Vector3(0.22, 0.44, 0.475), Vector3(0.058, 0.058, 0.03), Color.WHITE)
		stage.put(bulb.mesh(), Stage.light(Color.WHITE), torch)

	func pose(angle: float, asleep: bool, step: float, time: float) -> void:
		turn.rotation.y = PI / 2.0 - angle
		if asleep:
			turn.rotation.y = 0.0
		eyes.visible = not asleep
		shut.visible = asleep
		torch.visible = not asleep
		turn.scale.y = 1.0 + (0.025 * sin(time * 1.8) if asleep else 0.0)
		_walk(step, 0.55)
