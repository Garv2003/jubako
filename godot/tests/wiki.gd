extends SceneTree
## Writes the pages about the games in kb/wiki/games/ from the games themselves,
## and checks the whole knowledge base.
##
##   godot --headless --path godot -s tests/wiki.gd             write and check
##   godot --headless --path godot -s tests/wiki.gd -- --check  only check

const Registry := preload("res://games/registry.gd")
const LENGTHS := ["a few minutes", "ten minutes or so", "long"]

var _bad := 0
var _root := ProjectSettings.globalize_path("res://").path_join("../kb/wiki").simplify_path()


func _init() -> void:
	var only_check := "--check" in OS.get_cmdline_user_args()
	var pages := _pages()
	for name: String in pages:
		var path := _root.path_join("games/%s.md" % name)
		if only_check:
			if _read(path) != pages[name]:
				_wrong("games/%s.md is out of date: run tests/wiki.gd" % name)
		else:
			DirAccess.make_dir_recursive_absolute(path.get_base_dir())
			var file := FileAccess.open(path, FileAccess.WRITE)
			file.store_string(pages[name])
	_check()
	print("WIKI OK" if _bad == 0 else "%d WRONG" % _bad)
	quit(mini(_bad, 1))


func _wrong(what: String) -> void:
	_bad += 1
	print("FAIL  ", what)


func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path).replace("\r\n", "\n")


func _pages() -> Dictionary:
	var trays := {}
	for item: Array in Registry.LIST:
		var id: String = item[0]
		var code := _read(Registry.script_path(id))
		var people := Registry.players(item)
		var who := str(people[0]) if people[0] == people[1] else "%d to %d" % [people[0], people[1]]
		var text := "## %s (`%s`)\n\n%s\n\n" % [item[1], id, _about(code)]
		text += "- **Players:** %s. **One go:** %s.\n" % [who, LENGTHS[clampi(Registry.length(item), 0, 2)]]
		var hint := RegEx.create_from_string("hud\\.setup\\(self, \"[^\"]*\", \"[^\"]*\", \"([^\"]*)\"").search(code)
		if hint == null:
			hint = RegEx.create_from_string("const HINT := \"([^\"]*)\"").search(code)
		if hint != null and hint.get_string(1) != "":
			text += "- **Hint:** %s\n" % _sentence(hint.get_string(1))
		var kit: Array[String] = []
		for found in RegEx.create_from_string("preload\\(\"res://shared/(\\w+)\\.gd\"\\)").search_all(code):
			if not found.get_string(1) in ["ui", "hud"] and not found.get_string(1) in kit:
				kit.append(found.get_string(1))
		if not kit.is_empty():
			text += "- **Uses:** %s\n" % ", ".join(kit.map(func(one: String) -> String: return "`%s`" % one))
		if code.contains("func show_how("):
			text += "- **Showing hand:** yes\n"
		trays.get_or_add(item[2], []).append(text)
	var pages := {}
	for tray: String in trays:
		pages[tray.to_lower()] = ("---\ntitle: %s games\nmade_by: godot/tests/wiki.gd\n---\n\n# %s games\n\n" % [tray, tray]
			+ "%d games. Made from the code by `tests/wiki.gd`, so do not edit this page:\n" % trays[tray].size()
			+ "change the comment at the top of the game and run the tool again.\n\n" + "\n".join(trays[tray]))
	return pages


func _sentence(text: String) -> String:
	return text.substr(0, 1).to_upper() + text.substr(1).to_lower()


## The comment at the top of a game.
func _about(code: String) -> String:
	var lines: Array[String] = []
	for line in code.split("\n"):
		if line.begins_with("##"):
			lines.append(line.substr(2).strip_edges())
		elif not lines.is_empty():
			break
	# A blank comment line starts a note for programmers.
	return "\n".join(lines).split("\n\n")[0]


## Every link leads somewhere, every page is in the index, every path exists.
func _check() -> void:
	var pages: Array[String] = []
	_list(_root, "", pages)
	var index := _read(_root.path_join("index.md"))
	for page in pages:
		var text := _read(_root.path_join(page + ".md"))
		if not text.begins_with("---\n"):
			_wrong("%s has no head with its title" % page)
		if page != "index" and not index.contains("[[%s]]" % page):
			_wrong("%s is not in the index" % page)
		for found in RegEx.create_from_string("\\[\\[([^\\]]+)\\]\\]").search_all(text):
			if not found.get_string(1) in pages:
				_wrong("%s links to %s, which is not there" % [page, found.get_string(1)])
		for found in RegEx.create_from_string("`((?:godot|docs|kb)/[\\w./-]+)`").search_all(text):
			var path := _root.path_join("../..").path_join(found.get_string(1)).simplify_path()
			if not found.get_string(1).contains("build/") and not FileAccess.file_exists(path) and not DirAccess.dir_exists_absolute(path):
				_wrong("%s names %s, which is not there" % [page, found.get_string(1)])


func _list(folder: String, under: String, into: Array[String]) -> void:
	for name in DirAccess.get_directories_at(folder):
		_list(folder.path_join(name), under + name + "/", into)
	for name in DirAccess.get_files_at(folder):
		if name.ends_with(".md"):
			into.append(under + name.get_basename())
