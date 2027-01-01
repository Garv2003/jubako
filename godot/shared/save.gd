extends RefCounted
## Best result per game, kept on the phone.

static var path := "user://scores.cfg"
## Bests to go by instead of the own ones, while a game of another phone opens.
static var pretend := {}


## The whole file. One that cannot be read is replaced by the copy from before.
static func read() -> ConfigFile:
	var file := ConfigFile.new()
	var state := file.load(path)
	if state != OK:
		file = ConfigFile.new()
		if file.load(path + ".bak") != OK:
			file = ConfigFile.new()
	return file


## Writes beside the old file first, so a phone that dies halfway loses nothing.
static func write(file: ConfigFile) -> void:
	if file.save(path + ".new") != OK:
		return
	if ConfigFile.new().load(path) == OK:
		DirAccess.copy_absolute(path, path + ".bak")
	DirAccess.rename_absolute(path + ".new", path)


static func best(game: String) -> int:
	if pretend.has(game):
		return pretend[game]
	return read().get_value("best", game, 0)


## Every best at once, for the menu: {id: best}. Reads the file only once.
static func all() -> Dictionary:
	var file := read()
	var found := {}
	for game in file.get_section_keys("best") if file.has_section("best") else PackedStringArray():
		found[game] = file.get_value("best", game, 0)
	return found


## Stores the score if it beats the best one. Returns the best score.
static func submit(game: String, score: int) -> int:
	var file := read()
	var top: int = maxi(score, file.get_value("best", game, 0))
	file.set_value("best", game, top)
	write(file)
	return top


## Everything kept beside the scores too. For tests, which use a path of their own.
static func wipe() -> void:
	assert(path != "user://scores.cfg")
	if path == "user://scores.cfg":
		return
	for end in ["", ".bak", ".new"]:
		DirAccess.remove_absolute(path + end)
	var folder := path.get_basename() + "_going/"
	for file in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
		DirAccess.remove_absolute(folder + file)
	DirAccess.remove_absolute(folder)
