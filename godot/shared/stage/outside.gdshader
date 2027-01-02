shader_type canvas_item;
// Ground at night from above, behind a flat game: grass, earth, snow or paving
// under a lamp, with the shadow of a fir over a corner. Nothing moves, so the
// screen can rest.

uniform sampler2D ground : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D soil : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D branch : hint_default_black, filter_linear_mipmap;
uniform int kind = 0; // 0 grass, 1 earth, 2 snow, 3 paving
uniform float tint = 0.16;
uniform float mown = 0.0; // stripes in the width of a phone
uniform vec2 lamp = vec2(0.5, 0.42);
uniform vec3 accent : source_color = vec3(1.0);
uniform float turn = 0.0; // so that two games do not look the same

float dice(vec2 n) {
	return fract(sin(dot(n, vec2(12.9898, 78.233))) * 43758.5453);
}

float twig(vec2 p, vec2 from, float way, float long) {
	vec2 q = p - from;
	q = vec2(dot(q, vec2(cos(way), sin(way))), dot(q, vec2(-sin(way), cos(way)))) / long;
	vec2 uv = vec2(q.x, 0.5 + q.y);
	float on = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.02, uv.y) * step(uv.y, 0.98);
	return on * textureLod(branch, uv, 2.6).a;
}

void fragment() {
	// One unit is the width of a phone.
	float wide = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 whole = wide < 1.0 ? vec2(1.0, 1.0 / wide) : vec2(wide, 1.0) * 1.3;
	vec2 p = UV * whole;
	vec2 s = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p;
	vec3 wider = texture(soil, s * 0.23 + 0.37).rgb;
	vec3 m;
	float c;
	float deep = 1.0;
	if (kind == 0) {
		m = mix(texture(ground, s * 2.3).rgb, texture(ground, s.yx * 1.45 + 0.3).rgb, 0.35);
		c = (0.35 + 1.05 * m.b) * (0.72 + 0.55 * wider.b);
		if (mown > 0.0) {
			c *= 1.0 + 0.17 * clamp(sin((p.x * 0.35 + p.y) * mown * 3.1416) * 30.0, -1.0, 1.0);
		}
		deep = 0.9;
	} else if (kind == 1) {
		m = texture(ground, s * 1.5).rgb;
		c = 0.45 + 0.75 * m.b + 0.35 * (wider.b - 0.5);
		deep = 1.3;
	} else if (kind == 2) {
		m = mix(texture(ground, s * 0.75).rgb, texture(ground, s.yx * 2.1).rgb, 0.3);
		c = 0.75 + 0.45 * m.b;
		deep = 1.1;
	} else {
		// Slabs laid half over each other, each a little different.
		vec2 g = p * 4.0;
		g.x += 0.5 * mod(floor(g.y), 2.0);
		vec2 slab = floor(g);
		vec2 in_it = fract(g);
		float own = dice(slab);
		m = texture(ground, s * 1.1 + own * 3.0).rgb;
		vec2 edge = min(in_it, 1.0 - in_it);
		float near = min(edge.x, edge.y);
		c = (0.66 + 0.30 * own) * (0.70 + 0.55 * m.b);
		c *= 0.28 + 0.72 * smoothstep(0.008, 0.035, near);
		// Worn edges take the light on two sides.
		c *= 1.0 + 0.35 * smoothstep(0.07, 0.03, min(in_it.x, in_it.y)) * smoothstep(0.02, 0.035, near);
		deep = 0.7;
	}
	vec2 slope = (m.rg - 0.5) * 2.0;
	float lit = clamp(0.80 - dot(slope, vec2(0.55, 0.75)) * deep, 0.15, 1.7);
	float far = length((UV - lamp) * whole);
	float pool = 0.34 + 0.95 * exp(-far * far * 2.3);
	float shade = max(max(twig(p, vec2(whole.x + 0.08, whole.y * 0.72), 2.75, 0.85), twig(p, vec2(whole.x + 0.10, whole.y * 0.90), 2.95, 1.05)),
			max(twig(p, vec2(-0.10, whole.y * 0.16), 0.45, 0.70), twig(p, vec2(whole.x + 0.05, whole.y * 1.04), 3.45, 0.9)));
	float light = tint * c * lit * pool * (1.0 - 0.55 * shade);
	COLOR = vec4(vec3(light) + accent * light * 0.10 * exp(-far * far * 4.0), 1.0);
}
