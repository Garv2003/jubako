extends Node2D
## One Lies: a few animals each say something about a small trouble, and one of
## them is lying (later two). Tap the one who did it. Tapping what somebody says
## notes it as a lie or as true. A wrong guess tells why it cannot be.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Save := preload("res://shared/save.gd")
const Shapes := preload("res://shared/shapes.gd")
const Stars := preload("res://shared/star_row.gd")
const Logic := preload("res://games/one_lies/logic.gd")
const Faces := preload("res://games/one_lies/faces.gd")
const Cases := preload("res://games/one_lies/cases.gd")

enum { NONE, LIE, TRUE }
const BAR := 96.0
const FACE := 132.0
const MOST := 150.0  # height of a row
const NUMBERS := ["Nobody", "One", "Two", "Three", "Four", "Five", "Six"]

var level := 1
var size := 3
var lying := 1
var culprit := 0
var liars := 0
var says: Array = []
var hats: Array = []
var who: Array = []  # the animal in each row
var question := ""
var sorry := ""
var pick := -1
var notes: Array[int] = []
var sure: Array[bool] = []  # notes that came from a clue
var out: Array[bool] = []  # cannot have done it
var wrong := 0
var clues := 0
var won := false

var hud := Hud.new()

var _shake := 0.0
var _ending := -1.0
var _cursor := false
var _changed := true
var _seen := Rect2()
var _clue := _make_button("Extra clue", clue, Ui.Kind.OUTLINE)
var _accuse := _make_button("Who was it?", accuse, Ui.Kind.ACCENT)
var _font: Font


func _ready() -> void:
	Shapes.prepare(self)
	_font = ThemeDB.fallback_font
	Ui.style(_accuse, Ui.Kind.ACCENT)
	hud.setup(self, "one_lies", "ONE LIES", "One is lying. Tap who did it")
	hud.next.connect(func() -> void: deal(level + 1))
	deal(Save.best("one_lies") + 1)
	refresh()
	Scenes.set_up(self)


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	var made := Logic.make(level)
	size = made.size
	lying = made.lying
	culprit = made.culprit
	liars = made.liars
	says = made.says
	hats = made.hats
	var rng := RandomNumberGenerator.new()
	rng.seed = 300 + level
	who = range(Faces.NAMES.size())
	for i in range(who.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var kept: int = who[i]
		who[i] = who[j]
		who[j] = kept
	who = who.slice(0, size)
	var one: Array = Cases.LIST[(level - 1) * 5 % Cases.LIST.size() if level > Cases.LIST.size() else level - 1]
	question = one[0]
	sorry = one[1]
	pick = -1
	notes.clear()
	sure.clear()
	out.clear()
	for i in size:
		notes.append(NONE)
		sure.append(false)
		out.append(false)
	wrong = 0
	clues = 0
	won = false
	_shake = 0.0
	_ending = -1.0
	hud.title.text = "CASE %d" % level
	hud.message.text = "%s lying" % ("One is" if lying == 1 else "Two are")
	hud.show_hint({1: "One is lying. Tap who did it", 2: "Tap their words to note lie or true", 3: "The one who did it may still tell the truth"}.get(level,
		"Two of them are lying now" if lying == 2 and level < 40 else ""), 9999.0)
	_update()


func name_of(at: int) -> String:
	return Faces.NAMES[who[at]]


func words(at: int) -> String:
	var said: Array = says[at]
	match said[0]:
		Logic.NOT_ME:
			return "It was not me."
		Logic.WAS:
			return "It was the %s." % name_of(said[1])
		Logic.NOT:
			return "It was not the %s." % name_of(said[1])
		Logic.EITHER:
			if said[1] == at or said[2] == at:
				return "It was me or the %s." % name_of(said[2] if said[1] == at else said[1])
			return "It was the %s or the %s." % [name_of(said[1]), name_of(said[2])]
		Logic.HAT:
			return "Whoever did it has a hat."
		Logic.NO_HAT:
			return "Whoever did it has no hat."
		Logic.ABOVE:
			return "It was somebody above me."
		Logic.BELOW:
			return "It was somebody below me."
		Logic.HONEST:
			return "The %s tells the truth." % name_of(said[1])
	return "The %s is lying." % name_of(said[1])


func stars() -> int:
	return maxi(1, 3 - wrong - clues)


func choose(at: int) -> void:
	if won or at < 0 or at >= size:
		return
	pick = at
	hud.play("tick", 0.9 + at * 0.07)
	_update()


## No note, a lie, true, and round again. A clue's own note stays.
func note(at: int) -> void:
	if won or sure[at]:
		return
	notes[at] = (notes[at] + 1) % 3
	hud.play("tick", [0.8, 1.0, 1.2][notes[at]])
	hud.buzz()
	_update()


func accuse() -> void:
	if won:
		return
	if pick < 0:
		hud.play("tick", 0.8)
		hud.show_hint("Tap the one you think did it", 4.0)
		return
	if out[pick]:
		hud.play("tick", 0.8)
		hud.show_hint("We know it was not the %s" % name_of(pick), 4.0)
		return
	if pick == culprit:
		won = true
		_ending = 1.6
		for at in size:
			notes[at] = LIE if liars & (1 << at) else TRUE
		hud.play("great")
		hud.buzz(30)
		hud.burst(_face(pick), Ui.ACCENT, 20)
		hud.show_hint("\"%s\"" % sorry, 9999.0)
	else:
		wrong += 1
		out[pick] = true
		_shake = 0.35
		hud.play("hit", 0.9)
		hud.buzz(25)
		hud.show_hint(why_not(pick), 9999.0)
	_update()


## What would follow if this one had done it.
func why_not(at: int) -> String:
	var ways := Logic.ways(says, at, hats)
	if ways.is_empty():
		return "If the %s did it, their words cannot all fit" % name_of(at)
	var many := Logic.count(ways[0])
	return "If the %s did it, %s would be lying" % [name_of(at), NUMBERS[many].to_lower()]


## Tells one more certain thing: first who is honest, then who did not do it.
func clue() -> void:
	if won:
		return
	var told := false
	if clues % 2 == 0:
		for at in size:
			if not sure[at] and not liars & (1 << at) and says[at][0] != Logic.NOT_ME:
				sure[at] = true
				notes[at] = TRUE
				hud.show_hint("The %s tells the truth, that is certain" % name_of(at), 9999.0)
				told = true
				break
	if not told:
		for at in size:
			if at != culprit and not out[at]:
				out[at] = true
				if pick == at:
					pick = -1
				hud.show_hint("It was not the %s, that is certain" % name_of(at), 9999.0)
				told = true
				break
	if not told:
		pick = culprit
		hud.show_hint("Only the %s is left" % name_of(culprit), 9999.0)
	clues += 1
	hud.play("good", 0.9)
	_update()


func advance(delta: float) -> void:
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta)
		_changed = true
	if _ending > 0.0:
		_ending -= delta
		if _ending <= 0.0:
			hud.cleared(level, "%d star%s" % [stars(), "" if stars() == 1 else "s"], "It was the %s. %s" % [name_of(culprit), "The liar was somebody else!" if lying == 1 and not liars & (1 << culprit) else "Well worked out"])


func _update() -> void:
	_accuse.text = "Who was it?" if pick < 0 else "It was the %s" % name_of(pick)
	_changed = true


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	var room := hud.area()
	if room != _seen:
		_seen = room
		_changed = true
		var wide := minf(room.size.x, 700.0)
		var left := room.get_center().x - wide / 2.0
		_clue.size = Vector2(wide * 0.4 - 7.0, BAR)
		_clue.position = Vector2(left, room.end.y - BAR)
		_accuse.size = Vector2(wide * 0.6 - 7.0, BAR)
		_accuse.position = Vector2(left + wide * 0.4 + 7.0, room.end.y - BAR)
	if _changed:
		_changed = false
		queue_redraw()


# --- Where things are ---------------------------------------------------------

func _row(at: int) -> Rect2:
	var room := hud.area()
	var top := room.position.y + 66.0
	var space := room.end.y - BAR - 14.0 - top
	var high := minf(space / size, MOST)
	var wide := minf(room.size.x, 760.0)
	return Rect2(room.get_center().x - wide / 2.0, top + (space - high * size) / 2.0 + at * high, wide, high)


func _face(at: int) -> Vector2:
	var row := _row(at)
	return Vector2(row.position.x + FACE / 2.0, row.get_center().y)


func _bubble(at: int) -> Rect2:
	var row := _row(at)
	return Rect2(row.position.x + FACE + 22.0, row.position.y + 7.0, row.size.x - FACE - 22.0, row.size.y - 14.0)


func _unhandled_input(event: InputEvent) -> void:
	if won:
		return
	if event is InputEventScreenTouch and event.pressed:
		_cursor = false
		_changed = true
		for at in size:
			if _bubble(at).has_point(event.position):
				note(at)
				return
			if _row(at).has_point(event.position):
				choose(at)
				return
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		accuse()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_H:
		clue()
	elif event.is_action_pressed("ui_accept"):
		if pick >= 0:
			note(pick)
	elif event.is_action_pressed("ui_down", true):
		_cursor = true
		choose((pick + 1) % size)
	elif event.is_action_pressed("ui_up", true):
		_cursor = true
		choose(posmod(maxi(pick, 0) - 1, size))


# --- Drawing --------------------------------------------------------------------

func _draw() -> void:
	Stars.row(self, Stars.corner(self, hud), stars())
	var room := hud.area()
	draw_string(_font, Vector2(room.position.x, room.position.y + 44.0), question, HORIZONTAL_ALIGNMENT_CENTER, room.size.x, 42, Color.WHITE)
	for at in size:
		_draw_row(at)


func _draw_row(at: int) -> void:
	var middle := _face(at)
	var reach := minf(_row(at).size.y, FACE) / 2.0
	if at == pick:
		if _shake > 0.0:
			middle.x += sin(_shake * 55.0) * 7.0
		Shapes.ring(self, middle, reach, 0.1, Ui.ACCENT)
	var quiet := out[at] and not (won and at == culprit)
	Faces.draw(self, who[at], middle + Vector2(0, reach * 0.12), reach * 0.8, hats[at], int(won and at == culprit), Color(0.45, 0.45, 0.45) if quiet else Color.WHITE)
	if quiet:
		draw_line(middle + Vector2(-0.6, -0.6) * reach, middle + Vector2(0.6, 0.6) * reach, Color.BLACK, 16.0)
		draw_line(middle + Vector2(-0.6, -0.6) * reach, middle + Vector2(0.6, 0.6) * reach, Color.WHITE, 7.0)
	var box := _bubble(at)
	var lie := notes[at] == LIE
	# A lie is an empty bubble, so it differs without colour.
	var tail := PackedVector2Array([Vector2(box.position.x + 6.0, box.get_center().y - 15.0), Vector2(box.position.x - 20.0, box.get_center().y + 4.0), Vector2(box.position.x + 6.0, box.get_center().y + 15.0)])
	draw_colored_polygon(tail, Color.WHITE)
	Shapes.bar(self, box, 24.0, Color.WHITE)
	if lie:
		Shapes.bar(self, box.grow(-5.0), 20.0, Color.BLACK)
	var ink := Color.WHITE if lie else Color.BLACK
	var space := box.size.x - 114.0
	draw_string(_font, Vector2(box.position.x + 24.0, box.position.y + 36.0), name_of(at).capitalize(), HORIZONTAL_ALIGNMENT_LEFT, space, 28, Color(0.72, 0.72, 0.72) if lie else Color(0.35, 0.35, 0.35))
	var text := words(at)
	if _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x <= space:
		draw_string(_font, Vector2(box.position.x + 24.0, box.position.y + 82.0), text, HORIZONTAL_ALIGNMENT_LEFT, space, 34, ink)
	elif _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x <= space:
		draw_string(_font, Vector2(box.position.x + 24.0, box.position.y + 80.0), text, HORIZONTAL_ALIGNMENT_LEFT, space, 30, ink)
	else:
		draw_multiline_string(_font, Vector2(box.position.x + 24.0, box.position.y + 68.0), text, HORIZONTAL_ALIGNMENT_LEFT, space, 30, 2, ink)
	var spot := Vector2(box.end.x - 50.0, box.get_center().y)
	if notes[at] == NONE:
		Shapes.ring(self, spot, 25.0, 0.1, Color(0.6, 0.6, 0.6))
	elif lie:
		draw_line(spot - Vector2(17, 17), spot + Vector2(17, 17), Color.WHITE, 9.0, true)
		draw_line(spot - Vector2(17, -17), spot + Vector2(17, -17), Color.WHITE, 9.0, true)
	else:
		if sure[at]:
			Shapes.disc(self, spot, 32.0, Color(0.8, 0.8, 0.8))
		draw_polyline(PackedVector2Array([spot + Vector2(-19, 1), spot + Vector2(-6, 15), spot + Vector2(20, -15)]), Color.BLACK, 9.0, true)


func _make_button(caption: String, action: Callable, kind: Ui.Kind) -> Button:
	var node := Ui.button(caption, kind)
	node.focus_mode = Control.FOCUS_NONE
	node.custom_minimum_size = Vector2.ZERO
	node.pressed.connect(action)
	add_child(node)
	return node
