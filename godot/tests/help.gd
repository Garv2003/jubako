extends SceneTree
## The hand that shows how a game goes, and the answer to taps that do nothing.
## Needs a real display:
##   godot --path godot --position -4000,0 -s tests/help.gd [-- ids]

const Registry := preload("res://games/registry.gd")

var _bad := 0


func _init() -> void:
	_run()


func _say(ok: bool, what: String) -> void:
	_bad += int(not ok)
	print("ok    " if ok else "FAIL  ", what)


func _tap(at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = at
		event.pressed = down
		Input.parse_input_event(event)
		await create_timer(0.05).timeout


func _run() -> void:
	await process_frame
	var Save: GDScript = load("res://shared/save.gd")
	Save.path = "user://help_%d.cfg" % OS.get_process_id()
	load("res://shared/settings.gd").path = "user://help_set.cfg"
	root.size = Vector2i(720, 1280)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.6).timeout
	var only := OS.get_cmdline_user_args()
	for id in Registry.ids():
		if not only.is_empty() and not id in only:
			continue
		var script: GDScript = load(Registry.script_path(id))
		if not script.get_script_method_list().any(func(one: Dictionary) -> bool: return one.name == "show_how"):
			continue
		main.open_game(id)
		await create_timer(1.3).timeout
		var hud: Node = main._game.hud
		var ghost: Node2D = hud._ghost
		_say(ghost.visible, "%s: the hand comes at the first go" % id)
		var view := root.get_visible_rect()
		for step: Variant in ghost.steps:
			for at: Vector2 in ([step] if step is Vector2 else Array(step) if step is PackedVector2Array else []):
				_say(view.has_point(at), "%s: %s is on the screen" % [id, at.round()])
		await _tap(Vector2(360, 245))
		_say(not ghost.visible, "%s: a touch sends it away" % id)
		if Registry.calm(id):
			# The touch above was the first of the two.
			await create_timer(0.5).timeout
			await _tap(Vector2(700, 1270))
			await create_timer(0.5).timeout
			_say(ghost.visible, "%s: two taps on nothing bring it back" % id)
		main.close_game()
		await create_timer(0.3).timeout
		main.open_game(id)
		await create_timer(1.3).timeout
		_say(not main._game.hud._ghost.visible, "%s: it does not come every time" % id)
		main.close_game()
		await create_timer(0.3).timeout
	Save.wipe()
	print("HELP OK" if _bad == 0 else "%d WRONG" % _bad)
	quit(_bad)
