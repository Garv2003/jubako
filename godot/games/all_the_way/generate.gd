extends SceneTree
## Makes boards.txt, one board with one answer per line. From godot/:
##   godot --headless --path . -s games/all_the_way/generate.gd -- --seconds=80
## Boards that are there already are kept, so run it again until it says "all".
## When the list is whole, boards of a kind are put in order, short thinking first.

const Logic := preload("res://games/all_the_way/logic.gd")
const FILE := "res://games/all_the_way/boards.txt"
const POOL := "user://all_the_way_pool.txt"
## [side, how many levels, numbers at first and at last, walls at first and at last]
const PLAN := [[4, 3, 6, 5, 0, 0], [5, 4, 8, 6, 0, 0], [5, 7, 6, 4, 3, 6], [6, 10, 9, 7, 0, 4],
	[6, 14, 7, 5, 5, 10], [7, 14, 11, 9, 0, 8], [7, 16, 9, 6, 8, 14], [8, 16, 14, 11, 4, 12], [8, 20, 11, 8, 12, 20]]


func _init() -> void:
	var seconds := 60.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seconds="):
			seconds = float(arg.trim_prefix("--seconds="))
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	var rng := RandomNumberGenerator.new()
	var pool: Dictionary = {}
	if FileAccess.file_exists(POOL):
		pool = str_to_var(FileAccess.get_file_as_string(POOL))
	var missing := 0
	for row in PLAN.size():
		var plan: Array = PLAN[row]
		for i: int in plan[1]:
			var key := row * 100 + i
			var t: float = i / maxf(1.0, plan[1] - 1.0)
			while not pool.has(key) and Time.get_ticks_msec() < until:
				var board := Logic.make(rng, plan[0], roundi(lerpf(plan[2], plan[3], t)), roundi(lerpf(plan[4], plan[5], t)), 12000)
				if not board.is_empty():
					pool[key] = [Logic.search(board).steps, Logic.write(board)]
			missing += int(not pool.has(key))
	FileAccess.open(POOL, FileAccess.WRITE).store_string(var_to_str(pool))
	if missing:
		print("%d still missing" % missing)
		quit()
		return
	var text := ""
	for row in PLAN.size():
		var found := range(PLAN[row][1]).map(func(i: int) -> Array: return pool[row * 100 + i])
		found.sort()
		print(PLAN[row][0], ": ", found.map(func(each: Array) -> int: return each[0]))
		for each: Array in found:
			text += each[1] + "\n"
	FileAccess.open(FILE, FileAccess.WRITE).store_string(text)
	DirAccess.remove_absolute(POOL)
	print("all")
	quit()
