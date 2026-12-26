extends SceneTree
## Makes meadows.txt. From godot/:
##   godot --headless --path . -s games/one_fence/generate.gd -- --seconds=80
## One meadow per line: the numbers, "." for none, then which fields lie inside.
## Run it again to go on improving the meadows already there.

const Logic := preload("res://games/one_fence/logic.gd")
const FILE := "res://games/one_fence/meadows.txt"
const LEVELS := 80
const THREADS := 2

var _until := 0
var _best: Array = []


func _init() -> void:
	var seconds := 60.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seconds="):
			seconds = float(arg.trim_prefix("--seconds="))
	_until = Time.get_ticks_msec() + int(seconds * 1000)
	var old := FileAccess.get_file_as_string(FILE).split("\n", false)
	for i in LEVELS:
		_best.append([INF, ""])
		if i < old.size():
			var bits := old[i].split(" ")
			var clues := numbers(bits[0])
			var side := int(sqrt(clues.size()))
			if side == plan(i + 1)[0]:
				_best[i] = [_cost(i + 1, clues, Logic.solve(Logic.grid(side), clues, plan(i + 1)[3])), old[i]]
	for wide in range(3, 8):
		Logic.grid(wide)
	var group := WorkerThreadPool.add_group_task(_search, THREADS, THREADS)
	WorkerThreadPool.wait_for_group_task_completion(group)
	var text := ""
	var costs := []
	for each in _best:
		text += each[1] + "\n"
		costs.append(snappedf(each[0], 0.1))
	print(costs)
	FileAccess.open(FILE, FileAccess.WRITE).store_string(text)
	quit()


static func numbers(text: String) -> PackedInt32Array:
	var clues := PackedInt32Array()
	for letter in text:
		clues.append(-1 if letter == "." else int(letter))
	return clues


## [fields along a side, share of them with a number, trials wanted, and allowed]
static func plan(level: int) -> Array:
	if level <= 2:
		return [3, 1.0, 0, 0]
	if level <= 10:
		return [4, lerpf(1.0, 0.68, (level - 3) / 7.0), 0, 0]
	if level <= 24:
		var t := (level - 11) / 13.0
		return [5, lerpf(0.75, 0.5, t), int(t * 3.0), int(t * 3.0)]
	if level <= 46:
		var t := (level - 25) / 21.0
		var want := 1 + int(t * 5.0) if level % 5 else 0
		return [6, lerpf(0.62, 0.46, t), want, want + 2]
	var t := (level - 47) / float(LEVELS - 47)
	var want := 2 + int(t * 8.0) if level % 5 else 1
	return [7, lerpf(0.58, 0.44, t), want, want + 4]


func _cost(level: int, clues: PackedInt32Array, found: Array) -> float:
	var wanted := plan(level)
	if found.is_empty() or not found[0]:
		return INF
	var cost: float = absf(1.0 - clues.count(-1) / float(clues.size()) - wanted[1]) * 30.0 + absf(found[2] - wanted[2]) * 2.0
	# Threes and noughts are where people start.
	if level <= 24:
		cost += maxf(0.0, 3 - clues.count(3) - clues.count(0))
	return cost


func _search(index: int) -> void:
	var rng := RandomNumberGenerator.new()
	var level := index * LEVELS / THREADS
	while Time.get_ticks_msec() < _until:
		level = level % LEVELS + 1
		if level % THREADS != index or _best[level - 1][0] < 1.0:
			if rng.randf() < 0.0001:
				OS.delay_msec(1)
			continue
		_one(rng, level)


func _one(rng: RandomNumberGenerator, level: int) -> void:
	var wanted := plan(level)
	var wide: int = wanted[0]
	var at := Logic.grid(wide)
	var inside := Logic.lump(rng, wide, int(wide * wide * rng.randf_range(0.42, 0.62)))
	var answer := Logic.fence(at, inside)
	if answer.count(Logic.FENCE) < wide * wide * 0.7 + 3:
		return
	var clues := PackedInt32Array()
	for field in wide * wide:
		clues.append(Logic.count(at, answer, field))
	var found := Logic.solve(at, clues, wanted[3])
	if not found[0]:
		return
	var order := range(clues.size())
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var kept: int = order[i]
		order[i] = order[j]
		order[j] = kept
	var left := clues.size()
	for field: int in order:
		if left <= clues.size() * wanted[1] or Time.get_ticks_msec() > _until:
			break
		var kept := clues[field]
		clues[field] = -1
		var next := Logic.solve(at, clues, wanted[3])
		if next[0]:
			found = next
			left -= 1
		else:
			clues[field] = kept
	var text := ""
	for number in clues:
		text += "." if number < 0 else str(number)
	if text.contains("1") and _cost(level, clues, found) < _best[level - 1][0]:
		var line := text + " " + inside
		if not _best.any(func(each: Array) -> bool: return each[1] == line):
			_best[level - 1] = [_cost(level, clues, found), line]
