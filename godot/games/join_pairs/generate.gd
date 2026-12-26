extends SceneTree
## Makes gardens.txt, one garden with one answer per line. From godot/:
##   godot --headless --path . -s games/join_pairs/generate.gd -- --seconds=90 --side=6
## Adds what it finds to a pool in user://, then writes the best of the pool, so
## run it once for every side from 4 to 8, and then delete the pool.

const Logic := preload("res://games/join_pairs/logic.gd")
## [side, how many levels, fewest pairs, most pairs]
const PLAN := [[4, 5, 2, 4], [5, 12, 3, 6], [6, 20, 4, 8], [7, 26, 5, 9], [8, 30, 6, 10]]
## The first garden only teaches to draw: every way is straight.
const FIRST := "aaaabbbbccccdddd"


func _init() -> void:
	var seconds := 60.0
	var side := 5
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seconds="):
			seconds = float(arg.trim_prefix("--seconds="))
		elif arg.begins_with("--side="):
			side = int(arg.trim_prefix("--side="))
	var pool := {}
	for line in FileAccess.get_file_as_string("user://join_pairs_pool.txt").split("\n", false):
		pool[line] = true
	var rng := RandomNumberGenerator.new()
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	var tried := 0
	var before := pool.size()
	var row: Array = PLAN.filter(func(each: Array) -> bool: return each[0] == side)[0]
	while Time.get_ticks_msec() < until:
		var text := Logic.make(rng, side, side * 2 + 1)
		if text == "":
			continue
		var lines := Logic.vines(text)
		if lines.size() < row[2] or lines.size() > row[3]:
			continue
		tried += 1
		if Logic.ways(side, lines.map(func(line: Array) -> Array: return [line[0], line[-1]])) == 1:
			pool[text] = true
	print("side %d: %d tried, %d new, " % [side, tried, pool.size() - before])
	FileAccess.open("user://join_pairs_pool.txt", FileAccess.WRITE).store_string("\n".join(pool.keys()) + "\n")
	_write(pool.keys())
	quit()


## From each size the wanted number, from few detours and many vines to the
## other way round.
func _write(pool: Array) -> void:
	var text := FIRST + "\n"
	for row in PLAN:
		var fit := []
		for line: String in pool:
			if line.length() == row[0] * row[0]:
				fit.append([Logic.detour(line) - 1.5 * Logic.vines(line).size(), line])
		fit.sort()
		print(row[0], ": ", fit.size(), " in the pool")
		for i in mini(row[1], fit.size()):
			var share := pow(i / maxf(1.0, row[1] - 1.0), 0.8)
			# A new size starts a little easier than the last one ended.
			if row[0] > 4:
				share = lerpf(0.12, 1.0, share)
			var one: Array = fit[int((fit.size() - 1) * share)]
			text += one[1] + "\n"
	FileAccess.open("res://games/join_pairs/gardens.txt", FileAccess.WRITE).store_string(text)
