extends SceneTree
## Chooses a board for each level and writes their numbers to seeds.txt:
##   godot --headless --path godot -s games/screw_loose/generate.gd
## Of the boards it makes it takes the one where taps without a plan end as often
## as they should at that level. It works for 90 seconds and goes on where the file
## ends, so delete the file and run it until it says 120.

const Logic := preload("res://games/screw_loose/logic.gd")

const LEVELS := 120
const GOES := 24


func _init() -> void:
	var words := PackedStringArray()
	var said := PackedStringArray()
	var from := Time.get_ticks_msec()
	var path := "res://games/screw_loose/seeds.txt"
	if FileAccess.file_exists(path):
		words = FileAccess.get_file_as_string(path).strip_edges().split(" ", false)
	for level in range(words.size() + 1, LEVELS + 1):
		if Time.get_ticks_msec() - from > 90000:
			break
		var wanted := 1.0 if level < 6 else 0.3 if level % 5 == 0 else clampf(0.75 - level * 0.02, 0.0, 1.0)
		var best := -1
		var least := INF
		var found := 0
		for number in range(level * 1000, level * 1000 + 400):
			var began := Time.get_ticks_usec()
			var board := Logic.build(level, number)
			if board.is_empty() or Time.get_ticks_usec() - began > 22000:
				continue
			found += 1
			var off := absf(wins(board, GOES) - wanted)
			if off < least:
				least = off
				best = number
			if least < 0.03 or found >= 14:
				break
		words.append(str(best))
		said.append("%.2f" % wins(Logic.build(level, best), GOES))
	FileAccess.open(path, FileAccess.WRITE).store_string(" ".join(words) + "\n")
	print(words.size(), " levels, wins without a plan: ", " ".join(said), "  ", (Time.get_ticks_msec() - from) / 1000, " s")
	quit()


## How often somebody gets through who takes what fits a box, and else anything.
static func wins(board: Dictionary, goes: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var won := 0
	for go in goes:
		var state := Logic.start(board)
		while true:
			var can := Array(Logic.open_screws(board, state.out)).filter(func(i: int) -> bool: return Logic.fits(board, state, i))
			var right := can.filter(func(i: int) -> bool: return state.open[0][0] == board.signs[i] or state.open[1][0] == board.signs[i])
			if can.is_empty():
				won += int(state.out == (1 << board.of.size()) - 1)
				break
			if not right.is_empty():
				can = right
			Logic.take(board, state, can[rng.randi_range(0, can.size() - 1)])
	return float(won) / goes
