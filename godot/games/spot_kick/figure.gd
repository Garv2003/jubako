extends Node3D
## A football player, about two units tall, with the middle at the origin so it
## can lean and dive. Looks along -z until turned round.

const Clay := preload("res://shared/stage/clay.gd")
const Motor := preload("res://shared/stage/motor.gd")

const SKIN := Color(0.80, 0.80, 0.80, 0.8)
const HAIR := Color(0.16, 0.16, 0.16, 0.8)
const SHORTS := Color(0.20, 0.20, 0.20, 0.8)
const KNEE := 0.36

var _all := Node3D.new()
var _look := Motor.paint(Color.WHITE)
var _belt: MeshInstance3D
var _gloves: Array[MeshInstance3D] = []
var _legs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _arms: Array[Node3D] = []


func _init() -> void:
	add_child(_all)
	var upright := Basis(Vector3.BACK, PI / 2.0)
	var body := Clay.new()
	# From the hips to the neck: [height, half depth, left, right].
	body.loft([[-0.20, 0.125, -0.185, 0.185], [-0.05, 0.128, -0.185, 0.185], [0.14, 0.145, -0.225, 0.225], [0.32, 0.150, -0.270, 0.270],
			[0.42, 0.125, -0.250, 0.250], [0.49, 0.075, -0.105, 0.105]], 2.6, Motor.CLOTH, upright)
	body.loft([[-0.36, 0.12, -0.16, 0.16], [-0.30, 0.135, -0.195, 0.195], [-0.17, 0.134, -0.192, 0.192], [-0.15, 0.12, -0.18, 0.18]], 2.8, SHORTS, upright)
	body.pill(Vector3(0, 0.46, 0), Vector3(0, 0.58, -0.01), 0.07, SKIN)
	body.ball(Vector3(0, 0.72, -0.01), Vector3(0.150, 0.185, 0.165), SKIN)
	body.ball(Vector3(0, 0.785, 0.028), Vector3(0.165, 0.150, 0.168), HAIR)
	body.ball(Vector3(0, 0.70, -0.175), Vector3(0.024, 0.030, 0.030), SKIN)
	for side: float in [-1.0, 1.0]:
		body.ball(Vector3(side * 0.152, 0.71, 0), Vector3(0.025, 0.042, 0.03), SKIN)
		body.ball(Vector3(side * 0.055, 0.735, -0.158), Vector3(0.020, 0.026, 0.014), Motor.BLACK)
	# The number on the back: 10.
	body.box(Vector3(-0.085, 0.17, 0.152), Vector3(0.035, 0.20, 0.02), 0.0, Motor.BLACK)
	for side: float in [-1.0, 1.0]:
		body.box(Vector3(0.06 + side * 0.045, 0.17, 0.152), Vector3(0.03, 0.20, 0.02), 0.0, Motor.BLACK)
		body.box(Vector3(0.06, 0.17 + side * 0.085, 0.152), Vector3(0.09, 0.03, 0.02), 0.0, Motor.BLACK)
	_all.add_child(Motor.node(body.mesh(), _look))
	var band := Clay.new()
	band.loft([[0.00, 0.142, -0.205, 0.205], [0.06, 0.146, -0.215, 0.215]], 2.6, Motor.BLACK, upright)
	_belt = Motor.node(band.mesh(), _look)
	_all.add_child(_belt)
	for side: float in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.11, -0.26, 0)
		_all.add_child(leg)
		var thigh := Clay.new()
		thigh.pill(Vector3(0, 0, 0), Vector3(side * 0.015, -0.17, 0), 0.108, SHORTS)
		thigh.pill(Vector3(side * 0.01, -0.18, 0), Vector3(0, -KNEE, 0), 0.074, SKIN)
		leg.add_child(Motor.node(thigh.mesh(), _look))
		var shin := Clay.new()
		shin.pill(Vector3(0, 0, 0), Vector3(0, -0.10, 0.008), 0.066, SKIN)
		shin.pill(Vector3(0, -0.10, 0.012), Vector3(0, -0.29, 0), 0.068, Motor.CLOTH)
		shin.loft([[-0.19, 0.045, -0.385, -0.325], [-0.13, 0.058, -0.39, -0.305], [0.0, 0.056, -0.39, -0.27], [0.07, 0.048, -0.39, -0.28]], 3.0, Motor.BLACK, Basis(Vector3.UP, -PI / 2.0))
		var low := Node3D.new()
		low.position.y = -KNEE
		low.add_child(Motor.node(shin.mesh(), _look))
		leg.add_child(low)
		_legs.append(leg)
		_shins.append(low)
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.27, 0.37, 0)
		_all.add_child(arm)
		var limb := Clay.new()
		limb.pill(Vector3.ZERO, Vector3(side * 0.02, -0.17, 0), 0.078, Motor.CLOTH)
		limb.pill(Vector3(side * 0.02, -0.18, 0), Vector3(side * 0.02, -0.29, -0.01), 0.052, SKIN)
		limb.pill(Vector3(side * 0.02, -0.29, -0.01), Vector3(side * 0.01, -0.50, -0.07), 0.045, SKIN)
		limb.ball(Vector3(side * 0.01, -0.57, -0.09), Vector3(0.045, 0.065, 0.05), SKIN)
		arm.add_child(Motor.node(limb.mesh(), _look))
		var glove := Clay.new()
		glove.ball(Vector3(side * 0.01, -0.58, -0.09), Vector3(0.085, 0.105, 0.065), Color.WHITE * Color(0.95, 0.95, 0.95, 0.8))
		glove.pill(Vector3(side * 0.01, -0.48, -0.07), Vector3(side * 0.01, -0.50, -0.07), 0.065, Motor.BLACK)
		_gloves.append(Motor.node(glove.mesh(), _look))
		arm.add_child(_gloves[-1])
		_arms.append(arm)


## The side above also wears a belt, so the two differ in more than shade.
func wear(material: StandardMaterial3D, belt: bool) -> void:
	_look.set_shader_parameter("tint", material.albedo_color)
	_belt.visible = belt


## The keeper looks up the field and wears gloves.
func keep(keeps: bool) -> void:
	_all.rotation.y = PI if keeps else 0.0
	for glove in _gloves:
		glove.visible = keeps


## `swing` is where the legs are in a step; `up` how far the arms are raised.
func move(swing: float, up: float) -> void:
	for i in 2:
		var way := 1.0 if i == 0 else -1.0
		var step := swing * way
		_legs[i].rotation.x = step
		_shins[i].rotation.x = -0.12 - maxf(0.0, -step) * 1.3
		_arms[i].rotation = Vector3(-step * 0.7, 0, way * (0.25 + up * 2.6) * -1.0)
