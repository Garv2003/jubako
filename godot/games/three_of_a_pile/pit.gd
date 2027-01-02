extends Node3D
## The box the things lie in, and their bodies. The engine lets them fall. What lies
## still is held fast, as a phone cannot move a whole heap at once: when a thing is
## taken only those near it are let go, and those near one that really moves.

const Kinds := preload("res://games/three_of_a_pile/kinds.gd")

const HALF := Vector2(3.5, 3.4)  # inside
const NEAR := 1.75  # from middle to middle
const PATIENCE := 1.2  # seconds after which a slow one is held again
const LAST := 4.0  # and any
const SLOW := 0.25
const FAR := 0.25  # one that moved so far lets its neighbours go

var hold := true  # not while heaps are made
var loose := {}  # thing -> [seconds, where it was let go, whether its neighbours are]


func _init() -> void:
	var walls := StaticBody3D.new()
	for side: Array in [[Vector3.UP, 0.0], [Vector3.LEFT, -HALF.x], [Vector3.RIGHT, -HALF.x], [Vector3.FORWARD, -HALF.y], [Vector3.BACK, -HALF.y]]:
		var shape := CollisionShape3D.new()
		var flat := WorldBoundaryShape3D.new()
		flat.plane = Plane(side[0], side[1])
		shape.shape = flat
		walls.add_child(shape)
	walls.name = "walls"
	add_child(walls)


static func shape_of(part: Array) -> Shape3D:
	match part[0]:
		Kinds.SPHERE:
			var ball := SphereShape3D.new()
			ball.radius = part[3]
			return ball
		Kinds.ROLL:
			var roll := CylinderShape3D.new()
			roll.radius = part[3]
			roll.height = part[4] * 2.0
			return roll
		Kinds.PILL:
			var pill := CapsuleShape3D.new()
			pill.radius = part[3]
			pill.height = (part[4] + part[3]) * 2.0
			return pill
	var box := BoxShape3D.new()
	box.size = part[3] * 2.0
	return box


func clear() -> void:
	for body in get_children():
		if body is RigidBody3D:
			remove_child(body)
			body.queue_free()
	loose.clear()


func put(i: int, kind: int, pose: Transform3D, still := true) -> void:
	var body := RigidBody3D.new()
	body.name = str(i)
	body.mass = 1.0
	body.linear_damp = 0.25
	body.angular_damp = 1.2
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.friction = 0.7
	body.physics_material_override.bounce = 0.05
	for part: Array in Kinds.parts(kind):
		var shape := CollisionShape3D.new()
		shape.shape = shape_of(part)
		shape.transform = Transform3D(part[2], part[1])
		body.add_child(shape)
	body.transform = pose
	body.freeze = still
	add_child(body)
	if not still:
		loose[i] = [0.0, pose.origin, true]


## Takes a body away and wakes those near it.
func take(i: int) -> void:
	var body := get_node_or_null(str(i)) as RigidBody3D
	if body == null:
		return
	var at := body.position
	remove_child(body)
	body.queue_free()
	loose.erase(i)
	_let_go(at)


func _let_go(near: Vector3) -> void:
	for body in get_children():
		if body is RigidBody3D and body.freeze and body.position.distance_squared_to(near) < NEAR * NEAR:
			body.freeze = false
			body.sleeping = false
			loose[int(String(body.name))] = [0.0, body.position, false]


## Writes where the loose ones are into `at`, and returns whether there are any.
func follow(at: Array, delta: float) -> bool:
	var moved := false
	for i: int in loose.keys():
		var body: RigidBody3D = get_node(str(i))
		if not hold:
			at[i] = body.transform
			moved = moved or not body.sleeping
			continue
		moved = true
		var about: Array = loose[i]
		about[0] += delta
		var place := body.position
		if place.y < -0.5 or absf(place.x) > HALF.x + 0.3 or absf(place.z) > HALF.y + 0.3 or not place.is_finite():
			body.position = Vector3(0, 5, 0)
			body.linear_velocity = Vector3.ZERO
		at[i] = body.transform
		if not about[2] and place.distance_to(about[1]) > FAR:
			about[2] = true
			_let_go(about[1])
		if about[0] > PATIENCE and (body.sleeping or body.linear_velocity.length() < SLOW) or about[0] > LAST:
			body.freeze = true
			loose.erase(i)
	return moved
