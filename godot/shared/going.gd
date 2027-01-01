extends RefCounted
## The unfinished game of each kind, on the phone. resume.gd reads and writes the
## games themselves; this keeps the files whole.
##
## A file is written beside the old one and then takes its place, so a phone that
## dies halfway loses nothing. A file that is damaged, or from another version of
## the app, is thrown away. It never touches the scores.

const Save := preload("res://shared/save.gd")
const Resume := preload("res://shared/resume.gd")

const MAGIC := 0x4A554231
const SHORTEST := 3.0  # seconds of play worth keeping

static var on := false  # only the app itself keeps games, not the tests


static func folder() -> String:
	return Save.path.get_basename() + "_going/"


static func _file(id: String) -> String:
	return folder() + id + ".sav"


static func has(id: String) -> bool:
	return on and FileAccess.file_exists(_file(id))


## Keeps this game. Gives back whether it worked.
static func keep(game: Node) -> bool:
	if not on:
		return false
	var found := Resume.take(game)
	if found.why != "":
		push_warning("%s is not kept: %s" % [game.hud.id, found.why])
		return false
	found.app = _app()
	DirAccess.make_dir_recursive_absolute(folder())
	return _write(_file(game.hud.id), var_to_bytes(found))


## The kept game, or {}. It is taken out of the folder, so a game that cannot be
## opened again does so only once.
static func pull(id: String) -> Dictionary:
	if not has(id):
		return {}
	var found := _read(_file(id))
	forget(id)
	return found if found.get("app") == _app() and found.get("id") == id and found.get("format") == Resume.FORMAT else {}


static func forget(id: String) -> void:
	if has(id):
		DirAccess.remove_absolute(_file(id))


static func _app() -> String:
	return ProjectSettings.get_setting("application/config/version", "")


static func _write(path: String, body: PackedByteArray) -> bool:
	var beside := path + ".new"
	var file := FileAccess.open(beside, FileAccess.WRITE)
	if file == null:
		return false
	var good := file.store_32(MAGIC) and file.store_32(body.size()) and file.store_buffer(body) and file.store_buffer(_sum(body))
	file.flush()
	good = good and file.get_error() == OK
	file.close()
	if not good:
		DirAccess.remove_absolute(beside)
		return false
	return DirAccess.rename_absolute(beside, path) == OK


static func _read(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 40 or file.get_32() != MAGIC:
		return {}
	var size := file.get_32()
	if size != file.get_length() - 40:
		return {}
	var body := file.get_buffer(size)
	if file.get_buffer(32) != _sum(body):
		return {}
	var found: Variant = bytes_to_var(body)  # never makes objects
	return found if found is Dictionary else {}


static func _sum(body: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(body)
	return context.finish()
