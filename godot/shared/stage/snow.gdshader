shader_type spatial;
// Snow at night: soft drifts from the wind, grains that glitter as you pass,
// and light that goes a little way in, so its shadows are never black.

uniform sampler2D relief : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.62);
uniform float glitter = 1.0;
uniform vec2 moved = vec2(0.0); // how far the ground has gone by

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	place.xz += moved;
}

void fragment() {
	vec2 p = place.xz;
	float away = length(VERTEX);
	// Ripples lie across the wind and are longer than they are deep.
	vec3 drift = texture(relief, p * vec2(0.045, 0.075)).rgb;
	vec3 fine = texture(relief, p.yx * 0.31).rgb;
	vec2 slope = (drift.rg - 0.5) * 0.9 + (fine.rg - 0.5) * 0.55 * smoothstep(40.0, 5.0, away);
	NORMAL = normalize((VIEW_MATRIX * vec4(slope.x, 1.0, slope.y, 0.0)).xyz);
	vec2 cell = floor(p * 26.0);
	float pick = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	vec2 spot = fract(p * 26.0) - 0.5;
	float turn = fract(pick * 71.0 + dot(VIEW, vec3(3.1, 5.7, 1.3)) * 2.0);
	float spark = step(0.965, pick) * smoothstep(0.86, 1.0, turn) * smoothstep(0.35, 0.0, length(spot)) * smoothstep(26.0, 7.0, away);
	ALBEDO = tint * (0.86 + 0.28 * drift.b);
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	EMISSION = tint * 0.035 + vec3(spark * glitter);
}
