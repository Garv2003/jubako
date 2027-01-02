shader_type spatial;
render_mode unshaded, fog_disabled;
// Houses at night, far or near. Some windows are lit.

uniform vec3 wall : source_color = vec3(0.11);
uniform vec3 mist : source_color = vec3(0.115, 0.165, 0.235);
uniform vec3 lamp : source_color = vec3(0.90, 0.76, 0.55);
uniform vec3 accent : source_color = vec3(0.85); // some windows have the colour of the game
uniform float street = 0.16; // light that comes up from between the houses
uniform vec2 window = vec2(0.9, 1.2);
uniform float lit = 0.32;
uniform float mist_top = 10.0;
uniform float haze = 0.35;

varying vec3 place;
varying vec3 facing;
varying float own;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
	own = fract(dot(MODEL_MATRIX[3].xz, vec2(0.731, 0.377)));
}

float dice(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	bool top = facing.y > 0.6;
	float along = abs(facing.x) > abs(facing.z) ? place.z : place.x;
	vec2 at = vec2(along, place.y) / window;
	vec2 cell = floor(at);
	vec2 in_it = abs(fract(at) - 0.5);
	float soft = fwidth(at.y) + 0.02;
	float glass = (1.0 - smoothstep(0.24, 0.24 + soft, in_it.x)) * (1.0 - smoothstep(0.30, 0.30 + soft, in_it.y));
	float pick = dice(cell + own * 91.0);
	float on = step(1.0 - lit, pick) * (0.45 + 0.55 * fract(pick * 37.0));
	float light = 0.55 + 0.45 * max(0.0, dot(facing, normalize(vec3(-0.7, 0.5, 0.5))));
	vec3 c = wall * light * (0.8 + 0.4 * own) * (top ? 1.3 : 1.0);
	if (!top) {
		// Most of a floor is dark or lit together, as in an office.
		float whole = step(0.90, dice(vec2(cell.y, own * 57.0)));
		on = max(on, whole * 0.5);
		vec3 bulb = fract(pick * 71.0) > 0.72 ? accent : lamp;
		c = mix(c, mix(vec3(0.03), bulb, on), glass);
		c += street * exp(-max(0.0, place.y) / (mist_top * 0.35)) * (0.6 + 0.4 * own);
	}
	float fog = clamp(haze + 0.7 * exp(-max(0.0, place.y) / mist_top) * step(0.01, haze), 0.0, 1.0);
	ALBEDO = mix(c, mist, fog * (1.0 - on * glass * 0.6));
}
