extends SceneTree
## Makes cloths.txt, one cloth with one answer per line. From godot/:
##   godot --headless --path . -s games/patch_by_patch/generate.gd -- --seconds=60
## Many cloths of each size are made and put in order by how much there is to
## think about; the levels are taken evenly from the easy to the hard end.

const Logic := preload("res://games/patch_by_patch/logic.gd")
const FILE := "res://games/patch_by_patch/cloths.txt"
## [wide, tall, how many levels, biggest patch]
const PLAN := [[4, 4, 4, 6], [5, 5, 8, 8], [5, 6, 10, 9], [6, 7, 16, 10], [6, 8, 18, 12], [7, 8, 20, 12], [7, 9, 28, 14]]


func _init() -> void:
	var seconds := 60.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seconds="):
			seconds = float(arg.trim_prefix("--seconds="))
	var rng := RandomNumberGenerator.new()
	var text := ""
	for plan: Array in PLAN:
		var until := Time.get_ticks_msec() + int(seconds * 1000 / PLAN.size())
		var pool := {}
		while Time.get_ticks_msec() < until:
			var cloth := Logic.make(rng, plan[0], plan[1], plan[3])
			if cloth.is_empty():
				continue
			# A cloth of little pieces is only work.
			if cloth.sizes.count(2) > cloth.sizes.size() / 3.0:
				continue
			var found := Logic.search(cloth)
			pool[Logic.write(cloth)] = found.guesses * 2.0 + float(found.choices) / cloth.sizes.size()
		var order := pool.keys()
		order.sort_custom(func(a: String, b: String) -> bool: return pool[a] < pool[b])
		print("%d x %d: %d found" % [plan[0], plan[1], order.size()])
		var costs := []
		for i: int in plan[2]:
			var t: float = i / (plan[2] - 1.0)
			# Each size starts easier than the last one ended.
			var one: String = order[int((order.size() - 1) * lerpf(0.05 if plan[0] > 4 else 0.0, 0.97, t))]
			costs.append(snappedf(pool[one], 0.1))
			text += one + "\n"
		print(costs)
	FileAccess.open(FILE, FileAccess.WRITE).store_string(text)
	quit()
