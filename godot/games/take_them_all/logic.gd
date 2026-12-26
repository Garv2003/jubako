extends RefCounted
## The rules of Take Them All.
## A board is a text with a letter for each square, row by row: K Q R B N are
## pieces, small letters wear the crown, "." is empty and "#" is no square.

const LINES: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]
const SLANTS: Array[Vector2i] = [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
const HOPS: Array[Vector2i] = [Vector2i(1, 2), Vector2i(2, 1), Vector2i(-1, 2), Vector2i(-2, 1), Vector2i(1, -2), Vector2i(2, -1), Vector2i(-1, -2), Vector2i(-2, -1)]

static var _lanes := {}  # side -> kind -> square -> lists of squares, near to far


static func ways(kind: String) -> Array[Vector2i]:
	match kind:
		"R":
			return LINES
		"B":
			return SLANTS
		"N":
			return HOPS
	return LINES + SLANTS


static func lanes(side: int, kind: String, at: int) -> Array:
	if not _lanes.has(side):
		var all := {}
		for each in "KQRBN":
			var squares := []
			for square in side * side:
				var found := []
				for way in ways(each):
					var lane := PackedInt32Array()
					var to := Vector2i(square % side, square / side) + way
					while Rect2i(0, 0, side, side).has_point(to):
						lane.append(to.y * side + to.x)
						to += way
						if each in "KN":
							break
					if not lane.is_empty():
						found.append(lane)
				squares.append(found)
			all[each] = squares
		_lanes[side] = all
	return _lanes[side][kind][at]


## What a piece can take, and the empty squares it could go to if it had to
## take nothing.
static func reach(board: String, side: int, at: int) -> Array:
	var hit := PackedInt32Array()
	var free := PackedInt32Array()
	for lane: PackedInt32Array in lanes(side, board[at].to_upper(), at):
		for to in lane:
			var there := board[to]
			if there == ".":
				free.append(to)
				continue
			if there != "#":
				hit.append(to)
			break
	return [hit, free]


static func is_piece(letter: String) -> bool:
	return letter != "." and letter != "#"


static func crowned(letter: String) -> bool:
	return letter == "." or letter != letter.to_upper()


static func take(board: String, from: int, to: int) -> String:
	board[to] = board[from]
	board[from] = "."
	return board


## Every (from, to) that takes something. The crowned piece is never taken.
static func moves(board: String, side: int) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for at in board.length():
		if is_piece(board[at]):
			for to in reach(board, side, at)[0]:
				if board[to] == board[to].to_upper():
					found.append(Vector2i(at, to))
	return found


static func count(board: String) -> int:
	return board.length() - board.count(".") - board.count("#")
