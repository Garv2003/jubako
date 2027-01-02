extends RefCounted
## Every game in the app, in menu order. A game lives in games/<id>/<id>.gd and
## has its checks and bot in games/<id>/test.gd.

## Category: [colour of its tray and highlights, key its sounds play in].
## Each colour is bright enough to read on black and to carry black text, and
## they differ in lightness as well as hue. Names are always shown too.
const GROUPS := {
	"Classics": [Color("d9a566"), 0],
	"Steer": [Color("ff8552"), 0],
	"Tap": [Color("ffc83d"), 2],
	"Aim": [Color("5cc8ff"), -3],
	"Think": [Color("4fe0a8"), -5],
	"Numbers": [Color("b9a2ff"), 4],
	"Versus": [Color("ff8fb8"), -1],
	"Cards": [Color("f2eee4"), 5],
	"Remember": [Color("c7e86b"), 1],
	"Together": [Color("ff6f7d"), 3],
	"Party": [Color("f07bf0"), -2],
}

## Categories whose games wait for the player.
const CALM := ["Classics", "Think", "Numbers", "Versus", "Cards", "Remember", "Party"]
## Games in those categories that never stand still, so they always run at full rate.
const LIVE := ["push_over", "walled_in", "face_off", "hair_trigger", "ghost_step", "munch_maze", "brick_breaker",
	"through_gap", "over_net", "spot_kick", "drop_and_double", "quick_piles", "row_drop",
	"short_lines", "stand_guard", "follow_that",
	"arms_length", "junk_mail", "barely_there", "two_ends", "full_brim"]

## How long one go takes, for "Pick for me". Everything else is over in a few minutes.
const MEDIUM := ["snakes_ladders", "carrom", "bingo", "matching_ends", "hand_cricket", "munch_maze", "word_search",
	"flip_side", "four_fall", "fenced_in", "seedlings", "nowhere_left", "borrowed_moves", "sent_there", "corner_only",
	"let_me_out", "patience", "twenty_ones", "pocket_dice", "free_tiles", "clean_table", "change_suit",
	"blind_bids", "tidy_hand", "one_more_roll", "nine_lids", "under_cup", "deck_of_trouble", "one_fence", "see_three",
	"all_four", "little_island", "secret_letters", "row_drop", "soft_shoes", "inkling", "island_hop", "six_pack",
	"in_your_head", "crossroads"]
const LONG := ["ludo", "chess", "quick_tables", "kingmaker", "long_way_round", "three_and_take", "round_the_bend",
	"spare_rooms", "winding_words", "hot_merge", "drop_and_double",
	"held_high", "word_by_word", "best_to_worst", "line_up", "add_a_beat", "say_and_pass"]

## Games that phones on one Wi-Fi can play at the same time: for one person, and
## with a score or a level to clear at the end.
const RACE := [
	"row_drop", "munch_maze", "brick_breaker", "bubble_shooter", "word_search", "maze", "sinkhole",
	"downdraft", "tunnel_turn", "ski_line", "low_pass", "long_hop", "stack", "overunder", "knife_edge",
	"two_step", "loose_orbit", "swing_out", "brick_echo", "dial_in", "deep_line", "ricochet", "short_putt",
	"bank_shot", "ten_down", "skipstone", "catch_rain", "all_white", "tip_over", "full_coat", "snug_fit",
	"safe_steps", "way_out", "black_ice", "leakproof", "shove", "even_odds", "hot_merge", "inkling",
	"island_hop", "six_pack", "drop_and_double", "one_crown", "weigh_up", "one_fence", "see_three",
	"all_four", "long_tail", "gathering_snow", "into_wind", "back_it_up", "thick_of_it", "feel_your_way",
	"soft_shoes", "last_peg", "patience", "twenty_ones", "up_down", "pocket_dice", "free_tiles",
	"deck_of_trouble", "spare_rooms", "blackout", "ghost_step", "shifty_pairs", "what_changed", "follow_that",
	"copy_tune", "back_to_door", "turntable", "one_more_room", "pour_over", "arrow_tangle", "right_door",
	"picture_belt", "bus_queue", "short_lines", "stand_guard", "from_here", "one_letter", "winding_words",
	"secret_letters", "four_groups", "one_lies", "join_pairs", "loose_knots", "turn_the_room", "fold_flat",
	"even_split", "three_of_me", "walk_through", "take_them_all", "little_island", "odd_shape",
	"two_flippers", "soft_landing", "heavy_feather", "swing_load", "lift_duty", "keep_them_up", "chain_bloom",
	"all_the_way", "patch_by_patch", "spot_rules", "bend_the_light", "camp_site", "lamp_each_room", "gear_up", "make_a_ten",
	"hex_heaps", "screw_loose", "ant_line", "down_the_hole", "yarn_ends", "tidy_shelf", "three_of_a_pile", "merge_orders"]

## Not for a party night: all win or lose together, or nobody wins at all.
const NO_NIGHT := ["long_rope", "table_lift", "one_way_each", "crossroads", "three_part_beast", "line_up", "two_ends"]

## id, title, category, how the saved best reads on the menu, and the fewest and
## most players when it is not a game for one.
const LIST := [
	["hand_cricket", "Hand Cricket", "Classics", "Beat rival %d", [1, 2]],
	["ludo", "Ludo", "Classics", "Won %d", [1, 4]],
	["snakes_ladders", "Snake Ladder", "Classics", "Won %d", [1, 4]],
	["row_drop", "Row Drop", "Classics", "Best %d"],
	["chess", "Chess", "Classics", "Beat level %d", [1, 2]],
	["munch_maze", "Munch Maze", "Classics", "Best %d"],
	["stone_paper", "Stone Paper", "Classics", "Beat rival %d", [1, 2]],
	["tic_tac_toe", "Tic Tac Toe", "Classics", "Beat level %d", [1, 2]],
	["carrom", "Carrom", "Classics", "Beat rival %d", [1, 2]],
	["bingo", "Bingo", "Classics", "Won %d", [1, 4]],
	["brick_breaker", "Brick Break", "Classics", "Level %d"],
	["bubble_shooter", "Bubble Pop", "Classics", "Level %d"],
	["word_search", "Word Search", "Classics", "Level %d"],
	["matching_ends", "Dominoes", "Classics", "%d won", [1, 4]],
	["quick_tables", "Backgammon", "Classics", "Beat rival %d", [1, 2]],
	["maze", "Tilt Maze", "Steer", "Level %d"],
	["sinkhole", "Sinkhole", "Steer", "Best %d"],
	["downdraft", "Downdraft", "Steer", "Best %d"],
	["tunnel_turn", "Tunnel Turn", "Steer", "Best %d"],
	["ski_line", "Ski Line", "Steer", "Best %d"],
	["low_pass", "Low Pass", "Steer", "Best %d"],
	["long_hop", "Long Hop", "Steer", "Best %d"],
	["stack", "Block Drop", "Tap", "Best %d"],
	["overunder", "Overunder", "Tap", "Best %d"],
	["knife_edge", "Knife Edge", "Tap", "Best %d"],
	["two_step", "Two Step", "Tap", "Best %d"],
	["loose_orbit", "Loose Orbit", "Tap", "Best %d"],
	["swing_out", "Swing Out", "Tap", "Best %d"],
	["brick_echo", "Brick Echo", "Tap", "Best %d"],
	["dial_in", "Dial In", "Tap", "Best %d"],
	["deep_line", "Deep Line", "Steer", "Best %d"],
	["ricochet", "Ricochet", "Aim", "Board %d"],
	["short_putt", "Short Putt", "Aim", "Best %d"],
	["bank_shot", "Bank Shot", "Aim", "Best %d"],
	["ten_down", "Ten Down", "Aim", "Best %d"],
	["skipstone", "Skipstone", "Aim", "Best %d"],
	["last_stone", "Last Stone", "Aim", "Beat rival %d", [1, 2]],
	["thread_pair", "Thread Pair", "Aim", "Beat rival %d", [1, 2]],
	["hill_and_wind", "Hill & Wind", "Aim", "Beat rival %d", [1, 2]],
	["catch_rain", "Catch Rain", "Aim", "Best %d"],
	["exact_zero", "Exactly Zero", "Aim", "Beat rival %d", [1, 2]],
	["all_white", "All White", "Think", "Board %d"],
	["tip_over", "Tip Over", "Think", "Level %d"],
	["full_coat", "Full Coat", "Think", "Room %d"],
	["snug_fit", "Snug Fit", "Think", "Box %d"],
	["safe_steps", "Safe Steps", "Think", "Board %d"],
	["way_out", "Way Out", "Think", "Level %d"],
	["black_ice", "Black Ice", "Think", "Level %d"],
	["leakproof", "Leakproof", "Think", "Board %d"],
	["shove", "Shove", "Think", "Level %d"],
	["even_odds", "Even Odds", "Think", "Board %d"],
	["hot_merge", "Hot Merge", "Numbers", "Best %d"],
	["inkling", "Inkling", "Numbers", "Board %d"],
	["island_hop", "Island Hop", "Numbers", "Map %d"],
	["six_pack", "Six Pack", "Numbers", "Board %d"],
	["drop_and_double", "Drop Double", "Numbers", "Best %d"],
	["one_crown", "One Crown", "Numbers", "Board %d"],
	["weigh_up", "Weigh It Up", "Numbers", "Level %d"],
	["one_fence", "One Fence", "Numbers", "Meadow %d"],
	["see_three", "See Three", "Numbers", "City %d"],
	["all_four", "All Four", "Numbers", "Best %d"],
	["make_a_ten", "Make a Ten", "Numbers", "Best %d"],
	["merge_orders", "Merge Orders", "Numbers", "Best %d"],
	["flip_side", "Flip Side", "Versus", "Beat level %d", [1, 2]],
	["four_fall", "Four Fall", "Versus", "Beat level %d", [1, 2]],
	["fenced_in", "Fenced In", "Versus", "Beat level %d", [1, 2]],
	["kingmaker", "Kingmaker", "Versus", "Beat level %d", [1, 2]],
	["seedlings", "Seedlings", "Versus", "Beat level %d", [1, 2]],
	["long_tail", "Long Tail", "Steer", "Best %d"],
	["gathering_snow", "Snowball", "Steer", "Best %d"],
	["into_wind", "Into Wind", "Steer", "Race %d"],
	["back_it_up", "Back It Up", "Steer", "Day %d"],
	["thick_of_it", "Thick of It", "Steer", "Best %d"],
	["feel_your_way", "Feel a Way", "Steer", "Best %d"],
	["soft_shoes", "Soft Shoes", "Steer", "Room %d"],
	["last_peg", "Last Peg", "Think", "Board %d"],
	["patience", "Patience", "Cards", "Deal %d"],
	["twenty_ones", "Twenty Ones", "Cards", "Best %d"],
	["up_down", "Up Down", "Cards", "Best %d"],
	["pocket_dice", "Pocket Dice", "Cards", "Best %d"],
	["free_tiles", "Free Tiles", "Cards", "Table %d"],
	["clean_table", "Clean Table", "Cards", "Beat rival %d", [1, 2]],
	["change_suit", "Change Suit", "Cards", "%d won", [1, 4]],
	["quick_piles", "Quick Piles", "Cards", "Beat rival %d", [1, 2]],
	["blind_bids", "Secret Nine", "Cards", "Beat rival %d", [1, 2]],
	["tidy_hand", "Tidy Hand", "Cards", "Beat rival %d", [1, 2]],
	["one_more_roll", "Roll Again", "Cards", "%d won", [1, 4]],
	["nine_lids", "Nine Lids", "Cards", "Best %d", [1, 4]],
	["under_cup", "Under a Cup", "Cards", "%d won", [1, 6]],
	["deck_of_trouble", "Trouble Deck", "Cards", "Dungeon %d"],
	["spare_rooms", "Spare Rooms", "Cards", "Deal %d"],
	["push_over", "Push Over", "Versus", "Beat rival %d", [1, 2]],
	["walled_in", "Walled In", "Versus", "Beat rival %d", [1, 2]],
	["face_off", "Face Off", "Versus", "Beat rival %d", [1, 2]],
	["hair_trigger", "Hair Trigger", "Versus", "Beat rival %d", [1, 2]],
	["nowhere_left", "Nowhere Left", "Versus", "Beat level %d", [1, 2]],
	["borrowed_moves", "Borrowed", "Versus", "Beat level %d", [1, 2]],
	["sent_there", "Sent There", "Versus", "Beat level %d", [1, 2]],
	["corner_only", "Corners Only", "Versus", "Beat level %d", [1, 2]],
	["long_way_round", "Long Way", "Versus", "Beat level %d", [1, 2]],
	["through_gap", "Mind the Gap", "Versus", "Beat rival %d", [1, 2]],
	["spot_kick", "Spot Kick", "Versus", "Beat rival %d", [1, 2]],
	["over_net", "Over the Net", "Versus", "Beat rival %d", [1, 2]],
	["arms_length", "Arm's Length", "Versus", "Beat rival %d", [1, 2]],
	["junk_mail", "Junk Mail", "Versus", "Beat rival %d", [1, 2]],
	["barely_there", "Barely There", "Versus", "Beat rival %d", [1, 2]],
	["two_ends", "Two Ends", "Versus", "Best %d", [1, 2]],
	["corner_hare", "Corner Hare", "Versus", "Beat level %d", [1, 2]],
	["let_me_out", "Let Me Out", "Versus", "Beat level %d", [1, 2]],
	["three_and_take", "Three & Take", "Versus", "Beat level %d", [1, 2]],
	["round_the_bend", "Round a Bend", "Versus", "Beat level %d", [1, 2]],
	["out_of_air", "Out of Air", "Versus", "Beat level %d", [1, 2]],
	["drift_ring", "Drift Ring", "Tap", "Best %d", [1, 2]],
	["blackout", "Blackout", "Remember", "Best %d"],
	["ghost_step", "Ghost Step", "Remember", "Best %d"],
	["shifty_pairs", "Shifty Pairs", "Remember", "Best %d"],
	["what_changed", "What Changed", "Remember", "Best %d"],
	["follow_that", "Follow That", "Remember", "Best %d"],
	["copy_tune", "Copy a Tune", "Remember", "Best %d"],
	["back_to_door", "Back to Door", "Remember", "Best %d"],
	["turntable", "Turntable", "Think", "Best %d"],
	["one_more_room", "One More", "Think", "Best %d"],
	["pour_over", "Pour Over", "Think", "Tray %d"],
	["arrow_tangle", "Arrow Tangle", "Think", "Level %d"],
	["right_door", "Right Door", "Think", "Level %d"],
	["picture_belt", "Picture Belt", "Think", "Level %d"],
	["bus_queue", "Bus Queue", "Think", "Level %d"],
	["short_lines", "Short Lines", "Think", "Best %d"],
	["stand_guard", "Stand Guard", "Think", "Best %d"],
	["from_here", "From Here", "Think", "Picture %d"],
	["one_letter", "One Letter", "Think", "Level %d"],
	["winding_words", "Wind a Word", "Think", "Best %d"],
	["secret_letters", "Secret Signs", "Think", "Saying %d"],
	["four_groups", "Four Groups", "Think", "Table %d"],
	["one_lies", "One Lies", "Think", "Case %d"],
	["join_pairs", "Join Pairs", "Think", "Garden %d"],
	["loose_knots", "Loose Knots", "Think", "Net %d"],
	["turn_the_room", "Turn a Room", "Think", "Room %d"],
	["fold_flat", "Fold It Flat", "Think", "Shape %d"],
	["even_split", "Even Split", "Think", "Best %d"],
	["three_of_me", "Three of Me", "Think", "Room %d"],
	["walk_through", "Robot Walk", "Think", "Floor %d"],
	["take_them_all", "Take All", "Think", "Board %d"],
	["little_island", "My Island", "Think", "Best %d"],
	["all_the_way", "All the Way", "Think", "Board %d"],
	["patch_by_patch", "Patchwork", "Think", "Cloth %d"],
	["spot_rules", "Spot Rules", "Think", "Board %d"],
	["bend_the_light", "Bend Light", "Think", "Room %d"],
	["camp_site", "Camp Site", "Think", "Camp %d"],
	["lamp_each_room", "Lamp Rooms", "Think", "House %d"],
	["gear_up", "Gear Up", "Think", "Box %d"],
	["hex_heaps", "Hex Heaps", "Think", "Best %d"],
	["screw_loose", "Screw Loose", "Think", "Board %d"],
	["ant_line", "Ant Line", "Think", "Picture %d"],
	["down_the_hole", "Down a Hole", "Think", "Square %d"],
	["yarn_ends", "Yarn Ends", "Think", "Picture %d"],
	["tidy_shelf", "Tidy Shelf", "Think", "Shop %d"],
	["three_of_a_pile", "Pile of 3", "Think", "Heap %d"],
	["odd_shape", "Odd Shape", "Tap", "Best %d"],
	["two_flippers", "Two Flippers", "Tap", "Best %d"],
	["soft_landing", "Soft Land", "Tap", "Best %d"],
	["heavy_feather", "Feather", "Tap", "Best %d"],
	["swing_load", "Swing Load", "Tap", "Best %d"],
	["lift_duty", "Lift Duty", "Tap", "Best %d"],
	["keep_them_up", "Keep Them Up", "Tap", "Best %d"],
	["chain_bloom", "One Bloom", "Tap", "Best %d"],
	["not_me", "Not Me", "Together", "Won %d", [1, 4]],
	["which_me", "Which Me", "Together", "Won %d", [1, 4]],
	["here_cat", "Here, Cat", "Together", "Won %d", [1, 4]],
	["recoil_room", "Recoil Room", "Together", "Won %d", [1, 4]],
	["low_tide", "Low Tide", "Together", "Won %d", [1, 4]],
	["last_brake", "Last Brake", "Together", "Won %d", [1, 4]],
	["long_rope", "Long Rope", "Together", "Best %d", [1, 4]],
	["table_lift", "Table Lift", "Together", "Best %d", [1, 4]],
	["one_way_each", "One Way Each", "Together", "Best %d", [1, 4]],
	["crossroads", "Crossroads", "Together", "Best %d", [1, 4]],
	["in_stroke", "In Stroke", "Together", "Won %d", [1, 4]],
	["two_a_side", "Two a Side", "Together", "Won %d", [1, 4]],
	["finger_tangle", "Finger Knot", "Together", "Won %d", [2, 4]],
	["tippy_plate", "Tippy Plate", "Together", "Won %d", [1, 4]],
	["you_cut", "You Cut", "Together", "Won %d", [1, 4]],
	["in_your_head", "In Your Head", "Together", "Won %d", [1, 4]],
	["peek_throw", "Peek Throw", "Together", "Won %d", [1, 4]],
	["corner_flip", "Corner Flip", "Together", "Won %d", [1, 4]],
	["hot_crown", "Hot Crown", "Together", "Won %d", [1, 4]],
	["land_loop", "Land Loop", "Together", "Won %d", [1, 4]],
	["all_at_once", "All at Once", "Together", "Won %d", [1, 4]],
	["keep_up", "Keep Up", "Together", "Won %d", [1, 4]],
	["same_same", "Same, Same", "Together", "Won %d", [1, 4]],
	["about_that_many", "About Many", "Together", "Won %d", [1, 4]],
	["going_going", "Going, Going", "Together", "Won %d", [1, 4]],
	["tongue_out", "Tongue Out", "Together", "Won %d", [1, 4]],
	["when_it_looks", "Owl Looks", "Together", "Won %d", [1, 4]],
	["copy_of_copy", "Copy Chain", "Party", "Played %d", [3, 10]],
	["one_line_each", "One Line", "Party", "Played %d", [3, 10]],
	["three_part_beast", "Mixed Beast", "Party", "Played %d", [3, 10]],
	["who_drew_it", "Who Drew It?", "Party", "Played %d", [3, 10]],
	["eyes_shut", "Eyes Shut", "Party", "Played %d", [3, 10]],
	["five_strokes", "Five Strokes", "Party", "Played %d", [4, 10]],
	["blank_one", "Blank One", "Party", "Played %d", [3, 10]],
	["loose_plank", "Loose Plank", "Party", "Played %d", [5, 10]],
	["whats_in_box", "Sock Box", "Party", "Played %d", [3, 8]],
	["lowest_alone", "Lowest Alone", "Party", "Played %d", [3, 10]],
	["how_many_of_us", "How Many?", "Party", "Played %d", [4, 10]],
	["hide_and_peek", "Hide & Peek", "Party", "Played %d", [3, 10]],
	["held_high", "Held High", "Party", "Played %d", [3, 10]],
	["word_by_word", "Word by Word", "Party", "Played %d", [4, 10]],
	["say_it_like", "Say It Like", "Party", "Played %d", [3, 10]],
	["somewhere_between", "In Between", "Party", "Played %d", [3, 10]],
	["name_that_many", "Name So Many", "Party", "Played %d", [4, 10]],
	["say_and_pass", "Say & Pass", "Party", "Played %d", [3, 10]],
	["line_up", "Line Up", "Party", "Played %d", [3, 10]],
	["best_to_worst", "Best & Worst", "Party", "Played %d", [3, 10]],
	["real_or_made_up", "Real or Not?", "Party", "Played %d", [3, 10]],
	["add_a_beat", "Add a Beat", "Party", "Played %d", [3, 10]],
	["full_brim", "Full to Brim", "Party", "Played %d", [3, 10]],
]


static func script_path(id: String) -> String:
	return "res://games/%s/%s.gd" % [id, id]


static func test_path(id: String) -> String:
	return "res://games/%s/test.gd" % id


static func thumb_path(id: String) -> String:
	return "res://games/%s/thumb.png" % id


static func ids() -> Array[String]:
	var found: Array[String] = []
	for entry in LIST:
		found.append(entry[0])
	return found


## The list entry, or one made up for a game that is not listed yet.
static func entry(id: String) -> Array:
	for item in LIST:
		if item[0] == id:
			return item
	return [id, id.capitalize(), "Steer", "Best %d"]


## The fewest and most people who can play.
static func players(item: Array) -> Array:
	return item[4] if item.size() > 4 else [1, 1]


## 0 for a quick game, 1 for about ten minutes, 2 for longer.
static func length(item: Array) -> int:
	if item[0] in LONG:
		return 2
	return 1 if item[0] in MEDIUM or item[2] == "Party" else 0


## Up to `most` games for `people` and a length (-1 for any), the best fitting
## length first, new to this player before known, and of different kinds.
static func pick(people: int, long: int, known: Dictionary, most := 3) -> Array:
	var found := LIST.filter(func(item: Array) -> bool:
		var fits := players(item)
		return fits[0] <= people and people <= fits[1])
	found.shuffle()
	var rank := {}
	for item in found:
		rank[item[0]] = (0 if long < 0 else absi(length(item) - long) * 10) + int(known.get(item[0], 0) > 0)
	var kinds := {}
	var order := range(found.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var one: int = rank[found[a][0]]
		var two: int = rank[found[b][0]]
		return one < two if one != two else a < b)
	# The first of each kind, then the rest, without leaving the length asked for.
	for i in order:
		var item: Array = found[i]
		kinds[item[2]] = kinds.get(item[2], -1) + 1
		rank[item[0]] = rank[item[0]] / 10 * 1000 + kinds[item[2]] * 10 + rank[item[0]] % 10
	order.sort_custom(func(a: int, b: int) -> bool:
		var one: int = rank[found[a][0]]
		var two: int = rank[found[b][0]]
		return one < two if one != two else a < b)
	return order.slice(0, most).map(func(i: int) -> Array: return found[i])


## The games for a party night that all these people can play at once.
static func night_games(people: int) -> Array:
	return LIST.filter(func(item: Array) -> bool:
		var fits := players(item)
		# With three, there are no teams to race through the maze of Eyes Shut.
		return fits[1] > 1 and fits[0] <= people and people <= fits[1] and length(item) < 2 \
			and item[0] not in NO_NIGHT and not (item[0] == "eyes_shut" and people < 4))


## The next game of a night: not one of `used`, and another kind than the last.
static func night_pick(people: int, used: Array, last := "") -> String:
	var all := night_games(people)
	var fresh := all.filter(func(item: Array) -> bool: return item[0] not in used)
	if fresh.is_empty():
		fresh = all.filter(func(item: Array) -> bool: return item[0] != last)
	var other := fresh.filter(func(item: Array) -> bool: return last == "" or item[2] != entry(last)[2])
	return (other if not other.is_empty() else fresh).pick_random()[0]


## Whether a game stands still until somebody does something.
static func calm(id: String) -> bool:
	return entry(id)[2] in CALM and id not in LIVE
