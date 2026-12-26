extends RefCounted

const Game := preload("res://games/one_lies/one_lies.gd")
const Logic := preload("res://games/one_lies/logic.gd")
const Cases := preload("res://games/one_lies/cases.gd")

var _wait := 0


## Notes what everybody says, then names the right one.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 45 == 0 and not game.won:
		var at := _wait / 45 - 1
		if at < game.size:
			game.note(at)
			if not game.liars & (1 << at):
				game.note(at)
		elif at == game.size:
			game.choose(game.culprit)
		elif at > game.size:
			_wait = 0
			game.accuse()
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.deal(9)
	game.note(1)
	game.choose(2)


func run(t: RefCounted) -> void:
	var slow := 0
	var most := 0
	var covered := 0
	var kinds := {}
	for level in range(1, 201):
		var began := Time.get_ticks_usec()
		var made := Logic.make(level)
		slow = maxi(slow, Time.get_ticks_usec() - began)
		t.check(not made.is_empty(), "case %d can be made" % level)
		if made.is_empty():
			continue
		most = maxi(most, made.tries)
		covered += int(not made.liars & (1 << made.culprit))
		for said: Array in made.says:
			kinds[said[0]] = kinds.get(said[0], 0) + 1
		# The proof again, in a plainer way: try every culprit with every liar set.
		var fits := []
		for culprit: int in made.size:
			for liars in 1 << int(made.size):
				if Logic.count(liars) != made.lying:
					continue
				var good := true
				for who: int in made.size:
					if Logic.holds(made.says[who], who, culprit, liars, made.hats) != (not liars & (1 << who)):
						good = false
				if good:
					fits.append(culprit)
		t.check(fits == [made.culprit], "case %d has one answer" % level)
	print("      slowest case %.1f ms, %d tries, %d of 200 culprits told the truth, kinds %s" % [slow / 1000.0, most, covered, kinds])
	t.check(covered > 50 and covered < 150, "the liar is not always the one who did it")
	t.check(Logic.make(7) == Logic.make(7), "a case is always the same")
	var seen := {}
	for one: Array in Cases.LIST:
		t.check(not seen.has(one[0]), "%s comes once" % one[0])
		seen[one[0]] = true
	_check_play(t)


func _check_play(t: RefCounted) -> void:
	var game: Node = t.open("one_lies")
	var font := ThemeDB.fallback_font
	for level in range(1, 90):
		game.deal(level)
		game.refresh()
		t.check(game._row(game.size - 1).end.y <= game.hud.area().end.y - Game.BAR, "case %d fits" % level)
		for at: int in game.size:
			t.check(font.get_multiline_string_size(game.words(at), HORIZONTAL_ALIGNMENT_LEFT, game._bubble(at).size.x - 114.0, 30).y <= 90.0, "words fit in case %d" % level)
			t.check(game.why_not(at) != "", "there is a reason")
			t.check(font.get_string_size(game.why_not(at), HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x < 716.0, "the reason fits: %s" % game.why_not(at))
			if at != game.culprit:
				for way in Logic.ways(game.says, at, game.hats):
					t.check(Logic.count(way) != game.lying, "the reason is right")
	game.deal(6)
	var other: int = (game.culprit + 1) % game.size
	game.choose(other)
	game.accuse()
	t.check(game.stars() == 2 and game.out[other] and not game.won, "a wrong guess costs a star")
	game.accuse()
	t.check(game.stars() == 2, "but the same one only once")
	for i in 12:
		game.clue()
	t.check(game.pick == game.culprit and not game.out[game.culprit], "clues lead to the answer")
	game.accuse()
	t.check(game.won and game.stars() == 1, "and it still counts")
	game.free()
	game = t.play("one_lies", 1, 40.0)
	t.check(game.hud.is_open() and game.stars() == 3, "a right first guess earns three stars")
	game.free()
