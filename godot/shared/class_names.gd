extends RefCounted
## Names for the classes in our files, so shared/resume.gd can write down what
## kind of thing it kept and make one again.

## The parts every game has around it, which look after themselves.
static func skipped(script: Script) -> bool:
	return script.resource_path.get_file() in [
		"hud.gd", "sfx.gd", "fx.gd", "sheet.gd", "ghost.gd", "lamp_stage.gd", "place.gd"]


## "res://a.gd" or "res://a.gd::Inner", or "" if there is no way to find it again.
static func name_of(script: Script) -> String:
	if script == null:
		return ""
	if script.resource_path != "" and not "::" in script.resource_path:
		return script.resource_path
	return _inner.get(script, "")


static func script_of(name: String) -> Script:
	var parts := name.split("::")
	if not (parts[0].begins_with("res://games/") or parts[0].begins_with("res://shared/")) or ".." in parts[0] or not ResourceLoader.exists(parts[0]):
		return null
	var found: Script = load(parts[0])
	return found if parts.size() == 1 else found.get_script_constant_map().get(parts[1]) as Script


static var _inner := {}  # class inside a file -> its name


## Learns the names of the classes inside the files this game uses.
static func learn(script: Script, seen := {}) -> void:
	if script == null or seen.has(script):
		return
	seen[script] = true
	var inside := script.get_script_constant_map()
	for name: String in inside:
		if not inside[name] is Script:
			continue
		var found: Script = inside[name]
		if found.resource_path == "" or "::" in found.resource_path:
			if script.resource_path != "" and not "::" in script.resource_path:
				_inner[found] = script.resource_path + "::" + name
		else:
			learn(found, seen)
	learn(script.get_base_script(), seen)


## What of a node on the screen can change while playing.
static func shown(node: Node) -> Array:
	if node is Camera3D:
		return ["transform", "size", "fov"]
	if node is Node3D:
		return ["visible", "transform"]
	if node is Node2D:
		return ["visible", "modulate", "transform"]
	if node is Button:
		return ["visible", "modulate", "disabled", "text", "position", "size"]
	if node is Label:
		return ["visible", "modulate", "text", "position", "size"]
	return ["visible", "modulate", "position", "size"] if node is Control else []
