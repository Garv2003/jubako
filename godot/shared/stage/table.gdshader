shader_type canvas_item;
// A table at night, from above: boards or cloth, a lamp, and the moon through a
// window with branches before it. Nothing moves, so the screen can rest.

uniform sampler2D relief : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D drifts : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float tint = 0.15;
uniform float cloth = 0.0; // 0 wood, 1 cloth
uniform float moon = 1.0;
uniform vec2 lamp = vec2(0.5, 0.42);
uniform vec3 accent : source_color = vec3(1.0);

float dice(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

void fragment() {
	// One unit is the width of a phone.
	vec2 size = SCREEN_PIXEL_SIZE.yx / SCREEN_PIXEL_SIZE.x;
	float wide = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 p = UV * (wide < 1.0 ? vec2(1.0, 1.0 / wide) : vec2(wide, 1.0) * 1.3);
	vec2 whole = wide < 1.0 ? vec2(1.0, 1.0 / wide) : vec2(wide, 1.0) * 1.3;
	float c;
	if (cloth < 0.5) {
		// Boards run up the table, each from another tree.
		float board = floor(p.x * 4.0);
		float x = fract(p.x * 4.0);
		float own = dice(board + 3.0);
		vec2 g = vec2(p.x * 2.6 + own * 7.0, p.y * 0.20 + own * 3.0);
		float wave = texture(drifts, g * vec2(0.25, 0.6)).a;
		float ring = sin((g.x * 6.0 + wave * 7.0) * 6.2832) * 0.5 + 0.5;
		float line = texture(relief, vec2(p.x * 3.2 + own, p.y * 0.12)).b;
		c = tint * (0.72 + 0.22 * own + 0.16 * ring + 0.55 * (line - 0.5));
		float joint = smoothstep(0.0, 0.012, x) * smoothstep(0.0, 0.012, 1.0 - x);
		c *= 0.35 + 0.65 * joint;
		c += tint * 0.25 * smoothstep(0.03, 0.014, x) * joint;
	} else {
		float weave = texture(relief, p * 5.0).a - 0.5;
		float worn = texture(drifts, p * 0.35).a - 0.5;
		c = tint * (0.86 + weave * 0.45 + worn * 0.35);
	}
	// The lamp: a pool that is brightest in the middle.
	float far = length((UV - lamp) * whole);
	float pool = 0.22 + 1.0 * exp(-far * far * 2.6);
	// The window lies slanted over a lower corner.
	vec2 w = (UV - vec2(0.80, 0.84)) * whole;
	w = mat2(vec2(0.90, 0.34), vec2(-0.42, 0.90)) * w / vec2(0.44, 0.62);
	vec2 pane = abs(fract(w * vec2(2.0, 2.0) + 0.0) - 0.5);
	float inside = smoothstep(0.5, 0.47, abs(w.x)) * smoothstep(0.5, 0.47, abs(w.y));
	float bars = smoothstep(0.49, 0.455, pane.x) * smoothstep(0.49, 0.465, pane.y);
	float leaves = smoothstep(0.40, 0.60, textureLod(drifts, w * vec2(0.20, 0.26) + 0.31, 2.0).a);
	float shine = inside * bars * mix(0.25, 1.0, leaves) * moon;
	COLOR = vec4(vec3(c) * (pool + shine * 0.85) + accent * c * 0.10 * exp(-far * far * 4.0), 1.0);
}
