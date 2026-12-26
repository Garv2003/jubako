extends SceneTree
## Makes deals.txt: every set of four numbers from 1 to 10 that has an answer,
## sorted into five kinds. From godot/, once for each part:
##   godot --headless --path . -s games/all_four/generate.gd
## Each line is the kind and four numbers. All answers come from Logic.ways().

const Logic := preload("res://games/all_four/logic.gd")


func _init() -> void:
	var kinds := {"a": [], "b": [], "c": [], "d": [], "e": []}
	for a in range(1, 11):
		for b in range(a, 11):
			for c in range(b, 11):
				for d in range(c, 11):
					_sort(kinds, [a, b, c, d])
	var text := ""
	for kind: String in kinds:
		print(kind, ": ", kinds[kind].size())
		for deal: Array in kinds[kind]:
			text += "%s %d %d %d %d\n" % ([kind] + deal)
	FileAccess.open("res://games/all_four/deals.txt", FileAccess.WRITE).store_string(text)
	quit()


func _sort(kinds: Dictionary, deal: Array) -> void:
	var all := deal.map(func(n: int) -> Vector2i: return Vector2i(n, 1))
	if deal[3] < 10:
		# a: 10 with plus and minus only.
		var two := Logic.ways(all, 10, 2)
		if two.y >= 3:
			kinds.a.append(deal)
		# b: 10 with times as well, and not without it.
		elif two.x == 0:
			var three := Logic.ways(all, 10, 3)
			if three.y >= 3:
				kinds.b.append(deal)
	# c, d, e: 24 with all four, from many ways to few, or only by fractions.
	var four := Logic.ways(all, 24, 4)
	if four.x == 0:
		return
	if Logic.ways(all, 24, 3).y >= 8 and four.y >= 16:
		kinds.c.append(deal)
	elif four.y >= 5:
		kinds.d.append(deal)
	else:
		kinds.e.append(deal)
