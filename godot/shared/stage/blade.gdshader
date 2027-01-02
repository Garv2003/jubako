shader_type spatial;
render_mode cull_disabled;
// Blades that stand on a field. The root is dark, the tip is pale and moves in
// the wind. All of them take the light of the ground, so they never flicker.

uniform vec3 tint : source_color = vec3(0.34);
uniform vec2 stripe = vec2(0.0);
uniform float wind = 1.0;

varying float up;
varying float tone;

void vertex() {
	up = UV.y;
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float gust = sin(TIME * 1.6 + root.x * 0.9 + root.z * 0.6) + 0.5 * sin(TIME * 3.7 + root.x * 2.3);
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world.x += gust * 0.014 * up * up * wind;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	tone = COLOR.r;
	if (dot(stripe, stripe) > 0.0) {
		tone *= 1.0 + 0.24 * clamp(sin(dot(root.xz, stripe) * PI) * 9.0, -1.0, 1.0);
	}
}

void fragment() {
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALBEDO = tint * tone * (0.35 + 1.15 * up);
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
}
