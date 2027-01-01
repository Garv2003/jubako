shader_type spatial;
render_mode unshaded, fog_disabled;
// Water at night: dark when looked into, bright where it mirrors the sky, and a
// broken path of light under the moon.

uniform sampler2D drifts : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.035);
uniform vec3 low : source_color = vec3(0.17); // the sky at the horizon
uniform vec3 moon_at = vec3(0.3, 0.25, -1.0);
uniform float waves = 1.0; // how big they are
uniform float rough = 0.55;
uniform vec2 moved = vec2(0.0);
uniform float edge = 200.0; // where it ends in the mist

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = (place.xz + moved) / waves;
	float away = length(VERTEX);
	float calm = 1.0 / (1.0 + away * 0.03);
	vec2 s = texture(drifts, p * vec2(0.05, 0.085) + TIME * vec2(0.006, 0.011)).rg - 0.5;
	s += texture(drifts, p * vec2(0.13, 0.19) - TIME * vec2(0.013, 0.008)).rg - 0.5;
	s += (texture(drifts, p * 0.41 + TIME * vec2(-0.02, 0.024)).rg - 0.5) * 0.7;
	vec3 n = normalize(vec3(s.x * rough, 1.0, s.y * rough));
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float face = clamp(dot(n, eye), 0.0, 1.0);
	float mirror = 0.03 + 0.97 * pow(1.0 - face, 5.0);
	vec3 back = reflect(-eye, n);
	vec3 sky = mix(low, vec3(0.02), 1.0 - exp(-max(back.y, 0.0) * 5.0));
	float glint = pow(max(0.0, dot(back, normalize(moon_at))), 180.0) * 0.9 + pow(max(0.0, dot(back, normalize(moon_at))), 26.0) * 0.10;
	vec3 c = mix(deep * (1.0 + s.y * 2.2), sky, mirror) + glint;
	c += smoothstep(0.30, 0.9, s.x + s.y) * 0.07 * calm;
	ALBEDO = mix(c, low, smoothstep(edge * 0.35, edge, away));
}
