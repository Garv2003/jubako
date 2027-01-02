extends SceneTree
## Lets heaps fall with the physics of the engine, keeps those that can be cleared,
## and writes them to heaps.gd. It takes some minutes; give a range to make a part:
##   godot --headless --fixed-fps 60 --path godot -s games/three_of_a_pile/make_heaps.gd [-- 1 20]

const Kinds := preload("res://games/three_of_a_pile/kinds.gd")
const Heap := preload("res://games/three_of_a_pile/heap.gd")
const Pit := preload("res://games/three_of_a_pile/pit.gd")
const PATH := "res://games/three_of_a_pile/heaps.gd"


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var from := 1
	var to := Heap.BAKED
	var args := OS.get_cmdline_user_args()
	if args.size() == 2:
		from = int(args[0])
		to = int(args[1])
	var all: Array = []
	if FileAccess.file_exists(PATH):
		all = load(PATH).ALL.duplicate()
	all.resize(Heap.BAKED)
	var began := Time.get_ticks_msec()
	for level in range(from, to + 1):
		if Time.get_ticks_msec() - began > 60000:
			print("stopped before %d" % level)
			break
		for attempt in 12:
			var heap: Dictionary = await _fall(level, attempt)
			var rng := RandomNumberGenerator.new()
			rng.seed = level
			var there := PackedByteArray()
			there.resize(heap.kinds.size())
			var order := Heap.solve(heap.kinds, heap.at, there, [], rng, 12)
			if heap.still and not order.is_empty():
				all[level - 1] = Heap.pack(heap.kinds, heap.at)
				var counts := Heap.seen(heap.kinds, heap.at, there)
				var hidden := Array(counts).filter(func(n: int) -> bool: return n < Heap.SEEN).size()
				print("%d: %d things, %d hidden, %d tries, %d steps" % [level, heap.kinds.size(), hidden, attempt + 1, heap.steps])
				break
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("extends RefCounted\n## Made by make_heaps.gd: how the things of each level lie. See heap.gd.\n\nconst ALL := [\n")
	for one: Variant in all:
		file.store_string("\t\"%s\",\n" % (one if one != null else ""))
	file.store_string("]\n")
	file.close()
	quit()


func _fall(level: int, attempt: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = level * 100 + attempt
	var plan := Heap.plan(level)
	var pool := range(Kinds.COUNT)
	if level == 1:
		pool = [Kinds.BALL, Kinds.CUP, Kinds.STAR]
	else:
		for i in range(pool.size() - 1, 0, -1):
			var k := rng.randi_range(0, i)
			var keep: int = pool[i]
			pool[i] = pool[k]
			pool[k] = keep
	var list: Array = []
	for i in plan.things / 3:
		for k in 3:
			list.append(pool[i % plan.kinds])
	for i in range(list.size() - 1, 0, -1):
		var k := rng.randi_range(0, i)
		var keep: int = list[i]
		list[i] = list[k]
		list[k] = keep
	var pit := Pit.new()
	pit.hold = false
	root.add_child(pit)
	var at: Array = []
	# A mound: most fall near the middle.
	var wide := 0.55 + 0.35 * minf(list.size() / 40.0, 1.0)
	for i in list.size():
		var turn := Basis(Quaternion(Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(), rng.randf() * TAU))
		var place := Vector3(rng.randf_range(-1, 1) * 2.7 * wide, 1.4 + i * 0.5, rng.randf_range(-1, 1) * 2.6 * wide)
		at.append(Transform3D(turn, place))
		pit.put(i, list[i], at[i], false)
	var steps := 0
	var still := false
	while steps < 1500 and not still:
		await physics_frame
		steps += 1
		still = steps > 60 and not pit.follow(at, 0.0)
	pit.free()
	return {"kinds": PackedByteArray(list), "at": at, "still": still, "steps": steps}
