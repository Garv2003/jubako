extends RefCounted
## The surroundings of the games that do not build their own: light, ground, and
## what stands far away. Flat games get a place behind their drawing. A game calls set_up(self) at the end of _ready().
## Nothing here knows or changes rules.

const Place := preload("res://shared/stage/place.gd")
const Ui := preload("res://shared/ui.gd")
const Clay := preload("res://shared/stage/clay.gd")

const MOON := Vector3(0.27, 0.16, -1.0)


enum { GRASS, EARTH, SNOW, PAVING, WOOD, CLOTH }
## Flat games that only need something real to lie on: [what, how bright, where
## the lamp is, mown stripes].
const LIES_ON := {
	"hex_heaps": [WOOD, 0.15, Vector2(0.5, 0.42)],
	"screw_loose": [WOOD, 0.13, Vector2(0.4, 0.4)],
	"ant_line": [EARTH, 0.22, Vector2(0.5, 0.45)],
	"down_the_hole": [PAVING, 0.14, Vector2(0.5, 0.45)],
	"yarn_ends": [CLOTH, 0.17, Vector2(0.4, 0.4)],
	"tidy_shelf": [WOOD, 0.15, Vector2(0.55, 0.38)],
	"merge_orders": [WOOD, 0.17, Vector2(0.45, 0.4)],
	"all_the_way": [PAVING, 0.11, Vector2(0.5, 0.42)],
	"patch_by_patch": [WOOD, 0.17, Vector2(0.38, 0.36)],
	"spot_rules": [CLOTH, 0.17, Vector2(0.64, 0.4)],
	"bend_the_light": [PAVING, 0.11, Vector2(0.5, 0.5)],
	"camp_site": [GRASS, 0.25, Vector2(0.3, 0.48)],
	"lamp_each_room": [WOOD, 0.13, Vector2(0.5, 0.42)],
	"gear_up": [WOOD, 0.17, Vector2(0.64, 0.4)],
	"make_a_ten": [CLOTH, 0.17, Vector2(0.5, 0.42)],
	"hand_cricket": [GRASS, 0.25, Vector2(0.5, 0.42), 5.0],
	"stone_paper": [WOOD, 0.17, Vector2(0.38, 0.36)],
	"word_search": [WOOD, 0.17, Vector2(0.64, 0.4)],
	"sinkhole": [EARTH, 0.2, Vector2(0.5, 0.5)],
	"dial_in": [WOOD, 0.17, Vector2(0.3, 0.48)],
	"ricochet": [PAVING, 0.19, Vector2(0.7, 0.52)],
	"bank_shot": [CLOTH, 0.17, Vector2(0.5, 0.42)],
	"thread_pair": [CLOTH, 0.17, Vector2(0.38, 0.36)],
	"all_white": [PAVING, 0.19, Vector2(0.64, 0.4)],
	"snug_fit": [WOOD, 0.17, Vector2(0.5, 0.5)],
	"safe_steps": [GRASS, 0.25, Vector2(0.3, 0.48)],
	"way_out": [PAVING, 0.19, Vector2(0.7, 0.52)],
	"black_ice": [SNOW, 0.17, Vector2(0.5, 0.42)],
	"leakproof": [EARTH, 0.2, Vector2(0.38, 0.36)],
	"even_odds": [WOOD, 0.17, Vector2(0.64, 0.4)],
	"hot_merge": [WOOD, 0.17, Vector2(0.5, 0.5)],
	"inkling": [WOOD, 0.17, Vector2(0.3, 0.48)],
	"island_hop": [EARTH, 0.2, Vector2(0.7, 0.52)],
	"six_pack": [CLOTH, 0.17, Vector2(0.5, 0.42)],
	"drop_and_double": [WOOD, 0.17, Vector2(0.38, 0.36)],
	"one_crown": [CLOTH, 0.17, Vector2(0.64, 0.4)],
	"weigh_up": [WOOD, 0.17, Vector2(0.5, 0.5)],
	"one_fence": [GRASS, 0.25, Vector2(0.3, 0.48)],
	"all_four": [CLOTH, 0.17, Vector2(0.7, 0.52)],
	"face_off": [CLOTH, 0.17, Vector2(0.5, 0.42)],
	"hair_trigger": [EARTH, 0.2, Vector2(0.38, 0.36)],
	"nowhere_left": [SNOW, 0.11, Vector2(0.64, 0.4)],
	"sent_there": [PAVING, 0.11, Vector2(0.5, 0.5)],
	"long_way_round": [PAVING, 0.11, Vector2(0.3, 0.48)],
	"through_gap": [PAVING, 0.19, Vector2(0.7, 0.52)],
	"arms_length": [EARTH, 0.11, Vector2(0.5, 0.42)],
	"junk_mail": [WOOD, 0.17, Vector2(0.38, 0.36)],
	"barely_there": [PAVING, 0.19, Vector2(0.64, 0.4)],
	"two_ends": [CLOTH, 0.17, Vector2(0.5, 0.5)],
	"corner_hare": [GRASS, 0.25, Vector2(0.3, 0.48)],
	"let_me_out": [PAVING, 0.11, Vector2(0.7, 0.52)],
	"round_the_bend": [PAVING, 0.11, Vector2(0.5, 0.42)],
	"blackout": [WOOD, 0.17, Vector2(0.38, 0.36)],
	"ghost_step": [PAVING, 0.19, Vector2(0.64, 0.4)],
	"shifty_pairs": [CLOTH, 0.17, Vector2(0.5, 0.5)],
	"what_changed": [WOOD, 0.17, Vector2(0.3, 0.48)],
	"follow_that": [GRASS, 0.25, Vector2(0.7, 0.52)],
	"copy_tune": [WOOD, 0.17, Vector2(0.5, 0.42)],
	"one_more_room": [PAVING, 0.11, Vector2(0.38, 0.36)],
	"pour_over": [WOOD, 0.17, Vector2(0.64, 0.4)],
	"arrow_tangle": [PAVING, 0.19, Vector2(0.5, 0.5)],
	"right_door": [PAVING, 0.19, Vector2(0.3, 0.48)],
	"short_lines": [EARTH, 0.2, Vector2(0.7, 0.52)],
	"stand_guard": [GRASS, 0.25, Vector2(0.5, 0.42)],
	"from_here": [WOOD, 0.17, Vector2(0.38, 0.36)],
	"one_letter": [WOOD, 0.17, Vector2(0.64, 0.4)],
	"winding_words": [WOOD, 0.17, Vector2(0.5, 0.5)],
	"secret_letters": [WOOD, 0.17, Vector2(0.3, 0.48)],
	"four_groups": [CLOTH, 0.17, Vector2(0.7, 0.52)],
	"one_lies": [WOOD, 0.17, Vector2(0.5, 0.42)],
	"join_pairs": [EARTH, 0.2, Vector2(0.38, 0.36)],
	"loose_knots": [WOOD, 0.17, Vector2(0.64, 0.4)],
	"turn_the_room": [PAVING, 0.19, Vector2(0.5, 0.5)],
	"even_split": [CLOTH, 0.17, Vector2(0.3, 0.48)],
	"three_of_me": [PAVING, 0.19, Vector2(0.7, 0.52)],
	"walk_through": [PAVING, 0.19, Vector2(0.5, 0.42)],
	"take_them_all": [CLOTH, 0.17, Vector2(0.38, 0.36)],
	"odd_shape": [CLOTH, 0.17, Vector2(0.64, 0.4)],
	"two_flippers": [CLOTH, 0.17, Vector2(0.5, 0.5)],
	"not_me": [GRASS, 0.25, Vector2(0.3, 0.48)],
	"which_me": [GRASS, 0.25, Vector2(0.7, 0.52)],
	"one_way_each": [PAVING, 0.19, Vector2(0.5, 0.42)],
	"finger_tangle": [CLOTH, 0.17, Vector2(0.38, 0.36)],
	"you_cut": [WOOD, 0.17, Vector2(0.64, 0.4)],
	"in_your_head": [CLOTH, 0.17, Vector2(0.5, 0.5)],
	"peek_throw": [SNOW, 0.17, Vector2(0.3, 0.48)],
	"corner_flip": [PAVING, 0.19, Vector2(0.7, 0.52)],
	"hot_crown": [GRASS, 0.25, Vector2(0.5, 0.42)],
	"land_loop": [GRASS, 0.25, Vector2(0.38, 0.36)],
	"all_at_once": [EARTH, 0.2, Vector2(0.64, 0.4)],
	"same_same": [CLOTH, 0.17, Vector2(0.5, 0.5)],
	"going_going": [WOOD, 0.17, Vector2(0.3, 0.48)],
	"tongue_out": [GRASS, 0.25, Vector2(0.7, 0.52)],
	"copy_of_copy": [WOOD, 0.17, Vector2(0.5, 0.42)],
	"one_line_each": [WOOD, 0.17, Vector2(0.38, 0.36)],
	"three_part_beast": [WOOD, 0.17, Vector2(0.64, 0.4)],
	"who_drew_it": [WOOD, 0.17, Vector2(0.5, 0.5)],
	"eyes_shut": [WOOD, 0.17, Vector2(0.3, 0.48)],
	"five_strokes": [WOOD, 0.17, Vector2(0.7, 0.52)],
	"blank_one": [CLOTH, 0.17, Vector2(0.5, 0.42)],
	"loose_plank": [WOOD, 0.17, Vector2(0.38, 0.36)],
	"whats_in_box": [WOOD, 0.17, Vector2(0.64, 0.4)],
	"lowest_alone": [CLOTH, 0.17, Vector2(0.5, 0.5)],
	"how_many_of_us": [CLOTH, 0.17, Vector2(0.3, 0.48)],
	"hide_and_peek": [GRASS, 0.25, Vector2(0.7, 0.52)],
	"held_high": [CLOTH, 0.17, Vector2(0.5, 0.42)],
	"word_by_word": [WOOD, 0.17, Vector2(0.38, 0.36)],
	"say_it_like": [CLOTH, 0.17, Vector2(0.64, 0.4)],
	"somewhere_between": [WOOD, 0.17, Vector2(0.5, 0.5)],
	"name_that_many": [CLOTH, 0.17, Vector2(0.3, 0.48)],
	"say_and_pass": [GRASS, 0.25, Vector2(0.7, 0.52)],
	"line_up": [GRASS, 0.25, Vector2(0.5, 0.42)],
	"best_to_worst": [WOOD, 0.17, Vector2(0.38, 0.36)],
	"real_or_made_up": [WOOD, 0.17, Vector2(0.64, 0.4)],
	"add_a_beat": [CLOTH, 0.17, Vector2(0.5, 0.5)],
	"full_brim": [WOOD, 0.17, Vector2(0.3, 0.48)],
}


static func set_up(game: Node) -> void:
	var scenes := new()
	var on: Array = LIES_ON.get(game.hud.id, [])
	if on.is_empty():
		scenes.call(game.hud.id, game)
	elif on[0] >= WOOD:
		scenes._table(game, on[1], on[0] == CLOTH, 1.0, on[2])
	else:
		scenes._outside(game, on)


func _add(game: Node, node: Node3D, at := Vector3.ZERO) -> Node3D:
	node.position = at
	game.add_child(node)
	return node


## Posts, stones or anything else made once and put in several places.
func _put(game: Node3D, mesh: Mesh, places: Array, ink := Color(0.5, 0.5, 0.5), shadow := true) -> void:
	var paint := Ui.paint(ink)
	paint.vertex_color_use_as_albedo = true
	for at: Variant in places:
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = paint
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if at is Transform3D:
			node.transform = at
		else:
			node.position = at
		game.add_child(node)


## Peaks and cloud deep below, for a game high up in the air.
func _high_up(game: Node3D, camera: Camera3D, deep: float, follow := Vector3(1, 0, 1)) -> Node3D:
	var all := Node3D.new()
	all.add_child(Place.sky(MOON))
	var peaks := Place.mountains(70.0, 190.0, 60.0, 170.0)
	peaks.position.y = -deep - 6.0
	all.add_child(peaks)
	var cloud := Place.mist(260.0, 0.7)
	cloud.position.y = -deep
	all.add_child(cloud)
	game.add_child(all)
	Place.each_frame(game, func() -> void:
		all.position = camera.global_position * follow)
	return cloud


func back_it_up(game: Node3D) -> void:
	_add(game, Place.field(Vector2(70, 70), Color(0.34, 0.34, 0.34)), Vector3(0, -0.1, 0))
	_add(game, Place.forest(8.0, 15.0, 60, 0.9, 215.0, 0.0), Vector3(0, -0.1, -2))
	_add(game, Place.lamp(Vector3(-4.5, 7, -8), Vector3(0, 0, -4), 40.0, 1.6))
	_add(game, Place.lamp(Vector3(4.5, 7, 7), Vector3(0, 0, 3), 42.0, 1.2))
	Place.dress(game, {"sun": Vector3(-52, 40, 0), "power": 0.35, "fill": 0.28, "lift": 2.2, "world": true})


func back_to_door(game: Node3D) -> void:
	# The house is lit by the game itself, corner by corner. It only gets plaster.
	for node in game.find_children("*", "MeshInstance3D", true, false):
		var paint := node.material_override as StandardMaterial3D
		if paint != null and paint.albedo_texture == null and not paint.has_meta("real"):
			paint.set_meta("real", true)
			paint.albedo_texture = Place.Grain
			paint.uv1_triplanar = true
			paint.uv1_world_triplanar = true
			paint.uv1_scale = Vector3.ONE * 0.45


func downdraft(game: Node3D) -> void:
	var shaft := Clay.new()
	for ring in 24:
		for side in 4:
			for part in 4:
				var deep := -ring * 2.2 - 2.6
				var out := 4.45 + 0.12 * ((ring * 7 + side * 3 + part * 5) % 3)
				var at := Vector3((part - 1.5) * 2.3, deep, -out).rotated(Vector3.UP, side * PI / 2)
				var light := 0.34 / (1.0 + ring * 0.16)
				shaft.box(at, Vector3(2.2, 2.1, 1.2) if side % 2 == 0 else Vector3(1.2, 2.1, 2.2), 0.0, Color(light, light, light))
	_put(game, shaft.mesh(), [Vector3.ZERO], Color.WHITE, false)
	_add(game, Place.drift(Vector3(7, 20, 7), 50, Vector3(0, 9, 0), 0.05, Color(1, 1, 1, 0.35)), Vector3(0, -8, 0))
	Place.dress(game, {"sun": Vector3(-70, 30, 0), "power": 0.30, "fill": 0.38, "reach": 30.0, "grain": 0.3})


func drift_ring(game: Node3D) -> void:
	_add(game, Place.field(Vector2(60, 60), Color(0.34, 0.34, 0.34)), Vector3(0, -0.05, 0))
	_add(game, Place.forest(8.2, 15.0, 70, 0.55, 360.0, 0.0), Vector3(0, -0.05, 0))
	var bush := Place.forest(0.1, 1.1, 7, 0.28, 360.0, 0.0, 8)
	_add(game, bush, Vector3(0, -0.05, -0.2))
	var tyres := Clay.new()
	for i in 3:
		tyres.hoop(Vector3(0, 0.07 + i * 0.12, 0), 0.13, 0.065, Color(0.10, 0.10, 0.10) if i % 2 == 0 else Color(0.8, 0.8, 0.8))
	var stacks := []
	for i in 9:
		for end: float in [-1.0, 1.0]:
			var way := deg_to_rad(20 + i * 17.5)
			stacks.append(Vector3(cos(way) * 4.15, 0, end * (1.75 + sin(way) * 4.1)))
	_put(game, tyres.mesh(), stacks, Color.WHITE)
	for end: float in [-1.0, 1.0]:
		_add(game, Place.lamp(Vector3(end * 6, 8, end * -6), Vector3(0, 0, end * -2.5), 42.0, 1.4))
	Place.dress(game, {"sun": Vector3(-50, 35, 0), "power": 0.35, "fill": 0.30, "world": true, "lift": 1.3, "reach": 30.0})


func exact_zero(game: Node3D) -> void:
	var wall := Clay.new()
	# Bricks, laid half over each other.
	for row in 34:
		for column in 15:
			var tone := 0.13 + 0.05 * ((row * 5 + column * 3) % 4)
			wall.box(Vector3((column - 7 + 0.5 * (row % 2)) * 0.46, (row - 17) * 0.2, -0.22), Vector3(0.44, 0.18, 0.12), 0.0, Color(tone, tone, tone))
	_put(game, wall.mesh(), [Vector3.ZERO], Color.WHITE)
	_add(game, Place.lamp(Vector3(-0.8, 3.2, 3.4), Vector3(0, 0, 0), 30.0, 1.7, true))
	Place.dress(game, {"sun": Vector3(-40, -35, 0), "power": 0.25, "fill": 0.26, "grain": 1.1, "reach": 12.0})


func full_coat(game: Node3D) -> void:
	_add(game, Place.ground(Vector2(60, 60), Color(0.13, 0.13, 0.13)), Vector3(0, -0.6, 0))
	Place.dress(game, {"sun": Vector3(-55, -40, 0), "power": 0.6, "fill": 0.3, "reach": 90.0})


func gathering_snow(game: Node3D) -> void:
	_add(game, Place.ground(Vector2(120, 120), Color(0.52, 0.56, 0.625), Place.Powder, 1.0), Vector3(0, 0.0, 0))
	_add(game, Place.forest(44.0, 56.0, 70, 1.8), Vector3.ZERO)
	var flakes := Place.drift(Vector3(16, 10, 18), 110, Vector3(0.6, -1.5, 0.4), 0.05)
	game.add_child(flakes)
	Place.each_frame(game, func() -> void:
		flakes.position = game._camera.global_position + Vector3(0, -5, -6))
	Place.dress(game, {"sun": Vector3(-36, -50, 0), "power": 0.50, "fill": 0.28, "reach": 26.0, "grain": 0.0, "lift": 1.9})


func into_wind(game: Node3D) -> void:
	var sea := Place.sea(Vector3(0.3, 0.75, -0.6), 2.2, 300.0)
	sea.position.y = -0.12
	game.add_child(sea)
	Place.each_frame(game, func() -> void:
		var at: Vector3 = game._camera.global_position
		sea.position = Vector3(at.x, -0.12, at.z))
	Place.unseen(game._wave)
	Place.dress(game, {"sun": Vector3(-42, -45, 0), "power": 0.65, "fill": 0.32, "reach": 50.0})


func knife_edge(game: Node3D) -> void:
	_high_up(game, game._camera, 26.0, Vector3(0.94, 0, 0.94))
	Place.dress(game, {"sun": Vector3(-50, -60, 0), "power": 0.62, "fill": 0.28, "world": true, "grain": 0.35, "reach": 40.0, "shine": 0.6, "fog": [17.0, 30.0, Color(0.085, 0.12, 0.17)]})


func last_brake(game: Node3D) -> void:
	var cloud := Place.mist(240.0, 0.9, Color(0.42, 0.42, 0.42))
	_add(game, cloud, Vector3(10, -16, 0))
	for peak: Array in [[Vector3(44, -34, -22), 0.3], [Vector3(-16, -34, -42), 0.9], [Vector3(38, -34, 26), 2.2]]:
		var rock := Place.mountains(4.0, 34.0, 44.0, 120.0, peak[1] * 0.3)
		_add(game, rock, peak[0])
		rock.rotation.y = peak[1]
	_add(game, Place.drift(Vector3(40, 24, 30), 120, Vector3(2.0, -2.2, 0.6), 0.12), Vector3(8, 8, 0))
	Place.dress(game, {"sun": Vector3(-42, -30, 0), "power": 0.7, "fill": 0.32, "world": true, "grain": 0.16, "reach": 90.0, "lift": 1.9})


func last_stone(game: Node3D) -> void:
	_add(game, Place.ground(Vector2(40, 60), Color(0.11, 0.11, 0.11)), Vector3(0, -0.2, 6))
	var bank := Clay.new()
	for side: float in [-1.0, 1.0]:
		bank.box(Vector3(side * 2.75, 0.02, 7.5), Vector3(0.5, 0.35, 17.5), 0.05, Color(0.42, 0.42, 0.42))
		for i in 4:
			bank.box(Vector3(side * (3.6 + i * 0.8), i * 0.25 - 0.1, 7.5), Vector3(0.7, 0.2, 18.0), 0.0, Color(0.22, 0.22, 0.22))
	_put(game, bank.mesh(), [Vector3.ZERO], Color.WHITE)
	for z: float in [2.5, 8.0, 13.5]:
		_add(game, Place.lamp(Vector3(0, 7, z), Vector3(0, 0, z), 32.0, 1.0))
	Place.dress(game, {"sun": Vector3(-60, -50, 0), "power": 0.3, "fill": 0.3, "world": true, "lift": 4.2, "grain": 0.12, "reach": 60.0})


func little_island(game: Node3D) -> void:
	var sea := Place.sea(Vector3(-0.3, 0.85, -0.5), 1.1, 400.0)
	sea.position.y = -0.34
	game.add_child(sea)
	Place.unseen(game._sea)
	Place.dress(game, {"sun": Vector3(-46, -45, 0), "power": 0.62, "fill": 0.36, "grain": 0.9, "reach": 60.0})


func long_hop(game: Node3D) -> void:
	_high_up(game, game._camera, 9.0, Vector3(0.9, 0, 0))
	Place.dress(game, {"sun": Vector3(-48, -50, 0), "power": 0.66, "fill": 0.30, "grain": 0.4})


func low_pass(game: Node3D) -> void:
	var far := Node3D.new()
	far.add_child(Place.sky(MOON))
	far.add_child(Place.mountains(85.0, 220.0, 62.0))
	game.add_child(far)
	far.position.y = -3.0
	var ground := Place.ground(Vector2(260, 190), Color(0.46, 0.50, 0.56), Place.Powder)
	ground.position = Vector3(0, -0.06, -80)
	game.add_child(ground)
	Place.unseen(game._ground)
	var seen := [0.0, 0.0]
	Place.each_frame(game, func() -> void:
		# As far as the rows have come nearer, the ground has too.
		var here: float = game.rows[0].depth
		if here < seen[0]:
			seen[1] += seen[0] - here
		seen[0] = here
		ground.material_override.set_shader_parameter("moved", Vector2(0, -seen[1]))
		far.position.x = game._camera.position.x * 0.9)
	Place.dress(game, {"sun": Vector3(-40, -50, 0), "power": 0.66, "fill": 0.3, "grain": 0.3, "fog": [30.0, 95.0, Color(0.115, 0.165, 0.235)], "reach": 50.0})


func pocket_dice(game: Node3D) -> void:
	_add(game, Place.wood_floor(Vector2(40, 40), Color(0.13, 0.13, 0.13), 1.0), Vector3(0, -0.25, 0))
	Place.dress(game, {"sun": Vector3(-58, -40, 0), "power": 0.5, "fill": 0.34, "grain": 0.9, "reach": 60.0})


func push_over(game: Node3D) -> void:
	_high_up(game, game._camera, 22.0, Vector3.ZERO)
	var pillar := Clay.new()
	for i in 9:
		var tone := 0.30 / (1.0 + i * 0.25)
		pillar.disc(Vector3(0, -1.6 - i * 2.0, 0), 3.5 - 0.1 * (i % 2), 1.9, Color(tone, tone, tone))
	_put(game, pillar.mesh(), [Vector3.ZERO], Color.WHITE)
	Place.dress(game, {"sun": Vector3(-50, -42, 0), "power": 0.66, "fill": 0.28, "grain": 0.3, "reach": 35.0, "lift": 1.6})


func see_three(game: Node3D) -> void:
	_add(game, Place.ground(Vector2(80, 80), Color(0.20, 0.20, 0.20)), Vector3(0, -0.3, 0))
	# The rest of the town sleeps round the plots, however many there are.
	var paint := ShaderMaterial.new()
	paint.shader = Place.CityLook
	paint.set_shader_parameter("wall", Color(0.15, 0.15, 0.15))
	paint.set_shader_parameter("window", Vector2(0.17, 0.2))
	paint.set_shader_parameter("haze", 0.0)
	paint.set_shader_parameter("lit", 0.3)
	paint.set_shader_parameter("street", 0.06)
	paint.set_shader_parameter("mist_top", 0.8)
	var town := [0, null]
	Place.each_frame(game, func() -> void:
		if town[0] == game.side:
			return
		town[0] = game.side
		if town[1]:
			town[1].queue_free()
		town[1] = Place.houses(_town_round(game.side / 2.0 + 1.5), paint)
		_add(game, town[1]))
	Place.dress(game, {"sun": Vector3(-46, -42, 0), "power": 0.72, "fill": 0.30, "grain": 0.9, "reach": 50.0})


## Small houses in rows, none nearer to the middle than `free`.
func _town_round(free: float) -> Array[Transform3D]:
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	var all: Array[Transform3D] = []
	for x in range(-9, 10):
		for z in range(-9, 10):
			var at := Vector3(x * 1.1, 0, z * 1.1)
			var far := maxf(absf(at.x), absf(at.z)) - free
			if far < 0.0 or dice.randf() < 0.10:
				continue
			var size := Vector3(dice.randf_range(0.66, 0.92), dice.randf_range(0.3, 0.6) + far * 0.10 * dice.randf(), dice.randf_range(0.66, 0.92))
			all.append(Transform3D(Basis.from_scale(size), at + Vector3(0, size.y / 2.0 - 0.3, 0)))
	return all


func skipstone(game: Node3D) -> void:
	var far := Node3D.new()
	far.add_child(Place.sky(Vector3(0.16, 0.20, -1.0)))
	far.add_child(Place.mountains(95.0, 220.0, 66.0))
	var sea := Place.sea(Vector3(0.16, 0.20, -1.0), 0.8)
	far.add_child(sea)
	game.add_child(far)
	for row in game._rows:
		Place.unseen(row)
	Place.each_frame(game, func() -> void:
		var at: Vector3 = game._camera.global_position
		far.position = Vector3(at.x, 0, at.z)
		far.rotation.y = 0.0)
	Place.dress(game, {"sun": Vector3(-40, -50, 0), "power": 0.66, "fill": 0.34, "grain": 0.5})


func spot_kick(game: Node3D) -> void:
	var stripe := Vector2(0, 1.0 / 2.6)
	var worn := [[0.0, 0.5, 1.9, 0.9], [0.0, 8.0, 0.55, 0.8], [-0.9, 10.6, 0.9, 0.55]]
	_add(game, Place.field(Vector2(70, 80), Color(0.48, 0.48, 0.48), stripe, worn), Vector3(0, -0.005, 0))
	_add(game, Place.blades(Rect2(-5.2, -1.5, 10.4, 15.0), 3600, 0.085, Color(0.48, 0.48, 0.48), stripe, [[0.0, 0.5, 1.5], [0.0, 8.0, 0.35]]))
	Place.unseen(game._lawn)
	# The stands, full of people.
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	for end: float in [-1.0, 1.0]:
		var steps := Clay.new()
		for i in 9:
			steps.box(Vector3(0, 0.5 + i * 0.5, 0.8 * i), Vector3(44, 1.0 + i, 0.8), 0.0, Color(0.13, 0.13, 0.13))
		steps.box(Vector3(0, 0.45, -1.0), Vector3(44, 0.9, 0.15), 0.0, Color(0.5, 0.5, 0.5))
		var turn := Basis(Vector3.UP, PI if end < 0 else 0.0)
		_put(game, steps.mesh(), [Transform3D(turn, Vector3(0, 0, end * 13.0 + (6.0 if end > 0 else 0.0)))], Color.WHITE, false)
		var card := QuadMesh.new()  # a picture of a person, as there are hundreds
		card.size = Vector2(1.5, 1.5)
		card.center_offset = Vector3(0, 0.65, 0)
		var crowd := MultiMesh.new()
		crowd.transform_format = MultiMesh.TRANSFORM_3D
		crowd.use_colors = true
		crowd.use_custom_data = true
		crowd.mesh = card
		crowd.instance_count = 420
		for i in 420:
			var row := i % 9
			var at := Vector3((i / 9 - 23 + 0.5 * (row % 2) + rng.randf_range(-0.14, 0.14)) * 0.92, 1.0 + row, 0.8 * row - 0.2)
			# The cards face the pitch, which is where the camera is.
			crowd.set_instance_transform(i, Transform3D(turn, Vector3(0, 0, end * 13.0 + (6.0 if end > 0 else 0.0))) * Transform3D(Basis(Vector3.UP, PI), at))
			var tone := rng.randf_range(0.35, 0.95)
			crowd.set_instance_color(i, Color(tone, tone, tone))
			crowd.set_instance_custom_data(i, Color(rng.randi() % 6, rng.randf(), 1.0 if rng.randf() < 0.45 else 0.0, 0))
		var node := MultiMeshInstance3D.new()
		node.multimesh = crowd
		var look := ShaderMaterial.new()
		look.shader = preload("res://shared/stage/crowd.gdshader")
		look.set_shader_parameter("fans", preload("res://shared/stage/fans.png"))
		look.set_shader_parameter("accent", Ui.ACCENT)
		node.material_override = look
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		game.add_child(node)
	_add(game, Place.lamp(Vector3(-9, 12, 6), Vector3(0, 0, 3), 42.0, 1.5))
	_add(game, Place.lamp(Vector3(9, 12, 6), Vector3(0, 0, 3), 42.0, 1.2))
	Place.dress(game, {"sun": Vector3(-46, -50, 0), "power": 0.4, "fill": 0.30, "grain": 0.0, "lift": 1.7})


func stack(game: Node3D) -> void:
	# High over a city at night.
	var below := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var paint := ShaderMaterial.new()
	paint.shader = Place.CityLook
	paint.set_shader_parameter("accent", Ui.ACCENT)
	paint.set_shader_parameter("haze", 0.0)
	paint.set_shader_parameter("window", Vector2(0.42, 0.55))
	paint.set_shader_parameter("wall", Color(0.16, 0.16, 0.16))
	var all: Array[Transform3D] = []
	for i in 13 * 13:
		var cell := Vector2(i % 13 - 6, i / 13 - 6)
		var high := rng.randf_range(2.0, 8.0) if cell.length() > 1.5 else 0.1
		all.append(Transform3D(Basis().scaled(Vector3(rng.randf_range(1.6, 2.3), high, rng.randf_range(1.6, 2.3))), Vector3(cell.x * 3.0, high / 2.0, cell.y * 3.0)))
	below.add_child(Place.houses(all, paint))
	var street := Place.ground(Vector2(120, 120), Color(0.10, 0.10, 0.10))
	below.add_child(street)
	var cloud := Place.mist(120.0, 0.5, Color(0.22, 0.22, 0.22), 0.55)
	cloud.position.y = 7.0
	below.add_child(cloud)
	game.add_child(below)
	Place.each_frame(game, func() -> void:
		below.position = Vector3(0, -16.0 + (game._camera.position.y - 7.0) * 0.75, 0))
	var shaft := Clay.new()
	shaft.box(Vector3(0, -12.2, 0), Vector3(2.7, 24, 2.7), 0.0, Color(0.34, 0.34, 0.34))
	_put(game, shaft.mesh(), [Vector3.ZERO], Color.WHITE)
	Place.dress(game, {"sun": Vector3(-46, 20, 0), "power": 0.66, "fill": 0.30, "grain": 0.4, "reach": 60.0})


func swing_load(game: Node3D) -> void:
	var far := Node3D.new()
	far.add_child(Place.sky(Vector3(-0.22, 0.30, -1.0), 300.0, 1.0))
	var city := Place.city(60.0, 130.0, 42.0, 110.0)
	city.position.y = -1.0
	far.add_child(city)
	var sea := Place.sea(Vector3(-0.22, 0.30, -1.0), 0.7)
	sea.position.y = -1.4
	sea.material_override.set_shader_parameter("town", 1.0)
	far.add_child(sea)
	game.add_child(far)
	var quay := Clay.new()
	quay.box(Vector3(0, -1.1, 3.0), Vector3(40, 2.0, 12.0), 0.0, Color(0.30, 0.30, 0.30))
	for i in 9:
		quay.pill(Vector3((i - 4) * 3.4, -0.1, -2.6), Vector3((i - 4) * 3.4, 0.35, -2.6), 0.14, Color(0.6, 0.6, 0.6))
	for i in 22:
		quay.box(Vector3((i - 10.5) * 1.3, -0.085, 3.6), Vector3(0.7, 0.02, 0.16), 0.0, Color(0.75, 0.75, 0.75))
	_put(game, quay.mesh(), [Vector3.ZERO], Color.WHITE)
	_add(game, Place.lamp(Vector3(0, 12, 8), Vector3(0, 1, 0), 45.0, 1.2))
	var post := Clay.new()
	post.pill(Vector3.ZERO, Vector3(0, 3.0, 0), 0.06, Color(0.4, 0.4, 0.4))
	post.ball(Vector3(0, 3.1, 0), Vector3.ONE * 0.16, Color.WHITE)
	var posts := []
	for i in 5:
		posts.append(Vector3((i - 2) * 6.0 + 3.0, 0, -2.4))
		game.add_child(Place.glow(posts[i] + Vector3(0, 3.1, 0.1), 2.6, Color(1, 1, 1, 0.55)))
	_put(game, post.mesh(), posts, Color.WHITE, false)
	Place.dress(game, {"sun": Vector3(-46, -45, 0), "power": 0.5, "fill": 0.32, "grain": 0.5, "lift": 1.6})


func table_lift(game: Node3D) -> void:
	_add(game, Place.wood_floor(Vector2(80, 80), Color(0.20, 0.20, 0.20), 0.8), Vector3(0, -4.4, 0))
	_add(game, Place.lamp(Vector3(0, 14, 1), Vector3(0, 0, 0), 30.0, 1.0, false))
	Place.dress(game, {"sun": Vector3(-56, -38, 0), "power": 0.5, "fill": 0.30, "grain": 0.35, "reach": 70.0, "lift": 1.9})


func ten_down(game: Node3D) -> void:
	# Boards along the lane, gutters beside it and a dark hall behind the pins.
	var hall := Clay.new()
	for side: float in [-1.0, 1.0]:
		hall.box(Vector3(side * 2.9, -0.06, -4.2), Vector3(2.6, 0.16, 11.6), 0.0, Color(0.16, 0.16, 0.16))
		for lane in 2:
			hall.box(Vector3(side * (3.0 + lane * 3.0), -0.02, -4.2), Vector3(1.8, 0.16, 11.6), 0.0, Color(0.20, 0.20, 0.20))
	hall.box(Vector3(0, 0.9, -10.6), Vector3(22, 2.4, 0.3), 0.0, Color(0.10, 0.10, 0.10))
	hall.box(Vector3(0, 1.35, -10.3), Vector3(22, 0.16, 0.2), 0.0, Color(0.7, 0.7, 0.7))
	for i in 12:
		hall.box(Vector3((i - 5.5) * 1.9, 0.8, -10.35), Vector3(0.1, 1.2, 0.1), 0.0, Color(0.35, 0.35, 0.35))
	_put(game, hall.mesh(), [Vector3.ZERO], Color.WHITE, false)
	_add(game, Place.ground(Vector2(60, 60), Color(0.06, 0.06, 0.06)), Vector3(0, -0.3, 0))
	_add(game, Place.lamp(Vector3(0, 5.5, -5.2), Vector3(0, 0, -8.3), 34.0, 1.6))
	Place.dress(game, {"sun": Vector3(-58, -24, 0), "power": 0.5, "fill": 0.34, "grain": 0.2, "lift": 1.3, "reach": 20.0})
	# Waxed wood.
	game._lane.material_override = Place.wood(Color(0.36, 0.36, 0.36), 5.0, 0.3)


## The game builds its own table; this is only the lamp over it.
func three_of_a_pile(game: Node3D) -> void:
	Place.dress(game, {"sun": Vector3(-62, -32, 0), "power": 0.9, "fill": 0.34, "grain": 0.25})


func tip_over(game: Node3D) -> void:
	_add(game, Place.mist(120.0, 0.6), Vector3(0, -9, 0))
	Place.dress(game, {"sun": Vector3(-50, -30, 0), "power": 0.6, "fill": 0.30, "grain": 0.5, "reach": 70.0})


func tippy_plate(game: Node3D) -> void:
	_add(game, Place.mist(140.0, 0.7), Vector3(0, -11, 0))
	Place.dress(game, {"sun": Vector3(-52, -36, 0), "power": 0.6, "fill": 0.30, "grain": 0.35, "reach": 70.0, "lift": 1.7})


func tunnel_turn(game: Node3D) -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = 3.75
	tube.bottom_radius = 3.75
	tube.height = 90.0
	tube.radial_segments = 36
	tube.cap_top = false
	tube.cap_bottom = false
	var rock := Ui.paint(Color(0.34, 0.34, 0.34))
	rock.cull_mode = BaseMaterial3D.CULL_FRONT
	var wall := MeshInstance3D.new()
	wall.mesh = tube
	wall.material_override = rock
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.rotation.x = PI / 2.0
	wall.position.z = -38.0
	game._world.add_child(wall)
	Place.each_frame(game, func() -> void:
		rock.uv1_offset.y = fmod(-game._run * 0.2, 1.0))
	_add(game, Place.lamp(Vector3(0, 0, 6), Vector3(0, 0, -10), 60.0, 1.6))
	Place.dress(game, {"sun": Vector3(-30, -20, 0), "power": 0.4, "fill": 0.55, "grain": 0.2, "lift": 1.6, "fog": [6.0, 42.0, Color.BLACK]})


func turntable(game: Node3D) -> void:
	_add(game, Place.wood_floor(Vector2(90, 90), Color(0.20, 0.20, 0.20), 0.9), Vector3(0, -3.4, 0))
	_add(game, Place.lamp(Vector3(7, 9, 3), Vector3(-2, -1, 0), 30.0, 1.0))
	Place.dress(game, {"sun": Vector3(-44, 85, 0), "power": 0.5, "fill": 0.32, "grain": 0.35, "reach": 90.0})


func when_it_looks(game: Node3D) -> void:
	_add(game, Place.field(Vector2(60, 60), Color(0.40, 0.40, 0.40)), Vector3(0, -0.45, 0))
	_add(game, Place.forest(7.2, 13.0, 80, 0.9, 360.0, 0.25), Vector3(0, -0.45, 0))
	Place.unseen(game.get_child(game._camera.get_index() + 1))  # the flat yard
	Place.dress(game, {"sun": Vector3(-50, -40, 0), "power": 0.62, "fill": 0.30, "grain": 0.5, "reach": 60.0, "lift": 1.6})


# ---- A place behind a flat game ----

## A camera that sees the horizon at this part of the screen's height. Beyond 1
## it looks up, and below 0 down.
func _behind(game: Node, horizon: float) -> Camera3D:
	var camera := Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 56.0
	camera.rotation.x = atan((horizon - 0.5) * 2.0 * tan(deg_to_rad(28.0)) * 16.0 / 9.0)
	camera.position.y = 4.0
	camera.far = 700.0
	game.add_child(camera)
	return camera


func _from_above(game: Node, high := 14.0) -> void:
	var camera := Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 40.0
	camera.rotation.x = -PI / 2.0
	camera.position.y = high
	game.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -40, 0)
	sun.light_energy = 0.55
	game.add_child(sun)


func _valley(game: Node, horizon: float, moon: Vector3, tall := 62.0, start := 0.0, bright := 0.75, castle := 0.0) -> void:
	_behind(game, horizon)
	_add(game, Place.sky(moon, 300.0, 0.8))
	var peaks := Place.mountains(95.0, 220.0, tall, 150.0, start)
	peaks.material_override.set_shader_parameter("bright", bright)
	_add(game, peaks, Vector3(0, -3, 0))
	if castle != 0.0:  # how far it stands to the side, as a part of the picture
		var keep := _add(game, Place.castle(0 if castle > 0.0 else 1), Vector3(castle * 34.0, 7.0, -82.0))
		keep.rotation.y = -castle * 0.4
	_add(game, Place.mist(260.0, 0.8, Color(0.24, 0.24, 0.24)), Vector3(0, -6, 0))


func _town(game: Node, horizon: float, moon: Vector3, number: int) -> void:
	_behind(game, horizon)
	_add(game, Place.sky(moon, 300.0, 0.8))
	var houses := Place.city(70.0, 150.0, 52.0, 120.0, 120, number)
	houses.material_override.set_shader_parameter("lamp", Color(0.55, 0.45, 0.31))
	houses.material_override.set_shader_parameter("wall", Color(0.08, 0.08, 0.08))
	_add(game, houses)
	_add(game, Place.mist(260.0, 0.8, Color(0.16, 0.16, 0.16)), Vector3(0, -2, 0))


func loose_orbit(game: Node) -> void:
	_behind(game, 1.6)
	var space := Place.sky(Vector3(0.62, 0.42, -1.0), 300.0, 0.0)
	space.material_override.set_shader_parameter("moon_size", 0.34)
	space.material_override.set_shader_parameter("low", Color(0.02, 0.02, 0.02))
	space.material_override.set_shader_parameter("cloud", 0.35)
	_add(game, space)


func swing_out(game: Node) -> void:
	_valley(game, 0.62, Vector3.ZERO, 66.0, 0.15, 0.75, 0.40)


func hill_and_wind(game: Node) -> void:
	_valley(game, 0.72, Vector3(0.05, 0.62, -1.0), 58.0, 0.3, 0.6)


func catch_rain(game: Node) -> void:
	_valley(game, 0.86, Vector3.ZERO, 74.0, 0.45, 0.6, -0.40)


func heavy_feather(game: Node) -> void:
	_valley(game, 0.74, Vector3.ZERO, 64.0, 0.6, 0.65, 0.42)


func soft_landing(game: Node) -> void:
	_behind(game, 0.80)
	var space := Place.sky(Vector3(-0.30, 0.52, -1.0), 300.0, 0.0)
	space.material_override.set_shader_parameter("low", Color(0.02, 0.02, 0.02))
	space.material_override.set_shader_parameter("moon_size", 0.09)
	space.material_override.set_shader_parameter("cloud", 0.0)
	_add(game, space)
	var hills := Place.mountains(70.0, 200.0, 40.0, 150.0, 0.7)
	hills.material_override.set_shader_parameter("mist", Color(0.03, 0.03, 0.03))
	hills.material_override.set_shader_parameter("snow_line", 2.0)
	hills.material_override.set_shader_parameter("bright", 1.5)
	_add(game, hills, Vector3(0, -3, 0))


func over_net(game: Node) -> void:
	var camera := _behind(game, 0.62)
	# The beach begins where the court is drawn.
	var sand := Place.earth(Vector2(60, 24), Color(0.56, 0.56, 0.56), 1.1, 0.7)
	_add(game, sand)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, -40, 0)
	sun.light_energy = 0.55
	game.add_child(sun)
	Place.each_frame(game, func() -> void:
		var at := Vector2(camera.get_viewport().get_visible_rect().size.x / 2.0, game.to_screen(Vector2(0, game.FLOOR - 26.0)).y)
		var way := camera.project_ray_normal(at)
		if way.y < -0.01:
			sand.position = camera.position + way * ((camera.position.y + 0.2) / -way.y) + Vector3(0, 0, 12.0))
	var moon := Vector3(0.12, 0.34, -1.0)
	_add(game, Place.sky(Vector3.ZERO, 300.0, 0.8))  # a moon would look like the ball
	_add(game, Place.mountains(150.0, 230.0, 34.0, 150.0, 0.2), Vector3(0, -2, 0))
	_add(game, Place.sea(moon, 0.9), Vector3(0, -0.5, 0))


func overunder(game: Node) -> void:
	_town(game, 0.72, Vector3(0.24, 0.66, -1.0), 5)


func keep_them_up(game: Node) -> void:
	_town(game, 0.84, Vector3(-0.22, 0.78, -1.0), 9)


func lift_duty(game: Node) -> void:
	_town(game, 0.86, Vector3(0.05, 0.85, -1.0), 12)


func deep_line(game: Node) -> void:
	_from_above(game, 30.0)
	_add(game, Place.mist(90.0, 0.22, Color(0.13, 0.13, 0.13)))
	_add(game, Place.drift(Vector3(16, 6, 34), 60, Vector3(0.2, 0, -2.0), 0.10, Color(1, 1, 1, 0.35)), Vector3(0, 12, 0))


func low_tide(game: Node) -> void:
	_from_above(game, 22.0)
	_add(game, Place.sea(Vector3(-0.3, 0.85, -0.5), 1.3, 400.0))


func short_putt(game: Node) -> void:
	_from_above(game)
	_add(game, Place.field(Vector2(40, 40), Color(0.30, 0.30, 0.30), Vector2(0.55, 0.55)))


func here_cat(game: Node) -> void:
	_from_above(game)
	_add(game, Place.wood_floor(Vector2(40, 40), Color(0.24, 0.24, 0.24), 0.8))


## Ground under the drawing. It stands still, like a table.
func _outside(game: Node, on: Array) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shared/stage/outside.gdshader")
	paint.set_shader_parameter("ground", [Place.Grass, Place.Soil, Place.Powder, Place.Soil][on[0]])
	paint.set_shader_parameter("soil", Place.Soil)
	paint.set_shader_parameter("branch", preload("res://shared/stage/branch.png"))
	paint.set_shader_parameter("kind", on[0])
	paint.set_shader_parameter("tint", on[1])
	paint.set_shader_parameter("lamp", on[2])
	paint.set_shader_parameter("mown", on[3] if on.size() > 3 else 0.0)
	paint.set_shader_parameter("turn", float(hash(game.hud.id) % 628) / 100.0)
	paint.set_shader_parameter("accent", Ui.ACCENT)
	_under(game, paint)


func _under(game: Node, paint: ShaderMaterial) -> void:
	var under := CanvasLayer.new()
	under.layer = -10
	game.add_child(under)
	var top := ColorRect.new()
	top.set_anchors_preset(Control.PRESET_FULL_RECT)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.material = paint
	under.add_child(top)


# ---- A table at night under a flat board ----

## Wood or cloth under the drawing, with a lamp over it and the moon coming in
## through a window. It stands still, so a calm game can go on resting.
func _table(game: Node, tint := 0.15, cloth := false, moon := 1.0, lamp := Vector2(0.5, 0.42)) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shared/stage/table.gdshader")
	paint.set_shader_parameter("relief", Place.Relief)
	paint.set_shader_parameter("drifts", Place.Drifts)
	paint.set_shader_parameter("tint", tint)
	paint.set_shader_parameter("cloth", 1.0 if cloth else 0.0)
	paint.set_shader_parameter("moon", moon)
	paint.set_shader_parameter("lamp", lamp)
	paint.set_shader_parameter("accent", Ui.ACCENT)
	_under(game, paint)


func ludo(game: Node) -> void:
	_table(game, 0.20, false, 1.0, Vector2(0.5, 0.42))


func snakes_ladders(game: Node) -> void:
	_table(game, 0.20, false, 1.0, Vector2(0.35, 0.3))


func chess(game: Node) -> void:
	_table(game, 0.20, false, 1.0, Vector2(0.66, 0.36))


func carrom(game: Node) -> void:
	_table(game, 0.20, false, 1.0, Vector2(0.5, 0.42))


func tic_tac_toe(game: Node) -> void:
	_table(game, 0.20, false, 1.0, Vector2(0.35, 0.3))


func bingo(game: Node) -> void:
	_table(game, 0.20, false, 1.0, Vector2(0.66, 0.36))


func matching_ends(game: Node) -> void:
	_table(game, 0.20, false, 1.0, Vector2(0.5, 0.42))


func quick_tables(game: Node) -> void:
	_table(game, 0.20, false, 1.0, Vector2(0.35, 0.3))


func flip_side(game: Node) -> void:
	_table(game, 0.20, false, 1.0, Vector2(0.66, 0.36))


func four_fall(game: Node) -> void:
	_table(game, 0.20, false, 1.0, Vector2(0.5, 0.42))


func fenced_in(game: Node) -> void:
	_table(game, 0.20, false, 1.0, Vector2(0.35, 0.3))


func kingmaker(game: Node) -> void:
	_table(game, 0.20, false, 1.0, Vector2(0.66, 0.36))


func seedlings(game: Node) -> void:
	_table(game, 0.20, false, 1.0, Vector2(0.5, 0.42))


func last_peg(game: Node) -> void:
	_table(game, 0.20, false, 1.0, Vector2(0.35, 0.3))


func walled_in(game: Node) -> void:
	_table(game, 0.20, false, 1.0, Vector2(0.66, 0.36))


func corner_only(game: Node) -> void:
	_table(game, 0.20, false, 1.0, Vector2(0.5, 0.42))


func borrowed_moves(game: Node) -> void:
	_table(game, 0.20, false, 1.0, Vector2(0.35, 0.3))


func three_and_take(game: Node) -> void:
	_table(game, 0.20, false, 1.0, Vector2(0.66, 0.36))


func out_of_air(game: Node) -> void:
	_table(game, 0.20, false, 1.0, Vector2(0.5, 0.42))


func fold_flat(game: Node) -> void:
	_table(game, 0.20, false, 1.0, Vector2(0.35, 0.3))


func patience(game: Node) -> void:
	_table(game, 0.17, true, 1.0, Vector2(0.5, 0.45))


func twenty_ones(game: Node) -> void:
	_table(game, 0.17, true, 1.0, Vector2(0.38, 0.36))


func up_down(game: Node) -> void:
	_table(game, 0.17, true, 1.0, Vector2(0.64, 0.4))


func free_tiles(game: Node) -> void:
	_table(game, 0.17, true, 1.0, Vector2(0.5, 0.45))


func clean_table(game: Node) -> void:
	_table(game, 0.17, true, 1.0, Vector2(0.38, 0.36))


func change_suit(game: Node) -> void:
	_table(game, 0.17, true, 1.0, Vector2(0.64, 0.4))


func quick_piles(game: Node) -> void:
	_table(game, 0.17, true, 1.0, Vector2(0.5, 0.45))


func blind_bids(game: Node) -> void:
	_table(game, 0.17, true, 1.0, Vector2(0.38, 0.36))


func tidy_hand(game: Node) -> void:
	_table(game, 0.17, true, 1.0, Vector2(0.64, 0.4))


func one_more_roll(game: Node) -> void:
	_table(game, 0.17, true, 1.0, Vector2(0.5, 0.45))


func nine_lids(game: Node) -> void:
	_table(game, 0.17, true, 1.0, Vector2(0.38, 0.36))


func under_cup(game: Node) -> void:
	_table(game, 0.17, true, 1.0, Vector2(0.64, 0.4))


func deck_of_trouble(game: Node) -> void:
	_table(game, 0.17, true, 1.0, Vector2(0.5, 0.45))


func spare_rooms(game: Node) -> void:
	_table(game, 0.17, true, 1.0, Vector2(0.38, 0.36))


# ---- More flat games with a place behind them ----

func brick_breaker(game: Node) -> void:
	_valley(game, 0.80, Vector3.ZERO, 60.0, 0.75, 0.6, -0.38)


func bubble_shooter(game: Node) -> void:
	_valley(game, 0.90, Vector3.ZERO, 70.0, 0.05, 0.6)


func row_drop(game: Node) -> void:
	_town(game, 0.80, Vector3.ZERO, 21)


func brick_echo(game: Node) -> void:
	_town(game, 0.88, Vector3.ZERO, 17)


func keep_up(game: Node) -> void:
	_town(game, 0.80, Vector3(0.2, 0.62, -1.0), 23)


func about_that_many(game: Node) -> void:
	_valley(game, 0.90, Vector3.ZERO, 60.0, 0.55, 0.5)


func chain_bloom(game: Node) -> void:
	_from_above(game, 22.0)
	# No moon on the pond: its sparks would look like the seeds.
	var pond := Place.sea(Vector3(0, -1, 0), 2.6, 400.0)
	pond.material_override.set_shader_parameter("rough", 0.28)
	_add(game, pond)


func in_stroke(game: Node) -> void:
	_from_above(game, 22.0)
	_add(game, Place.sea(Vector3(-0.3, 0.85, -0.5), 1.0, 400.0))


func long_rope(game: Node) -> void:
	_from_above(game)
	_add(game, Place.earth(Vector2(40, 40), Color(0.24, 0.24, 0.24), 2.6))


func two_a_side(game: Node) -> void:
	_from_above(game)
	_add(game, Place.field(Vector2(40, 40), Color(0.27, 0.27, 0.27), Vector2(0, 0.9)))


func crossroads(game: Node) -> void:
	_from_above(game)
	_add(game, Place.field(Vector2(40, 40), Color(0.27, 0.27, 0.27)))


func recoil_room(game: Node) -> void:
	_from_above(game)
	_add(game, Place.ground(Vector2(40, 40), Color(0.13, 0.13, 0.13)))


func two_step(game: Node) -> void:
	_valley(game, 0.86, Vector3.ZERO, 62.0, 0.35, 0.6, 0.45)
