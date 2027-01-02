extends Node3D
## Somebody made by tools/people.gd, with bones under one skin. Stands with the
## feet on y = 0 and looks along -z. Turn a bone with `turn("legL", ...)`.

const UNDER := {"chest": "hips", "head": "chest", "arm": "chest", "fore": "arm", "leg": "hips", "shin": "leg", "foot": "shin", "tail": "hips"}

var look := ShaderMaterial.new()
var _bones := Skeleton3D.new()
var _body := MeshInstance3D.new()
var _found := {}


func setup(mesh: Mesh, tint: Color) -> void:
	look.shader = preload("res://shared/people/person.gdshader")
	look.set_shader_parameter("tint", tint)
	var joints := {}
	var all: Dictionary = mesh.get_meta("bones")
	for name: String in all:
		_found[name] = _bones.add_bone(name)
		joints[name] = all[name][0]
	for name: String in all:
		var side := name.right(1) if name.right(1) in ["L", "R"] else ""
		var above: String = UNDER.get(name.trim_suffix(side), "")
		if above != "" and joints.has(above + side):
			above += side
		elif above != "" and not joints.has(above):
			above = "hips"  # somebody small has fewer bones
		if above != "":
			_bones.set_bone_parent(_found[name], _found[above])
		var rest := Transform3D(Basis.IDENTITY, joints[name] - (joints[above] if above != "" else Vector3.ZERO))
		_bones.set_bone_rest(_found[name], rest)
	_bones.reset_bone_poses()
	add_child(_bones)
	_body.mesh = mesh
	_body.material_override = look
	_body.custom_aabb = mesh.get_aabb().grow(0.6)  # arms may reach further than at rest
	_bones.add_child(_body)
	_body.skin = _bones.create_skin_from_rest_transforms()
	_body.skeleton = NodePath("..")


func turn(name: String, by: Vector3) -> void:
	_bones.set_bone_pose_rotation(_found[name], Quaternion.from_euler(by))


## Another skin over the same bones, such as one with its eyes shut.
func change(mesh: Mesh) -> void:
	_body.mesh = mesh
