extends SceneTree
## Makes decks.txt, one dungeon a line, a letter for each card. From godot/:
##   godot --headless --path . -s games/deck_of_trouble/generate.gd -- --seconds=80
## Every deck kept is won by the player in logic.gd, which gives the hints, so
## none is lost by the deal. They are sorted by how often a hasty player wins.
## It also prints how many fair deals of the full pack that player wins.

const Logic := preload("res://games/deck_of_trouble/logic.gd")
const FILE := "res://games/deck_of_trouble/decks.txt"
const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
const LEVELS := 120
const RUNS := 30
## The first dungeons are small: the highest monster, sword and potion.
const SMALL := [[4, 5, 4], [6, 6, 5], [8, 8, 6], [10, 10, 10], [11, 12, 12]]


func _init() -> void:
	var seconds := 60.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seconds="):
			seconds = float(arg.trim_prefix("--seconds="))
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	var rng := RandomNumberGenerator.new()
	rng.seed = 34
	var out := []
	for most: Array in SMALL:
		var best := [-1.0, []]
		for i in 14:
			var cards := _shuffled(rng, most)
			if Logic.play(cards) >= 12:
				var luck := _luck(cards, rng)
				if luck > best[0]:
					best = [luck, cards]
		out.append(best)
	var found := []
	var dealt := 0
	while Time.get_ticks_msec() < until:
		dealt += 1
		var cards := _shuffled(rng, [13, 13, 13])
		if Logic.play(cards) > 0:
			found.append([_luck(cards, rng), cards])
	print("the careful player wins %d of %d deals" % [found.size(), dealt])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var all := 0.0
	for each: Array in found:
		all += each[0]
	print("a hasty one wins %.0f%% of those" % (100.0 * all / found.size()))
	for i in LEVELS - SMALL.size():
		var at := i / float(LEVELS - SMALL.size() - 1)
		out.append(found[int(at * 0.72 * (found.size() - 1))])
	var text := ""
	var marks := []
	for each: Array in out:
		for card: int in each[1]:
			text += LETTERS[card]
		text += "\n"
		marks.append(snappedf(each[0], 0.01))
	print(marks)
	FileAccess.open(FILE, FileAccess.WRITE).store_string(text)
	quit()


static func _luck(cards: Array, rng: RandomNumberGenerator) -> float:
	var won := 0
	for i in RUNS:
		won += int(Logic.hasty(cards, rng, 0.2))
	return won / float(RUNS)


static func _shuffled(rng: RandomNumberGenerator, most: Array) -> Array:
	var cards := []
	for card in 52:
		if Logic.value(card) <= most[Logic.kind(card)]:
			cards.append(card)
	for i in range(cards.size() - 1, 0, -1):
		var k := rng.randi_range(0, i)
		var kept: int = cards[i]
		cards[i] = cards[k]
		cards[k] = kept
	return cards
