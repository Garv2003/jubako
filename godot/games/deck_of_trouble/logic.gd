extends RefCounted
## The rules of Deck of Trouble, and a player that thinks one room ahead.
##
## Spades and clubs are monsters, diamonds are swords, hearts are potions; the
## ace is 1, jack, queen and king are 11, 12 and 13. Four cards make a room.
## Three are dealt with, and the fourth waits in the next room.
##   A sword takes its number off a monster; the rest is lost health. Every
##   fight, great or small, then blunts it by 2. A new sword replaces the old.
##   Bare hands take the whole number and leave the sword alone.
##   A potion goes into the flask and can be drunk at any time, never above 20.
##   The flask holds one: a second potion pushes out the first, which is drunk.
##   A candle lets you sneak past an untouched room; it goes under the deck.
##
## A state is [health, sword, flask].

enum { MONSTER, SWORD, POTION }

const FULL := 20
const WEAR := 2
const CANDLES := 2
const LOST := -1.0e9


static func kind(card: int) -> int:
	return [MONSTER, POTION, MONSTER, SWORD][card / 13]


static func value(card: int) -> int:
	return card % 13 + 1


## The state after dealing with a card, or an empty list if it cannot be
## survived. `hands` is for monsters: leave the sword in its sheath.
static func deal_with(state: PackedInt32Array, card: int, hands := false) -> PackedInt32Array:
	var worth := value(card)
	match kind(card):
		SWORD:
			return PackedInt32Array([state[0], worth, state[2]])
		POTION:
			return PackedInt32Array([mini(FULL, state[0] + state[2]), state[1], worth])
	var hurt := loss(state, card, hands)
	if hurt >= state[0]:
		return PackedInt32Array()
	return PackedInt32Array([state[0] - hurt, state[1] if hands or state[1] == 0 else maxi(0, state[1] - WEAR), state[2]])


static func loss(state: PackedInt32Array, card: int, hands: bool) -> int:
	return value(card) if hands else maxi(0, value(card) - state[1])


static func drink(state: PackedInt32Array) -> PackedInt32Array:
	return PackedInt32Array([mini(FULL, state[0] + state[2]), state[1], 0])


## How many cards of a room have to go before the next is dealt.
static func to_take(room: int, deck: int) -> int:
	return 3 if room == 4 and deck > 0 else room


## What a state is worth with one card left over, -1 for none.
static func worth(health: int, sword: int, flask: int, rest: int) -> float:
	var sum := health + sword * 0.9 + sword * sword * 0.045 + flask * 0.75
	if health < 9:
		sum -= (9 - health) * 1.2
	if rest >= 0:
		var number := value(rest)
		match kind(rest):
			MONSTER:
				sum -= number * 0.42 + number * number * 0.02
			SWORD:
				sum += number * 0.35
			POTION:
				sum += number * 0.45
	return sum


## The best way through a room: [worth, steps]. Steps are [card] for swords and
## potions, [card, hands] for monsters and [] for a drink. No steps: no way.
## With `any` the first way that can be survived will do, which is quicker.
##
## Positions are packed into one number: health, sword, flask, and a bit for
## each card still there. `from` keeps the position before and the step.
static func plan(state: PackedInt32Array, room: Array, take: int, any := false) -> Array:
	var count := room.size()
	var kinds := PackedInt32Array()
	var numbers := PackedInt32Array()
	for card: int in room:
		kinds.append(kind(card))
		numbers.append(value(card))
	var goal := count - take
	var start := state[0] | state[1] << 5 | state[2] << 9 | ((1 << count) - 1) << 13
	var from := {start: -1}
	var line := PackedInt64Array([start])
	var best := LOST
	var end := -1
	while not line.is_empty():
		var here := line[-1]
		line.remove_at(line.size() - 1)
		var health := here & 31
		var sword := here >> 5 & 15
		var flask := here >> 9 & 15
		var left := here >> 13
		var bits := (left & 1) + (left >> 1 & 1) + (left >> 2 & 1) + (left >> 3)
		if bits == goal:
			var rest := -1
			for i in count:
				if left >> i & 1:
					rest = room[i]
			var sum := worth(health, sword, flask, rest)
			if sum > best:
				best = sum
				end = here
				if any:
					break
		if flask > 0 and health < FULL:
			var next := mini(FULL, health + flask) | sword << 5 | left << 13
			if not from.has(next):
				from[next] = here << 4 | 15
				line.append(next)
		if bits == goal:
			continue
		for i in count:
			if not left >> i & 1:
				continue
			var after := left & ~(1 << i)
			var number := numbers[i]
			var next := -1
			match kinds[i]:
				SWORD:
					next = health | number << 5 | flask << 9 | after << 13
				POTION:
					next = mini(FULL, health + flask) | sword << 5 | number << 9 | after << 13
				MONSTER:
					if number < health:
						next = health - number | sword << 5 | flask << 9 | after << 13
						if not from.has(next):
							from[next] = here << 4 | i << 1 | 1
							line.append(next)
					next = -1
					if sword > 0 and number - sword < health:
						next = health - maxi(0, number - sword) | maxi(0, sword - WEAR) << 5 | flask << 9 | after << 13
			if next >= 0 and not from.has(next):
				from[next] = here << 4 | i << 1
				line.append(next)
	var steps := []
	while end >= 0 and from[end] >= 0:
		var move: int = from[end] & 15
		if move == 15:
			steps.push_front([])
		elif kinds[move >> 1] == MONSTER:
			steps.push_front([room[move >> 1], move & 1 == 1])
		else:
			steps.push_front([room[move >> 1]])
		end = from[end] >> 4
	return [best, steps]


## Whether it is wiser to sneak past: the room costs far more than it brings.
static func should_sneak(state: PackedInt32Array, room: Array, deck: int, found: Array) -> bool:
	return room.size() == 4 and deck >= 4 and (found[0] <= LOST or found[0] < 0.0 or found[0] < worth(state[0], state[1], state[2], -1) - 9.0)


## Plays a whole deck as the hints would. Returns the health left, 0 for a loss.
static func play(cards: Array) -> int:
	var deck := cards.duplicate()
	var state := PackedInt32Array([FULL, 0, 0])
	var room := []
	var candles := CANDLES
	while true:
		while room.size() < 4 and not deck.is_empty():
			room.append(deck.pop_front())
		if room.is_empty():
			return state[0]
		var found := plan(state, room, to_take(room.size(), deck.size()))
		if candles > 0 and should_sneak(state, room, deck.size(), found):
			candles -= 1
			deck.append_array(room)
			room = []
			continue
		if found[0] <= LOST:
			return 0
		for step: Array in found[1]:
			if step.is_empty():
				state = drink(state)
			else:
				state = deal_with(state, step[0], step.size() > 1 and step[1])
				room.erase(step[0])
	return 0


## A hasty player: the sword on everything, potions as they come, a third of
## the time any card at all. Returns true for a win.
static func hasty(cards: Array, rng: RandomNumberGenerator, careless := 0.35) -> bool:
	var deck := cards.duplicate()
	var state := PackedInt32Array([FULL, 0, 0])
	var room := []
	while true:
		while room.size() < 4 and not deck.is_empty():
			room.append(deck.pop_front())
		if room.is_empty():
			return true
		for i in to_take(room.size(), deck.size()):
			if state[2] > 0 and (state[0] + state[2] <= FULL + 1 or state[0] < 7):
				state = drink(state)
			var pick: int = room[0]
			if rng.randf() < careless:
				pick = room[rng.randi_range(0, room.size() - 1)]
			else:
				var top := -INF
				for card: int in room:
					var number := value(card)
					var wish := float([20 - number, 50 + number if number > state[1] else -20, 10 if state[2] else 40][kind(card)])
					if wish > top:
						top = wish
						pick = card
			state = deal_with(state, pick, state[1] == 0)
			if state.is_empty():
				return false
			room.erase(pick)
	return false
