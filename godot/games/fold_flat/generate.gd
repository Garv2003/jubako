extends SceneTree
## Makes shapes.txt: folds the sheet in every way there is, so the fewest folds
## of every shape are known for certain. Then it picks shapes that are good to look at. From godot/:
##   godot --headless --path . -s games/fold_flat/generate.gd
## One shape per line: where its paper lies, then the folds.

const Logic := preload("res://games/fold_flat/logic.gd")
## How many shapes for each number of folds.
const WANTED := [0, 3, 9, 22, 30, 16]


func _init() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var sheets: Array[PackedByteArray] = [Logic.start()]
	var from := PackedInt32Array([-1])
	var by := PackedInt32Array([-1])
	var depth := PackedByteArray([0])
	var seen := {sheets[0]: true}
	var i := 0
	var began := Time.get_ticks_msec()
	while i < sheets.size() and depth[i] < 7:
		for which in Logic.creases().size() * 2:
			var after := Logic.fold(sheets[i], which)
			if not after.is_empty() and not seen.has(after):
				seen[after] = true
				sheets.append(after)
				from.append(i)
				by.append(which)
				depth.append(depth[i] + 1)
		i += 1
	print("%d sheets in %d ms, worked on up to %d" % [sheets.size(), Time.get_ticks_msec() - began, i])
	var each := [[], [], [], [], [], [], [], []]
	for k in sheets.size():
		each[depth[k]].append(k)
	print(each.map(func(list: Array) -> int: return list.size()))
	var text := ""
	var names := {}
	for folds in range(1, WANTED.size()):
		var best := []
		for go in mini(each[folds].size(), 5000):
			var k: int = each[folds][go if each[folds].size() <= 5000 else rng.randi_range(0, each[folds].size() - 1)]
			best.append([beauty(sheets[k]) + rng.randf() * 0.8, k])
		best.sort()
		best.reverse()
		var got := 0
		for pair: Array in best:
			var k: int = pair[1]
			var name := _name(sheets[k])
			if got == WANTED[folds]:
				break
			if names.has(name):
				continue
			names[name] = true
			got += 1
			var moves := []
			var at := k
			while from[at] >= 0:
				moves.push_front(by[at])
				at = from[at]
			text += Logic.write(sheets[k]) + " " + ",".join(moves) + "\n"
		print(folds, " folds: ", got)
	FileAccess.open("res://games/fold_flat/shapes.txt", FileAccess.WRITE).store_string(text)
	quit()


## Shapes that look like something: the same on both sides, with a few corners
## and some of them pointing in; not tiny and not all in bits.
static func beauty(sheet: PackedByteArray) -> float:
	var loops := Logic.rim(sheet)
	var size := sheet.count(1)
	if loops.size() != 1 or size < 10:
		return -9.0
	var loop := loops[0]
	var dents := 0
	for i in loop.size():
		var turn := (loop[i] - loop[i - 1]).cross(loop[(i + 1) % loop.size()] - loop[i])
		dents += int(turn < 0.0)
	var same := false
	var box := _moved(sheet)
	for how in [1, 2, 4, 7]:
		same = same or _moved(Logic.turned(sheet, how)) == box
	return (3.0 if same else 0.0) + minf(dents, 4.0) * 0.8 + minf(loop.size(), 9.0) * 0.15 - maxf(0.0, loop.size() - 11.0) * 0.4 + size / 40.0


## Pushed into the corner of the table, as text.
static func _moved(sheet: PackedByteArray) -> String:
	var low := Vector2i(9, 9)
	for i in Logic.COUNT:
		if sheet[i]:
			low = low.min(Vector2i(i / 4 % 6, i / 4 / 6))
	var after := PackedByteArray()
	after.resize(Logic.COUNT)
	for i in Logic.COUNT:
		if sheet[i]:
			after[i - (low.y * 6 + low.x) * 4] = 1
	return Logic.write(after)


## One name for a shape however it lies.
static func _name(sheet: PackedByteArray) -> String:
	var least := "z"
	for how in 8:
		var text := _moved(Logic.turned(sheet, how))
		if text < least:
			least = text
	return least
