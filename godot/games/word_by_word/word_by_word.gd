extends Node2D
## Word by Word: two people see a word and give a clue together, each saying one
## word at a time in turn, so that a sentence grows. The rest of their team guess.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Pass := preload("res://shared/pass.gd")
const Page := preload("res://shared/page.gd")
const Shapes := preload("res://shared/shapes.gd")
const Evening := preload("res://shared/evening.gd")
const Words := preload("res://shared/guess_words.gd")

const SECONDS := 60.0
const TEAMS_FROM := 6
const WORTH := [1, 2]

enum Phase { NONE, READY, PLAY, REVIEW, POINTS }

var rng := RandomNumberGenerator.new()
var phase := Phase.NONE
var word := ""
var said: Array = []  # this turn: [word, who guessed it, -1 for nobody]. In teams the guesser is 0
var pairs: Array = []  # the two who give clues, turn after turn
var turn := 0
var harder := 0

var hud := Hud.new()
var pass_round := Pass.new()
var _fair := Evening.Fair.new()
var _decks: Array[Evening.Deck] = []
var _gains := {}


func _ready() -> void:
	hud.setup(self, "word_by_word", "WORD BY WORD", "TWO PEOPLE BUILD ONE CLUE TOGETHER")
	Shapes.prepare(self)
	pass_round.setup(hud, "Two people see a word\nThey build a clue: one word each, in turn\nThe others guess", 4, TEAMS_FROM)
	pass_round.started.connect(_begin)
	pass_round.opened.connect(_opened)
	pass_round.time_up.connect(_review)
	# The same decks as Held High, so an evening with both does not repeat either.
	_decks = [Evening.Deck.new("easy", Words.EASY, rng), Evening.Deck.new("middle", Words.MIDDLE, rng), Evening.Deck.new("tricky", Words.TRICKY, rng)]
	get_viewport().size_changed.connect(queue_redraw)
	restart()
	Scenes.set_up(self)


func restart() -> void:
	word = ""
	said.clear()
	_go(Phase.NONE)
	pass_round.lobby()


func _go(to: Phase) -> void:
	phase = to
	queue_redraw()


## Whether only the two who give the clue may look.
func private() -> bool:
	return phase == Phase.PLAY


## Pairs for this many turns, so that each member is in as many as the others
## and partners change.
static func paired(members: Array, count: int) -> Array:
	var list := []
	var size := members.size()
	for i in count:
		var from := i * 2 + (i / (size / 2) if size % 2 == 0 else 0)
		list.append([members[from % size], members[(from + 1) % size]])
	return list


static func order_for(people: int, teams: bool) -> Array:
	if not teams:
		# With four, everybody meets everybody; two turns are a fair stretch.
		return [[0, 1], [2, 3], [0, 2], [1, 3], [0, 3], [1, 2]] if people == 4 else paired(range(people), people)
	var odd := range(0, people, 2)
	var one := paired(odd, odd.size())
	var two := paired(range(1, people, 2), odd.size())
	var list := []
	for i in odd.size():
		list.append(one[i])
		list.append(two[i])
	return list


func _begin() -> void:
	pairs = order_for(pass_round.people, pass_round.teams)
	_fair.begin(pass_round, 2 if pass_round.teams or pass_round.people == 4 else pass_round.people)
	turn = 0
	_next_turn()


func _next_turn() -> void:
	word = ""
	said.clear()
	_go(Phase.READY)
	pass_round.hand(pairs[turn][0], "Sit together. Only you two may look", pairs[turn][1])


func _opened() -> void:
	hud.message.text = "One word each"
	pass_round.offer("Start the clock with", [["Easy words: 1 point each", start.bind(0)], ["Harder words: 2 points each", start.bind(1)]])
	queue_redraw()


func start(level: int) -> void:
	harder = level
	hud.play("great")
	pass_round.clock(SECONDS)
	_draw_word()


## Who says the first word of the clue: the two take turns.
func starter() -> int:
	return pairs[turn][said.size() % 2]


func guessers() -> Array:
	return range(pass_round.people).filter(func(who: int) -> bool: return who not in pairs[turn])


func _draw_word() -> void:
	word = _decks[0 if harder == 0 else rng.randi_range(1, 2)].next()
	_ask()


func _ask() -> void:
	_go(Phase.PLAY)
	hud.message.text = "%d right" % count_right()
	var list := []
	var line := "Tap when they get it. A skip is free"
	if pass_round.teams:
		list = [["Skip", answer.bind(-1)], ["They got it", answer.bind(0), Ui.Kind.ACCENT]]
	else:
		line = "Tap the one who gets it. A skip is free"
		for who: int in guessers():
			list.append([who, answer.bind(who)])
		list.append(["Skip", answer.bind(-1)])
	if not said.is_empty():
		list.append(["Undo", undo])
	pass_round.offer(line, list, 2)


## Someone guessed the word, or -1 to skip it.
func answer(who: int) -> void:
	if phase != Phase.PLAY:
		return
	said.append([word, who])
	hud.play("good" if who >= 0 else "whoosh", 1.0 + 0.12 * mini(count_right(), 12) if who >= 0 else 1.0)
	_draw_word()


## Back to the last word, to judge it again.
func undo() -> void:
	if said.is_empty() or phase != Phase.PLAY:
		return
	word = said.pop_back()[0]
	_ask()


func count_right() -> int:
	return said.filter(func(one: Array) -> bool: return one[1] >= 0).size()


func _review() -> void:
	hud.play("hit")
	hud.buzz(120)
	# A word called out on the last second can still count.
	said.append([word, -1])
	_go(Phase.REVIEW)
	_judge_last()


func _judge_last() -> void:
	hud.message.text = "Time!"
	var list := []
	if pass_round.teams:
		list = [["No", _last.bind(-1)], ["Yes", _last.bind(0)]]
	else:
		for who: int in guessers():
			list.append([who, _last.bind(who)])
		list.append(["Nobody", _last.bind(-1)])
	pass_round.offer("Did someone get \"%s\" in time?" % word, list, 2)


func _last(who: int) -> void:
	said[-1][1] = who
	hud.message.text = "%d right" % count_right()
	queue_redraw()
	pass_round.offer("", [["Change it", _judge_last], ["Done", _score, Ui.Kind.ACCENT]], 2)


func _score() -> void:
	word = ""
	_gains = {}
	var worth: int = WORTH[harder]
	for one: Array in said:
		if one[1] < 0:
			continue
		var winners := [Pass.team_of(pairs[turn][0])] if pass_round.teams else [one[1], pairs[turn][0], pairs[turn][1]]
		for who: int in winners:
			_gains[who] = _gains.get(who, 0) + worth
	for who: int in _gains:
		pass_round.score(who, _gains[who])
	_fair.turn_done(pass_round)
	for deck in _decks:
		deck.keep()
	turn += 1
	_go(Phase.POINTS)
	hud.message.text = "Points"
	hud.play("great" if not _gains.is_empty() else "tick")
	if turn == pairs.size():
		pass_round.offer("", [["See who won", pass_round.finish, Ui.Kind.ACCENT]])
	else:
		pass_round.offer("Turn %d of %d. Only full rounds count" % [turn + 1, pairs.size()],
			[["End here", stop], ["Next two", _next_turn, Ui.Kind.ACCENT]], 2)


func stop() -> void:
	_fair.stop(pass_round)


func advance(delta: float) -> void:
	if not hud.is_open():
		pass_round.advance(delta)


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))


func refresh() -> void:
	pass


func _draw() -> void:
	if pass_round.covering or pass_round.waiting:
		return
	match phase:
		Phase.READY:
			_example(Page.stage(hud, 2))
		Phase.PLAY:
			_word(Page.stage(hud, 2 if pass_round.teams else 3))
		Phase.REVIEW:
			_list(Page.stage(hud, 2))
		Phase.POINTS:
			Evening.board(self, Page.stage(hud, 1), pass_round, _gains)


## A clue grows, one word from each.
func _example(room: Rect2) -> void:
	var middle := room.get_center()
	var pair: Array = pairs[turn]
	Page.words(self, Vector2(middle.x, room.position.y + 30), "For \"Fish\" you could say", 36)
	var clue := ["It", "swims", "but", "never", "gets", "tired"]
	var tall := minf((room.size.y - 160.0) / 6.0, 84.0)
	for i in 6:
		var left := i % 2 == 0
		var y := room.position.y + 100 + i * tall
		var box := Rect2(middle.x - 230 if left else middle.x + 10, y, 220, tall - 12.0)
		Shapes.bar(self, box, 20.0, Color.WHITE)
		if not left:
			Shapes.bar(self, box.grow(-4), 17.0, Color.BLACK)
		Page.words(self, box.get_center(), clue[i], 38, Color.BLACK if left else Color.WHITE)
		if i < 2:
			Page.player(self, pair[i], Vector2(middle.x + (-285 if left else 285), box.get_center().y), 20.0)
	Page.words(self, Vector2(middle.x, room.end.y - 26), "The others listen: never two words at once!", 32)


func _word(room: Rect2) -> void:
	var middle := room.get_center()
	Evening.large(self, middle - Vector2(0, 60), word, Vector2(room.size.x, room.size.y - 240.0), Color.WHITE, 170)
	Page.player(self, starter(), Vector2(middle.x - 105, room.end.y - 60), 30.0, Ui.ACCENT)
	Page.words(self, Vector2(middle.x + 70, room.end.y - 60), "starts", 44)


## The words of this turn with what became of them.
func _list(room: Rect2) -> void:
	var rows := maxi(7, ceili(said.size() / 2.0))
	var tall := minf(room.size.y / rows, 96.0)
	for i in said.size():
		var at := room.position + Vector2((i / rows) * room.size.x / 2.0, (i % rows + 0.5) * tall)
		if said.size() <= rows:
			at.x += room.size.x / 4.0
		if said[i][1] < 0:
			Evening.skip(self, at + Vector2(24, 0), 15.0, Color.WHITE)
		elif pass_round.teams:
			Evening.tick(self, at + Vector2(24, 0), 19.0, Ui.ACCENT)
		else:
			Page.player(self, said[i][1], at + Vector2(30, 0), 16.0, Ui.ACCENT)
		var font := ThemeDB.fallback_font
		var size := 36
		while font.get_string_size(said[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > room.size.x / 2.0 - 84.0:
			size -= 1
		draw_string(font, at + Vector2(72, 13), said[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, size)
