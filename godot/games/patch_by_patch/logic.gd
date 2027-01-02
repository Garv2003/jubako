extends RefCounted
## Makes and checks the cloths. A cloth is its width and a string of letters, one
## for each square, that says which patch lies there; the capital is where the
## number stands. At most 63 squares, so that squares fit into the bits of a number.


## {wide, tall, spots, sizes, patches}: where each number stands, what it says,
## and the patch that belongs to it. `how` mirrors the cloth in one of four ways.
static func read(text: String, how := 0) -> Dictionary:
	var wide := int(text.get_slice(" ", 0))
	var letters := text.get_slice(" ", 1)
	var tall := letters.length() / wide
	var spots: Array[Vector2i] = []
	var sizes: Array[int] = []
	var patches: Array[Rect2i] = []
	for k in 26:
		var patch := Rect2i()
		for i in letters.length():
			if letters.unicode_at(i) | 32 != 97 + k:
				continue
			var at := Vector2i(i % wide, i / wide)
			if how & 1:
				at.x = wide - 1 - at.x
			if how & 2:
				at.y = tall - 1 - at.y
			patch = patch.merge(Rect2i(at, Vector2i.ONE)) if patch.has_area() else Rect2i(at, Vector2i.ONE)
			if letters.unicode_at(i) < 97:
				spots.append(at)
		if not patch.has_area():
			break
		patches.append(patch)
		sizes.append(patch.get_area())
	return {"wide": wide, "tall": tall, "spots": spots, "sizes": sizes, "patches": patches}


static func write(cloth: Dictionary) -> String:
	var text := ""
	for y: int in cloth.tall:
		for x: int in cloth.wide:
			var at := Vector2i(x, y)
			for k: int in cloth.patches.size():
				if cloth.patches[k].has_point(at):
					text += char((65 if cloth.spots[k] == at else 97) + k)
	return "%d %s" % [cloth.wide, text]


static func bits(rect: Rect2i, wide: int) -> int:
	var row := ((1 << rect.size.x) - 1) << rect.position.x
	var found := 0
	for y in range(rect.position.y, rect.end.y):
		found |= row << (y * wide)
	return found


## For each number all patches of its size that hold it and no other number.
static func fits(wide: int, tall: int, spots: Array, sizes: Array) -> Array:
	var marks := 0
	for at: Vector2i in spots:
		marks |= 1 << (at.y * wide + at.x)
	var all := []
	for k in spots.size():
		var at: Vector2i = spots[k]
		var found: Array[Rect2i] = []
		for w in range(1, mini(wide, sizes[k]) + 1):
			if sizes[k] % w or sizes[k] / w > tall:
				continue
			var h: int = sizes[k] / w
			for y in range(maxi(0, at.y - h + 1), mini(at.y, tall - h) + 1):
				for x in range(maxi(0, at.x - w + 1), mini(at.x, wide - w) + 1):
					var rect := Rect2i(x, y, w, h)
					if bits(rect, wide) & marks == 1 << (at.y * wide + at.x):
						found.append(rect)
		all.append(found)
	return all


## Looks for ways to cover the cloth until it has two.
class Search:
	var found: Array = []
	var guesses := 0
	var choices := 0  # patches that could be tried at the start

	var _all := 0
	var _bits: Array[PackedInt64Array] = []
	var _rects: Array = []

	func run(cells: int, rects: Array, masks: Array[PackedInt64Array]) -> void:
		_all = (1 << cells) - 1
		_rects = rects
		_bits = masks
		for row in masks:
			choices += row.size()
		var open: Array[int] = []
		open.assign(range(_bits.size()))
		_go(0, open, {})

	func _go(covered: int, open: Array[int], chosen: Dictionary) -> void:
		if open.is_empty():
			if covered == _all:
				found.append(chosen.duplicate())
			return
		if guesses > 3000:
			return
		var best := -1
		var least := 999
		var reach := covered
		for k in open:
			var count := 0
			for mask in _bits[k]:
				if mask & covered == 0:
					count += 1
					reach |= mask
			if count < least:
				least = count
				best = k
		if least == 0 or reach != _all:
			return
		if least > 1:
			guesses += 1
		var rest := open.duplicate()
		rest.erase(best)
		for i in _bits[best].size():
			if _bits[best][i] & covered == 0 and found.size() < 2:
				chosen[best] = _rects[best][i]
				_go(covered | _bits[best][i], rest, chosen)
		chosen.erase(best)


static func search(cloth: Dictionary) -> Search:
	var rects := fits(cloth.wide, cloth.tall, cloth.spots, cloth.sizes)
	var masks: Array[PackedInt64Array] = []
	for list: Array in rects:
		var row := PackedInt64Array()
		for rect: Rect2i in list:
			row.append(bits(rect, cloth.wide))
		masks.append(row)
	var found := Search.new()
	found.run(cloth.wide * cloth.tall, rects, masks)
	return found


## Cuts a cloth at random and moves numbers about until only one way is left.
## {} when it did not work out.
static func make(rng: RandomNumberGenerator, wide: int, tall: int, most: int) -> Dictionary:
	var patches: Array[Rect2i] = []
	var covered := 0
	for i in wide * tall:
		if covered >> i & 1:
			continue
		var ways: Array[Rect2i] = []
		for h in range(1, tall - i / wide + 1):
			for w in range(1, wide - i % wide + 1):
				var rect := Rect2i(i % wide, i / wide, w, h)
				if w * h > 1 and w * h <= most and maxi(w, h) <= 6 and bits(rect, wide) & covered == 0:
					ways.append(rect)
					if mini(w, h) > 1:  # broad ones look best
						ways.append(rect)
						ways.append(rect)
		if ways.is_empty():
			return {}
		var one: Rect2i = ways[rng.randi() % ways.size()]
		patches.append(one)
		covered |= bits(one, wide)
	if patches.size() > 26:
		return {}
	var spots: Array[Vector2i] = []
	var sizes: Array[int] = []
	for patch in patches:
		spots.append(_spot(rng, patch))
		sizes.append(patch.get_area())
	var cloth := {"wide": wide, "tall": tall, "spots": spots, "sizes": sizes, "patches": patches}
	for go in 25:
		var found := search(cloth)
		if found.guesses > 3000:
			return {}
		if found.found.size() == 1:
			return cloth
		for k in patches.size():
			if found.found[0][k] != found.found[1][k] and rng.randf() < 0.6:
				spots[k] = _spot(rng, patches[k])
	return {}


static func _spot(rng: RandomNumberGenerator, patch: Rect2i) -> Vector2i:
	return patch.position + Vector2i(rng.randi() % patch.size.x, rng.randi() % patch.size.y)
