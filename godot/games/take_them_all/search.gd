extends RefCounted
## Looks for a way to win, spread over as many frames as it takes. Call run()
## until it says true.

const Logic := preload("res://games/take_them_all/logic.gd")

var way: Array[Vector2i] = []
var found := false

var _side := 0
var _line: Array = []  # [board, moves left to try, move that led here]
var _seen := {}


func _init(board: String, side: int) -> void:
	_side = side
	_line = [[board, Logic.moves(board, side), Vector2i.ZERO]]
	_seen[board] = true
	found = Logic.count(board) == 1


func run(steps: int) -> bool:
	while steps > 0 and not found and not _line.is_empty():
		steps -= 1
		var here: Array = _line[-1]
		if here[1].is_empty():
			_line.pop_back()
			continue
		var move: Vector2i = here[1].pop_back()
		var next := Logic.take(here[0], move.x, move.y)
		if _seen.has(next):
			continue
		_seen[next] = true
		_line.append([next, Logic.moves(next, _side), move])
		if Logic.count(next) == 1:
			found = true
			for i in range(1, _line.size()):
				way.append(_line[i][2])
	return found or _line.is_empty()
