extends Node2D
## Weigh Up: every scale stands level, so what does each shape weigh? Choose a
## shape, press its number, then try: the scales show what your numbers do.
## Every fifth level hides one false coin among good ones instead.

signal exit_requested

const Scenes := preload("res://shared/stage/scenes.gd")
const Ui := preload("res://shared/ui.gd")
const Hud := preload("res://shared/hud.gd")
const Save := preload("res://shared/save.gd")
const Shapes := preload("res://shared/shapes.gd")
const Signs := preload("res://shared/signs.gd")
const Stars := preload("res://shared/star_row.gd")
const Logic := preload("res://games/weigh_up/logic.gd")

const BAR := 96.0
const KEY := 100.0
const BOX := 104.0
const WEIGHINGS := 2  # spare ones, to check a single number
const GREY := Color(0.55, 0.55, 0.55)

var level := 1
var coins := false
var won := false
var wrong := 0
var hints := 0
# Shapes
var weights: Array[int] = []
var scales: Array = []
var signs: Array = []
var guess: Array[int] = []  # 0 for none yet
var sure: Array[bool] = []  # weights a hint or a weighing made certain
var told: Array[String] = []  # what a weighing said about a shape
var pick := 0
var spare := WEIGHINGS
# The false coin
var count := 0
var par := 0
var way := 0
var left: Array[int] = []
var right: Array[int] = []
var doubts: Array = []
var used := 0  # weighings
var naming := false
var good: Array[int] = []  # coins a hint has marked as good
var past: Array = []  # [left, right, result] of each weighing

var hud := Hud.new()

var _tilts: Array[float] = []  # of each scale as drawn, -1 to 1
var _aims: Array[float] = []
var _glow := -1  # the scale a hint talks about
var _shake := 0.0
var _ending := -1.0
var _show_cursor := false
var _coin := 0  # under the key cursor
var _one_at := -1  # the shape that was just given a typed 1
var _changed := true
var _seen := Rect2()
var _hint := _make_button("Hint", hint, Ui.Kind.OUTLINE)
var _weigh := _make_button("Weigh", weigh, Ui.Kind.OUTLINE)
var _done := _make_button("Try", done, Ui.Kind.ACCENT)
var _font: Font


func _ready() -> void:
	Shapes.prepare(self)
	_font = ThemeDB.fallback_font
	Ui.style(_done, Ui.Kind.ACCENT)
	hud.setup(self, "weigh_up", "WEIGH IT UP", "What does each shape weigh?")
	hud.next.connect(func() -> void: deal(level + 1))
	deal(Save.best("weigh_up") + 1)
	refresh()
	Scenes.set_up(self)


func restart() -> void:
	deal(level)


func deal(number: int) -> void:
	level = number
	coins = Logic.is_coins(level)
	won = false
	wrong = 0
	hints = 0
	_glow = -1
	_shake = 0.0
	_ending = -1.0
	_tilts.clear()
	_aims.clear()
	hud.title.text = "LEVEL %d" % level
	if coins:
		_deal_coins()
	else:
		_deal_shapes()
	for i in (1 if coins else scales.size()):
		_tilts.append(0.0)
		_aims.append(0.0)
	_update()


func _deal_shapes() -> void:
	var made := Logic.make(level)
	weights = made.weights
	scales = made.scales
	signs = made.signs
	guess.clear()
	sure.clear()
	told.clear()
	for i in weights.size():
		guess.append(0)
		sure.append(false)
		told.append("")
	pick = 0
	spare = WEIGHINGS
	hud.show_hint({1: "Both sides weigh the same", 2: "Press a number, then Try", 3: "Weigh checks one number for you", 4: "Unused weighings earn a bonus star"}.get(level, ""), 9999.0)


func _deal_coins() -> void:
	var rule := Logic.coins(level)
	count = rule[0]
	par = rule[1]
	way = rule[2]
	left.clear()
	right.clear()
	good.clear()
	past.clear()
	doubts = Logic.doubts(count, way)
	used = 0
	naming = false
	_coin = 0
	hud.show_hint(_about(), 9999.0)


func _about() -> String:
	return "One coin is %s. Which one?" % ["lighter", "too light or too heavy", "heavier"][way + 1]


func stars() -> int:
	return maxi(1, 3 - wrong - hints - (maxi(0, used - par) if coins else 0))


func bonus() -> bool:
	return won and not coins and spare == WEIGHINGS and hints == 0 and wrong == 0


# --- Shapes -------------------------------------------------------------------

func choose(at: int) -> void:
	if won or coins or at < 0 or at >= weights.size():
		return
	pick = at
	hud.play("tick", 1.0 + at * 0.08)
	_update()


func put(number: int) -> void:
	if won or coins or number < 1 or number > Logic.MOST:
		return
	if sure[pick]:
		hud.show_hint("This one is certain already", 3.0)
		return
	guess[pick] = number
	_glow = -1
	for i in _aims.size():
		_aims[i] = 0.0
	hud.play("tap", 0.8 + number * 0.04)
	hud.buzz()
	for step in range(1, weights.size()):
		var next := (pick + step) % weights.size()
		if guess[next] == 0:
			pick = next
			break
	_update()


## Tries the numbers on all scales.
func _try() -> void:
	if 0 in guess:
		hud.play("tick", 0.8)
		hud.show_hint("Give every shape a number first", 4.0)
		pick = guess.find(0)
		_update()
		return
	var tipped := 0
	for i in scales.size():
		var off := Logic.tilt(scales[i], guess)
		_aims[i] = signf(off)
		tipped += int(off != 0)
	if tipped == 0:
		_win()
		return
	wrong += 1
	hud.play("hit", 0.8)
	hud.buzz(25)
	hud.show_hint("%s. Look again" % ("One scale tips" if tipped == 1 else "%d scales tip" % tipped), 9999.0)
	_update()


func _win() -> void:
	won = true
	_ending = 1.0
	hud.play("great")
	hud.buzz(30)
	hud.burst(hud.area().get_center(), Ui.ACCENT, 24)
	hud.show_hint("", 0.0)
	_update()


## Checks one number: the chosen shape against its guess.
func _weigh_one() -> void:
	if spare == 0:
		hud.play("tick", 0.8)
		hud.show_hint("No weighings are left", 3.0)
		return
	if guess[pick] == 0:
		hud.play("tick", 0.8)
		hud.show_hint("Guess its number first, then weigh", 4.0)
		return
	if sure[pick]:
		hud.show_hint("This one is certain already", 3.0)
		return
	spare -= 1
	var off := weights[pick] - guess[pick]
	told[pick] = "exactly" if off == 0 else "over %d" % guess[pick] if off > 0 else "under %d" % guess[pick]
	sure[pick] = off == 0
	hud.play("good" if off == 0 else "tap")
	hud.show_hint("It weighs exactly that" if off == 0 else "It is heavier than %d" % guess[pick] if off > 0 else "It is lighter than %d" % guess[pick], 9999.0)
	_update()


## Works out the next shape from a scale on which all others are certain.
func _hint_shape() -> void:
	hints += 1
	var shape := -1
	_glow = -1
	for i in scales.size():
		var open := range(weights.size()).filter(func(one: int) -> bool: return scales[i][0][one] + scales[i][1][one] > 0 and not sure[one])
		if open.size() == 1:
			shape = open[0]
			_glow = i
			break
	if shape < 0:
		shape = sure.find(false)
	if shape < 0:
		_try()
		return
	guess[shape] = weights[shape]
	sure[shape] = true
	told[shape] = "exactly"
	pick = shape
	for i in _aims.size():
		_aims[i] = 0.0
	hud.play("good")
	hud.show_hint("This scale tells its weight: %d" % weights[shape] if _glow >= 0 else "This shape weighs %d" % weights[shape], 9999.0)
	_update()


# --- The false coin -----------------------------------------------------------

## From the table to the left pan, to the right pan and back. While naming, this
## is the coin that is meant.
func tap_coin(coin: int) -> void:
	if won or not coins or coin < 0 or coin >= count:
		return
	_coin = coin
	if naming:
		_name(coin)
		return
	_aims[0] = 0.0
	if coin in left:
		left.erase(coin)
		if right.size() < 6:
			right.append(coin)
	elif coin in right:
		right.erase(coin)
	elif left.size() < 6:
		left.append(coin)
	elif right.size() < 6:
		right.append(coin)
	hud.play("tick", 1.2 if coin in left else 1.0 if coin in right else 0.8)
	hud.buzz()
	_update()


## The scales always do what helps least, so luck never finds the coin.
func _weigh_coins() -> void:
	if left.is_empty() or left.size() != right.size():
		hud.play("tick", 0.8)
		hud.show_hint("Put as many coins left as right", 4.0)
		return
	var parts := Logic.split(doubts, left, right)
	var worst := 2
	for i in 2:
		if parts[i].size() > parts[worst].size():
			worst = i
	doubts = parts[worst]
	used += 1
	naming = false
	past.append([left.duplicate(), right.duplicate(), worst])
	_aims[0] = [1.0, -1.0, 0.0][worst]
	hud.play("whoosh", 0.9)
	hud.show_hint(["The left side is heavier", "The right side is heavier", "Both sides weigh the same"][worst], 9999.0)
	_update()


func _name(coin: int) -> void:
	naming = false
	var left_over := Logic.suspects(doubts)
	if not coin in left_over:
		wrong += 1
		_shake = 0.35
		hud.play("hit", 0.9)
		hud.show_hint("That coin is good: a weighing showed it", 5.0)
	elif left_over.size() > 1:
		_shake = 0.35
		hud.play("tick", 0.7)
		hud.show_hint("Not certain yet: it could be %d coins" % left_over.size(), 5.0)
	else:
		_win()
		return
	_update()


## First marks the coins that must be good, then loads a clever weighing.
func _hint_coins() -> void:
	hints += 1
	naming = false
	var open := Logic.suspects(doubts)
	var fine := range(count).filter(func(coin: int) -> bool: return not coin in open)
	hud.play("good")
	if fine.size() > good.size():
		good.assign(fine)
		left.clear()  # so that the ticks show
		right.clear()
		_aims[0] = 0.0
		hud.show_hint("The ticked coins must be good", 9999.0)
	elif open.size() == 1:
		_coin = open[0]
		_show_cursor = true
		naming = true
		hud.show_hint("Only one is left. Tap it", 9999.0)
	else:
		var plan := Logic.best(doubts, count)
		left.assign(plan[0])
		right.assign(plan[1])
		_aims[0] = 0.0
		hud.show_hint("Try this weighing", 9999.0)
	_update()


# --- Buttons --------------------------------------------------------------------

func hint() -> void:
	if won:
		return
	if coins:
		_hint_coins()
	else:
		_hint_shape()


func weigh() -> void:
	if won:
		return
	if coins:
		_weigh_coins()
	else:
		_weigh_one()


func done() -> void:
	if won:
		return
	if not coins:
		_try()
		return
	naming = not naming
	hud.play("tick")
	hud.show_hint("Tap the false coin" if naming else _about(), 9999.0)
	_update()


func advance(delta: float) -> void:
	for i in _tilts.size():
		if _tilts[i] != _aims[i]:
			_tilts[i] = move_toward(_tilts[i], _aims[i], delta * 4.0)
			_changed = true
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta)
		_changed = true
	if _ending > 0.0:
		_ending -= delta
		if _ending <= 0.0:
			var note := "Found in %d weighing%s" % [used, "" if used == 1 else "s"] if coins else "Every scale stands level"
			hud.cleared(level, "%d star%s%s" % [stars(), "" if stars() == 1 else "s", " and a bonus star" if bonus() else ""], note)


func _update() -> void:
	if coins:
		hud.message.text = "One false coin"
		_weigh.text = "Weigh"
		_done.text = "Cancel" if naming else "Name it"
	else:
		hud.message.text = "All are level"
		_weigh.text = "Weigh (%d)" % spare
		_done.text = "Try"
	_changed = true


func _process(delta: float) -> void:
	advance(minf(delta, 0.033))
	refresh()


func refresh() -> void:
	var room := hud.area()
	if room != _seen:
		_seen = room
		_changed = true
		var third := (minf(room.size.x, 700.0) - 28.0) / 3.0
		for i in 3:
			var button: Button = [_hint, _weigh, _done][i]
			button.size = Vector2(third, BAR)
			button.position = Vector2(room.get_center().x + (i - 1.5) * (third + 14.0) + 7.0, room.end.y - BAR)
	if _changed:
		_changed = false
		queue_redraw()


# --- Where things are ---------------------------------------------------------

func _wide() -> float:
	return minf(hud.area().size.x, 760.0)


## The keys for 1 to 12, two rows of six.
func _key(number: int) -> Rect2:
	var room := hud.area()
	var side := _wide() / 6.0
	return Rect2(room.get_center().x + ((number - 1) % 6 - 3) * side, room.end.y - BAR - 16.0 - KEY * (2 - (number - 1) / 6), side, KEY).grow(-4.0)


func _box(at: int) -> Rect2:
	var room := hud.area()
	var side := _wide() / weights.size()
	return Rect2(room.get_center().x - _wide() / 2.0 + at * side, _key(1).position.y - BOX - 14.0, side, BOX).grow(-5.0)


## The space of one scale: under each other, or two by two.
func _scale(at: int) -> Rect2:
	var room := hud.area()
	var space := Rect2(room.get_center().x - _wide() / 2.0, room.position.y, _wide(), _box(0).position.y - room.position.y - 8.0)
	if scales.size() <= 2:
		var high := space.size.y / scales.size()
		return Rect2(space.position + Vector2(space.size.x * 0.14, at * high), Vector2(space.size.x * 0.72, high))
	var half := space.size / 2.0
	var x := at % 2 * half.x
	if scales.size() == 3 and at == 2:
		x = half.x / 2.0
	return Rect2(space.position + Vector2(x, at / 2 * half.y), half)


func _coin_at(coin: int) -> Vector2:
	var room := hud.area()
	var across := mini(6, count)
	var rows := ceili(count / 6.0)
	var side := _wide() / 6.0
	return Vector2(room.get_center().x + (coin % 6 - (across - 1) / 2.0) * side, room.end.y - BAR - 76.0 - (rows - 1 - coin / 6) * 116.0)


func _unhandled_input(event: InputEvent) -> void:
	if won:
		return
	if event is InputEventScreenTouch and event.pressed:
		_show_cursor = false
		_changed = true
		if coins:
			for coin in count:
				if _coin_at(coin).distance_to(event.position) < 58.0:
					tap_coin(coin)
					return
			return
		for at in weights.size():
			if _box(at).grow(5.0).has_point(event.position):
				choose(at)
				return
		for number in range(1, Logic.MOST + 1):
			if _key(number).grow(4.0).has_point(event.position):
				put(number)
				return
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_H:
				hint()
				return
			KEY_X:
				weigh()
				return
			KEY_ENTER, KEY_KP_ENTER:
				if coins and naming and _show_cursor:
					tap_coin(_coin)
				else:
					done()
				return
		var digit: int = event.keycode - KEY_0
		if event.keycode >= KEY_KP_0 and event.keycode <= KEY_KP_9:
			digit = event.keycode - KEY_KP_0
		if digit >= 0 and digit <= 9 and not coins:
			_digit(digit)
			return
	if event.is_action_pressed("ui_accept"):
		if coins:
			_show_cursor = true
			tap_coin(_coin)
		else:
			choose((pick + 1) % weights.size())
		return
	for step in [["ui_left", -1, 0], ["ui_right", 1, 0], ["ui_up", -6, 1], ["ui_down", 6, -1]]:
		if event.is_action_pressed(step[0], true):
			if coins:
				_show_cursor = true
				if _coin + step[1] >= 0 and _coin + step[1] < count:
					_coin += step[1]
				_changed = true
			elif step[2] == 0:
				choose(posmod(pick + step[1], weights.size()))
			else:
				var at := pick
				put(clampi(guess[pick] + step[2], 1, Logic.MOST))
				choose(at)


## Typed digits: 1 and then 2 makes 12, on the shape the 1 went to.
func _digit(digit: int) -> void:
	var last := posmod(pick - 1, weights.size())
	for at in [pick, last]:
		if digit <= 2 and guess[at] == 1 and not sure[at] and _one_at == at:
			_one_at = -1
			pick = at
			put(10 + digit)
			return
	_one_at = pick if digit == 1 else -1
	if digit > 0:
		put(digit)


# --- Drawing --------------------------------------------------------------------

func _draw() -> void:
	Stars.row(self, Stars.corner(self, hud), stars())
	if coins:
		_draw_coins()
		return
	if spare == WEIGHINGS and hints == 0 and wrong == 0:
		Stars.row(self, Stars.corner(self, hud) + Vector2(0, 46), int(won), 1, 20.0, Ui.ACCENT)
	for i in scales.size():
		_draw_scale(i)
	for at in weights.size():
		_draw_box(at)
	for number in range(1, Logic.MOST + 1):
		var key := _key(number)
		var on := guess[pick] == number and not won
		Shapes.bar(self, key, 16.0, Color.WHITE if on else Color(0.3, 0.3, 0.3))
		draw_string(_font, Vector2(key.position.x, key.get_center().y + 16.0), str(number), HORIZONTAL_ALIGNMENT_CENTER, key.size.x, 44, Color.BLACK if on else Color.WHITE)


func _draw_box(at: int) -> void:
	var box := _box(at)
	var chosen := at == pick and not won
	Shapes.bar(self, box, 20.0, Ui.ACCENT if chosen else Color(0.4, 0.4, 0.4))
	Shapes.bar(self, box.grow(-6.0 if chosen else -3.0), 16.0, Color.BLACK)
	var middle := box.get_center()
	var lift := -11.0 if told[at] != "" else 0.0
	Signs.draw(self, signs[at], middle + Vector2(-44, lift), 27.0, Color.WHITE)
	draw_string(_font, middle + Vector2(-6, 18 + lift), str(guess[at]) if guess[at] > 0 else "?", HORIZONTAL_ALIGNMENT_CENTER, 72, 50, Color.WHITE if guess[at] > 0 else GREY)
	if told[at] != "":
		draw_string(_font, Vector2(box.position.x, box.end.y - 11.0), told[at], HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 25, Color(0.8, 0.8, 0.8))


## A beam on a post with two hanging pans. `lean` is above 0 when left is down.
func _draw_beam(space: Rect2, lean: float, color: Color) -> Array[Vector2]:
	var middle := Vector2(space.get_center().x, space.position.y + 26.0)
	var foot := space.end.y - 12.0
	var reach := space.size.x * 0.27
	var pan := space.size.x * 0.4
	draw_line(middle, Vector2(middle.x, foot), color, 9.0)
	draw_line(Vector2(middle.x - 46.0, foot), Vector2(middle.x + 46.0, foot), color, 9.0)
	var drop := lean * 22.0
	draw_line(middle + Vector2(-reach, drop), middle + Vector2(reach, -drop), color, 9.0, true)
	Shapes.disc(self, middle, 13.0, color)
	var pans: Array[Vector2] = []
	for side: float in [-1.0, 1.0]:
		var hook := middle + Vector2(side * reach, -side * drop)
		var plate := Vector2(hook.x, foot - 42.0 - side * drop)
		draw_line(hook, plate + Vector2(-pan / 2.0, 0), GREY, 3.0, true)
		draw_line(hook, plate + Vector2(pan / 2.0, 0), GREY, 3.0, true)
		draw_line(plate - Vector2(pan / 2.0, 0), plate + Vector2(pan / 2.0, 0), color, 9.0)
		pans.append(plate - Vector2(0, 5))
	return pans


func _draw_scale(at: int) -> void:
	var space := _scale(at).grow(-6.0)
	if at == _glow:
		Shapes.bar(self, space.grow(4.0), 20.0, Ui.ACCENT)
		Shapes.bar(self, space, 17.0, Color.BLACK)
	var pans := _draw_beam(space, _tilts[at], Color.WHITE)
	for side in 2:
		var things := []
		for shape in weights.size():
			for i: int in scales[at][side][shape]:
				things.append(signs[shape])
		if scales[at][side + 2] > 0:
			things.append(-scales[at][side + 2])
		var tall := pans[side].y - space.position.y - 40.0
		var step := minf(minf(66.0, tall / (1.0 if things.size() <= 2 else 2.0)), space.size.x * 0.4 / 2.0)
		for i in things.size():
			var low := mini(things.size(), 2)
			var row := i / 2
			var across := low if row == 0 else things.size() - 2
			var spot := pans[side] + Vector2((i % 2 - (across - 1) / 2.0) * step, -(row + 0.5) * step)
			if things[i] >= 0:
				Signs.draw(self, things[i], spot, step * 0.42, Color.WHITE)
			else:
				# A number is a grey block, so it cannot be mistaken for a shape.
				Shapes.tile(self, spot, step * 0.9, 0.12, Color(0.34, 0.34, 0.34))
				draw_string(_font, spot + Vector2(-step / 2.0, step * 0.22), str(-things[i]), HORIZONTAL_ALIGNMENT_CENTER, step, int(step * 0.62), Color.WHITE)


func _draw_coins() -> void:
	var room := hud.area()
	var top := _coin_at(0).y - 70.0
	var space := Rect2(room.get_center().x - _wide() / 2.0 + 20.0, room.position.y + 8.0, _wide() - 40.0, minf(top - room.position.y - 100.0, 420.0))
	var pans := _draw_beam(space, _tilts[0], Color.WHITE)
	for side in 2:
		var on: Array[int] = [left, right][side]
		for i in on.size():
			var across := mini(on.size(), 3) if i < 3 else on.size() - 3
			_draw_coin(pans[side] + Vector2((i % 3 - (across - 1) / 2.0) * 74.0, -36.0 - i / 3 * 72.0), 34.0, on[i], false)
	# What each weighing showed.
	var lines := past.slice(-3).map(func(one: Array) -> String:
		var verbs := ["is heavier than", "is lighter than", "weighs the same as"] if one[0].size() == 1 else ["are heavier than", "are lighter than", "weigh the same as"]
		return "%s %s %s" % [_list(one[0]), verbs[one[2]], _list(one[1])])
	if past.is_empty():
		lines = ["%d weighings can be enough" % par if par > 1 else "One weighing is enough"]
	for i in lines.size():
		draw_string(_font, Vector2(room.position.x, space.end.y + 28.0 + i * 33.0), lines[i], HORIZONTAL_ALIGNMENT_CENTER, room.size.x, 28, Color(0.75, 0.75, 0.75))
	for coin in count:
		var at := _coin_at(coin)
		if coin == _coin and _shake > 0.0:
			at.x += sin(_shake * 55.0) * 7.0
		var away := coin in left or coin in right
		if away:
			Shapes.ring(self, at, 46.0, 0.1, GREY)
			var point := -1.0 if coin in left else 1.0
			draw_colored_polygon(PackedVector2Array([at + Vector2(point * 20.0, 0), at + Vector2(-point * 10.0, -18), at + Vector2(-point * 10.0, 18)]), GREY)
		else:
			_draw_coin(at, 46.0, coin, coin in good)
		if naming or (_show_cursor and coin == _coin):
			Shapes.ring(self, at, 57.0, 0.1, Ui.ACCENT if coin == _coin or not _show_cursor else GREY)
		if won and coin == _coin:
			Shapes.ring(self, at, 60.0, 0.15, Ui.ACCENT)


func _list(on: Array) -> String:
	return ", ".join(on.map(func(coin: int) -> String: return str(coin + 1)))


## A good coin carries a tick instead of its number.
func _draw_coin(at: Vector2, radius: float, coin: int, fine: bool) -> void:
	Shapes.disc(self, at, radius, Color.WHITE if not fine else GREY)
	Shapes.ring(self, at, radius * 0.86, 0.1, Color.BLACK)
	if fine:
		draw_polyline(PackedVector2Array([at + Vector2(-0.4, 0.0) * radius, at + Vector2(-0.1, 0.32) * radius, at + Vector2(0.42, -0.34) * radius]), Color.BLACK, 8.0, true)
	else:
		draw_string(_font, at + Vector2(-radius, radius * 0.3), str(coin + 1), HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, int(radius * 0.86), Color.BLACK)


func _make_button(caption: String, action: Callable, kind: Ui.Kind) -> Button:
	var node := Ui.button(caption, kind)
	node.focus_mode = Control.FOCUS_NONE
	node.custom_minimum_size = Vector2.ZERO
	node.pressed.connect(action)
	add_child(node)
	return node
