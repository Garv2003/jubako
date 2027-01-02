extends RefCounted

const Save := preload("res://shared/save.gd")
const Logic := preload("res://games/ant_line/logic.gd")
const Pictures := preload("res://games/ant_line/pictures.gd")

var _wait := 0


## Sends the rows in the order the picture was made with.
func step(game: Node) -> void:
	_wait += 1
	if _wait % 50 == 0 and not game.won:
		game.send(game.board.answer[game._trail.size() % game.board.answer.size()])
	game.advance(1.0 / 60)


func pose(game: Node) -> void:
	game.deal(10)
	game.refresh()
	for i in 4:
		game.send(game.board.answer[i])
		for k in 55:
			game.advance(1.0 / 60)
	game.hud._fx.clear()


func run(t: RefCounted) -> void:
	for which in Pictures.LIST.size():
		var picture := Pictures.get_picture(which)
		t.check(picture.cells.size() == picture.wide * picture.tall and picture.wide <= 12 and picture.tall <= 12 and picture.parts in [2, 3, 4], "picture %d is well drawn" % which)
		t.check((picture.wide <= 8) == (which < Pictures.SMALL), "the small ones come first")
	var took := []
	var seen := {}
	for level: int in range(1, 127) + [127, 189, 190, 1000, 99999]:
		var began := Time.get_ticks_usec()
		var board := Logic.make(level)
		took.append(Time.get_ticks_usec() - began)
		t.check(not board.is_empty() and not seen.has(str(board)), "picture %d is made and new" % level)
		seen[str(board)] = true
		var state := Logic.start(board)
		for nest: int in board.answer:
			t.check(Logic.send(board, state, nest) != null, "picture %d: the kept order works" % level)
		t.check(state.left == 0 and state.waiting.is_empty(), "picture %d is carried away, and nobody is left waiting" % level)
	took.sort()
	var slowest: int = took[took.size() * 95 / 100]  # a busy PC may interrupt a few
	print("      ant_line: a picture in %.1f ms, 19 times of 20" % (slowest / 1000.0))
	t.check(slowest < 30000, "no long pause")
	_rules(t)

	var game: Node = t.open("ant_line")
	for level: int in [1, 3, 20]:
		game.deal(level)
		game.refresh()
		for i in 9000:
			if not game.won:
				step(game)
		t.check(game.won and game.rating() == 3, "no hints is three stars")
	for i in 900:
		game.advance(t.DT)
	t.check(Save.best("ant_line") == 20 and game.hud.is_open() and game._seen.count(-1) == game._seen.size(), "a finished picture is saved")
	game.hud._close_panel(true)
	# Hints lead out of a muddle.
	var rng := RandomNumberGenerator.new()
	for level: int in [14, 47]:
		game.deal(level)
		game.refresh()
		rng.seed = level
		for i in 8:
			game.send(rng.randi_range(0, 3))
		for i in 6000:
			if game.won:
				break
			if game._mind.is_empty():
				game.hint()
			game.advance(t.DT)
		t.check(game.won, "hints finish picture %d from a muddle" % level)
	_hands(t, game)
	game.free()


func _rules(t: RefCounted) -> void:
	# Two signs, one above the other: only the lower lies open.
	var board := {"cells": PackedInt32Array([0, 0, 1, 1]), "wide": 2, "tall": 2, "leaves": 1, "nests": [[[0, 2]], [[1, 1], [1, 1]]], "answer": PackedInt32Array([1, 1, 0])}
	var state := Logic.start(board)
	t.check(Logic.open_crumbs(board, state, 0).is_empty() and Logic.open_crumbs(board, state, 1).size() == 2, "only what lies open can be reached")
	t.check(Logic.send(board, state, 0) == [] and state.waiting.size() == 1, "ants with no crumb wait")
	t.check(Logic.send(board, state, 1).size() == 3 and state.waiting.is_empty(), "and go on by themselves when one comes free")
	Logic.send(board, state, 1)
	t.check(state.left == 0 and state.waiting.is_empty(), "until all is gone")
	board.nests = [[[0, 2]], [[0, 1]], [[1, 2]]]
	state = Logic.start(board)
	Logic.send(board, state, 0)
	t.check(Logic.send(board, state, 1) == null and state.sent[1] == 0, "no row goes out to wait when no leaf is free")


func _hands(t: RefCounted, game: Node) -> void:
	game.deal(2)
	game.refresh()
	var nest: int = game.board.answer[0]
	_touch(game, game._nests[nest] + Vector2(0, 70))
	t.check(game._trail.size() == 1 and not game._walkers.is_empty(), "a tap sends ants")
	var left: int = game._seen.count(-1)
	for i in 300:
		game.advance(t.DT)
	t.check(game._walkers.is_empty() and game._seen == game.state.cells and game._seen.count(-1) > left, "they carry their crumbs home")
	game.undo()
	t.check(game.state.sent[nest] == 0 and game._seen == game.board.cells, "undo brings them back")
	for i in 40:
		for turn in game.board.nests.size():
			if game.won or game._cursor == game.board.answer[mini(game._trail.size(), game.board.answer.size() - 1)]:
				break
			_press(game, "ui_right")
		_press(game, "ui_accept")
	t.check(game.won, "keys finish a picture")


func _touch(game: Node, at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = at
		event.pressed = down
		game._unhandled_input(event)


func _press(game: Node, action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	game._unhandled_input(event)
