extends RefCounted
## Cases for One Lies: who says what, and the proof that only one suspect fits.
## A statement is [kind, suspect, suspect]. Everything comes from the level
## number, so a case is always the same.

enum { NOT_ME, WAS, NOT, EITHER, HAT, NO_HAT, ABOVE, BELOW, HONEST, LIES }


## [suspects, liars, kinds of statement allowed]
static func plan(level: int) -> Array:
	if level <= 2:
		return [3, 1, [NOT_ME, WAS, NOT]]
	if level <= 5:
		return [3 if level < 5 else 4, 1, [NOT_ME, WAS, NOT, HAT, NO_HAT]]
	if level <= 12:
		return [4, 1, [NOT_ME, WAS, NOT, EITHER, HAT, NO_HAT]]
	if level <= 20:
		return [4 + level % 2, 1, [NOT_ME, WAS, NOT, EITHER, HAT, NO_HAT, ABOVE, BELOW]]
	if level <= 32:
		return [5, 1, [NOT_ME, WAS, NOT, EITHER, HAT, ABOVE, BELOW, HONEST, LIES]]
	if level <= 45:
		return [5, 2 - level % 2, [NOT_ME, WAS, NOT, EITHER, HAT, NO_HAT, ABOVE, BELOW]]
	if level <= 60:
		return [5 + level % 2, 1 + level / 2 % 2, [NOT_ME, WAS, NOT, EITHER, HAT, NO_HAT, ABOVE, BELOW, HONEST, LIES]]
	return [6 if level % 3 else 5, 2 if level % 4 else 1, [NOT_ME, WAS, NOT, EITHER, HAT, NO_HAT, ABOVE, BELOW, HONEST, LIES]]


## Whether what `who` says is true when `culprit` did it and the suspects in the
## bit set `liars` lie.
static func holds(said: Array, who: int, culprit: int, liars: int, hats: Array) -> bool:
	match said[0]:
		NOT_ME:
			return culprit != who
		WAS:
			return culprit == said[1]
		NOT:
			return culprit != said[1]
		EITHER:
			return culprit == said[1] or culprit == said[2]
		HAT:
			return hats[culprit]
		NO_HAT:
			return not hats[culprit]
		ABOVE:
			return culprit < who
		BELOW:
			return culprit > who
		HONEST:
			return not liars & (1 << said[1])
	return liars & (1 << said[1]) != 0


## Every way the words can fit when `culprit` did it: sets of liars, any number.
static func ways(says: Array, culprit: int, hats: Array) -> Array[int]:
	var found: Array[int] = []
	for liars in 1 << says.size():
		var fits := true
		for who in says.size():
			if holds(says[who], who, culprit, liars, hats) == bool(liars & (1 << who)):
				fits = false
				break
		if fits:
			found.append(liars)
	return found


static func count(liars: int) -> int:
	var sum := 0
	while liars:
		sum += liars & 1
		liars >>= 1
	return sum


## All [culprit, liars] with the right number of liars, or the first `most`.
static func answers(says: Array, hats: Array, lying: int, most := 99) -> Array:
	var found := []
	for liars in 1 << says.size():
		if count(liars) != lying:
			continue
		for culprit in says.size():
			var fits := true
			for who in says.size():
				if holds(says[who], who, culprit, liars, hats) == (liars & (1 << who) != 0):
					fits = false
					break
			if fits:
				found.append([culprit, liars])
				if found.size() == most:
					return found
	return found


static func make(level: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5100 + level
	var rule := plan(level)
	var size: int = rule[0]
	var lying: int = rule[1]
	# Now the culprit lies and now somebody else covers up, so neither can be
	# taken for granted.
	var self_lies := rng.randf() < 0.55
	for go in 3000:
		var hats := []
		for i in size:
			hats.append(false)
		var hatted := rng.randi_range(1, size - 1)
		while hats.count(true) < hatted:
			hats[rng.randi_range(0, size - 1)] = true
		var culprit := rng.randi_range(0, size - 1)
		var liars := 1 << culprit if self_lies else 0
		while count(liars) < lying:
			var other := rng.randi_range(0, size - 1)
			if other != culprit:
				liars |= 1 << other
		var says := []
		for who in size:
			var said := _say(rng, rule[2], who, size, culprit, liars, hats, says)
			if said.is_empty():
				break
			says.append(said)
		if says.size() < size:
			continue
		var fits := answers(says, hats, lying, 2)
		if fits.size() == 1:
			return {"size": size, "lying": lying, "culprit": culprit, "liars": liars, "says": says, "hats": hats, "tries": go}
	return {}


## Something new for this suspect to say that is true or false as needed.
static func _say(rng: RandomNumberGenerator, kinds: Array, who: int, size: int, culprit: int, liars: int, hats: Array, says: Array) -> Array:
	for go in 30:
		var kind: int = kinds[rng.randi_range(0, kinds.size() - 1)]
		var a := (who + rng.randi_range(1, size - 1)) % size
		var b := rng.randi_range(0, size - 1)
		var said := [kind, a, 0]
		if kind == EITHER:
			if a == b:
				continue
			said = [kind, mini(a, b), maxi(a, b)]
		elif kind in [NOT_ME, HAT, NO_HAT, ABOVE, BELOW]:
			said = [kind, 0, 0]
		if kind == ABOVE and who == 0 or kind == BELOW and who == size - 1:
			continue  # nobody is there
		var alike := says.filter(func(other: Array) -> bool: return other[0] == kind)
		if alike.size() >= 2 or (kind != NOT_ME and kind != ABOVE and kind != BELOW and said in says):
			continue
		if kind in [HAT, NO_HAT] and not says.filter(func(other: Array) -> bool: return other[0] in [HAT, NO_HAT]).is_empty():
			continue
		if holds(said, who, culprit, liars, hats) != bool(liars & (1 << who)):
			return said
	return []
