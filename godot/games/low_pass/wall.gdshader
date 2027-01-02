shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
// A unit box seen as a piece of castle wall: stones, slits, and battlements cut
// out of its top, so that the highest stone is exactly where the dart would hit.

uniform sampler2D soil : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 mist : source_color = vec3(0.115, 0.165, 0.235);
uniform float light = 1.0; // less far away

varying vec3 place; // in units of the valley
varying vec3 size;
varying vec3 out_way;

const float TEETH = 0.34; // how deep the gaps are
const vec3 MOON = vec3(-0.52, 0.47, 0.71);

float dice(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	out_way = NORMAL * sign(dot(NORMAL, VERTEX - vec3(0.0, 0.5, 0.0))); // always outwards
	if (out_way.y > 0.5) {
		VERTEX.y -= TEETH / size.y; // the walk behind the teeth
	}
	place = VERTEX * size + vec3(MODEL_MATRIX[3].x, 0.0, 0.0);
}

void fragment() {
	vec3 n = normalize(out_way);
	vec2 p = abs(n.x) > 0.5 ? place.zy : abs(n.y) > 0.5 ? place.xz : place.xy;
	float below = size.y - place.y;
	float soft = clamp(fwidth(p.y) * 3.0, 0.0, 1.0);
	// Whole teeth on every wall, however wide it is.
	float along = abs(n.x) > 0.5 ? place.z / size.z + 0.5 : (place.x - MODEL_MATRIX[3].x) / size.x + 0.5;
	float wide = abs(n.x) > 0.5 ? size.z : size.x;
	float many = max(2.0, floor(wide / 0.62)) - 0.42;
	if (abs(n.y) < 0.5 && below < TEETH && fract(along * many) > 0.58) {
		discard;
	}
	vec2 stone = vec2(0.52, 0.27);
	float row = floor(p.y / stone.y);
	float x = p.x / stone.x + 0.5 * mod(row, 2.0) + dice(vec2(row, 3.0)) * 0.35;
	float own = dice(vec2(floor(x), row));
	vec2 in_it = vec2(fract(x), fract(p.y / stone.y)) * stone;
	float edge = min(min(in_it.x, stone.x - in_it.x), min(in_it.y, stone.y - in_it.y));
	vec3 fine = texture(soil, p * 1.1).rgb;
	vec3 ink = vec3(0.45, 0.455, 0.47) * (0.72 + 0.42 * own) * mix(0.42, 1.0, mix(smoothstep(0.0, 0.03, edge), 0.9, soft));
	ink *= 0.64 + 0.7 * texture(soil, p * vec2(0.7, 0.05)).b;
	n = normalize(n + vec3(fine.r - 0.5, 0.0, fine.g - 0.5) * 0.6);
	vec3 c = ink * (vec3(0.92, 0.96, 1.06) * max(0.0, dot(n, MOON)) * 1.7 + vec3(0.24, 0.30, 0.39) * (1.0 + 0.4 * n.y));
	if (abs(out_way.y) < 0.5) {
		// A ledge under the teeth, with its shadow.
		c *= 1.0 + 0.35 * step(abs(below - TEETH - 0.05), 0.05) - 0.5 * smoothstep(0.30, 0.0, below - TEETH - 0.10) * step(TEETH + 0.10, below);
		c *= mix(0.55, 1.0, smoothstep(0.0, 0.9, place.y));
		if (abs(out_way.z) > 0.5 && size.y > 2.6) {
			// Slits, a few of them with a lamp behind.
			vec2 cell = vec2(along * max(1.0, floor(size.x / 1.5)), place.y / 2.1);
			vec2 at = (fract(cell) - vec2(0.5, 0.55)) * vec2(size.x / max(1.0, floor(size.x / 1.5)), 2.1);
			float hole = step(abs(at.x), 0.065) * step(abs(at.y), 0.30);
			if (floor(cell.y + 1.0) * 2.1 < size.y - 0.3) {
				float lit = step(0.62, dice(floor(cell) + MODEL_MATRIX[3].x));
				c = mix(c, mix(vec3(0.01), vec3(1.0, 0.72, 0.38), lit), hole);
			}
		}
	}
	if (!FRONT_FACING) {
		c *= 0.7; // the inner side of the far teeth
	}
	ALBEDO = mix(mist * 0.55, c, light);
}
