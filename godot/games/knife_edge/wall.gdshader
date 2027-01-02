shader_type spatial;
render_mode diffuse_burley, specular_disabled;
// A unit box hanging below y 0, seen as a high castle wall: flagstones to roll
// on, a ledge under them, and rows of blocks that go down into the mist.

uniform sampler2D soil : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float light = 1.0;

varying vec3 place; // in units of the game
varying vec3 size;
varying vec3 flat_way;

float dice(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	place = VERTEX * size;
	flat_way = abs(NORMAL);
}

void fragment() {
	bool top = flat_way.y > 0.5;
	vec2 p = top ? (size.x > size.z ? place.xz : place.zx) : flat_way.x > 0.5 ? place.zy : place.xy;
	vec2 stone = top ? vec2(0.62, min(size.x, size.z) / 2.0) : vec2(0.66, 0.34);
	float row = floor(p.y / stone.y);
	float x = p.x / stone.x + 0.5 * mod(row, 2.0) + dice(vec2(row, 3.0)) * 0.3;
	float own = dice(vec2(floor(x), row));
	vec2 in_it = vec2(fract(x), fract(p.y / stone.y)) * stone;
	float edge = min(min(in_it.x, stone.x - in_it.x), min(in_it.y, stone.y - in_it.y));
	float soft = clamp(fwidth(p.y) * 4.0, 0.0, 1.0);
	float joint = mix(smoothstep(0.0, 0.035, edge), 0.9, soft);
	float grain = texture(soil, p * 0.9).b;
	float worn = texture(soil, p * 0.21 + 0.3).b;
	vec3 ink = vec3(0.72, 0.73, 0.75) * (0.74 + 0.36 * own) * mix(0.35, 1.0, joint) * (0.62 + 0.45 * grain + 0.35 * worn);
	if (top) {
		// Worn pale along both edges, so that they are easy to see.
		float rim = (size.x > size.z ? size.z : size.x) / 2.0 - abs(p.y);
		ink = mix(ink, vec3(0.95), 0.75 * smoothstep(0.09, 0.03, rim));
	} else {
		float below = -place.y;
		ink *= 0.60 + 0.5 * texture(soil, p * vec2(0.6, 0.04)).b;
		ink *= 1.0 + 0.5 * step(below, 0.10) - 0.55 * smoothstep(0.45, 0.10, below) * step(0.10, below);
		ink *= exp(-below * 0.16);
	}
	ALBEDO = ink * light;
	ROUGHNESS = 1.0;
}
