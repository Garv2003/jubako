extends RefCounted
## Our own pictures of crumbs. Letters are parts, a dot is bare ground. Half rows
## are mirrored to the right. The first five are small, for the first levels.

const LIST := [
	# Cherry cake
	"..bb aaaa aaaa bbbb bbbb aaaa",
	# Leaf
	"...a..b. ..aaab.. .aabbaa. aaabaaaa aabaaaaa .baaaaa. b..aaa..",
	# Toadstool
	"..aa .aab aaaa abaa aaaa ..cc ..cc .ccc",
	# Fish
	"...bb... ..aaaa.b .aaaaabb aacaaabb aaaaaabb .aaaaabb ..aaaa.b ...bb...",
	# Flower
	"..aa .aaa aabb aabb .aaa ..aa c..c cccc",
	# Owl
	"a..... aa.aaa aaaaaa abbbaa abccba abccbd aabbad aaaaaa aabaab ababaa aaaaaa ..dd..",
	# Teapot
	".....cc..... ....bbbb.... ..aaaaaaaa.. .aaaaaaaaaab aabbbbbbbbab aaaaaaaaaab. baaaaaaaaab. .bacacacaab. ..aaaaaaaab. ..aaaaaaaa.. ...aaaaaa... ..bbbbbbbb..",
	# Beetle
	"..c... ...c.c ...ccc ..accc .aaaac c.abac .aaaac caabac .aaaac c.aaac ..aaac ....aa",
	# Sailing boat
	".....b...... .....ba..... ....abaa.... ...aabaaa... ..aaabaaaa.. .aaaabaaaaa. aaaaabaaaaaa .....b...... cccccccccccc .ccdccdccdc. ..cccccccc.. dddddddddddd",
	# Cat
	"b..... bb...b bab.bb aaaaaa aaaaaa accaaa acdaaa aaaaab aaaabd caaaad .aaaaa ..aaaa",
	# Hot-air balloon
	"...aab ..aabb .aaabb .aaabb .aaabb .aaabb ..aabb ...aab ....c. ....c. ....dd ....dd",
	# Candle
	".....a...... ....aa...... ....aba..... ....bba..... .....c...... ....dddd.... ....dddd.... ....dcdd.... ....dddc.... ....dddd.... .bbbbbbbbbb. ..bbbbbbbb..",
	# Snail
	"....bbbb.... ..bbccccb..a .bbcbbbbcb.a .bcbbccbcbaa .bcbcbcbcbaa .bcbcbbbcbaa .bbcbcccbbaa ..bbcbbbbaaa aaabbbbbaaa. .aaaaaaaaaa. ..aaaaaaaa.. dddddddddddd",
	# Umbrella
	".....a ...aab .aabbb aabbba abbbaa b.bb.a .....c .....c .....c .....c .....c .....c",
	# Butterfly
	"aa..c. abbaac abdbac abdbbc aabbbc .aaabc .abbac abdbac abddac aabbac .aaa.c ......",
	# Castle
	"b.b... bbb..d .b...d bbb.aa bcbaaa bbbaba bbbaaa bcbaaa bbbacc bbbacc bbbacc dddddd",
	# Ice cream
	"....aaaa.... ...aaaaaa... ..aabaaaba.. ..aaaaaaaa.. .ccccccccccc .cccdccccdc. ..cccccccc.. ..bbdbbdbb.. ...bdbbdb... ...bbddbb... ....bddb.... .....bb.....",
	# Turtle
	"............ ...bbbbb.... ..bcbbbcb... .bbbcbcbbb.. .bcbbcbbc.aa bbbcbbbcbbaa bcbbbcbbbcaa aaaaaaaaaaa. .aaaaaaaaa.. .aaa...aaa.. .aaa...aaa.. dddddddddddd",
	# Lighthouse
	"....cc..d... d...cc..dd.. dd.abba..dd. .dabccbad... ..abccba.... ...aaaa..... ...bbbb..... ...aaaa..... ..bbbbbb.... ..aaaaaa.... .bbbbbbbb... cccccccccccc",
	# Pear and plum
	"......c..... .....cc..... ....ac...... ...aaa...c.. ...aaaa.c... ..aaaaabbb.. .aabaabbbbb. .abaaabbcbbb .aaaaabcbbbb ..aaaabbbbbb ...aaa.bbbb. dddddddddddd",
	# Night
	"dddddddddddd ddaaaddddbdd daaadddddddd daaddddbdddd daaddddddddd daaadddadddd ddaaaaaddddd dddaaadddddd ccddddddccdd cccdddcccccd cccccccccccc cbccbcccbccb",
	# Robot
	".....c .....d ..dddd ..dabd ..dabd ..dddd ....cc .aaaaa .acdda .accca cacdda d.aaaa",
	# Tulip
	"..a..a b.aaaa b.aaaa .baaaa ..aaaa c..aaa cc..cc .cc.cc ..cccc ...ccc ....cc dddddd",
	# Whale
	"...c.c...... ....c....... ....c....... ..aaaaa....a .aaaaaaa..aa aabaaaaaa.a. aaaaaaaaaaaa aaaaaaaaaaa. dddddaaaaa.. .ddddddaa... bbbbbbbbbbbb bbbbbbbbbbbb",
	# Bee
	"..c......c.. ...c.cc.c... ....cccc.... ccc.cbbc.ccc cddcaaaacddc cdddccccdddc .cddaaaaddc. ..ccccccccc. ...caaaac... ...cccccc... ....aaaa.... .....cc.....",
	# Train
	"..dd........ .dd...bbbbbb ..c...bcccdb ..c...bcccdb .bbb..bbbbbb .aaaaaaaaaab aaaaaaaaaaab aaaaaaaaaaab bbbbbbbbbbbb .ccc.ccc.ccc .cdc.cdc.cdc dddddddddddd",
]
const SMALL := 5


## {cells: part numbers row by row or -1, wide, tall, parts}
static func get_picture(which: int) -> Dictionary:
	var rows: PackedStringArray = LIST[which].split(" ")
	var wide := 0
	for row in rows:
		wide = maxi(wide, row.length() if row.length() > 7 else row.length() * 2)
	var cells := PackedInt32Array()
	var parts := 0
	for row in rows:
		if row.length() <= 7:
			for i in range(row.length() - 1, -1, -1):
				row += row[i]
		for x in wide:
			var part := "abcdef".find(row[x]) if x < row.length() else -1
			cells.append(part)
			parts = maxi(parts, part + 1)
	return {"cells": cells, "wide": wide, "tall": rows.size(), "parts": parts}
