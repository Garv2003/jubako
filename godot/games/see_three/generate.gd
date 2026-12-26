extends SceneTree
## Makes cities.txt. From godot/:
##   godot --headless --path . -s games/see_three/generate.gd -- --seconds=80
## One city per line: the heights, the numbers round it, and which towers stand
## there from the start. Run it again to go on improving the cities.

const Logic := preload("res://games/see_three/logic.gd")
const FILE := "res://games/see_three/cities.txt"
const LEVELS := 80


func _init() -> void:
	var seconds := 60.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seconds="):
			seconds = float(arg.trim_prefix("--seconds="))
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	var old := FileAccess.get_file_as_string(FILE).split("\n", false)
	var best := []
	for i in LEVELS:
		best.append([INF, ""])
		if i < old.size():
			var bits := old[i].split(" ")
			best[i] = [_cost(i + 1, digits(bits[1]), digits(bits[2]), bits[0].length()), old[i]]
	var rng := RandomNumberGenerator.new()
	var level := 0
	while Time.get_ticks_msec() < until:
		level = level % LEVELS + 1
		if best[level - 1][0] < 0.6:
			continue
		var plan := plan_of(level)
		var side: int = plan[0]
		var city := Logic.random(rng, side)
		var clues := Logic.views(side, city)
		var stands := PackedInt32Array()
		stands.resize(side * side)
		while side * side - stands.count(0) < plan[2]:
			var square := rng.randi_range(0, side * side - 1)
			stands[square] = city[square]
		if not Logic.solve(side, clues, stands)[0]:
			continue
		var order := range(side * 4)
		for i in range(order.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var kept: int = order[i]
			order[i] = order[j]
			order[j] = kept
		for number: int in order:
			if clues.size() - clues.count(0) <= plan[1]:
				break
			var kept := clues[number]
			clues[number] = 0
			if not Logic.solve(side, clues, stands)[0]:
				clues[number] = kept
		var cost := _cost(level, clues, stands, side * side)
		if cost < best[level - 1][0]:
			var line := "%s %s %s" % [_text(city), _text(clues), _text(stands)]
			if not best.any(func(each: Array) -> bool: return each[1] == line):
				best[level - 1] = [cost, line]
	print(best.map(func(each: Array) -> float: return snappedf(each[0], 0.1)))
	FileAccess.open(FILE, FileAccess.WRITE).store_string("\n".join(best.map(func(each: Array) -> String: return each[1])) + "\n")
	quit()


## [side, numbers round it, towers that stand there already, rounds of looking]
static func plan_of(level: int) -> Array:
	if level <= 2:
		return [3, 12, 0, 1]
	if level <= 22:
		var t := (level - 3) / 19.0
		return [4, int(lerpf(16.0, 7.0, t)), 2 if level <= 5 else 1 if level <= 8 else 0, 1 + int(t * 3.0)]
	if level <= 56:
		var t := (level - 23) / 33.0
		if level % 5 == 0:
			t *= 0.4  # a breather
		return [5, int(lerpf(17.0, 10.0, t)), 2 if level <= 30 else 0, 2 + int(t * 4.0)]
	var t := (level - 57) / float(LEVELS - 57)
	if level % 5 == 0:
		t *= 0.4
	return [6, int(lerpf(20.0, 14.0, t)), 4 if level <= 62 else 2, 3 + int(t * 4.0)]


func _cost(level: int, clues: PackedInt32Array, stands: PackedInt32Array, squares: int) -> float:
	var plan := plan_of(level)
	if squares != plan[0] * plan[0]:
		return INF
	var found := Logic.solve(plan[0], clues, stands)
	if not found[0]:
		return INF
	return absf(clues.size() - clues.count(0) - plan[1]) * 0.5 + absf(found[1] - plan[3])


static func digits(text: String) -> PackedInt32Array:
	var found := PackedInt32Array()
	for letter in text:
		found.append(int(letter))
	return found


static func _text(numbers: PackedInt32Array) -> String:
	return "".join(Array(numbers).map(func(number: int) -> String: return str(number)))
