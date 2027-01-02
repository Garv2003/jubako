extends SceneTree
## Makes the houses of Lamp in Each Room and writes houses.txt, a line each:
## score, then the floor. Run it again until it says done:
##   godot --headless --path godot -s games/lamp_each_room/generate.gd

const Logic := preload("res://games/lamp_each_room/logic.gd")
const PATH := "res://games/lamp_each_room/houses.txt"
const WANTED := {5: 8, 6: 16, 7: 24, 8: 32}
const WALLS := {5: [5, 7], 6: [8, 11], 7: [10, 14], 8: [13, 19]}
const KEEP := {5: 7, 6: 3, 7: 1, 8: 0}
const LEAST := {5: 0, 6: 14, 7: 26, 8: 42}  # score, so larger houses are not easier


func _init() -> void:
	var began := Time.get_ticks_msec()
	var houses := []  # [side, score, text]
	if FileAccess.file_exists(PATH):
		for line in FileAccess.get_file_as_string(PATH).split("\n", false):
			var parts := line.split(" ")
			houses.append([int(sqrt(parts[1].length())), int(parts[0]), parts[1]])
	var rng := RandomNumberGenerator.new()
	rng.seed = began + houses.size() * 31
	var missing := true
	while missing and Time.get_ticks_msec() - began < 80000:
		missing = false
		for side: int in WANTED:
			var have := houses.filter(func(one: Array) -> bool: return one[0] == side)
			if have.size() >= WANTED[side]:
				continue
			missing = true
			var text := Logic.make(side, rng.randi_range(WALLS[side][0], WALLS[side][1]), KEEP[side], rng)
			if text == "" or houses.any(func(one: Array) -> bool: return one[2] == text):
				continue
			var uses := Logic.rate(Logic.read(text))
			if Logic.score(uses) < LEAST[side]:
				continue
			# The first houses need only simple thoughts, and have a few numbers.
			if side == 5 and uses[Logic.SHORT] + uses[Logic.DARK] > 0 or side == 6 and uses[Logic.DARK] > 1:
				continue
			houses.append([side, Logic.score(uses), text])
	houses.sort_custom(func(a: Array, b: Array) -> bool: return a[0] * 1000 + a[1] < b[0] * 1000 + b[1])
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	for one in houses:
		file.store_line("%d %s" % [one[1], one[2]])
	file.close()
	for side: int in WANTED:
		var have := houses.filter(func(one: Array) -> bool: return one[0] == side)
		print(side, ": ", have.size(), " scores ", have.map(func(one: Array) -> int: return one[1]))
	print("run again" if missing else "done")
	quit()
