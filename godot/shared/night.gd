extends RefCounted
## What a party night knows: who plays, how many games, who won what. The screen
## is party_night.gd. Games ask `on` to start with the right people, and tell who
## won through hud.won() or hud.rank().

const Save := preload("res://shared/save.gd")

const FEWEST := 2
const MOST := 10
const LENGTHS := [3, 5, 7]
const NAMES := ["Disc", "Square", "Triangle", "Diamond", "Cross", "Ring", "Star", "Heart", "Moon", "Hourglass"]
const SECTION := "night"

static var on := false  # the game that is open belongs to the night
static var going := false  # a night has begun and is not over
static var people := 4
static var rounds := 5
static var wins: Array[int] = []
static var played: Array[String] = []  # games that were counted
static var game := ""  # the next one, or the one being played
static var winners: Array[int] = []  # of the last game, as far as it can tell
static var ended := false  # it came to its end, nobody left it before


static func begin(count: int, games: int) -> void:
	people = clampi(count, FEWEST, MOST)
	rounds = games
	wins.resize(people)
	wins.fill(0)
	played.clear()
	game = ""
	going = true


## Before a game opens.
static func enter() -> void:
	on = true
	winners.clear()
	ended = false


## Only people of the night can win, no computer in an empty seat.
static func won(who: Array) -> void:
	winners.assign(who.filter(func(one: int) -> bool: return one >= 0 and one < people))


## The best of the people here, by points for each seat.
static func rank(points: Array, fewest := false) -> void:
	var here := points.slice(0, people)
	var best: Variant = here.min() if fewest else here.max()
	won(range(here.size()).filter(func(who: int) -> bool: return here[who] == best))


static func count(who: Array[int]) -> void:
	for one in who:
		wins[one] += 1
	played.append(game)
	game = ""


static func leaders() -> Array[int]:
	var found: Array[int] = []
	for who in wins.size():
		if wins[who] == wins.max() and wins[who] > 0:
			found.append(who)
	return found


static func over() -> bool:
	return played.size() >= rounds


## "Star wins the night", or who shares it.
static func headline() -> String:
	var best := leaders()
	if best.is_empty():
		return "Nobody won yet"
	if best.size() == people:
		return "You are all equal"
	var names := best.map(func(who: int) -> String: return NAMES[who])
	if names.size() == 1:
		return "%s wins the night" % names[0]
	return "%s and %s share the night" % [", ".join(names.slice(0, -1)), names[-1]]


## A phone may close the app during a call, so the night is kept.
static func store() -> void:
	var file := ConfigFile.new()
	file.load(Save.path)
	if file.has_section(SECTION):
		file.erase_section(SECTION)
	if going:
		file.set_value(SECTION, "rounds", rounds)
		file.set_value(SECTION, "wins", wins)
		file.set_value(SECTION, "played", played)
		file.set_value(SECTION, "game", game)
	file.save(Save.path)


static func restore() -> void:
	var file := ConfigFile.new()
	file.load(Save.path)
	var kept: Variant = file.get_value(SECTION, "wins", [])
	going = kept is Array and kept.size() >= FEWEST and kept.size() <= MOST
	if not going:
		return
	wins.assign(kept)
	people = wins.size()
	rounds = file.get_value(SECTION, "rounds", 5)
	played.assign(file.get_value(SECTION, "played", []))
	game = file.get_value(SECTION, "game", "")
