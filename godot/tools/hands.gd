extends SceneTree
## Sculpts the seven hands of shared/hands.gd and takes their picture, white on
## nothing, so that a game can tint them. Needs a window:
##   godot --path godot --position -4000,0 -s tools/hands.gd

const Sculpt := preload("res://tools/sculpt.gd")
const Photo := preload("res://tools/photo.gd")
const Hands := preload("res://shared/hands.gd")
const SKIN := Color(0.97, 0.97, 0.97, 0.8)


func _initialize() -> void:
	await process_frame
	var photo := Photo.new(Hands.CELL)
	root.add_child(photo)
	var sheet := Image.create_empty(Hands.CELL.x * Hands.COUNT.size(), Hands.CELL.y, false, Image.FORMAT_RGBA8)
	for i in Hands.COUNT.size():
		var shot: Image = await photo.take(_hand(Hands.COUNT[i]).make(), Hands.BOX, false, 0.17)
		sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, Hands.CELL), Vector2i(Hands.CELL.x * i, 0))
	sheet.fix_alpha_edges()
	sheet.save_png("res://shared/hands.png")
	quit()


## The palm is towards us. One unit is half a hand.
func _hand(up: Array) -> Sculpt:
	var it := Sculpt.new()
	it.want = 999999
	it.zoom = 0.5
	var skin := it.layer(SKIN, 0.021)
	skin.block(Vector3(0.0, -0.42, 0), Vector3(0.44, 0.44, 0.15), 0.14)
	skin.egg(Vector3(-0.26, -0.56, 0.10), Vector3(0.20, 0.30, 0.15), 0.05)  # the ball of the thumb
	skin.egg(Vector3(0.28, -0.58, 0.07), Vector3(0.16, 0.30, 0.13), 0.05)
	skin.limb(Vector3(0.0, -0.75, -0.01), Vector3(0.0, -1.25, -0.02), 0.27, 0.245, 0.06)
	var across: Array[float] = [-0.335, -0.112, 0.112, 0.325]
	var long: Array[float] = [0.74, 0.86, 0.78, 0.60]
	var thick: Array[float] = [0.112, 0.116, 0.112, 0.098]
	var two: bool = up[0] and up[1] and not up[2]
	for i in 4:
		var r: float = thick[i]
		var root_at := Vector3(across[i], -0.06 - absf(i - 1.3) * 0.02, 0.0)
		if up[i]:
			var lean: float = (i - 1.5) * 0.085
			if two:
				lean = [-0.24, 0.16][i]
			var way := Vector3(lean, 1.0, 0.0).normalized()
			var a: Vector3 = root_at + way * long[i] * 0.45
			var b: Vector3 = root_at + way * long[i] * 0.75 + Vector3(0, 0, 0.012)
			var c: Vector3 = root_at + way * long[i] + Vector3(0, 0, 0.030)
			skin.limb(root_at, a, r * 1.06, r * 0.98, 0.018)
			skin.limb(a, b, r * 0.98, r * 0.93, 0.010)
			skin.limb(b, c, r * 0.94, r * 0.80, 0.010)
			for joint: Vector3 in [a, b, root_at + way * 0.10]:
				var side := Vector3(way.y, -way.x, 0) * r * 0.8
				skin.limb(joint - side + Vector3(0, 0, r * 1.05), joint + side + Vector3(0, 0, r * 1.05), 0.014, 0.014, 0.010).cut()
		else:
			# Bent towards us, so the nail side is hidden and the joints show.
			var knuckle := root_at + Vector3(0, 0.07, 0.15)
			var low := root_at + Vector3(0, -0.34 + absf(i - 1.0) * 0.02, 0.25)
			skin.limb(root_at, knuckle, r * 1.05, r * 1.06, 0.02)
			skin.limb(knuckle, low, r * 1.06, r * 0.98, 0.006)
			skin.limb(low, low + Vector3(0, -0.02, -0.12), r * 0.98, r * 0.85, 0.01)
			var crease := knuckle.lerp(low, 0.52) + Vector3(0, 0, r * 1.06)
			skin.limb(crease - Vector3(r * 0.7, 0, 0), crease + Vector3(r * 0.7, 0, 0), 0.012, 0.012, 0.010).cut()
	if up[4]:
		skin.limb(Vector3(-0.28, -0.56, 0.08), Vector3(-0.56, -0.16, 0.08), 0.150, 0.118, 0.05)
		skin.limb(Vector3(-0.56, -0.16, 0.08), Vector3(-0.70, 0.18, 0.07), 0.116, 0.088, 0.010)
		skin.limb(Vector3(-0.62, -0.20, 0.20), Vector3(-0.47, -0.13, 0.20), 0.013, 0.013, 0.010).cut()
	else:
		skin.limb(Vector3(-0.34, -0.60, 0.14), Vector3(-0.24, -0.40, 0.40), 0.145, 0.122, 0.04)
		skin.limb(Vector3(-0.24, -0.40, 0.40), Vector3(0.10, -0.33, 0.43), 0.120, 0.092, 0.010)
		# Its nail.
		var nail := it.layer(Color(1, 1, 1, 0.6), 0.014)
		nail.egg(Vector3(0.095, -0.322, 0.500), Vector3(0.075, 0.056, 0.030))
	var creases := func(p: Vector3) -> float:
		return 0.010 * sin(p.y * 22.0 + p.x * 5.0) * smoothstep(-1.12, -1.25, p.y)
	var cuff := it.layer(Color(0.62, 0.62, 0.62, 0.9), 0.024, [], creases)
	cuff.limb(Vector3(0, -1.06, -0.02), Vector3(0, -1.5, -0.02), 0.325, 0.350)
	cuff.block(Vector3(0, -0.90, 0), Vector3(0.6, 0.20, 0.6), 0.0, 0.012).cut()
	return it
