extends "res://tools/people.gd"
## Sculpts animals and takes their pictures for flat games. Needs a window:
##   godot --path godot --position -4000,0 -s tools/animals.gd [-- sheep dog bird]
## A sheep takes long: make its frames one by one with --only=0 to 3, which go to
## the user folder, and join them with `-- join sheep`.

const Photo := preload("res://tools/photo.gd")
## Where the pictures go, and how many frames there are.
const FILES := {
	"sheep": ["res://games/follow_that/sheep.png", 4],
	"dog": ["res://games/follow_that/dog.png", 3],
	"bird": ["res://games/heavy_feather/bird.png", 4],
}


func _initialize() -> void:
	await process_frame
	var wanted := OS.get_cmdline_user_args()
	if "join" in wanted:
		for who: String in FILES:
			if who in wanted:
				_join(who, FILES[who][0], FILES[who][1])
		quit()
		return
	if wanted.is_empty() or "sheep" in wanted:
		await _sheet("res://games/follow_that/sheep.png", 192, 4, func(i: int) -> Sculpt: return sheep(i), Rect2(-150, -305, 340, 340), -PI / 2.0 + PI - 0.5)
	if wanted.is_empty() or "dog" in wanted:
		await _sheet("res://games/follow_that/dog.png", 192, 3, func(i: int) -> Sculpt: return dog(i), Rect2(-150, -345, 300, 300), 0.28)
	if wanted.is_empty() or "bird" in wanted:
		await _sheet("res://games/heavy_feather/bird.png", 192, 4, func(i: int) -> Sculpt: return bird(i), Rect2(-190, -190, 380, 380), -PI / 2.0 + PI - 0.35)
	quit()


func _join(who: String, path: String, count: int) -> void:
	var sheet: Image
	for i in count:
		var one := Image.load_from_file(OS.get_user_data_dir() + "/%s_%d.png" % [who, i])
		if sheet == null:
			sheet = Image.create_empty(one.get_width(), one.get_height(), false, Image.FORMAT_RGBA8)
		var wide := one.get_width() / count
		sheet.blit_rect(one, Rect2i(wide * i, 0, wide, one.get_height()), Vector2i(wide * i, 0))
		DirAccess.remove_absolute(OS.get_user_data_dir() + "/%s_%d.png" % [who, i])
	sheet.save_png(path)


## With `--only=2` just that frame is made anew, so frames can be made side by side.
func _sheet(path: String, cell: int, count: int, make: Callable, box: Rect2, turn: float) -> void:
	var only := -1
	for word in OS.get_cmdline_user_args():
		if word.begins_with("--only="):
			only = int(word.trim_prefix("--only="))
	var photo := Photo.new(Vector2i(cell, cell))
	root.add_child(photo)
	var sheet := Image.create_empty(cell * count, cell * 2, false, Image.FORMAT_RGBA8)
	for i in count:
		if only >= 0 and i != only:
			continue
		var it: Sculpt = make.call(i)
		var shots: Array[Image] = await photo.take_two(it.make(), box, turn)
		if "sheep" in path:
			# Most of them wear no scarf.
			shots[0] = await photo.take(sheep(i, false).make(), box, true, 0.0, Color.WHITE, turn)
		for row in 2:
			sheet.blit_rect(shots[row], Rect2i(0, 0, cell, cell), Vector2i(cell * i, cell * row))
	sheet.fix_alpha_edges()
	sheet.save_png(path if only < 0 else OS.get_user_data_dir() + "/%s_%d.png" % [path.get_file().get_basename(), only])
	photo.free()


## A sheep in four steps of its walk, with a scarf.
func sheep(step: int, dressed := true) -> Sculpt:
	var it := Sculpt.new()
	it.want = 24000
	var curls := func(p: Vector3) -> float:
		return 0.020 * (sin(p.x * 34.0 + 2.0 * sin(p.y * 17.0)) * sin(p.y * 31.0 + 1.5 * sin(p.z * 19.0)) * sin(p.z * 33.0 + 2.0 * sin(p.x * 15.0)))
	var wool := it.layer(grey(0.93, PLAIN), 0.022, [], curls)
	wool.egg(Vector3(0, 0.78, 0.08), Vector3(0.34, 0.33, 0.50))
	wool.egg(Vector3(0, 0.84, -0.22), Vector3(0.30, 0.31, 0.27), 0.05)
	wool.egg(Vector3(0, 0.98, -0.44), Vector3(0.19, 0.20, 0.18), 0.05)
	wool.egg(Vector3(0, 0.82, 0.60), Vector3(0.08, 0.12, 0.09), 0.03)
	wool.egg(Vector3(0, 1.26, -0.56), Vector3(0.145, 0.085, 0.14), 0.02)
	var skin := it.layer(grey(0.62, PLAIN), 0.014)
	skin.egg(Vector3(0, 1.13, -0.62), Vector3(0.130, 0.150, 0.150))
	skin.limb(Vector3(0, 1.10, -0.68), Vector3(0, 1.00, -0.84), 0.105, 0.078, 0.05)
	skin.egg(Vector3(0.185, 1.17, -0.55), Vector3(0.105, 0.040, 0.060), 0.03).both()
	var shift := [0.0, 0.10, 0.0, -0.10]
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			var go: float = shift[step] * side * end
			var lift := 0.05 if go < 0.0 else 0.0
			var knee := Vector3(side * 0.17, 0.30 + lift, 0.10 + end * 0.27 + go * 0.5)
			skin.limb(Vector3(side * 0.17, 0.55, 0.10 + end * 0.27), knee, 0.068, 0.046, 0.02)
			skin.limb(knee, Vector3(side * 0.17, 0.08 + lift, 0.10 + end * 0.27 + go), 0.046, 0.042, 0.01)
			it.layer(grey(0.12, SHINY), 0.014).egg(Vector3(side * 0.17, 0.045 + lift, 0.085 + end * 0.27 + go), Vector3(0.056, 0.050, 0.066))
	var fine := Clay.new()
	for side: float in [-1.0, 1.0]:
		fine.ball(Vector3(side * 0.108, 1.175, -0.690), Vector3(0.050, 0.058, 0.060), grey(0.98, SHINY))
		fine.ball(Vector3(side * 0.134, 1.172, -0.712), Vector3(0.032, 0.040, 0.040), grey(0.03, SHINY))
		fine.ball(Vector3(side * 0.030, 1.02, -0.905), Vector3(0.011, 0.014, 0.010), grey(0.08, SHINY))
	it.stick(fine, [])
	if not dressed:
		return it
	var folds := func(p: Vector3) -> float: return 0.006 * sin(p.y * 70.0 + p.x * 12.0)
	var scarf := it.layer(Color.WHITE, 0.016, [], folds)
	scarf.egg(Vector3(0, 0.99, -0.50), Vector3(0.235, 0.075, 0.215))
	scarf.limb(Vector3(0.15, 0.98, -0.66), Vector3(0.19, 0.66, -0.60), 0.062, 0.072, 0.02)
	return it


## The bust of a sheepdog: awake, asleep, barking.
func dog(mood: int) -> Sculpt:
	var it := Sculpt.new()
	it.want = 20000
	var fur := func(p: Vector3) -> float:
		return 0.007 * sin(p.y * 62.0 + 4.0 * sin(p.x * 23.0)) * sin(p.x * 48.0 + p.z * 30.0)
	var low := -0.10 if mood == 1 else 0.0
	var black := it.layer(grey(0.46, PLAIN), 0.016, [], fur)
	black.egg(Vector3(0, 0.34, 0.10), Vector3(0.46, 0.52, 0.34))
	black.egg(Vector3(0, 1.14 + low, 0), Vector3(0.37, 0.33, 0.34), 0.06)
	for side: float in [-1.0, 1.0]:
		# One ear stands, the other has fallen over.
		if side > 0.0 or mood == 1:
			black.limb(Vector3(side * 0.25, 1.38 + low, 0.02), Vector3(side * 0.43, 1.32 + low, -0.06), 0.12, 0.085, 0.04)
			black.limb(Vector3(side * 0.43, 1.32 + low, -0.06), Vector3(side * 0.48, 1.10 + low, -0.12), 0.085, 0.035, 0.03)
		else:
			black.limb(Vector3(side * 0.24, 1.38 + low, 0.02), Vector3(side * 0.34, 1.70 + low, 0.02), 0.13, 0.03, 0.04)
	var white := it.layer(grey(0.95, PLAIN), 0.016, [], fur)
	white.egg(Vector3(0, 0.50, -0.10), Vector3(0.27, 0.42, 0.24))
	white.limb(Vector3(0, 1.42 + low, -0.20), Vector3(0, 1.16 + low, -0.34), 0.055, 0.10, 0.03)
	white.egg(Vector3(0, 1.03 + low, -0.34), Vector3(0.200, 0.150, 0.190), 0.05)
	white.egg(Vector3(0.10, 0.98 + low, -0.40), Vector3(0.105, 0.085, 0.120), 0.04).both()
	var fine := Clay.new()
	if mood == 2:
		it.layer(grey(0.95, PLAIN), 0.016, [], fur).egg(Vector3(0, 0.82, -0.36), Vector3(0.120, 0.055, 0.130))
		it.layer(grey(0.07, PLAIN), 0.014).egg(Vector3(0, 0.90, -0.40), Vector3(0.100, 0.075, 0.110))
		it.layer(grey(0.60, SHINY), 0.014).egg(Vector3(0, 0.872, -0.47), Vector3(0.060, 0.025, 0.080))
	else:
		for side: float in [-1.0, 1.0]:
			fine.pill(Vector3(0, 0.935 + low, -0.535), Vector3(side * 0.09, 0.895 + low, -0.505), 0.009, grey(0.10, PLAIN))
	fine.ball(Vector3(0, 1.07 + low, -0.535), Vector3(0.070, 0.050, 0.045), grey(0.05, SHINY))
	fine.ball(Vector3(-0.020, 1.095 + low, -0.570), Vector3(0.018, 0.010, 0.010), grey(0.85, SHINY))
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * 0.155, 1.215 + low, -0.298)
		if mood == 1:
			fine.pill(at + Vector3(-0.055, 0, 0), at + Vector3(0.055, -0.012, 0), 0.012, grey(0.85, PLAIN))
		else:
			fine.ball(at, Vector3(0.062, 0.062, 0.040), grey(0.98, SHINY))
			fine.ball(at + Vector3(-side * 0.008, 0, -0.022), Vector3(0.040, 0.044, 0.026), grey(0.03, SHINY))
			fine.ball(at + Vector3(-0.014, 0.020, -0.046), Vector3(0.012, 0.012, 0.006), Color(1, 1, 1, SHINY))
	it.stick(fine, [])
	return it


## A small round bird: wings up, level, down, and folded for the dive.
func bird(pose: int) -> Sculpt:
	var it := Sculpt.new()
	it.want = 20000
	var down := func(p: Vector3) -> float:
		return 0.006 * sin(p.z * 46.0 + 3.0 * sin(p.x * 21.0)) * sin(p.y * 40.0)
	var coat := it.layer(Color.WHITE, 0.016, [], down)
	coat.egg(Vector3(0, 0, 0.05), Vector3(0.40, 0.38, 0.48))
	coat.egg(Vector3(0, 0.15, -0.25), Vector3(0.30, 0.29, 0.29), 0.08)
	coat.limb(Vector3(0, 0.05, 0.42), Vector3(0, 0.12, 0.86), 0.13, 0.07, 0.05)
	coat.limb(Vector3(0, 0.42, -0.24), Vector3(0, 0.56, -0.08), 0.05, 0.018, 0.03)
	var pale := it.layer(grey(0.95, PLAIN), 0.016, [], down)
	pale.egg(Vector3(0, -0.10, -0.05), Vector3(0.330, 0.300, 0.420))
	pale.egg(Vector3(0.14, 0.10, -0.36), Vector3(0.130, 0.120, 0.140), 0.03).both()
	var feathers := func(p: Vector3) -> float: return 0.011 * sin(p.z * 52.0)
	var high: float = [0.62, 0.10, -0.42, 0.02][pose]
	for side: float in [-1.0, 1.0]:
		var root_at := Vector3(side * 0.32, 0.10, 0.02)
		if pose == 3:
			it.layer(grey(0.52, PLAIN), 0.015, [], feathers).egg(Vector3(side * 0.375, 0.06, 0.22), Vector3(0.060, 0.17, 0.42))
			continue
		var wing := it.layer(grey(0.52, PLAIN), 0.015, [], feathers)
		for k in 6:
			# Feathers like a hand, the longest in the middle.
			var back := 0.06 + k * 0.10
			var long: float = [0.62, 0.72, 0.74, 0.68, 0.55, 0.40][k]
			wing.limb(root_at + Vector3(0, 0, k * 0.055), root_at + Vector3(side * long, high * long * 1.4, back * 1.35), 0.070, 0.036, 0.03)
	var beak := it.layer(grey(0.62, SHINY), 0.012)
	beak.limb(Vector3(0, 0.13, -0.50), Vector3(0, 0.07, -0.72), 0.075, 0.016, 0.01)
	var fine := Clay.new()
	for side: float in [-1.0, 1.0]:
		fine.ball(Vector3(side * 0.205, 0.215, -0.430), Vector3(0.070, 0.074, 0.050), grey(0.99, SHINY))
		fine.ball(Vector3(side * 0.226, 0.215, -0.458), Vector3(0.044, 0.050, 0.034), grey(0.03, SHINY))
		fine.ball(Vector3(side * 0.240, 0.238, -0.486), Vector3(0.014, 0.014, 0.008), Color(1, 1, 1, SHINY))
	it.stick(fine, [])
	return it
