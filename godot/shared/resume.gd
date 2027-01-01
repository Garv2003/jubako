extends RefCounted
## Keeps an unfinished game and puts it back exactly as it was, also after the
## phone has closed the app.
##
## A game needs no code for it. take() reads all its variables, and put() writes
## them into a newly opened copy. Pieces on the screen cannot be stored, so the
## copy first deals the same level again, with the same random numbers. A node that
## makes pieces while playing has a resumed() that makes them for the new state.
##
## Only plain data is stored, never code, and a file that does not fit is thrown
## away. tests/resume.gd plays both copies on and compares them.

const Names := preload("res://shared/class_names.gd")

const FORMAT := 1

static var path := "user://going/"


# ---- Reading a game ----

class Reader:
	var why := ""  # first thing that cannot be stored
	var _next := 0
	var _objects := {}  # instance id -> number
	var _early := {}  # the same, for nodes not written down yet
	var _boxes := {}  # hash -> [[array or dictionary, number]], as two names may hold the same one

	func whole(game: Node) -> Dictionary:
		_objects[game.get_instance_id()] = _next
		_next += 1
		# Its own nodes have a number from the start: a button may call one before
		# its turn comes.
		for about in game.get_property_list():
			var part: Variant = game.get(about.name) if about.usage & PROPERTY_USAGE_SCRIPT_VARIABLE else null
			if is_instance_valid(part) and part is Node and part.get_script() != null and not Names.skipped(part.get_script()) and not _objects.has(part.get_instance_id()):
				_early[part.get_instance_id()] = _next
				_next += 1
		return all(game)

	func all(thing: Object) -> Dictionary:
		var found := {}
		for about in thing.get_property_list():
			if about.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				found[about.name] = value(thing.get(about.name), about.name)
		return found

	func value(what: Variant, name: String) -> Variant:
		match typeof(what):
			TYPE_OBJECT:
				return _object(what, name)
			TYPE_CALLABLE:
				return _call(what, name)
			TYPE_SIGNAL, TYPE_RID:
				return {"k": 0}
			TYPE_ARRAY, TYPE_DICTIONARY:
				return _box(what, name)
		return what

	## A button's job is kept by the name of the function and what goes into it.
	func _call(what: Callable, name: String) -> Dictionary:
		if what.is_null():
			return {"m": null}
		var of: Object = what.get_object()
		if what.is_custom() and what.get_bound_arguments_count() == 0 or of == null or not of.has_method(what.get_method()):
			return {"k": 0}
		var id := of.get_instance_id()
		return {"m": {"r": _early[id]} if _early.has(id) else value(of, name), "f": String(what.get_method()), "b": value(what.get_bound_arguments(), name)}

	func _box(what: Variant, name: String) -> Dictionary:
		var key := hash(what)
		for pair in _boxes.get(key, []):
			if is_same(pair[0], what):
				return {"r": pair[1]}
		var number := _next
		_next += 1
		if not _boxes.has(key):
			_boxes[key] = []
		_boxes[key].append([what, number])
		var items := []
		if what is Array:
			for item in what:
				items.append(value(item, name))
			if what.is_typed():
				return {"a": number, "v": items, "t": [what.get_typed_builtin(), what.get_typed_class_name(), Names.name_of(what.get_typed_script())]}
			return {"a": number, "v": items}
		for item in what:
			items.append(value(item, name))
			items.append(value(what[item], name))
		return {"d": number, "v": items}

	## Many small pieces drawn as one, and paints that change colour.
	func _thing(what: Object) -> Dictionary:
		if what is MultiMesh:
			return {"k": 2, "many": what.buffer, "shown": what.visible_instance_count}
		if what is StandardMaterial3D:
			return {"k": 2, "ink": what.albedo_color}
		return {"k": 2}

	func _look(node: Node) -> Array:
		return Names.shown(node).map(func(name: String) -> Variant: return node.get(name))

	func _object(what: Variant, name: String) -> Variant:
		if not is_instance_valid(what):
			return null
		if what is RandomNumberGenerator:
			return {"g": [what.seed, what.state]}
		var script: Script = what.get_script()
		if what is Resource or script == null or Names.skipped(script):
			return {"k": 1, "l": _look(what)} if what is Node else _thing(what)
		var id: int = what.get_instance_id()
		if _objects.has(id):
			return {"r": _objects[id]}
		if not _early.has(id):
			_early[id] = _next
			_next += 1
		var number: int = _early[id]
		_objects[id] = number
		if what is Node:
			return {"n": number, "l": _look(what), "v": all(what)}
		var kind := Names.name_of(script)
		if kind == "":
			why = "%s has a class without a name" % name
		return {"o": number, "c": kind, "v": all(what)}


# ---- Writing it into a new copy ----

class Writer:
	var why := ""
	var _made := {}  # number -> object, array or dictionary
	var _again := false  # the one being written makes its own pieces

	func whole(game: Node, from: Dictionary) -> void:
		_made[0] = game
		for name: String in from:
			if from[name] is Dictionary and from[name].has("n"):
				_made[from[name].n] = game.get(name)
		all(game, from)

	func all(thing: Object, from: Dictionary) -> void:
		var before := _again
		_again = thing is Node and thing.has_method("resumed")
		for name: String in from:
			var now: Variant = thing.get(name)
			var new: Variant = value(from[name], now, name)
			if not is_same(now, new):
				thing.set(name, new)
		_again = before

	## `now` is what the new copy has in this place.
	func value(what: Variant, now: Variant, name: String) -> Variant:
		if not what is Dictionary:
			return what
		if what.has("k"):
			if now == null and what.k != 2:  # a picture made when first needed is made again
				_fail("%s is missing" % name)
			if what.has("l") and now is Node:
				_wear(now, what.l)
			if what.has("many") and now is MultiMesh and now.buffer.size() == what.many.size():
				now.buffer = what.many
				now.visible_instance_count = what.shown
			if what.has("ink") and now is StandardMaterial3D:
				now.albedo_color = what.ink
			return now
		if what.has("r"):
			if not _made.has(what.r):
				_fail("%s points at nothing" % name)
			return _made.get(what.r)
		if what.has("m"):
			if what.m == null:
				return Callable()
			var of: Variant = value(what.m, now.get_object() if now is Callable else null, name)
			var bound: Variant = value(what.b, null, name)
			# Only functions of our own code: this may have come from another phone.
			if not of is Object or of.get_script() == null or not of.get_script().get_script_method_list().any(func(one: Dictionary) -> bool: return one.name == what.f):
				return Callable()
			return Callable(of, what.f).bindv(bound)
		if what.has("g"):
			var random: RandomNumberGenerator = now if now is RandomNumberGenerator else RandomNumberGenerator.new()
			random.seed = what.g[0]
			random.state = what.g[1]
			return random
		if what.has("n"):
			if not now is Node:
				_fail("%s is missing" % name)
				return now
			_made[what.n] = now
			_wear(now, what.l)
			all(now, what.v)
			return now
		if what.has("o"):
			return _object(what, now, name)
		if what.has("a"):
			return _array(what, now, name)
		return _dictionary(what, now, name)

	func _object(what: Dictionary, now: Variant, name: String) -> Variant:
		var thing: Variant = now
		if not now is Object or Names.name_of(now.get_script()) != what.c or _used(now):
			var script := Names.script_of(what.c)
			thing = null if script == null or not _simple(script) else script.new()
			if thing == null:
				_fail("%s cannot be made" % name)
				return now
		_made[what.o] = thing
		all(thing, what.v)
		return thing

	func _array(what: Dictionary, now: Variant, name: String) -> Array:
		var was: Array = now if now is Array else []
		if _again and was.size() != what.v.size() and (_pieces(was) or what.v.any(func(one: Variant) -> bool: return one is Dictionary and (one.has("n") or one.has("k")))):
			_made[what.a] = was
			return was  # resumed() puts the right ones here
		if was.size() != what.v.size() and what.v.any(func(one: Variant) -> bool: return one is Dictionary and one.get("k") == 2):
			_made[what.a] = was
			return was
		# Always a new one: the old one may be a table that all games share.
		var new := []
		if what.has("t"):
			new = Array([], what.t[0], what.t[1], null if what.t[2] == "" else Names.script_of(what.t[2]))
		_made[what.a] = new
		for i in what.v.size():
			new.append(value(what.v[i], was[i] if i < was.size() else null, name))
		return new

	func _dictionary(what: Dictionary, now: Variant, name: String) -> Dictionary:
		var was: Dictionary = now if now is Dictionary else {}
		var new := was.duplicate()
		new.clear()
		_made[what.d] = new
		for i in range(0, what.v.size(), 2):
			var key: Variant = value(what.v[i], null, name)
			new[key] = value(what.v[i + 1], was.get(key), name)
		return new

	func _wear(node: Node, look: Array) -> void:
		var names := Names.shown(node)
		for i in mini(names.size(), look.size()):
			if node.get(names[i]) != look[i]:
				node.set(names[i], look[i])

	func _pieces(list: Array) -> bool:
		return list.any(func(one: Variant) -> bool: return one is Node)

	func _used(thing: Variant) -> bool:
		for other in _made.values():
			if is_same(other, thing):
				return true
		return false

	func _simple(script: Script) -> bool:
		for method in script.get_script_method_list():
			if method.name == "_init":
				return method.args.size() == method.default_args.size()
		return true

	func _fail(text: String) -> void:
		if why == "":
			why = text


# ---- A whole game ----

## Everything about a game as plain data, or {} if something in it cannot be kept.
static func take(game: Node) -> Dictionary:
	Names.learn(game.get_script())
	var reader := Reader.new()
	var found := {"format": FORMAT, "id": game.hud.id, "vars": reader.whole(game), "why": "",
		"deal": game.hud.dealt, "words": [game.hud.title.text, game.hud.message.text, game.hud.hint.text],
		"nodes": _looks(game)}
	if reader.why != "":
		return {"why": reader.why}
	return found


## Puts a game that was just opened with begin() into the kept state. Gives back
## what went wrong, or "".
static func put(game: Node, kept: Dictionary) -> String:
	var deal: Dictionary = kept.deal
	if deal.has("vars"):
		var first := Writer.new()
		first.whole(game, deal.vars)
		game.hud.dealt = deal
		game.hud.emit_signal(deal.how)
	Names.learn(game.get_script())
	var writer := Writer.new()
	writer.whole(game, kept.vars)
	if writer.why != "":
		return writer.why
	var makers := game.find_children("*", "", true, false).filter(func(node: Node) -> bool: return node.has_method("resumed"))
	for node in makers:
		node.resumed()
	if game.has_method("resumed"):
		game.resumed()
	game.hud.title.text = kept.words[0]
	game.hud.message.text = kept.words[1]
	game.hud.show_hint(kept.words[2])
	_dress(game, kept.nodes)
	# The screen may have another size by now, so everything finds its place again.
	game.get_viewport().size_changed.emit()
	for node in game.find_children("*", "CanvasItem", true, false):
		node.queue_redraw()
	if game is CanvasItem:
		game.queue_redraw()
	return ""


## Places, sizes and words of what is on the screen, in the order of the tree.
static func _looks(game: Node) -> Array:
	var found := []
	for node in _parts(game):
		var look := [node.get_class()]
		for name in Names.shown(node):
			look.append(node.get(name))
		found.append(look)
	return found


static func _dress(game: Node, looks: Array) -> void:
	var parts := _parts(game)
	if parts.size() != looks.size():
		return
	for i in parts.size():
		if parts[i].get_class() != looks[i][0]:
			return
	for i in parts.size():
		var names := Names.shown(parts[i])
		for j in names.size():
			if parts[i].get(names[j]) != looks[i][j + 1]:
				parts[i].set(names[j], looks[i][j + 1])


static func _parts(node: Node, found: Array[Node] = []) -> Array[Node]:
	for child in node.get_children():
		if child.is_queued_for_deletion() or child.get_script() != null and Names.skipped(child.get_script()) and not child is Node3D:
			continue
		found.append(child)
		_parts(child, found)
	return found
