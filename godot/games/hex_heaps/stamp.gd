extends RefCounted
## Flat shapes that look solid: every edge is lit by a lamp at the upper left.
## A stamp is a list of coloured triangles, so many of them can be joined into
## one mesh, which then costs a single drawing call.

const LAMP := Vector2(-0.6, -0.8)
const SOFT := 0.9  # width of the clear rim that keeps edges smooth

var points := PackedVector2Array()
var inks := PackedColorArray()


func mesh() -> ArrayMesh:
	var made := ArrayMesh.new()
	if points.is_empty():
		return made
	var parts := []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = points
	parts[Mesh.ARRAY_COLOR] = inks
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	return made


## Puts another stamp on this one.
func add(other: RefCounted, where: Transform2D) -> void:
	points.append_array(where * (other.points as PackedVector2Array))
	inks.append_array(other.inks)


## A filled outline, clockwise on the screen. `slope` makes it lighter towards
## the lamp, by that share from its middle to its edge.
func fill(line: PackedVector2Array, ink: Color, slope := 0.0) -> void:
	var middle := Vector2.ZERO
	for at in line:
		middle += at / line.size()
	var far := 0.001
	for at in line:
		far = maxf(far, at.distance_to(middle))
	var tones := PackedColorArray()
	for at in line:
		tones.append(tone(ink, 1.0 + slope * (at - middle).dot(LAMP) / far))
	for i in Geometry2D.triangulate_polygon(line):
		points.append(line[i])
		inks.append(tones[i])
	_rim(line, tones)


## A thin band that fades out, so that no edge looks like steps.
func _rim(line: PackedVector2Array, tones: PackedColorArray) -> void:
	var outer := grown(line, SOFT)
	for i in line.size():
		var j := (i + 1) % line.size()
		four(line[i], line[j], outer[j], outer[i], tones[i], tones[j], Color(tones[j], 0.0), Color(tones[i], 0.0))


## The slanting edge inside an outline, each side as bright as it faces the lamp.
func bevel(line: PackedVector2Array, wide: float, ink: Color, strong := 0.4, inner_ink := Color(0, 0, 0, 0)) -> void:
	var inner := grown(line, -wide)
	for i in line.size():
		var j := (i + 1) % line.size()
		var out := (line[j] - line[i]).normalized().orthogonal()
		var lit := tone(ink, 1.0 + strong * out.dot(LAMP))
		var deep := lit if inner_ink.a == 0.0 else inner_ink
		four(line[i], line[j], inner[j], inner[i], lit, lit, deep, deep)


## A dark shape that fades over `blur`.
func shadow(line: PackedVector2Array, blur: float, dark: float) -> void:
	var core := grown(line, -blur * 0.4)
	var outer := grown(line, blur * 0.6)
	var ink := Color(0, 0, 0, dark)
	for i in Geometry2D.triangulate_polygon(core):
		points.append(core[i])
		inks.append(ink)
	for i in line.size():
		var j := (i + 1) % line.size()
		four(core[i], core[j], outer[j], outer[i], ink, ink, Color(0, 0, 0, 0), Color(0, 0, 0, 0))


## A ball or the round head of something: bright towards the lamp.
func ball(at: Vector2, half: Vector2, ink: Color, dark := 0.35) -> void:
	var many := clampi(int(maxf(half.x, half.y) * 1.2), 10, 36)
	var shine := at + half * LAMP * 0.45
	var ring := PackedVector2Array()
	var tones := PackedColorArray()
	for i in many:
		var way := Vector2.from_angle(TAU * i / many)
		ring.append(at + way * half)
		tones.append(tone(ink, lerpf(dark, 0.95, 0.5 + 0.5 * way.dot(LAMP))))
	var bright := tone(ink, 1.15)
	for i in many:
		var j := (i + 1) % many
		var a := ring[i].lerp(shine, 0.55)
		var b := ring[j].lerp(shine, 0.55)
		var mid_a := tones[i].lerp(ink, 0.7)
		var mid_b := tones[j].lerp(ink, 0.7)
		four(ring[i], ring[j], b, a, tones[i], tones[j], mid_b, mid_a)
		three(a, b, shine, mid_a, mid_b, bright)
	_rim(ring, tones)


func line(from: Vector2, to: Vector2, wide: float, ink: Color, end_wide := -1.0) -> void:
	var side := (to - from).normalized().orthogonal() * 0.5
	var last := side * (wide if end_wide < 0.0 else end_wide)
	side *= wide
	fill(PackedVector2Array([from + side, to + last, to - last, from - side]), ink)


func four(a: Vector2, b: Vector2, c: Vector2, d: Vector2, ia: Color, ib: Color, ic: Color, id: Color) -> void:
	points.append_array([a, b, c, a, c, d])
	inks.append_array([ia, ib, ic, ia, ic, id])


func three(a: Vector2, b: Vector2, c: Vector2, ia: Color, ib: Color, ic: Color) -> void:
	points.append_array([a, b, c])
	inks.append_array([ia, ib, ic])


## The six signs of shared/signs.gd as solid shapes.
func sign(which: int, at: Vector2, r: float, ink: Color, squash := 1.0) -> void:
	for part in sign_lines(which):
		var line := PackedVector2Array()
		for spot in part:
			line.append(at + spot * Vector2(r, r * squash))
		fill(line, ink)


static func sign_lines(which: int) -> Array[PackedVector2Array]:
	match which:
		0:
			return [oval(Vector2.ZERO, Vector2(0.86, 0.86), 24)]
		1:
			return [PackedVector2Array([Vector2(0, -0.92), Vector2(0.92, 0.76), Vector2(-0.92, 0.76)])]
		2:
			var cross := PackedVector2Array()
			for i in 4:
				for spot: Vector2 in [Vector2(-0.27, -1.0), Vector2(0.27, -1.0), Vector2(0.27, -0.27)]:
					cross.append(spot.rotated(PI / 4 + i * PI / 2))
			return [cross]
		3:
			var found: Array[PackedVector2Array] = []
			for i in 4:
				var side := PackedVector2Array()
				for spot: Vector2 in [Vector2(-0.85, -0.85), Vector2(0.85, -0.85), Vector2(0.47, -0.47), Vector2(-0.47, -0.47)]:
					side.append(spot.rotated(i * PI / 2))
				found.append(side)
			return found
		4:
			var heart := PackedVector2Array([Vector2(0, -0.44)])
			for i in 9:
				heart.append(Vector2(0.43, -0.36) + Vector2.from_angle(lerpf(-PI * 0.86, PI * 0.2, i / 8.0)) * 0.47)
			heart.append(Vector2(0, 0.82))
			for i in range(8, -1, -1):
				var way := Vector2.from_angle(lerpf(-PI * 0.86, PI * 0.2, i / 8.0)) * 0.47
				heart.append(Vector2(-0.43 - way.x, -0.36 + way.y))
			return [heart]
	return [box(Rect2(-0.88, -0.75, 1.76, 0.54)), box(Rect2(-0.88, 0.21, 1.76, 0.54))]


static func box(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])


static func oval(at: Vector2, half: Vector2, many := 28) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in many:
		line.append(at + Vector2.from_angle(TAU * i / many) * half)
	return line


## The same outline with its corners cut round.
static func rounded(line: PackedVector2Array, r: float, steps := 5) -> PackedVector2Array:
	var found := PackedVector2Array()
	for i in line.size():
		var here := line[i]
		var before := line[i - 1]
		var after := line[(i + 1) % line.size()]
		var cut := minf(r, minf(here.distance_to(before), here.distance_to(after)) * 0.48)
		var a := here.move_toward(before, cut)
		var b := here.move_toward(after, cut)
		for k in steps + 1:
			var t := float(k) / steps
			found.append(a.lerp(here, t).lerp(here.lerp(b, t), t))
	return found


## Every corner moved outwards, or inwards when `by` is negative.
static func grown(line: PackedVector2Array, by: float) -> PackedVector2Array:
	var found := PackedVector2Array()
	for i in line.size():
		var a := (line[i] - line[i - 1]).normalized().orthogonal()
		var b := (line[(i + 1) % line.size()] - line[i]).normalized().orthogonal()
		var out := (a + b).normalized()
		found.append(line[i] + out * by / maxf(0.5, out.dot(a)))
	return found


static func tone(ink: Color, much: float) -> Color:
	return Color(minf(ink.r * much, 1.0), minf(ink.g * much, 1.0), minf(ink.b * much, 1.0), ink.a)
