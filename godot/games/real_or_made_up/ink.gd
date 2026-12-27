extends RefCounted
## How much white each part of picture.gd adds, out of a square of 200 by 200,
## measured from pictures of each alone. The card adds the rest as a border, so
## that a picture and an empty card light up a face alike.

const AREA := [
	[3514, 3019, 3571, 3220, 3065, 3250, 4032, 3228, 2922, 2516, 2734, 3988, 2940],
	[756, 1547, 1840, 847, 1251, 1386],
	[1000, 1541, 734, 1188, 1141, 2287, 1065, 982, 718, 1053],
	[1575, 967, 1056, 1288, 1114, 1270, 1693, 1337, 1229, 1181],
	[-152, -105, -233, -199, -326, -173],
	[938, 1430, 1210, 2007, 2636, 1424, 2036, 1780],
]


static func of(spec: Array[int]) -> float:
	var sum := 0.0
	for part in spec.size():
		sum += AREA[part][spec[part]]
	return sum
