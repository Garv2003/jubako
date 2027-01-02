extends "res://tools/fans.gd"
## Sculpts the heads of ten animals, calm and found out, and a tall hat, for One
## Is Lying and Corner the Hare. Needs a window. Made in parts that can run side by
## side, then joined:
##   godot --path godot --position -4000,0 -s tools/heads.gd -- 0 1 2 3
##   godot --headless --path godot -s tools/heads.gd -- join

const KINDS := ["cat", "dog", "rabbit", "pig", "bear", "owl", "frog", "duck", "hat", "lion", "panda"]
const SIDE := 192


func _initialize() -> void:
	await process_frame
	var wanted := OS.get_cmdline_user_args()
	if "join" in wanted:
		# Parts that were not made again stay as they are.
		var sheet := Image.create_empty(SIDE * KINDS.size(), SIDE * 2, false, Image.FORMAT_RGBA8)
		var was := Image.load_from_file("res://shared/people/heads.png")
		was.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(was, Rect2i(Vector2i.ZERO, was.get_size()), Vector2i.ZERO)
		for i in KINDS.size():
			var path := "user://head_%d.png" % i
			if not FileAccess.file_exists(path):
				continue
			sheet.blit_rect(Image.load_from_file(path), Rect2i(0, 0, SIDE, SIDE * 2), Vector2i(SIDE * i, 0))
			DirAccess.remove_absolute(path)
		sheet.fix_alpha_edges()
		sheet.save_png("res://shared/people/heads.png")
		quit()
		return
	var photo := Photo.new(Vector2i(SIDE, SIDE))
	root.add_child(photo)
	for word in wanted:
		var i := int(word)
		var both := Image.create_empty(SIDE, SIDE * 2, false, Image.FORMAT_RGBA8)
		for mood in 2:
			var hat: bool = KINDS[i] == "hat"
			var it: Sculpt = _tall_hat() if hat else call("_" + KINDS[i] + "_head", mood == 1)
			var shot: Image = await photo.take(it.make(), Rect2(-110, -225, 220, 220) if hat else Rect2(-105, -122, 210, 210), true, 0.0, Color.WHITE, 0.0 if hat else 0.24)
			both.blit_rect(shot, Rect2i(0, 0, SIDE, SIDE), Vector2i(0, SIDE * mood))
		both.save_png("user://head_%d.png" % i)
	quit()


func _begin() -> Sculpt:
	var it := Sculpt.new()
	it.want = 16000
	return it


func _fur(deep := 0.006) -> Callable:
	return func(p: Vector3) -> float: return deep * sin(p.y * 62.0 + 4.0 * sin(p.x * 23.0)) * sin(p.x * 48.0 + p.z * 30.0)


## Two eyes that look at us, or lids cast down and brows that plead.
func _eyes(it: Sculpt, at: Vector3, size: float, sorry: bool, white := 0.98) -> void:
	var fine := Clay.new()
	for side: float in [-1.0, 1.0]:
		var spot := Vector3(side * at.x, at.y, at.z - (0.034 if sorry else 0.0))
		if sorry:
			fine.pill(spot + Vector3(-size, 0.0, 0), spot + Vector3(0, -size * 0.45, -0.012), 0.011, grey(0.05, PLAIN))
			fine.pill(spot + Vector3(0, -size * 0.45, -0.012), spot + Vector3(size, 0.0, 0), 0.011, grey(0.05, PLAIN))
			fine.pill(spot + Vector3(side * -size * 0.9, size * 2.0, 0.0), spot + Vector3(side * size * 0.9, size * 1.35, 0.01), 0.012, grey(0.07, PLAIN))
		else:
			fine.ball(spot, Vector3(size, size * 1.08, size * 0.6), grey(white, SHINY))
			fine.ball(spot + Vector3(-side * size * 0.12, 0, -size * 0.36), Vector3(size * 0.62, size * 0.74, size * 0.40), grey(0.03, SHINY))
			fine.ball(spot + Vector3(-size * 0.25, size * 0.34, -size * 0.74), Vector3.ONE * size * 0.19, Color(1, 1, 1, SHINY))
	it.stick(fine, [])


## A curve up or down; `cat` for the kind with a fold under the nose.
func _mouth(it: Sculpt, at: Vector3, wide: float, sorry: bool, cat := false) -> void:
	var fine := Clay.new()
	for side: float in [-1.0, 1.0]:
		var was := at
		for k in range(1, 6):
			var part := k / 5.0
			var lift := -0.42 * part * part if sorry else -0.45 * sin(part * PI) + 0.10 * part if cat else 0.48 * part * part
			var next := at + Vector3(side * wide * part, wide * lift, 0.034 * part * part)
			fine.pill(was, next, 0.009, grey(0.06, PLAIN))
			was = next
	it.stick(fine, [])


func _nose(it: Sculpt, at: Vector3, half: Vector3, tone := 0.05) -> void:
	var fine := Clay.new()
	fine.ball(at, half, grey(tone, SHINY))
	fine.ball(at + Vector3(-half.x * 0.3, half.y * 0.45, -half.z * 0.8), Vector3(half.x * 0.28, half.y * 0.2, 0.008), grey(0.9, SHINY))
	it.stick(fine, [])


func _cat_head(sorry: bool) -> Sculpt:
	var it := _begin()
	var coat := it.layer(grey(0.74, PLAIN), 0.017, [], _fur())
	coat.egg(Vector3.ZERO, Vector3(0.335, 0.285, 0.290))
	coat.egg(Vector3(0.17, -0.09, -0.10), Vector3(0.150, 0.130, 0.150), 0.04).both()
	coat.limb(Vector3(0.20, 0.18, 0.0), Vector3(0.285, 0.43, 0.0), 0.120, 0.022, 0.03).both()
	coat.egg(Vector3(0.240, 0.290, -0.085), Vector3(0.050, 0.095, 0.045), 0.01).cut()
	coat.egg(Vector3(-0.240, 0.290, -0.085), Vector3(0.050, 0.095, 0.045), 0.01).cut()
	# Stripes lie a little over the fur.
	var bars := it.layer(grey(0.45, PLAIN), 0.015)
	for x: float in [-0.075, 0.0, 0.075]:
		bars.limb(Vector3(x, 0.265, -0.135), Vector3(x * 0.8, 0.150, -0.252), 0.020, 0.012)
	for y: float in [0.02, -0.06]:
		bars.limb(Vector3(0.330, y, -0.06), Vector3(0.245, y - 0.01, -0.205), 0.018, 0.009).both()
	var pale := it.layer(grey(0.94, PLAIN), 0.014)
	pale.egg(Vector3(0.062, -0.105, -0.265), Vector3(0.088, 0.066, 0.070), 0.015).both()
	pale.egg(Vector3(0, -0.175, -0.225), Vector3(0.075, 0.050, 0.070), 0.015)
	_nose(it, Vector3(0, -0.060, -0.330), Vector3(0.034, 0.024, 0.020), 0.22)
	_eyes(it, Vector3(0.135, 0.040, -0.258), 0.062, sorry, 0.86)
	_mouth(it, Vector3(0, -0.120, -0.340), 0.080, sorry, true)
	var hairs := Clay.new()
	for side: float in [-1.0, 1.0]:
		for lift: float in [-0.05, 0.0, 0.05]:
			hairs.pill(Vector3(side * 0.12, -0.10 + lift * 0.3, -0.325), Vector3(side * 0.42, -0.10 + lift, -0.27), 0.006, grey(0.95, PLAIN))
	it.stick(hairs, [])
	return it


func _dog_head(sorry: bool) -> Sculpt:
	var it := _begin()
	var coat := it.layer(grey(0.64, PLAIN), 0.017, [], _fur(0.005))
	coat.egg(Vector3(0, 0.02, 0), Vector3(0.310, 0.300, 0.290))
	coat.limb(Vector3(0.24, 0.20, 0.02), Vector3(0.37, 0.10, -0.03), 0.100, 0.100, 0.03).both()
	coat.limb(Vector3(0.37, 0.10, -0.03), Vector3(0.385, -0.17, -0.06), 0.100, 0.075, 0.02).both()
	var pale := it.layer(grey(0.94, PLAIN), 0.016, [], _fur(0.005))
	pale.limb(Vector3(0, 0.285, -0.120), Vector3(0, 0.05, -0.265), 0.045, 0.075, 0.03)
	pale.egg(Vector3(0, -0.085, -0.270), Vector3(0.165, 0.120, 0.160), 0.05)
	pale.egg(Vector3(0.075, -0.125, -0.325), Vector3(0.085, 0.066, 0.090), 0.03).both()
	_nose(it, Vector3(0, -0.035, -0.425), Vector3(0.060, 0.044, 0.036))
	_eyes(it, Vector3(0.128, 0.075, -0.262), 0.054, sorry)
	_mouth(it, Vector3(0, -0.125, -0.425), 0.085, sorry)
	return it


func _rabbit_head(sorry: bool) -> Sculpt:
	var it := _begin()
	var coat := it.layer(grey(0.92, PLAIN), 0.017, [], _fur())
	coat.egg(Vector3(0, -0.10, 0), Vector3(0.265, 0.250, 0.260))
	coat.egg(Vector3(0.13, -0.17, -0.12), Vector3(0.135, 0.110, 0.130), 0.04).both()
	coat.limb(Vector3(0.155, 0.08, 0.02), Vector3(0.215, 0.27, 0.03), 0.070, 0.088, 0.03).both()
	coat.limb(Vector3(0.215, 0.27, 0.03), Vector3(0.245, 0.46, 0.05), 0.088, 0.045, 0.03).both()
	var within := it.layer(grey(0.52, PLAIN), 0.014)
	within.limb(Vector3(0.205, 0.25, -0.058), Vector3(0.236, 0.42, -0.012), 0.032, 0.030).both()
	it.layer(grey(0.97, PLAIN), 0.014).egg(Vector3(0.050, -0.170, -0.240), Vector3(0.070, 0.055, 0.055), 0.012).both()
	_nose(it, Vector3(0, -0.125, -0.292), Vector3(0.032, 0.022, 0.018), 0.30)
	_eyes(it, Vector3(0.128, -0.030, -0.222), 0.056, sorry, 0.60)
	_mouth(it, Vector3(0, -0.175, -0.298), 0.060, sorry, true)
	var teeth := Clay.new()
	for side: float in [-0.017, 0.017]:
		teeth.box(Vector3(side, -0.226, -0.274), Vector3(0.030, 0.058, 0.014), 0.0, grey(1.0, SHINY))
	it.stick(teeth, [])
	return it


func _pig_head(sorry: bool) -> Sculpt:
	var it := _begin()
	var skin := it.layer(grey(0.80, PLAIN), 0.017)
	skin.egg(Vector3.ZERO, Vector3(0.330, 0.290, 0.290))
	skin.egg(Vector3(0.16, -0.12, -0.09), Vector3(0.150, 0.130, 0.140), 0.05).both()
	skin.limb(Vector3(0.20, 0.20, -0.04), Vector3(0.325, 0.345, -0.10), 0.095, 0.050, 0.03).both()
	skin.limb(Vector3(0.325, 0.345, -0.10), Vector3(0.315, 0.235, -0.215), 0.052, 0.018, 0.02).both()
	var snout := it.layer(grey(0.62, PLAIN), 0.014)
	snout.limb(Vector3(0, -0.055, -0.24), Vector3(0, -0.055, -0.375), 0.120, 0.112, 0.01)
	snout.block(Vector3(0, -0.055, -0.475), Vector3(0.2, 0.2, 0.085), 0.0, 0.012).cut()
	var fine := Clay.new()
	for side: float in [-1.0, 1.0]:
		fine.ball(Vector3(side * 0.044, -0.050, -0.388), Vector3(0.022, 0.036, 0.012), grey(0.06, PLAIN))
	it.stick(fine, [])
	_eyes(it, Vector3(0.140, 0.090, -0.255), 0.046, sorry)
	_mouth(it, Vector3(0, -0.195, -0.272), 0.085, sorry)
	return it


func _bear_head(sorry: bool) -> Sculpt:
	var it := _begin()
	var coat := it.layer(grey(0.84, PLAIN), 0.017, [], _fur(0.006))
	coat.egg(Vector3.ZERO, Vector3(0.340, 0.305, 0.300))
	coat.egg(Vector3(0.245, 0.245, 0.02), Vector3(0.115, 0.115, 0.070), 0.03).both()
	var pale := it.layer(grey(0.90, PLAIN), 0.014, [], _fur(0.004))
	pale.egg(Vector3(0, -0.095, -0.255), Vector3(0.160, 0.122, 0.140))
	pale.egg(Vector3(0.245, 0.245, -0.045), Vector3(0.068, 0.068, 0.030)).both()
	_nose(it, Vector3(0, -0.035, -0.385), Vector3(0.062, 0.044, 0.034))
	_eyes(it, Vector3(0.130, 0.070, -0.272), 0.044, sorry)
	_mouth(it, Vector3(0, -0.125, -0.392), 0.075, sorry)
	return it


func _owl_head(sorry: bool) -> Sculpt:
	var it := _begin()
	var down := func(p: Vector3) -> float: return 0.010 * sin(p.y * 55.0 + 2.0 * absf(sin(p.x * 22.0))) * sin(p.x * 30.0)
	var coat := it.layer(grey(0.70, PLAIN), 0.017, [], down)
	coat.egg(Vector3(0, -0.02, 0), Vector3(0.335, 0.300, 0.280))
	coat.limb(Vector3(0.17, 0.20, -0.06), Vector3(0.315, 0.390, -0.06), 0.085, 0.014, 0.04).both()
	# Two bowls of stiff feathers round the eyes.
	var rays := func(p: Vector3) -> float: return 0.006 * sin(atan2(p.y - 0.03, absf(p.x) - 0.135) * 22.0)
	var bowl := it.layer(grey(0.86, PLAIN), 0.014, [], rays)
	bowl.egg(Vector3(0.135, 0.025, -0.205), Vector3(0.155, 0.160, 0.085), 0.01).both()
	_eyes(it, Vector3(0.130, 0.030, -0.282), 0.082, sorry, 0.95)
	var beak := it.layer(grey(0.20, SHINY), 0.012)
	beak.limb(Vector3(0, -0.020, -0.290), Vector3(0, -0.125, -0.330), 0.040, 0.010)
	return it


func _frog_head(sorry: bool) -> Sculpt:
	var it := _begin()
	var wet := it.layer(grey(0.74, SHINY), 0.017)
	wet.egg(Vector3(0, -0.06, 0), Vector3(0.385, 0.235, 0.300))
	wet.egg(Vector3(0.190, 0.165, -0.075), Vector3(0.130, 0.130, 0.125), 0.04).both()
	var throat := it.layer(grey(0.88, PLAIN), 0.015)
	throat.egg(Vector3(0, -0.150, -0.060), Vector3(0.315, 0.158, 0.262))
	var fine := Clay.new()
	for side: float in [-1.0, 1.0]:
		fine.ball(Vector3(side * 0.040, 0.020, -0.302), Vector3(0.011, 0.015, 0.010), grey(0.06, PLAIN))
		for k in 5:
			var lift := (-0.010 if sorry else 0.012) * k * k * 0.5
			var at := Vector3(side * 0.066 * k, -0.105 + lift, -0.314 + 0.0068 * k * k)
			var next := Vector3(side * 0.066 * (k + 1), -0.105 + (-0.010 if sorry else 0.012) * (k + 1) * (k + 1) * 0.5, -0.314 + 0.0068 * (k + 1) * (k + 1))
			fine.pill(at, next, 0.010, grey(0.05, PLAIN))
	it.stick(fine, [])
	_eyes(it, Vector3(0.190, 0.180, -0.178), 0.068, sorry, 0.95)
	return it


func _duck_head(sorry: bool) -> Sculpt:
	var it := _begin()
	var down := it.layer(grey(0.94, PLAIN), 0.017, [], _fur(0.005))
	down.egg(Vector3(0, 0.02, 0), Vector3(0.285, 0.295, 0.275))
	down.egg(Vector3(0.13, -0.09, -0.07), Vector3(0.140, 0.120, 0.140), 0.05).both()
	for lean: float in [-0.10, 0.0, 0.10]:
		down.limb(Vector3(lean * 0.3, 0.29, 0.02), Vector3(lean, 0.43, 0.06), 0.030, 0.014, 0.02)
	var bill := it.layer(grey(0.66, SHINY), 0.013)
	bill.egg(Vector3(0, -0.065, -0.330), Vector3(0.155, 0.036, 0.155))
	bill.egg(Vector3(0, -0.035, -0.265), Vector3(0.085, 0.052, 0.080), 0.03)
	bill.egg(Vector3(0, -0.118 if sorry else -0.130, -0.290), Vector3(0.118, 0.026, 0.120))
	_eyes(it, Vector3(0.125, 0.095, -0.240), 0.050, sorry, 0.62)
	return it


func _lion_head(sorry: bool) -> Sculpt:
	var it := _begin()
	var mane := it.layer(grey(0.44, PLAIN), 0.017, [], func(p: Vector3) -> float: return 0.020 * sin(atan2(p.y, p.x) * 17.0 + 2.0 * sin(p.length() * 24.0)))
	mane.egg(Vector3(0, 0.0, 0.07), Vector3(0.430, 0.415, 0.235))
	var coat := it.layer(grey(0.80, PLAIN), 0.017, [], _fur(0.004))
	coat.egg(Vector3(0, -0.02, -0.06), Vector3(0.275, 0.262, 0.245))
	coat.egg(Vector3(0.245, 0.235, -0.110), Vector3(0.082, 0.082, 0.050), 0.02).both()
	var pale := it.layer(grey(0.95, PLAIN), 0.014)
	pale.egg(Vector3(0.060, -0.135, -0.290), Vector3(0.090, 0.072, 0.075), 0.02).both()
	pale.egg(Vector3(0, -0.205, -0.250), Vector3(0.080, 0.060, 0.070), 0.02)
	_nose(it, Vector3(0, -0.070, -0.358), Vector3(0.050, 0.034, 0.026), 0.12)
	_eyes(it, Vector3(0.112, 0.045, -0.276), 0.046, sorry)
	_mouth(it, Vector3(0, -0.145, -0.368), 0.080, sorry, true)
	return it


func _panda_head(sorry: bool) -> Sculpt:
	var it := _begin()
	var coat := it.layer(grey(0.94, PLAIN), 0.017, [], _fur(0.006))
	coat.egg(Vector3.ZERO, Vector3(0.345, 0.295, 0.290))
	var dark := it.layer(grey(0.30, PLAIN), 0.015, [], _fur(0.004))
	dark.egg(Vector3(0.250, 0.250, 0.02), Vector3(0.110, 0.110, 0.070)).both()
	dark.egg(Vector3(0.140, 0.035, -0.222), Vector3(0.088, 0.105, 0.065)).both()
	var pale := it.layer(grey(0.98, PLAIN), 0.014)
	pale.egg(Vector3(0, -0.110, -0.250), Vector3(0.120, 0.088, 0.100))
	_nose(it, Vector3(0, -0.065, -0.345), Vector3(0.048, 0.032, 0.026))
	_eyes(it, Vector3(0.130, 0.045, -0.284), 0.044, sorry)
	_mouth(it, Vector3(0, -0.125, -0.350), 0.060, sorry)
	return it
