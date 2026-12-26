extends RefCounted
## Odd shapes to cut, and the sums about them: area, sides of a line, and the
## cut that would have been exact.

const SIZE := 250.0  # about the radius of a shape

## Corners of shapes that are not lumps. They are turned, and sometimes
## mirrored, so nobody learns them by heart.
const CORNERS := [
	[[-1, -1], [1, -1], [1, -0.1], [0, -0.1], [0, 1], [-1, 1]],
	[[-1, -0.35], [0.15, -0.35], [0.15, -1], [1, 0], [0.15, 1], [0.15, 0.35], [-1, 0.35]],
	[[-0.9, -1], [0.9, -1], [0.9, -0.4], [0.3, -0.4], [0.3, 1], [-0.3, 1], [-0.3, -0.4], [-0.9, -0.4]],
	[[-1, -0.7], [0.4, -0.9], [1, 0.1], [0.5, 0.9], [-0.7, 0.6]],
	[[0, -1], [1, 0.1], [0.6, 0.1], [0.6, 0.95], [-0.6, 0.95], [-0.6, 0.1], [-1, 0.1]],
	[[-1, 0.8], [-0.8, -0.8], [0.1, 0.0], [1, -1], [0.8, 0.8]],
	[[-1, -1], [-0.2, -1], [-0.2, -0.1], [0.4, -0.1], [0.4, -0.8], [1, -0.8], [1, 1], [-1, 1]],
	[[-1, -0.9], [0.9, -0.9], [-0.1, 0.9], [-0.6, 0.9]],
	[[-1, -0.5], [-0.3, -0.5], [-0.3, -1], [0.3, -1], [0.3, 0.1], [1, 0.1], [1, 0.7], [-0.4, 0.7], [-0.4, 0.2], [-1, 0.2]],
]


static func lump(rng: RandomNumberGenerator, rough: float) -> PackedVector2Array:
	var line := PackedVector2Array()
	var waves := []
	for i in [1, 2, 3, 4, 5]:
		waves.append([i, rng.randf_range(0.05, 0.26) * rough / sqrt(i), rng.randf() * TAU])
	for i in 80:
		var angle := TAU * i / 80.0
		var far := 0.9
		for wave: Array in waves:
			far += wave[1] * sin(angle * wave[0] + wave[2])
		line.append(Vector2.from_angle(angle) * far * SIZE)
	return line


static func cornered(rng: RandomNumberGenerator, which: int) -> PackedVector2Array:
	var line := PackedVector2Array()
	var turned := rng.randf() * TAU
	var flip := 1.0 if rng.randf() < 0.5 else -1.0
	var squeeze := rng.randf_range(0.82, 1.0)
	for corner: Array in CORNERS[which % CORNERS.size()]:
		line.append(Vector2(corner[0] * flip, corner[1] * squeeze).rotated(turned) * SIZE * 0.88)
	return line


## Moves the middle of the area to zero and makes all shapes about as large.
static func settle(line: PackedVector2Array) -> PackedVector2Array:
	var from := middle(line)
	var by := SIZE * 1.55 / sqrt(area(line))
	var far := 0.0
	for at in line:
		far = maxf(far, (at - from).length() * by)
	by *= minf(1.0, SIZE * 1.24 / far)
	var out := PackedVector2Array()
	for at in line:
		out.append((at - from) * by)
	return out


static func area(line: PackedVector2Array) -> float:
	var sum := 0.0
	for i in line.size():
		sum += line[i].cross(line[(i + 1) % line.size()])
	return absf(sum) / 2.0


static func middle(line: PackedVector2Array) -> Vector2:
	var sum := Vector2.ZERO
	var twice := 0.0
	for i in line.size():
		var next := line[(i + 1) % line.size()]
		var bit := line[i].cross(next)
		sum += (line[i] + next) * bit
		twice += bit
	return sum / (3.0 * twice) if absf(twice) > 0.01 else line[0]


## The pieces of some outlines on one side of the line through a and b.
static func side(lines: Array, a: Vector2, b: Vector2, which: float) -> Array:
	var along := (b - a).normalized() * 3000.0
	var across := along.orthogonal() * which
	var half := PackedVector2Array([a - along, a + along, a + along + across, a - along + across])
	var found := []
	for line: PackedVector2Array in lines:
		for piece in Geometry2D.intersect_polygons(line, half):
			if area(piece) > 1.0:
				found.append(piece)
	return found


static func sum(lines: Array) -> float:
	var all := 0.0
	for line: PackedVector2Array in lines:
		all += area(line)
	return all


static func share(line: PackedVector2Array, a: Vector2, b: Vector2) -> float:
	return sum(side([line], a, b, 1.0)) / area(line)


## The line in this direction that leaves `part` of the area on its first side.
static func exact(line: PackedVector2Array, way: Vector2, part: float) -> Array:
	var across := way.normalized().orthogonal()
	var low := -SIZE * 2.0
	var high := SIZE * 2.0
	for i in 22:
		var mid := (low + high) / 2.0
		if share(line, across * mid, across * mid + way) > part:
			low = mid
		else:
			high = mid
	return [across * low, across * low + way]


static func inside(at: Vector2, line: PackedVector2Array, margin: float) -> bool:
	if not Geometry2D.is_point_in_polygon(at, line):
		return false
	for i in line.size():
		if Geometry2D.get_closest_point_to_segment(at, line[i], line[(i + 1) % line.size()]).distance_to(at) < margin:
			return false
	return true
