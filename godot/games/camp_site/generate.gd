extends SceneTree
## Makes the camps of Camp Site and writes camps.txt, a line each: score, then
## the ground. Run it again until it says done:
##   godot --headless --path godot -s games/camp_site/generate.gd

const Logic := preload("res://games/camp_site/logic.gd")
const PATH := "res://games/camp_site/camps.txt"
const WANTED := {5: 8, 6: 16, 7: 24, 8: 32}
const TENTS := {5: 5, 6: 7, 7: 10, 8: 12}
const LEAST := {5: 0, 6: 14, 7: 26, 8: 40}  # score, so larger camps are not easier


func _init() -> void:
	var began := Time.get_ticks_msec()
	var camps := []  # [side, score, text]
	if FileAccess.file_exists(PATH):
		for line in FileAccess.get_file_as_string(PATH).split("\n", false):
			var parts := line.split(" ")
			camps.append([int(sqrt(parts[1].length())), int(parts[0]), parts[1]])
	var rng := RandomNumberGenerator.new()
	rng.seed = began + camps.size() * 31
	var missing := true
	while missing and Time.get_ticks_msec() - began < 80000:
		missing = false
		for side: int in WANTED:
			var have := camps.filter(func(one: Array) -> bool: return one[0] == side)
			if have.size() >= WANTED[side]:
				continue
			missing = true
			var text := Logic.make(side, TENTS[side], rng)
			if text == "" or camps.any(func(one: Array) -> bool: return one[2] == text):
				continue
			var uses := Logic.rate(Logic.read(text))
			if uses.is_empty() or Logic.score(uses) < LEAST[side]:
				continue
			# The first camps need only simple thoughts.
			if side == 5 and uses[Logic.TAKEN] + uses[Logic.CLOSE] + uses[Logic.LINE] > 0 or side == 6 and uses[Logic.LINE] > 1:
				continue
			camps.append([side, Logic.score(uses), text])
	camps.sort_custom(func(a: Array, b: Array) -> bool: return a[0] * 1000 + a[1] < b[0] * 1000 + b[1])
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	for one in camps:
		file.store_line("%d %s" % [one[1], one[2]])
	file.close()
	for side: int in WANTED:
		var have := camps.filter(func(one: Array) -> bool: return one[0] == side)
		print(side, ": ", have.size(), " scores ", have.map(func(one: Array) -> int: return one[1]))
	print("run again" if missing else "done")
	quit()
