extends RefCounted
## The dark room: tiles, and four pillars placed alike for both ends.

const WIDE := 7
const TALL := 9

var pillars: Array[Vector2i] = []


## Two pillars in one half, and the same two turned round in the other.
func build(rng: RandomNumberGenerator) -> void:
	pillars.clear()
	while pillars.size() < 4:
		var spot := Vector2i(rng.randi_range(0, WIDE - 1), rng.randi_range(2, 3))
		var twin := Vector2i(WIDE - 1, TALL - 1) - spot
		var free := true
		for other in pillars:
			free = free and maxi(absi(other.x - spot.x), absi(other.y - spot.y)) > 1 and maxi(absi(other.x - twin.x), absi(other.y - twin.y)) > 1
		if free:
			pillars.append(spot)
			pillars.append(twin)


func is_free(at: Vector2i) -> bool:
	return at.x >= 0 and at.y >= 0 and at.x < WIDE and at.y < TALL and not pillars.has(at)
