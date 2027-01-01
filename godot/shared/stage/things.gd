extends RefCounted
## Things that more than one game puts on the lamp stage.

const Stage := preload("res://shared/stage/lamp_stage.gd")
const Clay := preload("res://shared/stage/clay.gd")


## A doorway seen from the front. `open_door` lights it or shuts it.
static func door(stage: Stage) -> Node3D:
	var all := Node3D.new()
	stage.add_child(all)
	# It leans back, or from above one would see only its lintel.
	var lean := Node3D.new()
	lean.rotation.x = -0.75
	lean.position = Vector3(0, 0.0, 0.16)
	all.add_child(lean)
	var dark := Clay.new()
	dark.box(Vector3(0, 0.36, 0), Vector3(0.56, 0.74, 0.10), 0.03, Color(0.02, 0.02, 0.02))
	stage.put(dark.mesh(), Stage.paint(Color.WHITE, 0.0, 1.0, true), lean)
	var frame := Clay.new()
	for side: float in [-1.0, 1.0]:
		frame.box(Vector3(0.31 * side, 0.38, 0.03), Vector3(0.11, 0.78, 0.16), 0.03, Color.WHITE)
	frame.box(Vector3(0, 0.79, 0.03), Vector3(0.76, 0.12, 0.18), 0.03, Color.WHITE)
	frame.box(Vector3(0, 0.03, 0.14), Vector3(0.70, 0.06, 0.20), 0.02, Color.WHITE)
	frame.ball(Vector3(0.17, 0.36, 0.075), Vector3.ONE * 0.04, Color.WHITE)
	stage.put(frame.mesh(), Stage.paint(Color.WHITE, 0.2, 0.6, true), lean)
	var bars := Clay.new()
	for y: float in [0.24, 0.52]:
		bars.box(Vector3(0, y, 0.09), Vector3(0.66, 0.10, 0.06), 0.02, Color.WHITE)
	stage.put(bars.mesh(), Stage.paint(Color(0.5, 0.5, 0.5), 0.5, 0.7, true), lean)
	stage.halo(all, 2.1, load("res://shared/ui.gd").ACCENT)
	return all


static func open_door(all: Node3D, open: bool, ink: Color) -> void:
	var frame: ShaderMaterial = all.get_child(0).get_child(1).material_override
	frame.set_shader_parameter("tint", ink.darkened(0.2) if open else Color(0.42, 0.42, 0.42))
	frame.set_shader_parameter("glow", ink.darkened(0.45) if open else Color.BLACK)
	all.get_child(0).get_child(2).visible = not open
	all.get_child(1).visible = open


## A cut stone that floats and turns; the game sets `rotation.y`.
static func gem(stage: Stage, ink: Color) -> MeshInstance3D:
	var cut := Clay.new()
	cut.jewel(Vector3(0, 0.36, 0), Vector3(0.19, 0.27, 0.19), Color.WHITE)
	var shine := Stage.paint(ink, 0.0, 0.25, true)
	shine.set_shader_parameter("glow", ink.darkened(0.55))
	var node := stage.put(cut.mesh(), shine)
	stage.halo(node, 1.1, ink)
	return node
