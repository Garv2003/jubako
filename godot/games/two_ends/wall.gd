extends RefCounted
## One wall full of holes. A winding way up is drawn first and the holes are put
## beside it, so that every wall can be climbed.

const SIZE := Vector2(640, 940)
const HOLE := 34.0
const CATCH := 25.0  # a ball this near the middle of a hole falls in
const GOAL := 42.0
const GOAL_CATCH := 36.0
const APART := 92.0

var holes: Array[Dictionary] = []  # {at, slide, phase}; slide is how far it moves
var goal := Vector2.ZERO
var star := Vector2.INF
var way := PackedVector2Array()  # from the start to the goal


## `from` is where the ball lies at first.
func build(level: int, from: Vector2, rng: RandomNumberGenerator) -> void:
	var hard := clampf((level - 1) / 11.0, 0.0, 1.0)
	var top := maxf(90.0, 600.0 - (level - 1) * 95.0) + rng.randf_range(-20.0, 20.0)
	way = PackedVector2Array([from])
	var at := Vector2(from.x, from.y - 70.0)
	way.append(at)
	while at.y - top > 190.0:
		at = Vector2(rng.randf_range(70.0, SIZE.x - 70.0), at.y - rng.randf_range(110.0, 150.0))
		way.append(at)
	goal = Vector2(rng.randf_range(90.0, SIZE.x - 90.0), top)
	way.append(goal)
	var free := CATCH + lerpf(46.0, 23.0, hard) - clampf((level - 12) * 0.7, 0.0, 5.0)
	var many := mini(4 + level * 2, 19)
	var sliding := 0 if level < 6 else mini(5, 1 + (level - 6) / 3)
	holes.clear()
	for tries in 260:
		if holes.size() == many:
			break
		var spot := Vector2(rng.randf_range(40.0, SIZE.x - 40.0), rng.randf_range(60.0, from.y - 95.0))
		var slide := 46.0 if holes.size() < sliding else 0.0
		if spot.distance_to(goal) < 104.0 + slide or slide > 0.0 and absf(spot.x - SIZE.x / 2.0) > SIZE.x / 2.0 - 90.0:
			continue
		var good := _far(spot - Vector2(slide, 0)) > free and _far(spot + Vector2(slide, 0)) > free and _far(spot) > free
		for other in holes:
			good = good and spot.distance_to(other.at) > APART + slide + other.slide
		if good:
			holes.append({"at": spot, "slide": slide, "phase": rng.randf() * TAU})
	# Something worth a small detour, away from the easy way up.
	star = Vector2.INF
	if level < 2:
		return
	for tries in 60:
		var spot := Vector2(rng.randf_range(50.0, SIZE.x - 50.0), rng.randf_range(top - 10.0, from.y - 110.0))
		var good := _far(spot) > 70.0 and spot.distance_to(goal) > 110.0
		for other in holes:
			good = good and spot.distance_to(other.at) > CATCH + 34.0 + other.slide
		if good:
			star = spot
			return


func _far(spot: Vector2) -> float:
	var least := INF
	for i in range(1, way.size()):
		least = minf(least, spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, way[i - 1], way[i])))
	return least


static func place(hole: Dictionary, clock: float) -> Vector2:
	return hole.at if hole.slide == 0.0 else hole.at + Vector2(sin(clock * 0.9 + hole.phase) * hole.slide, 0)
