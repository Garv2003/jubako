extends RefCounted

const Game := preload("res://games/from_here/from_here.gd")
const Pictures := preload("res://games/from_here/pictures.gd")
const Save := preload("res://shared/save.gd")

## Sees only how far apart the ends of the wires are, as a person does, and
## turns the way that brought them nearer. It never asks where the answer is.
var speed := 45.0  # degrees a second
var blur := 0.0  # how badly two sights are compared
var _rng := RandomNumberGenerator.new()
var _way := Vector2.RIGHT
var _left := 0.0  # of this stretch, in degrees
var _before := -1.0
var _fails := 0
var _stretch := 14.0
var _level := 0


func step(game: Node) -> void:
	game.advance(1.0 / 60)
	if game.level != _level or not game.turned:
		_level = game.level
		_before = -1.0
		_way = Vector2.RIGHT
		_stretch = 14.0
		_fails = 0
		_left = 0.0
	if game.phase != Game.TURN:
		return
	if _left <= 0.0:
		var now: float = game.gaps() * (1.0 + _rng.randfn() * blur)
		if _before >= 0.0 and now > _before:
			# Worse: turn round. Worse again: try up and down instead, more finely.
			_fails += 1
			if _fails % 2 == 1:
				_way = -_way
			else:
				_way = _way.orthogonal()
				_stretch = maxf(3.0, _stretch * 0.75)
			if _fails > 16:
				_stretch = 14.0
				_fails = 0
		_before = now
		_left = _stretch
	var by := minf(_left, speed / 60.0)
	_left -= by
	game.turn(_way * by)


func pose(game: Node) -> void:
	game.deal(6)
	game.view = game.goal + Vector2(19, 9)


func run(t: RefCounted) -> void:
	# A person who only looks finds every picture.
	var game: Node = t.open("from_here", 1)
	var slow: Array[int] = []
	var early := 0.0
	for number in range(1, 41):
		game.deal(number)
		var bot: RefCounted = get_script().new()
		bot.blur = 0.05
		bot._rng.seed = number
		var used := 0.0
		while used < 90.0 and not game.phase in [Game.GLIDE, Game.SEEN]:
			bot.step(game)
			used += t.DT
		if used >= 90.0:
			slow.append(number)
		if number <= 3:
			early = maxf(early, used)
	t.check(slow.size() <= 1, "found by looking, but not %s" % [slow])
	t.check(early < 30.0, "the first three are found in %.0f s" % early)

	# From the right place all ends meet, from the start they do not.
	var fine := true
	var apart := 99.0
	for number in range(1, 200):
		game.deal(number)
		apart = minf(apart, game.gaps())
		fine = fine and game.off() > 30.0 and game.names.count(game.picture) == 1 and game.names.size() == 4
		game.view = game.goal
		fine = fine and game.gaps() < 0.01 and game.off() < 0.1
		game.view = Vector2(game.goal.x + 180.0, -game.goal.y)
		fine = fine and game.gaps() < 0.01 and game.off() < 0.1
	t.check(fine, "the picture is whole from its place and from behind, and nowhere near at the start")
	t.check(apart > 6.0, "at the start the ends are apart, least %.1f" % apart)
	var names := {}
	for item in Pictures.LIST:
		names[item[0]] = true
	t.check(names.size() == Pictures.LIST.size() and names.size() >= 60, "%d different pictures" % names.size())
	for number in Pictures.LIST.size():
		for line in Pictures.lines(number):
			for at in line:
				t.check(at.abs().x <= 50.0 and at.abs().y <= 50.0, "%s stays in its square" % Pictures.LIST[number][0])
	var came := {}
	for number in range(1, Pictures.LIST.size() * 2 + 1):
		came[Game.picture_at(number)] = true
	t.check(came.size() == Pictures.LIST.size(), "every picture comes")

	# Naming: early is two on, a wrong name only loses the star.
	DirAccess.remove_absolute(Save.path)
	game.deal(1)
	game.know()
	game.say(game.names.find(game.picture))
	for frame in 60 * 5:
		game.advance(t.DT)
	t.check(game.hud.is_open() and Save.best("from_here") == 2, "a name said early goes on two")
	game.hud._close_panel(true)
	game.hud.next.emit()
	t.check(game.level == 3, "and the third picture comes next")
	game.know()
	game.say((game.names.find(game.picture) + 1) % 4)
	t.check(game.phase == Game.TURN and not game.star, "a wrong name loses only the star")
	game.know()
	t.check(game.phase == Game.TURN, "there is one guess")
	var before: float = game.off()
	game.help()
	for frame in 90:
		game.advance(t.DT)
	t.check(game.phase == Game.TURN and game.off() < before * 0.7, "help turns it nearer")
	for go in 6:
		game.help()
		for frame in 90:
			game.advance(t.DT)
	game.let_go()
	for frame in 60 * 5:
		game.advance(t.DT)
	t.check(game.hud.is_open() and Save.best("from_here") == 3, "found with help counts one")
	game.hud._close_panel(true)

	# Fingers and keys.
	game.deal(1)
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = game.to_screen(Game.MIDDLE)
	game._unhandled_input(touch)
	var side := signf(game.view.x - game.goal.x)
	for i in 60:
		var drag := InputEventScreenDrag.new()
		drag.position = game.to_screen(Game.MIDDLE)
		drag.relative = Vector2(4.0 * side, 0)
		game._unhandled_input(drag)
	t.check(game.phase == Game.GLIDE, "one finger finds the first picture with a sideways drag")
	# What is near moves along with the finger, both ways.
	for way: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
		game.deal(9)
		game._finger = -1
		touch.position = game.to_screen(Game.MIDDLE)
		game._unhandled_input(touch)
		var near: Vector3 = game.lens().inverse() * Vector3.BACK
		var drag := InputEventScreenDrag.new()
		drag.relative = way * 10.0
		game._unhandled_input(drag)
		var now: Vector3 = game.lens() * near
		t.check(Vector2(now.x, now.y).dot(way) > 0.01, "the wires follow the finger %s" % way)
	game.deal(2)
	touch = InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = game.to_screen(Game.KNOW.get_center())
	game._unhandled_input(touch)
	t.check(game.phase == Game.NAME, "a finger opens the names")
	touch.position = game.to_screen(Game.name_box(game.names.find(game.picture)).get_center())
	game._unhandled_input(touch)
	t.check(game.named, "a finger says one")
	game.deal(2)
	_press(game, "ui_accept")
	var to: int = game.names.find(game.picture)
	if to % 2 == 1:
		_press(game, "ui_right")
	if to / 2 == 1:
		_press(game, "ui_down")
	_press(game, "ui_accept")
	t.check(game.named, "keys say a name")
	game.free()


func _press(game: Node, action: String) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	game._unhandled_input(press)
