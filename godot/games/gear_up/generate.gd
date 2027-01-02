extends SceneTree
## Finds the try that works for each box and writes the list for works.gd.
## Run it again after any change to works.gd:
##   godot --headless --path godot -s games/gear_up/generate.gd

const Works := preload("res://games/gear_up/works.gd")
const COUNT := 1000


func _init() -> void:
	var found: PackedStringArray = []
	var slowest := 0
	for level in range(1, COUNT + 1):
		var began := Time.get_ticks_usec()
		found.append(str(Works.search(level, 0)[1]))
		slowest = maxi(slowest, Time.get_ticks_usec() - began)
	var file := FileAccess.open(Works.LIST, FileAccess.WRITE)
	file.store_string(" ".join(found))
	file.close()
	print("%d boxes, the slowest took %.1f ms" % [COUNT, slowest / 1000.0])
	quit()
