extends SceneTree
## Chooses the nests of each level and writes their numbers to seeds.txt:
##   godot --headless --path godot -s games/ant_line/generate.gd
## It takes those where sending rows without a plan ends well as often as it
## should at that level. It works for 90 seconds and goes on where the file ends,
## so delete the file and run it until it says 126.

const Logic := preload("res://games/ant_line/logic.gd")

const LEVELS := 126
const GOES := 16


func _init() -> void:
	var words := PackedStringArray()
	var said := PackedStringArray()
	var from := Time.get_ticks_msec()
	if FileAccess.file_exists(Logic.PATH):
		words = FileAccess.get_file_as_string(Logic.PATH).strip_edges().split(" ", false)
	for level in range(words.size() + 1, LEVELS + 1):
		if Time.get_ticks_msec() - from > 90000:
			break
		var wanted := 1.0 if level < 5 else 0.4 if level % 5 == 0 else clampf(0.8 - level * 0.02, 0.06, 1.0)
		var best := -1
		var least := INF
		var found := 0
		for number in range(level * 1000, level * 1000 + 300):
			var board := Logic.build(level, number)
			if board.is_empty():
				continue
			found += 1
			var off := absf(wins(board, GOES) - wanted)
			if off < least:
				least = off
				best = number
			if least < 0.04 or found >= 12:
				break
		words.append(str(best))
		said.append("%.2f" % wins(Logic.build(level, best), GOES))
	FileAccess.open(Logic.PATH, FileAccess.WRITE).store_string(" ".join(words) + "\n")
	print(words.size(), " levels, wins without a plan: ", " ".join(said), "  ", (Time.get_ticks_msec() - from) / 1000, " s")
	quit()


## How often somebody gets through who sends any row that finds a crumb.
static func wins(board: Dictionary, goes: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var won := 0
	for go in goes:
		var state := Logic.start(board)
		while state.left > 0:
			var can := range(board.nests.size()).filter(func(nest: int) -> bool: return not Logic.front(board, state, nest).is_empty())
			var right := can.filter(func(nest: int) -> bool: return not Logic.open_crumbs(board, state, Logic.front(board, state, nest)[0]).is_empty())
			if not right.is_empty():
				can = right
			var sent := false
			while not can.is_empty() and not sent:
				var nest: int = can.pop_at(rng.randi_range(0, can.size() - 1))
				sent = Logic.send(board, state, nest) != null
			if not sent:
				break
		won += int(state.left == 0)
	return float(won) / goes
