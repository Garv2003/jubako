extends Node3D
## Round and shaggy, with eyes that shine in the dark once it is awake.

const Stage := preload("res://shared/stage/lamp_stage.gd")
const Clay := preload("res://shared/stage/clay.gd")

var _fur := Stage.paint(Color.WHITE, 0.5, 0.95, true)
var _body: MeshInstance3D
var _eyes: Array[MeshInstance3D] = []
var _lids: MeshInstance3D
var _feet: Array[MeshInstance3D] = []


func setup(stage: Stage) -> void:
	stage.contact(self, 0.95)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var body := Clay.new()
	body.ball(Vector3(0, 0.30, 0), Vector3(0.27, 0.27, 0.25), Color(0.34, 0.34, 0.34))
	# Locks of hair that hang down all round, paler at the tips of the coat.
	for ring in 4:
		var high := 0.50 - ring * 0.12
		var wide := [0.12, 0.22, 0.27, 0.26][ring] as float
		var count := [5, 9, 12, 12][ring] as int
		for i in count:
			var way := Vector2.from_angle(TAU * (i + 0.5 * (ring % 2)) / count + rng.randf() * 0.25)
			var tone := rng.randf_range(0.38, 0.70)
			if ring in [1, 2] and way.y > 0.72:
				continue  # the face stays free
			body.pill(Vector3(way.x * wide, high, way.y * wide * 0.92), Vector3(way.x * (wide + 0.05), high - 0.12, way.y * (wide + 0.05) * 0.92), 0.058, Color(tone, tone, tone))
	for side: float in [-1.0, 1.0]:
		body.pill(Vector3(0.12 * side, 0.52, 0), Vector3(0.19 * side, 0.67, 0), 0.032, Color(0.8, 0.8, 0.8))
	body.ball(Vector3(0, 0.245, 0.235), Vector3(0.10, 0.025, 0.03), Color(0.03, 0.03, 0.03))
	for side: float in [-1.0, 1.0]:
		body.ball(Vector3(0.045 * side, 0.235, 0.26), Vector3(0.018, 0.03, 0.012), Color.WHITE)
	_body = stage.put(body.mesh(), _fur, self)
	var lids := Clay.new()
	for side: float in [-1.0, 1.0]:
		lids.pill(Vector3(0.05 * side, 0.36, 0.25), Vector3(0.15 * side, 0.355, 0.225), 0.018, Color(0.85, 0.85, 0.85))
	_lids = stage.put(lids.mesh(), _fur, self)
	var shine := Stage.light(Color.WHITE)
	var black := Stage.paint(Color(0.01, 0.01, 0.01), 0.0, 0.5, true)
	for side: float in [-1.0, 1.0]:
		var white := Clay.new()
		white.ball(Vector3.ZERO, Vector3(0.082, 0.088, 0.05), Color.WHITE)
		var eye := stage.put(white.mesh(), shine, self)
		eye.position = Vector3(0.095 * side, 0.37, 0.225)
		var dot := Clay.new()
		dot.ball(Vector3.ZERO, Vector3(0.034, 0.04, 0.02), Color.WHITE)
		stage.put(dot.mesh(), black, eye)
		_eyes.append(eye)
		var foot := Clay.new()
		foot.ball(Vector3.ZERO, Vector3(0.085, 0.045, 0.11), Color(0.6, 0.6, 0.6))
		_feet.append(stage.put(foot.mesh(), _fur, self))


## `seen` is how well its coat shows, `open` how wide its eyes are.
func pose(seen: float, open: float, look: Vector2, step: float) -> void:
	_fur.set_shader_parameter("shine", seen)
	_lids.visible = open <= 0.0
	rotation.y = look.x * 0.5
	_body.scale = Vector3(1.0 + 0.03 * step, 1.0 - 0.04 * step, 1.0)
	for i in 2:
		_eyes[i].visible = open > 0.0
		_eyes[i].scale.y = maxf(0.15, open)
		_eyes[i].get_child(0).position = Vector3(look.x * 0.035, -look.y * 0.03, 0.045)
		_feet[i].position = Vector3(0.11 * (i * 2 - 1), 0.04 + maxf(0.0, step * (i * 2 - 1)) * 0.05, 0.12)
