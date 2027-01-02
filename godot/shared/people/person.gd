extends Node3D
## Somebody made by tools/people.gd, with bones under one skin. Stands with the
## feet on y = 0 and looks along -z. Turn a bone with `turn("legL", ...)`.

const UNDER := {"chest": "hips", "head": "chest", "arm": "chest", "fore": "arm", "leg": "hips", "shin": "leg", "foot": "shin", "tail": "hips"}

var look := ShaderMaterial.new()
var _bones := Skeleton3D.new()
var _body := MeshInstance3D.new()
var _found := {}
var _ends := {}  # where each bone begins and ends at rest


func setup(mesh: Mesh, tint: Color) -> void:
	look.shader = preload("res://shared/people/person.gdshader")
	look.set_shader_parameter("tint", tint)
	var joints := {}
	var all: Dictionary = mesh.get_meta("bones")
	for name: String in all:
		_found[name] = _bones.add_bone(name)
		joints[name] = all[name][0]
	_ends = all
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


func pose(name: String, to: Quaternion) -> void:
	_bones.set_bone_pose_rotation(_found[name], to)


## A bone from the one it hangs on, as it is now.
func joint(name: String) -> Transform3D:
	return _bones.get_bone_pose(_found[name])


## Turns for an upper and a lower bone that bring their end to `goal`, or as near
## as they reach. `under` is the bone they hang on, in the same space as the goal;
## `hinge` the axis the lower one bends round. With `by` the limb goes round that
## side, which keeps an arm sane when it points up.
func solve(upper: String, lower: String, last: String, under: Transform3D, goal: Vector3, hinge: Vector3, by := Vector3.ZERO) -> Array:
	var above := upper.trim_suffix("L").trim_suffix("R")
	var base: Vector3 = _ends["hips" if above == "leg" else "chest"][0]
	var from: Vector3 = _ends[upper][0]
	var middle: Vector3 = _ends[lower][0]
	var tip: Vector3 = _ends[last][0] if last != "" else _ends[lower][1]
	var a := middle - from
	var b := tip - middle
	var to := under.affine_inverse() * goal - (from - base)
	var long := clampf(to.length(), absf(a.length() - b.length()) + 0.02, a.length() + b.length() - 0.002)
	var bend := acos(clampf((long * long - a.length_squared() - b.length_squared()) / (2.0 * a.length() * b.length()), -1.0, 1.0))
	var along := a.normalized()
	var axis := (hinge - along * hinge.dot(along)).normalized()
	var low := Quaternion(b.normalized(), along.rotated(axis, bend))
	var whole := (a + low * b).normalized()
	var aim := to.normalized()
	if by == Vector3.ZERO:
		return [Quaternion(whole, aim), low]
	return [Quaternion(by, aim) * Quaternion(whole, by), low]


## Another skin over the same bones, such as one with its eyes shut.
func change(mesh: Mesh) -> void:
	_body.mesh = mesh
