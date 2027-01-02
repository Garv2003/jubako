extends "res://tools/heads.gd"
## Sculpts the owl of When It Looks, without its eyes, and the four animals that
## creep up to it on all fours. Needs no window:
##   godot --headless --path godot -s tools/yard.gd [-- owl body 0 1 2 3]

const TO := "res://games/when_it_looks/"


func _initialize() -> void:
	await process_frame
	var wanted := OS.get_cmdline_user_args()
	for word in wanted if not wanted.is_empty() else PackedStringArray(["owl", "body", "0", "1", "2", "3"]):
		var it: Sculpt
		match word:
			"owl":
				it = _bare_owl()
			"body":
				it = _perched()
			_:
				it = _creeping(int(word))
		ResourceSaver.save(it.make(), TO + ("creeper%s.res" % word if word.is_valid_int() else word + ".res"), ResourceSaver.FLAG_COMPRESS)
	quit()


func _down(deep := 0.010) -> Callable:
	return func(p: Vector3) -> float: return deep * sin(p.y * 55.0 + 2.0 * absf(sin(p.x * 22.0))) * sin(p.x * 30.0)


func _bare_owl() -> Sculpt:
	var it := Sculpt.new()
	it.want = 9000
	var coat := it.layer(grey(0.62, PLAIN), 0.017, [], _down())
	coat.egg(Vector3(0, -0.02, 0), Vector3(0.335, 0.300, 0.280))
	coat.limb(Vector3(0.17, 0.20, -0.06), Vector3(0.315, 0.390, -0.06), 0.085, 0.014, 0.04).both()
	# Stiff feathers stand in a ring round each eye, and meet over the beak.
	var rays := func(p: Vector3) -> float: return 0.007 * sin(atan2(p.y - 0.03, absf(p.x) - 0.135) * 24.0)
	var bowl := it.layer(grey(0.88, PLAIN), 0.013, [], rays)
	bowl.egg(Vector3(0.135, 0.025, -0.205), Vector3(0.160, 0.165, 0.085), 0.01).both()
	var brow := it.layer(grey(0.30, PLAIN), 0.013, [], _down(0.006))
	brow.limb(Vector3(0.020, 0.075, -0.290), Vector3(0.200, 0.215, -0.215), 0.016, 0.030).both()
	var beak := it.layer(grey(0.16, SHINY), 0.011)
	beak.limb(Vector3(0, -0.015, -0.285), Vector3(0, -0.120, -0.330), 0.036, 0.010, 0.01)
	return it


## Upright, wings folded, on two feet with claws.
func _perched() -> Sculpt:
	var it := Sculpt.new()
	it.want = 7000
	var coat := it.layer(grey(0.60, PLAIN), 0.020, [], _down(0.012))
	coat.egg(Vector3(0, 0.0, 0), Vector3(0.300, 0.360, 0.270))
	var breast := it.layer(grey(0.86, PLAIN), 0.018, [], _down(0.014))
	breast.egg(Vector3(0, 0.0, -0.075), Vector3(0.215, 0.300, 0.220))
	var wing := it.layer(grey(0.40, PLAIN), 0.018, [], func(p: Vector3) -> float: return 0.012 * sin(p.y * 48.0 + absf(p.z) * 20.0))
	wing.egg(Vector3(0.270, -0.02, 0.05), Vector3(0.085, 0.330, 0.210), 0.02).both()
	var feet := it.layer(grey(0.20, SHINY), 0.014)
	for x: float in [0.07, 0.13, 0.19]:
		feet.limb(Vector3(0.13, -0.335, -0.10), Vector3(x, -0.365, -0.27), 0.030, 0.016, 0.01).both()
	return it


## The head of a player with a long low body behind it.
func _creeping(who: int) -> Sculpt:
	var it := [_cat_head, _rabbit_head, _bear_head, _duck_head][who].call(false) as Sculpt
	it.want = 9000
	var tone: float = [0.74, 0.92, 0.84, 0.93][who]
	var coat := it.layer(grey(tone, PLAIN), 0.018, [], _fur())
	coat.limb(Vector3(0, -0.16, 0.24), Vector3(0, -0.13, 0.66), 0.190, 0.235, 0.05)
	if who == 3:
		# A duck: wings at the sides, a tail that turns up, broad feet.
		coat.limb(Vector3(0, -0.10, 0.80), Vector3(0, 0.08, 1.00), 0.120, 0.030, 0.06)
		var wing := it.layer(grey(0.72, PLAIN), 0.016, [], _fur(0.008))
		wing.egg(Vector3(0.215, -0.10, 0.58), Vector3(0.060, 0.130, 0.260), 0.02).both()
		var feet := it.layer(grey(0.30, SHINY), 0.016)
		feet.egg(Vector3(0.15, -0.385, 0.42), Vector3(0.100, 0.026, 0.140), 0.02).both()
		feet.limb(Vector3(0.13, -0.26, 0.56), Vector3(0.14, -0.38, 0.50), 0.030, 0.030, 0.01).both()
		return it
	coat.limb(Vector3(0.12, -0.20, 0.28), Vector3(0.17, -0.355, 0.10), 0.085, 0.062, 0.03).both()
	coat.egg(Vector3(0.17, -0.365, 0.05), Vector3(0.072, 0.048, 0.100), 0.03).both()
	coat.egg(Vector3(0.18, -0.20, 0.72), Vector3(0.110, 0.170, 0.170), 0.03).both()
	coat.egg(Vector3(0.20, -0.365, 0.66), Vector3(0.072, 0.048, 0.120), 0.03).both()
	match who:
		0:
			coat.limb(Vector3(0, -0.06, 0.86), Vector3(0.10, 0.10, 1.10), 0.048, 0.044, 0.03)
			coat.limb(Vector3(0.10, 0.10, 1.10), Vector3(0.02, 0.34, 1.18), 0.044, 0.034, 0.03)
			var bars := it.layer(grey(0.45, PLAIN), 0.016)
			for z: float in [0.42, 0.56, 0.70]:
				bars.limb(Vector3(-0.13, 0.045, z), Vector3(0.13, 0.045, z), 0.026, 0.026, 0.0)
				bars.limb(Vector3(0, 0.082, z), Vector3(0.15, 0.020, z), 0.024, 0.016, 0.02).both()
		1:
			it.layer(grey(1.0, PLAIN), 0.016, [], _fur(0.010)).egg(Vector3(0, -0.02, 0.90), Vector3(0.095, 0.095, 0.085))
		2:
			coat.egg(Vector3(0, -0.04, 0.89), Vector3(0.060, 0.060, 0.050), 0.03)
	return it
