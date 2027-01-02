shader_type spatial;
render_mode unshaded, fog_disabled;
// Castles and old houses by moonlight. They carry their own light, as the
// mountains do. Stones are laid by the UV, which is in metres.

uniform sampler2D soil : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 accent : source_color = vec3(1.0);
uniform vec3 lamp : source_color = vec3(1.0, 0.80, 0.50);
uniform vec3 moon = vec3(-0.55, 0.50, 0.66);
uniform vec3 mist : source_color = vec3(0.115, 0.165, 0.235);
uniform float haze = 0.0;
uniform float mist_top = 0.0; // how high the mist lies, 0 for none
uniform float bright = 1.0;
uniform int only = 0; // for the photo tool: 1 all but cloth, 2 cloth alone

varying vec3 out_way;
varying float kind;
varying float high;

float dice(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	out_way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	kind = COLOR.a;
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec2 p = UV;
	vec3 worn = texture(soil, p * 0.17).rgb;
	vec3 fine = texture(soil, p * 0.9).rgb;
	vec3 n = normalize(out_way);
	float soft = clamp(fwidth(p.y) * 2.5, 0.0, 1.0); // far off, the joints go
	vec3 ink = vec3(0.34);
	float rough = 0.0;
	if (kind > 0.95) {
		// Blocks in rows, each with its own tone, its edges worn.
		float row = floor(p.y / 0.42);
		float x = p.x / 0.78 + 0.5 * mod(row, 2.0) + dice(vec2(row, 3.0)) * 0.35;
		vec2 in_it = vec2(fract(x) * 0.78, fract(p.y / 0.42) * 0.42);
		float own = dice(vec2(floor(x), row));
		float edge = min(min(in_it.x, 0.78 - in_it.x), min(in_it.y, 0.42 - in_it.y));
		float joint = mix(smoothstep(0.0, 0.045, edge), 0.9, soft);
		ink = vec3(0.40, 0.405, 0.42) * (0.72 + 0.42 * own * (1.0 - soft * 0.5)) * mix(0.42, 1.0, joint);
		// Rain has left dark streaks from the top down.
		ink *= 0.62 + 0.75 * texture(soil, p * vec2(0.55, 0.035)).b;
		rough = 0.6;
	} else if (kind > 0.85) {
		float row = floor(p.y / 0.26);
		float x = p.x / 0.34 + 0.5 * mod(row, 2.0);
		float own = dice(vec2(floor(x), row));
		float lap = fract(p.y / 0.26);
		ink = vec3(0.155, 0.17, 0.205) * (0.7 + 0.6 * own * (1.0 - soft)) * mix(0.55 + 0.6 * lap, 0.9, soft);
		rough = 0.3;
	} else if (kind > 0.75) {
		ink = vec3(0.11, 0.10, 0.095) * (0.7 + 0.6 * texture(soil, p * vec2(3.0, 0.2)).b);
	} else if (kind > 0.55 && kind < 0.65) {
		ink = accent * 0.9;
	} else if (kind > 0.45 && kind < 0.55) {
		ink = vec3(0.010, 0.012, 0.018);
	} else if (kind < 0.35) {
		// A crag: snow where it can lie, bare rock where it is steep.
		float steep = smoothstep(0.44, 0.62, n.y + (worn.b - 0.5) * 0.7 + (fine.b - 0.5) * 0.3);
		ink = mix(vec3(0.12, 0.125, 0.14) * (0.45 + 0.8 * worn.b + 0.5 * fine.b), vec3(0.50, 0.54, 0.60), steep);
		rough = 0.9;
	} else if (kind < 0.45) {
		ink = vec3(0.47, 0.47, 0.46) * (0.65 + 0.55 * worn.b);
		rough = 0.25;
	}
	n = normalize(n + vec3((fine.rg - 0.5) * rough, 0.0).xzy);
	float key = max(0.0, dot(n, normalize(moon)));
	float sky = 0.5 + 0.5 * n.y;
	vec3 light = vec3(0.92, 0.96, 1.06) * key * 1.75 + vec3(0.17, 0.23, 0.31) * (0.5 + 0.8 * sky);
	vec3 c = ink * light * COLOR.rgb * bright;
	if (kind > 0.65 && kind < 0.75) {
		vec2 pane = abs(fract(p * 3.0) - 0.5);
		c = lamp * (0.80 + 0.35 * fine.b) * mix(smoothstep(0.5, 0.44, max(pane.x, pane.y)), 0.9, soft);
	}
	bool cloth = kind > 0.55 && kind < 0.65;
	if ((only == 1 && cloth) || (only == 2 && !cloth)) {
		discard;
	}
	float fog = haze;
	if (mist_top > 0.0) {
		fog = clamp(haze + 0.9 * exp(-max(0.0, high + 8.0) / mist_top), 0.0, 1.0);
	}
	ALBEDO = mix(c, mist, fog);
}
