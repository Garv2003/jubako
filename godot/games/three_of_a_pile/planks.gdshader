shader_type spatial;
// Wood that takes light and shadows: the boards of the table, and the box and the
// tray cut from one piece each. With `cloth` it is felt.

uniform sampler2D relief : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D drifts : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float tint = 0.2;
uniform float board = 0.0; // how wide a board is, 0 for one piece
uniform float cloth = 0.0;
uniform bool along_x = false; // the way the grain runs

varying vec3 place;
varying vec3 facing;

float dice(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = abs(normalize(mat3(MODEL_MATRIX) * NORMAL));
}

void fragment() {
	vec2 p = along_x ? vec2(facing.y > 0.6 ? place.z : place.y + 7.0, place.x) : vec2(facing.y > 0.6 ? place.x : place.y + 7.0, place.z);
	float c;
	if (cloth > 0.5) {
		float weave = texture(relief, place.xz * 1.1).a - 0.5;
		float worn = texture(drifts, place.xz * 0.06).a - 0.5;
		c = tint * (0.95 + weave * 0.5 + worn * 0.5);
		ROUGHNESS = 1.0;
		SPECULAR = 0.1;
	} else {
		float number = board > 0.0 ? floor(p.x / board) : 0.0;
		float x = board > 0.0 ? fract(p.x / board) : 0.5;
		float own = dice(number + 3.0);
		vec2 g = vec2(p.x * 0.30 + own * 7.0, p.y * 0.025 + own * 3.0);
		float wave = texture(drifts, g * vec2(0.25, 0.6)).a;
		float ring = sin((g.x * 6.0 + wave * 7.0) * 6.2832) * 0.5 + 0.5;
		float line = texture(relief, vec2(p.x * 0.42 + own, p.y * 0.018)).b;
		c = tint * (0.80 + 0.22 * own + 0.18 * ring + 0.6 * (line - 0.5));
		float wide = max(board, 0.01);
		float joint = board > 0.0 ? smoothstep(0.0, 0.03 / wide, x) * smoothstep(0.0, 0.03 / wide, 1.0 - x) : 1.0;
		c *= 0.2 + 0.8 * joint;
		ROUGHNESS = 0.55 - 0.15 * ring;
		SPECULAR = 0.35;
	}
	ALBEDO = vec3(c);
}
