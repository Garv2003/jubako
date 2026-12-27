extends RefCounted
## Shared by the six "Talk, act, shout" party games: decks that do not repeat for
## many evenings, turns that are fair to uneven teams, stopping early with a fair
## result, a list to tick, a table of points and a few signs.

const Ui := preload("res://shared/ui.gd")
const Pass := preload("res://shared/pass.gd")
const Page := preload("res://shared/page.gd")
const Save := preload("res://shared/save.gd")
const Shapes := preload("res://shared/shapes.gd")
const Shuffle := preload("res://shared/words.gd")
const Marks := preload("res://shared/marks.gd")

const SECTION := "decks"


## A shuffled list that goes on where the last evening stopped. Only a number
## for the order and a place in it are kept, beside the best scores.
class Deck:
	var id := ""
	var left := 0  # cards before the list starts again
	var _list: Array
	var _order: Array = []
	var _rng: RandomNumberGenerator
	var _seed := 0

	func _init(deck_id: String, list: Array, rng: RandomNumberGenerator) -> void:
		id = deck_id
		_list = list
		_rng = rng

	func next() -> Variant:
		if _order.is_empty():
			var file := ConfigFile.new()
			file.load(Save.path)
			var kept: Variant = file.get_value(SECTION, id, [])
			if kept is Array and kept.size() == 2 and kept[0] is int and kept[1] is int:
				_deal(kept[0], clampi(kept[1], 0, _list.size()))
			else:
				_deal(_rng.randi(), 0)
		if left == 0:
			var last: Variant = _order[-1]
			_deal(_rng.randi(), 0)
			if _order[0] == last:
				_order.push_back(_order.pop_front())
		left -= 1
		return _order[_order.size() - left - 1]

	func _deal(number: int, used: int) -> void:
		_seed = number
		var own := RandomNumberGenerator.new()
		own.seed = number
		_order = _list.duplicate()
		Shuffle.shuffle(_order, own)
		left = _order.size() - used

	## Writes down how far it got. Call between turns, never while a clock runs.
	func keep() -> void:
		if _order.is_empty():
			return
		var file := ConfigFile.new()
		file.load(Save.path)
		file.set_value(SECTION, id, [_seed, _order.size() - left])
		file.save(Save.path)


## Whose turn it is, turn after turn. In teams the sides alternate and get the
## same number of turns: in the smaller one somebody goes twice.
static func turns(people: int, teams: bool, rounds: int) -> Array[int]:
	var list: Array[int] = []
	if not teams:
		for lap in rounds:
			list.append_array(range(people))
		return list
	var odd := range(0, people, 2)
	var even := range(1, people, 2)
	for i in rounds * odd.size():
		list.append(odd[i % odd.size()])
		list.append(even[i % even.size()])
	return list


## Lets a match stop early. Only full laps count, in which everybody, or both
## teams, had the same number of turns.
class Fair:
	var points: Array[int] = []  # at the end of the last full lap
	var laps := 0
	var _lap := 1
	var _turns := 0

	func begin(pass_round: Pass, turns_in_a_lap: int) -> void:
		points = pass_round.points.duplicate()
		_lap = turns_in_a_lap
		_turns = 0
		laps = 0

	func turn_done(pass_round: Pass) -> void:
		_turns += 1
		if _turns % _lap == 0:
			laps += 1
			points = pass_round.points.duplicate()

	func stop(pass_round: Pass) -> void:
		pass_round.points = points.duplicate()
		pass_round.finish("" if laps > 0 else "No full round yet")


## Buttons to tick, for the one who judges: each [text or player, ticked].
class Ticks extends GridContainer:
	signal changed

	const TALL := 92.0
	const SPACE := 10.0

	var on: Array[bool] = []
	var _age := 0.0

	class Box extends Control:
		var ticked := false
		var who := -1

		func _draw() -> void:
			var ink := Color.BLACK if ticked else Color.WHITE
			var at := Vector2(34, size.y / 2.0)
			draw_rect(Rect2(at - Vector2(15, 15), Vector2(30, 30)), ink, false, 4.0)
			if ticked:
				draw_polyline(PackedVector2Array([at + Vector2(-10, -2), at + Vector2(-2, 8), at + Vector2(16, -18)]), ink, 7.0)
			if who >= 0:
				var middle := Vector2((size.x + 50.0) / 2.0, size.y / 2.0)
				Marks.draw(self, who, middle - Vector2(18, 0), 20.0, ink, Color.WHITE if ticked else Color.BLACK)
				Page.words(self, middle + Vector2(30, 0), str(who + 1), 34, ink)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_constant_override("h_separation", int(SPACE))
		add_theme_constant_override("v_separation", int(SPACE))
		hide()

	func fill(items: Array, across: int, room: Rect2) -> void:
		clear()
		_age = 0.0
		columns = across
		var wide := (room.size.x - SPACE * (across - 1)) / across
		for i in items.size():
			var what: Variant = items[i][0]
			on.append(items[i][1])
			var button := Ui.button("" if what is int else what)
			button.custom_minimum_size = Vector2(wide, TALL)
			button.clip_text = true
			button.accessibility_name = "Player %d" % (what + 1) if what is int else what
			var box := Box.new()
			box.who = what if what is int else -1
			box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			Shapes.prepare(box)
			button.add_child(box)
			button.pressed.connect(press.bind(i))
			add_child(button)
			var size_of := 36
			var font := button.get_theme_font("font")
			while size_of > 24 and font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_of).x > wide - 76.0:
				size_of -= 1
			button.add_theme_font_size_override("font_size", size_of)
			_paint(i)
		var rows := ceili(float(items.size()) / across)
		position = room.position + Vector2(0, maxf(0.0, (room.size.y - rows * (TALL + SPACE)) / 2.0))
		size = Vector2(room.size.x, 0)
		show()

	func clear() -> void:
		on.clear()
		for old in get_children():
			remove_child(old)
			old.queue_free()
		hide()

	func advance(delta: float) -> void:
		_age += delta

	func press(i: int) -> void:
		if _age < Pass.GUARD or i >= on.size():
			return
		on[i] = not on[i]
		_paint(i)
		changed.emit()

	func _paint(i: int) -> void:
		var button: Button = get_child(i)
		Ui.style(button, Ui.Kind.PLAIN if on[i] else Ui.Kind.OUTLINE)
		# The text keeps clear of the box on its left.
		for state in ["normal", "hover", "pressed"]:
			button.get_theme_stylebox(state).content_margin_left = 62.0
		var box: Box = button.get_child(0)
		box.ticked = on[i]
		box.queue_redraw()


## Everybody's points, or those of the two teams with their members below.
static func board(canvas: CanvasItem, room: Rect2, pass_round: Pass, gains := {}, title := "Points") -> void:
	if not pass_round.teams:
		_everybody(canvas, room, pass_round, gains, title)
		return
	var wide := (room.size.x - 20.0) / 2.0
	var small := room.size.y < 400.0
	var tall := minf(room.size.y, 420.0)
	for team in 2:
		var box := Rect2(room.position + Vector2(team * (wide + 20.0), (room.size.y - tall) / 2.0), Vector2(wide, tall))
		var gain: int = gains.get(team, 0)
		Shapes.bar(canvas, box, 26.0, Ui.ACCENT if gain > 0 else Color.WHITE)
		Shapes.bar(canvas, box.grow(-5.0), 22.0, Color.BLACK)
		var middle := box.get_center().x
		Page.words(canvas, Vector2(middle, box.position.y + 46), Pass.TEAMS[team], 34, Color.WHITE, wide - 30.0)
		if small:
			var at := Vector2(middle, box.position.y + 62.0 + (tall - 62.0) / 2.0)
			Page.words(canvas, at - Vector2(55.0 if gain > 0 else 0.0, 0), str(pass_round.points[team]), int(minf(tall - 90.0, 130.0)))
			if gain > 0:
				Page.words(canvas, at + Vector2(70, 0), "+%d" % gain, 44, Ui.ACCENT)
			continue
		Page.words(canvas, Vector2(middle, box.position.y + 168), str(pass_round.points[team]), 150)
		if gain > 0:
			Page.words(canvas, Vector2(middle, box.position.y + 270), "+%d" % gain, 44, Ui.ACCENT)
		var members := range(team, pass_round.people, 2)
		var step := minf(62.0, (wide - 20.0) / members.size())
		for i in members.size():
			var at := Vector2(middle + (i - (members.size() - 1) / 2.0) * step, box.end.y - 84)
			Marks.draw(canvas, members[i], at, 19.0)
			Page.words(canvas, at + Vector2(0, 44), str(members[i] + 1), 28)


## Two columns, so that signs and points can be large even for ten.
static func _everybody(canvas: CanvasItem, room: Rect2, pass_round: Pass, gains: Dictionary, title: String) -> void:
	var people := pass_round.people
	var across := 1 if people <= 4 and room.size.y > people * 80.0 + 60.0 else 2
	if room.size.y < 60.0 + 64.0 * ceili(float(people) / across):
		across = 3
	var rows := ceili(float(people) / across)
	var cell := Vector2(room.size.x / across, minf((room.size.y - 60.0) / rows, 130.0))
	if across == 1:
		cell.x = minf(cell.x, 440.0)
	var left := room.get_center().x - cell.x * across / 2.0
	var top := room.position.y + (room.size.y - 60.0 - cell.y * rows) / 2.0
	var middle := room.get_center().x
	Page.words(canvas, Vector2(middle, top + 24), title, 36, Color(1, 1, 1, 0.85))
	var size := int(clampf(cell.y * 0.55, 30.0, 60.0)) if across < 3 else 34
	for who in people:
		var box := Rect2(left + who / rows * cell.x, top + 60.0 + who % rows * cell.y, cell.x, cell.y).grow(-5.0)
		var gain: int = gains.get(who, 0)
		Shapes.bar(canvas, box, 20.0, Ui.ACCENT if gain > 0 else Ui.DIM)
		Shapes.bar(canvas, box.grow(-3.0), 17.0, Color.BLACK)
		var y := box.get_center().y
		Page.player(canvas, who, Vector2(box.position.x + size * 1.35, y), size * 0.45)
		Page.words(canvas, Vector2(box.end.x - size * 0.95, y), str(pass_round.points[who]), size)
		if gain > 0:
			Page.words(canvas, Vector2(box.end.x - size * (2.3 if across < 3 else 2.0), y), "+%d" % gain, int(size * 0.65), Ui.ACCENT)


## The largest size at which the text fits the box, and its lines: words are
## never cut, but may go below each other.
static func fitted(text: String, box: Vector2, most := 400) -> Array:
	var font := ThemeDB.fallback_font
	var parts := text.replace("-", "- ").split(" ")
	var widths: Array[float] = []
	for part in parts:
		widths.append(font.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x)
	var gap := font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x
	# Every run of words is one possible width of the longest line.
	var tried := {}
	var best := 0.0
	var lines := PackedStringArray()
	for from in parts.size():
		var wide := -gap
		for to in range(from, parts.size()):
			wide += widths[to] + gap
			if tried.has(snappedf(wide, 0.1)):
				continue
			tried[snappedf(wide, 0.1)] = true
			var now := PackedStringArray([""])
			var used := 0.0
			var widest := 0.0
			for i in parts.size():
				var joint := 0.0 if now[-1] == "" or now[-1].ends_with("-") else gap
				if now[-1] != "" and used + joint + widths[i] > wide + 0.5:
					now.append("")
					used = 0.0
					joint = 0.0
				now[-1] += (" " if joint > 0.0 else "") + parts[i]
				used += joint + widths[i]
				widest = maxf(widest, used)
			var size := minf(box.x / widest * 100.0, box.y / (now.size() * 1.12))
			if size > best + 1.0:
				best = size
				lines = now
	# Steps of eight, so that the font does not draw its letters anew each time.
	return [lines, clampi(int(best) / 8 * 8, 8, most)]


## Text as large as the box allows, in the canvas transform of the moment.
static func large(canvas: CanvasItem, at: Vector2, text: String, box: Vector2, color := Color.WHITE, most := 400) -> void:
	var made := fitted(text, box, most)
	var lines: PackedStringArray = made[0]
	for i in lines.size():
		Page.words(canvas, at + Vector2(0, (i - (lines.size() - 1) / 2.0) * made[1] * 1.12), lines[i], made[1], color, box.x + 4.0)


static func tick(canvas: CanvasItem, at: Vector2, r: float, ink: Color) -> void:
	canvas.draw_polyline(PackedVector2Array([at + Vector2(-0.8, 0.05) * r, at + Vector2(-0.2, 0.65) * r, at + Vector2(0.85, -0.65) * r]), ink, r * 0.34, true)


## Two arrow heads: on to the next.
static func skip(canvas: CanvasItem, at: Vector2, r: float, ink: Color) -> void:
	for x in [-0.55, 0.25]:
		canvas.draw_polyline(PackedVector2Array([at + Vector2(x - 0.15, -0.65) * r, at + Vector2(x + 0.45, 0) * r, at + Vector2(x - 0.15, 0.65) * r]), ink, r * 0.28, true)
