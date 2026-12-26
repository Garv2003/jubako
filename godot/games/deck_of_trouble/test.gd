extends RefCounted

const Save := preload("res://shared/save.gd")
const Logic := preload("res://games/deck_of_trouble/logic.gd")
const Game := preload("res://games/deck_of_trouble/deck_of_trouble.gd")

var _wait := 0


## Plays as the hints say.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 45 == 0 and not game.over:
		var next: Array = game.advice()
		if next.is_empty():
			game.drink()
		elif next[0] is String:
			game.sneak() if next[0] == "sneak" else game.undo()
		else:
			game.take(next[0], next.size() > 1 and next[1])
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.deal(20)
	for i in 60:
		game.advance(1.0 / 60)


func run(t: RefCounted) -> void:
	# The rules. Card numbers: 0 spades, 13 hearts, 26 clubs, 39 diamonds.
	var state := PackedInt32Array([20, 8, 0])
	t.check(Logic.deal_with(state, 9) == PackedInt32Array([18, 6, 0]), "a sword of 8 takes a 10 for 2 and goes blunt")
	t.check(Logic.deal_with(state, 9, true) == PackedInt32Array([10, 8, 0]), "bare hands take it all")
	t.check(Logic.deal_with(state, 1) == PackedInt32Array([20, 6, 0]), "a small one blunts it just the same")
	t.check(Logic.deal_with(PackedInt32Array([20, 1, 0]), 1) == PackedInt32Array([19, 0, 0]), "never below nothing")
	t.check(Logic.deal_with(state, 39 + 4) == PackedInt32Array([20, 5, 0]), "a new sword replaces the old")
	t.check(Logic.deal_with(PackedInt32Array([10, 0, 5]), 13 + 6) == PackedInt32Array([15, 0, 7]), "a second potion pushes out the first")
	t.check(Logic.drink(PackedInt32Array([17, 0, 9])) == PackedInt32Array([20, 0, 0]), "20 is full")
	t.check(Logic.deal_with(PackedInt32Array([9, 0, 0]), 8).is_empty(), "nobody takes what would be too much")

	var count := Game.list().size()
	t.check(count >= 100, "enough decks, %d" % count)
	var known := {}
	for number: int in range(1, count + 1) + [count + 1, count + 77, 3000]:
		var cards := Game.cards_of(number)
		if number <= count:
			t.check(not known.has(cards), "deck %d is new" % number)
			known[cards] = true
		var seen := {}
		for card: int in cards:
			seen[card] = true
		t.check(seen.size() == cards.size() and (cards.size() == 52 or number < 6), "deck %d is a proper pack" % number)
		if number % 4 == 1 or number < 6 or number > count:
			t.check(Logic.play(cards) > 0, "deck %d can be won, and the hints win it" % number)

	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	var quick := 0
	for number in range(6, 46):
		quick += int(Logic.hasty(Game.cards_of(number), rng))
	print("deck_of_trouble: a careless player wins %d of 40 early dungeons" % quick)
	t.check(quick < 36, "it is no walk")

	var game: Node = t.open("deck_of_trouble")
	var times := []
	for number: int in [1, 3, 20, count]:
		game.deal(number)
		for i in 600:
			if game.over:
				break
			var began := Time.get_ticks_usec()
			game.hint()
			times.append(Time.get_ticks_usec() - began)
			game.advance(t.DT)
		t.check(game.won and game.rating() == 1, "hints alone win dungeon %d" % number)
	# One in ten may be slow for the machine's own reasons, so not the worst.
	times.sort()
	var usual: int = times[times.size() * 9 / 10]
	print("deck_of_trouble: nine hints of ten within %.1f ms, the slowest %.1f" % [usual / 1000.0, times[-1] / 1000.0])
	t.check(usual < 30000, "a hint is quick")
	for i in 200:
		game.advance(t.DT)
	t.check(Save.best("deck_of_trouble") == count and game.hud.is_open(), "and it is saved")
	game.hud._close_panel(true)

	# Players at random: every game ends, and nothing gets out of hand.
	var lost := 0
	for number in range(6, 18):
		game.deal(number)
		for i in 500:
			if game.over:
				break
			var room: Array = game.room()
			var card: int = room[rng.randi_range(0, room.size() - 1)]
			if not game.take(card, rng.randf() < 0.5) and game._stuck or rng.randf() < 0.1:
				if game.can_sneak():
					game.sneak()
				else:
					game.undo()
			if rng.randf() < 0.3:
				game.drink()
			t.check(game.state[0] > 0 and game.state[0] <= 20 and game.state[1] >= 0, "health and sword stay in bounds")
			t.check(game.left() + game.taken <= 52, "no card twice")
		t.check(game.over, "a wild game ends, too")
		lost += int(not game.won)
	t.check(lost >= 5, "wild play mostly loses, %d of 12" % lost)
	for i in 120:
		game.advance(t.DT)
	if game.hud.is_open():
		game.hud._close_panel(true)

	# Undo stays within the room; the deck does not change.
	game.deal(8)
	var start: Array = game.slots.duplicate()
	for i in 2:
		game.hint()
		game.hint()
	for i in 6:
		game.undo()
	t.check(game.slots == start and game.state == PackedInt32Array([20, 0, 0]) and game.taken == 0, "undo leads back to the door")
	t.check(game.sneak() and game.candles == 1 and game.deck.slice(-4) == start, "a sneaked room goes under the deck")

	# By touch.
	game.deal(7)
	game.slots = [9, 39 + 7, 1, 13 + 4]
	for card: int in game.slots:
		game._seen[card] = Vector2.ZERO
	game._changed()
	game.refresh()
	_drag(game, game._places[1].get_center(), game._places[1].get_center())
	t.check(game.state[1] == 8 and game.taken == 1, "a tap takes a sword")
	_drag(game, game._places[0].get_center(), game._places[0].get_center())
	t.check(game.picked == 9 and game.taken == 1, "a tap picks a monster")
	_drag(game, game._boxes[0].get_center(), game._boxes[0].get_center())
	t.check(game.state == PackedInt32Array([18, 6, 0]), "a tap on the sword fights")
	game.undo()
	_drag(game, game._places[2].get_center(), game._boxes[1].get_center())
	t.check(game.state == PackedInt32Array([18, 8, 0]), "dragged to the heart it is bare hands")
	game.undo()
	_drag(game, game._places[0].get_center(), game._boxes[0].get_center())
	t.check(game.state == PackedInt32Array([18, 6, 0]), "dragged to the sword it is a fight")
	# By keys.
	game.deal(1)
	for i in 400:
		if game.over:
			break
		var event := InputEventAction.new()
		event.action = ["ui_accept", "ui_accept", "ui_right", "ui_accept", "ui_accept", "ui_down"][i % 6]
		event.pressed = true
		game._unhandled_input(event)
		if game._stuck:
			game.undo()
	t.check(game.over, "keys are enough")
	game.free()


func _drag(game: Node, from: Vector2, to: Vector2) -> void:
	_touch(game, true, from)
	if from != to:
		var event := InputEventScreenDrag.new()
		event.position = to
		game._unhandled_input(event)
	_touch(game, false, to)


func _touch(game: Node, down: bool, at: Vector2) -> void:
	var event := InputEventScreenTouch.new()
	event.pressed = down
	event.position = at
	game._unhandled_input(event)
