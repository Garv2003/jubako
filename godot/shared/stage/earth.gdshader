shader_type spatial;
// Trodden earth with small stones, or sand if it is smooth.

uniform sampler2D soil : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(0.30);
uniform float size = 1.8;
uniform float rough = 1.0;
uniform vec2 moved = vec2(0.0);

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	place.xz += moved;
}

void fragment() {
	vec2 p = place.xz;
	vec3 fine = texture(soil, p / size).rgb;
	vec3 wide = texture(soil, mat2(vec2(0.6, 0.8), vec2(-0.8, 0.6)) * p / (size * 5.3)).rgb;
	vec2 slope = ((fine.rg - 0.5) * 1.5 * smoothstep(40.0, 5.0, length(VERTEX)) + (wide.rg - 0.5) * 0.8) * rough;
	NORMAL = normalize((VIEW_MATRIX * vec4(slope.x, 1.0, slope.y, 0.0)).xyz);
	ALBEDO = tint * mix(0.9, 0.35 + 0.8 * fine.b + 0.45 * wide.b, 0.4 + 0.6 * rough);
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
}
