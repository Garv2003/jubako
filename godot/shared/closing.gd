extends RefCounted
## The buttons after a round: go on, or stop the match here, which asks once
## more so that a stray tap ends nothing.

const Ui := preload("res://shared/ui.gd")
const Pass := preload("res://shared/pass.gd")


## `more` is false after the last round, when only the result is left.
static func offer(pass_round: Pass, line: String, more: bool, next_text: String, next: Callable, stop: Callable) -> void:
	if not more:
		pass_round.offer(line, [["See the result", stop, Ui.Kind.ACCENT]])
		return
	pass_round.offer(line, [
		["Stop here", _ask.bind(pass_round, line, next_text, next, stop)],
		[next_text, next, Ui.Kind.ACCENT]], 2)


static func _ask(pass_round: Pass, line: String, next_text: String, next: Callable, stop: Callable) -> void:
	pass_round.offer("End the match now?", [
		["End it", stop],
		["Play on", offer.bind(pass_round, line, true, next_text, next, stop), Ui.Kind.ACCENT]], 2)


## "Player 3 wins", or "Players 1 and 4 win".
static func winners(who: Array) -> String:
	var names := who.map(func(one: int) -> String: return str(one + 1))
	if names.size() == 1:
		return "Player %s wins" % names[0]
	return "Players %s win" % (" and " if names.size() == 2 else ", ").join(names)


## Short notes, at most `across` to a line.
static func table(notes: Array, across: int) -> String:
	var rows := PackedStringArray()
	for from in range(0, notes.size(), across):
		rows.append("     ".join(PackedStringArray(notes.slice(from, from + across))))
	return "\n".join(rows)
